-- Dragon Haven : objectifs du nouveau joueur. Module pur : tout se déduit des données (State), rien
-- n'est enregistré. L'objectif affiché est le premier de la liste qui n'est pas encore fait.
local Config = require(script.Parent.Config)
local EggHome = require(script.Parent.EggHome)

local Goals = {}

-- Au-delà, le joueur connaît le jeu : plus aucun objectif (preuves qui ne reculent jamais)
Goals.VeteranLevel = 8
Goals.VeteranWins = 5

local function stat(data, name)
	return data.stats and data.stats[name] or 0
end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do
		n += 1
	end
	return n
end

local function veteran(data)
	return (Config.LevelFromXp(data.xp or 0)) >= Goals.VeteranLevel
		or count(data.campaign) >= Goals.VeteranWins
		or count(data.breedHistory) > 0
		or stat(data, "breeds") > 0
end

local function maxDragonLevel(data)
	local best = 0
	for _, d in pairs(data.dragons) do
		best = math.max(best, d.level)
	end
	return best
end

-- Dragons du plus haut niveau au plus bas (égalité : le plus ancien)
local function strongest(data)
	local ids = {}
	for id in pairs(data.dragons) do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local da, db = data.dragons[a], data.dragons[b]
		if da.level ~= db.level then
			return da.level > db.level
		end
		return tonumber(a) < tonumber(b)
	end)
	return ids
end

-- Preuves qu'un ancien joueur a déjà cultivé et récolté. L'inventaire n'en est pas une : un panier
-- acheté en gemmes puis mangé ferait valider puis revenir l'objectif.
local function harvested(data)
	return stat(data, "harvests") > 0 or count(data.campaign) > 0 or count(data.book) >= 2
end

----------------------------------------------------------------------
-- Où mener le joueur : { menu, tab?, building?, dragon?, egg?, species?, kind?, element?, stage? }
-- Chaque fonction renvoie la destination, et un texte plus précis quand l'objectif affiché doit changer.
----------------------------------------------------------------------

local function playerLevel(data)
	return (Config.LevelFromXp(data.xp or 0))
end

-- Ce qui rapporte : l'or d'un habitat, sinon une récolte mûre (XP, donc bientôt une récompense de niveau),
-- sinon attendre devant un habitat habité. Lancer une culture coûte de l'or : on n'y envoie pas.
local function goEarn(data, now, text)
	local habitats = Config.SortedBuildingIds(data, "habitat")
	for _, id in ipairs(habitats) do
		if Config.HabitatGold(data, id, now) >= 1 then
			return { menu = "world", building = id }, text
		end
	end
	for _, id in ipairs(Config.SortedBuildingIds(data, "farm")) do
		if Config.FarmStatus(data.buildings[id], now) > 0 then
			return { menu = "farm", building = id }, text
		end
	end
	for _, id in ipairs(habitats) do
		if #Config.HabitatDragons(data, id) > 0 then
			return { menu = "world", building = id }, text
		end
	end
	return { menu = "build", kind = "habitat" }, text
end

local function goFarm(data, now)
	local farm = Config.SortedBuildingIds(data, "farm")[1]
	if not farm then
		return { menu = "build", kind = "farm" }
	end
	local cost = Config.Foods[1].cost
	if not next(data.buildings[farm].jobs or {}) and data.gold < cost then
		return goEarn(data, now, "Earn " .. cost .. " gold to grow food")
	end
	return { menu = "farm", building = farm }
end

local function goFeed(data, now, id)
	if Config.InventoryValue(data) <= 0 then
		return goFarm(data, now)
	end
	return { menu = "dragon", dragon = id or strongest(data)[1] }
end

-- memo : table vide créée par l'objectif, pour ne chercher qu'une fois un emplacement libre (voir EggHome)
local function lookup(data, egg, memo)
	return EggHome.For(data, egg, memo).list[1]
end

