-- Dragon Haven : actions sur les dragons et les œufs (boutique, éclosion, nourrissage, vente,
-- surnoms, croisement). Chaque action est validée côté serveur ; le client ne fait qu'afficher.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local BuildingService = require(script.Parent:WaitForChild("BuildingService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local Timeout = require(script.Parent:WaitForChild("LeaderboardTimeout"))

local DragonService = {}
local Actions = {}
DragonService.Actions = Actions

local rng = Random.new()
-- tirage d'un croisement, dans [0, 1) ; remplacé par les tests
DragonService.Roll = function()
	return rng:NextNumber()
end
local settle = BuildingService.Settle

-- Seuls les dragons concernés sont reconstruits, pas le bâtiment
local function renderHabitat(player, data, id, t)
	if id then
		PlotService.RenderDragons(player, data, id, t)
	end
end

-- Inscrit une espèce dans le livre des dragons. Renvoie true si c'est une nouvelle découverte.
local function registerBook(data, species, via, t)
	local entry = data.book[species]
	if entry then
		entry.count += 1
		return false
	end
	data.book[species] = { at = t, via = via, count = 1 }
	return true
end

local FILTER_LIMIT = 10 -- s : passé ce délai, le filtre est tenu pour en panne

-- remplacées par les tests
DragonService.FilterDeps = {
	clock = os.clock,
	wait = task.wait,
	spawn = task.spawn,
	filter = function(text, userId)
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end,
}

-- Filtre un texte écrit par un joueur pour l'afficher à tous (surnoms visibles au-dessus des dragons).
-- Renvoie nil si le filtrage échoue ou ne répond pas à temps : dans ce cas on n'affiche rien.
function DragonService.FilterForBroadcast(text, userId)
	local deps = DragonService.FilterDeps
	local ok, filtered = pcall(Timeout, deps, function()
		return deps.filter(text, userId)
	end, function()
		return FILTER_LIMIT
	end)
	return ok and filtered or nil
end