-- Premier œuf de la couveuse que le serveur accepterait d'éclore, parmi ceux que le filtre garde
local function hatchable(data, memo, wanted)
	for _, egg in ipairs(data.eggs) do
		if (not wanted or wanted(egg)) and lookup(data, { kind = "hatchery", id = egg.id }, memo).freeNow then
			return { menu = "hatchery", egg = egg.id }
		end
	end
	return nil
end

-- buy = habitat manquant (EggHome)
local function goHabitat(data, now, buy)
	local what = Config.WithArticle(Config.Elements[buy.element].name) .. " habitat"
	if buy.missingLevel then
		return goEarn(data, now, "Reach level " .. buy.missingLevel .. " for " .. what)
	end
	if not buy.space then
		return { menu = "build", kind = "expand" }, "Make room for " .. what
	end
	if data.gold < buy.cost then
		return goEarn(data, now, "Earn " .. buy.cost .. " gold for " .. what)
	end
	return { menu = "build", kind = "habitat", element = buy.element }, "Build " .. what
end

-- Acheter un œuf qui aura une place tout de suite : le moins cher parmi les espèces que le filtre garde.
-- Sans place nulle part : l'habitat le moins cher d'abord.
local function goBuyEgg(data, now, memo, wanted)
	if #data.eggs >= Config.HatcheryCapacityFor(data) then
		return { menu = "hatchery" }, "Free a nest in your hatchery"
	end
	local level = playerLevel(data)
	local pick, missing
	for _, species in ipairs(Config.DragonOrder) do
		local def = Config.Dragons[species]
		if def.eggCost and level >= Config.SpeciesMinLevel(species) and (not wanted or wanted(species)) then
			local entry = lookup(data, { kind = "gold", species = species }, memo)
			if entry.home then
				if not pick or def.eggCost < Config.Dragons[pick].eggCost then
					pick = species
				end
			elseif not missing or entry.buy.cost < missing.cost then
				missing = entry.buy
			end
		end
	end
	if not pick then
		if missing then
			return goHabitat(data, now, missing)
		end
		return goEarn(data, now)
	end
	local egg = Config.WithArticle(Config.Dragons[pick].name) .. " egg"
	local cost = Config.Dragons[pick].eggCost
	if data.gold < cost then
		return goEarn(data, now, "Earn " .. cost .. " gold for " .. egg)
	end
	return { menu = "shop", tab = "supplies", species = pick }, "Buy " .. egg
end

local function goHatch(data, now)
	local memo = {}
	local go = hatchable(data, memo)
	if go then
		return go
	end
	local egg = data.eggs[1]
	if egg then
		return goHabitat(data, now, lookup(data, { kind = "hatchery", id = egg.id }, memo).buy)
	end
	return goBuyEgg(data, now, memo) -- œuf revendu avant d'éclore
end

local function goSecondSpecies(data, now)
	local function newEgg(egg)
		return not data.book[egg.species]
	end
	local memo = {}
	local go = hatchable(data, memo, newEgg)
	if go then
		return go, "Hatch your new egg"
	end
	for _, egg in ipairs(data.eggs) do
		if newEgg(egg) then
			return goHabitat(data, now, lookup(data, { kind = "hatchery", id = egg.id }, memo).buy)
		end
	end
	return goBuyEgg(data, now, memo, function(species)
		return not data.book[species]
	end)
end

-- Pour croiser il faut un deuxième dragon, de n'importe quelle espèce
local function goSecondDragon(data, now)
	local memo = {}
	local go = hatchable(data, memo)
	if go then
		return go, "Hatch a second dragon"
	end
	return goBuyEgg(data, now, memo)
end

----------------------------------------------------------------------
-- Liste ordonnée. done(data) ; go(data, now) : voir plus haut.
----------------------------------------------------------------------