-- Ajoute un œuf à la couveuse, avec un identifiant stable (le client désigne l'œuf par cet identifiant)
local function addEgg(data, species, readyAt, source)
	local id = data.nextEggId
	data.nextEggId += 1
	table.insert(data.eggs, { id = id, species = species, readyAt = readyAt, source = source })
end
DragonService.AddEgg = addEgg -- aussi pour l'œuf exclusif en gemmes (GemService)

function Actions.buyEgg(player, prof, t, species)
	local data = prof.data
	local def = type(species) == "string" and Config.Dragons[species]
	if not def or not def.eggCost then
		return false
	end
	local minLevel = Config.SpeciesMinLevel(species)
	if Progression.PlayerLevel(data) < minLevel then
		return false, "Reach level " .. minLevel .. " to buy this egg."
	end
	if #data.eggs >= Config.HatcheryCapacityFor(data) then
		return false, "Your hatchery is full: sell an egg or add a nest with 💎."
	end
	if data.gold < def.eggCost then
		return false, "Not enough gold."
	end
	data.gold -= def.eggCost
	addEgg(data, species, t + def.hatchTime, "shop")
	QuestService.Track(player, data, "eggsBought")
	PlotService.RenderHatchery(player, data, t)
	return true, def.name .. " egg added to your hatchery!"
end

-- Vendre un œuf de la couveuse (pas de place pour le dragon, ou nid à libérer) : la moitié du prix
-- d'achat de base (Config.EggSellValue), en or.
function Actions.sellEgg(player, prof, t, eggId)
	local data = prof.data
	if type(eggId) ~= "number" then
		return false
	end
	for i, egg in ipairs(data.eggs) do
		if egg.id == eggId then
			local value = Config.EggSellValue(egg.species, egg.source)
			table.remove(data.eggs, i)
			data.gold += value
			PlotService.RenderHatchery(player, data, t)
			return true, Config.Dragons[egg.species].name .. " egg sold for " .. value .. " 💰"
		end
	end
	return false
end

function Actions.placeEgg(player, prof, t, eggId, habitatId)
	local data = prof.data
	if type(eggId) ~= "number" or (type(habitatId) ~= "string" and type(habitatId) ~= "number") then
		return false
	end
	local egg, index
	for i, e in ipairs(data.eggs) do
		if e.id == eggId then
			egg, index = e, i
			break
		end
	end
	habitatId = tostring(habitatId)
	local b = data.buildings[habitatId]
	if not egg or not b or b.kind ~= "habitat" then
		return false
	end
	if egg.readyAt > t then
		return false, "This egg is not ready yet."
	end
	if not Config.CanLiveIn(egg.species, b.element) then
		return false, "This dragon can't live in that habitat."
	end
	if #Config.HabitatDragons(data, habitatId) >= Config.HabitatStats(b).capacity then
		return false, "This habitat is full."
	end
	settle(data, habitatId, t)
	local def = Config.Dragons[egg.species]
	local id = tostring(data.nextId)
	data.nextId += 1
	local source = egg.source or "shop"
	data.dragons[id] = { species = egg.species, level = 1, habitat = habitatId, source = source, born = t }
	table.remove(data.eggs, index)
	local discovered = registerBook(data, egg.species, source, t)
	-- espèce déjà connue : moitié de l'XP, arrondie en dessous
	Progression.AddXp(player, data, discovered and def.xp or def.xp // 2)
	QuestService.Track(player, data, "hatched")
	renderHabitat(player, data, habitatId, t)
	PlotService.RenderHatchery(player, data, t)
	if discovered then
		return true, def.name .. " hatched! New species in your Dragon Book 📖"
	end
	return true, def.name .. " hatched! 🐉"
end

-- Donner count unités d'un aliment à un dragon. Le client choisit l'aliment et la quantité voulue ; la
-- croissance gagnée et la quantité vraiment mangée (jamais plus que ce qu'il possède, ni au-delà du
-- niveau maximum) sont calculées ici (Config.FeedResult).
function Actions.feed(player, prof, t, dragonId, foodId, count)
	local data = prof.data
	local dragon = data.dragons[tostring(dragonId)]
	local food = type(foodId) == "string" and Config.FoodById[foodId]
	if not dragon or not food or type(count) ~= "number" or count % 1 ~= 0 or count < 1 then
		return false
	end
	if dragon.level >= Config.MaxLevel then
		return false, "Max level reached."
	end
	count = math.min(count, Config.FoodCount(data, food.id))
	if count < 1 then
		return false, "You have no " .. food.name .. " left. Grow some at your farm!"
	end
	local before = dragon.level
	local level, growth, used = Config.FeedResult(before, dragon.growth or 0, food, count)
	if not InventoryService.Take(data, food.id, used) then
		return false
	end
	dragon.growth = growth > 0 and growth or nil
	local payload = { food = food.id, used = used, from = before, to = level }
	local name = Config.DragonDisplayName(dragon)
	if level == before then
		return true, string.format("%s ate %d %s", name, used, food.icon), payload
	end
	settle(data, dragon.habitat, t) -- l'or produit jusqu'ici, avant le changement de niveau
	dragon.level = level
	local xp = 0
	for l = before + 1, level do
		xp += 3 * l
	end
	Progression.AddXp(player, data, xp)
	QuestService.Track(player, data, "fed", level - before)
	renderHabitat(player, data, dragon.habitat, t)
	if Config.StageIndex(level) > Config.StageIndex(before) then
		return true, name .. " grew into " .. Config.WithArticle(Config.Stage(level).name) .. "! ✨", payload
	end
	return true, name .. " reached level " .. level .. "!", payload
end

function Actions.sellDragon(player, prof, t, dragonId)
	local data = prof.data
	dragonId = tostring(dragonId)
	local dragon = data.dragons[dragonId]
	if not dragon then
		return false
	end
	if Config.BreedingParents(data)[dragonId] then
		return false, "This dragon is breeding. You can release it after collecting the egg."
	end
	-- sans dragon, ni or, ni combat : un joueur sans le prix d'un œuf resterait bloqué pour toujours
	if next(data.dragons, next(data.dragons)) == nil then
		return false, "You can't release your last dragon."
	end
	settle(data, dragon.habitat, t)
	local value = Config.SellValue(dragon)
	data.dragons[dragonId] = nil
	local slot = table.find(data.team, dragonId)
	if slot then
		table.remove(data.team, slot)
	end
	if data.favorite == dragonId then
		data.favorite = nil
	end
	data.gold += value
	renderHabitat(player, data, dragon.habitat, t)
	return true, Config.DragonDisplayName(dragon) .. " released: +" .. value .. " 💰"
end

-- Surnom : texte filtré par Roblox (visible par tous au-dessus du dragon), un renommage par minute.
-- Un texte vide rend au dragon le nom de son espèce.
function Actions.renameDragon(player, prof, t, dragonId, text)
	local data = prof.data
	local dragon = data.dragons[tostring(dragonId)]
	-- longueur brute bornée avant tout traitement (un client modifié peut envoyer des Mo de texte)
	if not dragon or type(text) ~= "string" or #text > 200 then
		return false
	end
	text = text:gsub("[%c]", ""):match("^%s*(.-)%s*$")
	local len = utf8.len(text)
	if not len then
		return false, "Invalid name."
	end
	if len > Config.NicknameMaxLength then
		return false, "Names can be " .. Config.NicknameMaxLength .. " characters at most."
	end
	local clock = os.clock()
	if prof.lastRename and clock - prof.lastRename < Config.NicknameCooldown then
		return false, "Wait " .. math.ceil(Config.NicknameCooldown - (clock - prof.lastRename)) .. "s before renaming again."
	end
	local previousRename = prof.lastRename
	prof.lastRename = clock
	if len == 0 then
		dragon.nickname = nil
	else
		local filtered = DragonService.FilterForBroadcast(text, player.UserId)
		if not filtered then
			-- le filtre est en panne : le délai d'une minute n'est pas consommé
			prof.lastRename = previousRename
			return false, "Names can't be checked right now. Try again later."
		end
		dragon.nickname = filtered
	end
	PlotService.HiddenNicknames[dragon] = nil
	renderHabitat(player, data, dragon.habitat, t)
	return true, "Name saved: " .. Config.DragonDisplayName(dragon)
end

-- À l'arrivée du joueur : les surnoms enregistrés sont filtrés à nouveau (règles de modération actuelles).
-- Les filtrages partent en parallèle pour ne pas retarder le chargement. Si le service de filtrage
-- est en panne, le surnom est gardé dans la sauvegarde mais pas affiché sur l'île (PlotService.HiddenNicknames).
function DragonService.RefilterNicknames(player, data)
	local pending = 0
	for _, dragon in pairs(data.dragons) do
		if dragon.nickname then
			pending += 1
			task.spawn(function()
				local filtered = DragonService.FilterForBroadcast(dragon.nickname, player.UserId)
				if filtered then
					dragon.nickname = filtered
					PlotService.HiddenNicknames[dragon] = nil
				else
					PlotService.HiddenNicknames[dragon] = true
				end
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
end

-- Les parents quittent leur habitat pour la plateforme, puis y reviennent à la récolte
local function renderParents(player, data, br, t)
	for _, id in ipairs({ br.idA, br.idB }) do
		local dragon = data.dragons[id]
		if dragon then
			renderHabitat(player, data, dragon.habitat, t)
		end
	end
end

function Actions.breed(player, prof, t, idA, idB)
	local data = prof.data
	if data.breeding then
		return false, "A breeding is already in progress."
	end
	idA, idB = tostring(idA), tostring(idB)
	if idA == idB then
		return false, "Pick two different dragons."
	end
	local a, b = data.dragons[idA], data.dragons[idB]
	if not a or not b then
		return false
	end
	if a.level < Config.BreedMinLevel or b.level < Config.BreedMinLevel then
		return false, "Both dragons must be level " .. Config.BreedMinLevel .. " or higher."
	end
	if not InventoryService.PayValue(data, Config.BreedFoodCost) then
		return false, "Breeding costs " .. Config.BreedFoodCost .. " 🍖 of food."
	end
	local odds, prismora = Config.BreedOdds(a.species, b.species)
	local roll, acc = DragonService.Roll(), 0
	local result = odds[#odds].species
	for _, o in ipairs(odds) do
		acc += o.chance
		if roll <= acc then
			result = o.species
			break
		end
	end
	-- recette de Prismora : certaine au dernier essai ; le compteur est tenu dès le lancement, il n'y a
	-- pas d'annulation
	if prismora then
		if data.prismoraTries >= Config.PrismoraGuarantee - 1 then
			result = "Prismora"
		end
		data.prismoraTries = if result == "Prismora" then 0 else data.prismoraTries + 1
	end
	local duration = Config.BreedFixedTime(odds) or Config.Dragons[result].breedTime
	-- parents gardés pour l'historique et la plateforme (le client les voit ; seul le résultat reste caché).
	-- idA / idB : dragons absents de leur habitat pendant le croisement (Config.BreedingParents)
	data.breeding = {
		species = result, startedAt = t, readyAt = t + duration,
		a = a.species, b = b.species, idA = idA, idB = idB, levelA = a.level, levelB = b.level,
	}
	Progression.AddXp(player, data, 10)
	QuestService.Track(player, data, "breeds")
	PlotService.RenderSanctuary(player, data, t)
	renderParents(player, data, data.breeding, t)
	return true, "Breeding started! 💞"
end

function Actions.collectBreed(player, prof, t)
	local data = prof.data
	local br = data.breeding
	if not br then
		return false
	end
	if br.readyAt > t then
		return false, "The breeding isn't finished yet."
	end
	if #data.eggs >= Config.HatcheryCapacityFor(data) then
		return false, "Your hatchery is full: sell an egg or add a nest with 💎."
	end
	local def = Config.Dragons[br.species]
	addEgg(data, br.species, t + def.hatchTime, "breeding")
	data.breeding = nil
	-- historique des croisements (les plus récents à la fin) ; « new » : espèce jamais obtenue avant
	if br.a and br.b then
		table.insert(data.breedHistory, { a = br.a, b = br.b, result = br.species, at = t, new = data.book[br.species] == nil })
		while #data.breedHistory > Config.BreedHistoryMax do
			table.remove(data.breedHistory, 1)
		end
	end
	PlotService.RenderSanctuary(player, data, t)
	PlotService.RenderHatchery(player, data, t)
	renderParents(player, data, br, t)
	return true, "It's " .. Config.WithArticle(def.name) .. " egg! It went to your hatchery.", { species = br.species, new = data.book[br.species] == nil }
end

return DragonService