Goals.List = {
	{
		id = "feed", icon = "🍖", text = "Feed your dragon to level 2",
		done = function(data)
			return stat(data, "fed") > 0 or maxDragonLevel(data) >= 2
		end,
		go = function(data, now)
			return goFeed(data, now)
		end,
	},
	{
		id = "plant", icon = "🌱", text = "Grow food on your farm",
		done = function(data)
			return stat(data, "planted") > 0 or harvested(data)
		end,
		go = goFarm,
	},
	{
		id = "buyEgg", icon = "🥚", text = "Buy a dragon egg",
		done = function(data)
			-- nextEggId et nextId ne baissent jamais : un œuf est entré en couveuse, un dragon est né
			return stat(data, "eggsBought") > 0 or (data.nextEggId or 1) > 1 or (data.nextId or 2) > 2
		end,
		go = function(data, now)
			return goBuyEgg(data, now, {})
		end,
	},
	{
		id = "hatch", icon = "🐣", text = "Hatch your egg",
		done = function(data)
			return stat(data, "hatched") > 0 or (data.nextId or 2) > 2
		end,
		go = goHatch,
	},
	{
		id = "harvest", icon = "🌾", text = "Harvest your farm",
		done = harvested,
		go = goFarm,
	},
	{
		id = "collect", icon = "💰", text = "Collect gold from a habitat",
		done = function(data)
			return stat(data, "goldCollected") > 0 or (data.maxUpgrades or 0) > 0 or count(data.expansions) > 0
		end,
		go = function(data, now)
			return goEarn(data, now)
		end,
	},
	{
		-- trois niveaux gagnés (compteur) plutôt qu'« un dragon au niveau 4 » : relâcher le dragon
		-- ferait revenir l'objectif
		id = "train", icon = "💪", text = "Level up your dragons 3 times",
		done = function(data)
			return stat(data, "fed") >= 3 or maxDragonLevel(data) >= 4 or count(data.campaign) > 0
		end,
		go = function(data, now)
			local go, text = goFeed(data, now)
			return go, text or string.format("Level up your dragons (%d/3)", stat(data, "fed"))
		end,
	},
	{
		id = "battle", icon = "⚔️", text = "Win your first battle",
		done = function(data)
			return count(data.campaign) > 0 or stat(data, "battlesWon") > 0
		end,
		go = function()
			return { menu = "battle", stage = "1" }
		end,
	},
	{
		id = "habitat", icon = "🏠", text = "Build a second habitat",
		done = function(data)
			-- le record de bâtiments ne baisse pas : vendre ne fait pas revenir l'objectif
			return (data.maxBuildings or 0) >= 3
		end,
		go = function(data, now)
			local water = Config.Elements.Water
			if data.gold < water.habitatCost then
				return goEarn(data, now, "Earn " .. water.habitatCost .. " gold for a Water habitat")
			end
			return { menu = "build", kind = "habitat", element = "Water" }
		end,
	},
	{
		id = "species", icon = "📖", text = "Discover a second species",
		done = function(data)
			return count(data.book) >= 2
		end,
		go = goSecondSpecies,
	},
	{
		id = "breed", icon = "💞", text = "Breed two dragons",
		done = function(data)
			return data.breeding ~= nil or stat(data, "breeds") > 0 or count(data.breedHistory) > 0
		end,
		go = function(data, now)
			local ids = strongest(data)
			local second = ids[2] and data.dragons[ids[2]]
			if not second then
				return goSecondDragon(data, now)
			end
			if second.level < Config.BreedMinLevel then
				local go, text = goFeed(data, now, ids[2])
				return go, text or "Get a 2nd dragon to level " .. Config.BreedMinLevel
			end
			if Config.InventoryValue(data) < Config.BreedFoodCost then
				local go, text = goFarm(data, now)
				return go, text or "Grow food to breed dragons"
			end
			return { menu = "sanctuary" }
		end,
	},
}

-- Premier objectif non fait { id, icon, text, go }, son rang et le total. nil quand tout est fait.
-- now = heure du serveur (or des habitats et récoltes mûres).
function Goals.Current(data, now)
	if veteran(data) then
		return nil
	end
	for rank, goal in ipairs(Goals.List) do
		if not goal.done(data) then
			local go, text = goal.go(data, now)
			return { id = goal.id, icon = goal.icon, text = text or goal.text, go = go }, rank, #Goals.List
		end
	end
	return nil
end

return Goals
