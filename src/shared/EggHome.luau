-- Dragon Haven : où ira le dragon d'un œuf ? Module pur, pour avertir avant l'achat.
-- Règle du serveur à l'éclosion (placeEgg) : un habitat de l'un des éléments de l'espèce, avec moins de
-- dragons que sa capacité. Il ne réserve rien pour les œufs en couveuse : on compte ici ces places
-- « promises », pour ne pas annoncer deux fois la même.
local Config = require(script.Parent.Config)
local Grid = require(script.Parent.Grid)

local EggHome = {}

-- Places libres de chaque habitat : { [id] = n }, et les ids triés
local function freeSpots(data)
	local free, ids = {}, Config.SortedBuildingIds(data, "habitat")
	for _, id in ipairs(ids) do
		local capacity = Config.HabitatStats(data.buildings[id]).capacity
		free[id] = math.max(0, capacity - #Config.HabitatDragons(data, id))
	end
	return free, ids
end

local function fits(data, species, id)
	return Config.CanLiveIn(species, data.buildings[id].element)
end

-- Loge une liste d'espèces au mieux (un hybride peut laisser sa place et aller ailleurs).
-- Renvoie, pour chaque rang, true si l'œuf a trouvé une place.
local function lodge(data, list)
	local free, ids = freeSpots(data)
	local taken = {} -- [habitat] = rangs logés
	local function place(i, seen)
		for _, id in ipairs(ids) do
			if not seen[id] and free[id] > 0 and fits(data, list[i], id) then
				seen[id] = true
				taken[id] = taken[id] or {}
				if #taken[id] < free[id] then
					table.insert(taken[id], i)
					return true
				end
				for k, other in ipairs(taken[id]) do
					if place(other, seen) then
						taken[id][k] = i
						return true
					end
				end
			end
		end
		return false
	end
	local ok = {}
	for i = 1, #list do
		ok[i] = place(i, {})
	end
	return ok
end

-- Reste-t-il un endroit sur l'île pour poser un habitat ?
local function hasSpace(data)
	for _, zone in ipairs(Config.Zones) do
		if Config.ZoneUnlocked(data, zone) then
			for x = zone.x0, zone.x1 - 1 do
				for z = zone.z0, zone.z1 - 1 do
					if Grid.CanPlace(data, "habitat", x, z, 0) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Habitat à acheter le moins cher pour cette espèce : d'abord ceux que le niveau permet
local function cheapest(data, species, eggCost, space)
	local level = (Config.LevelFromXp(data.xp or 0))
	local best, bestKey
	for _, element in ipairs(Config.Dragons[species].elements) do
		local e = Config.Elements[element]
		local locked = level < e.minLevel
		local key = (locked and 1e9 + e.minLevel * 1e6 or 0) + e.habitatCost
		if not bestKey or key < bestKey then
			bestKey = key
			best = {
				element = element,
				name = e.name .. " Habitat",
				cost = e.habitatCost,
				minLevel = e.minLevel,
				missingLevel = locked and e.minLevel or nil, -- niveau de compte à atteindre
				goldLeft = math.max(0, data.gold - eggCost), -- après l'achat de l'œuf
				missingGold = math.max(0, eggCost + e.habitatCost - data.gold),
			}
		end
	end
	best.space = space() -- false : île pleine, il faut un terrain ou une amélioration
	return best
end

-- egg : { kind = "gold", species } · { kind = "gem" } · { kind = "hatchery", id }
--       { kind = "breeding", a?, b? } (a, b = espèces des parents ; sans eux, le croisement en cours)
-- Renvoie nil si l'œuf est inconnu, sinon :
--   list = { { species, chance, home, freeNow, habitats = { ids }, buy = nil | {…} } }
--     home    : une place reste après les œufs déjà en couveuse
--     freeNow : le serveur accepterait l'éclosion maintenant
--     buy     : habitat à acheter, seulement si home est faux
--   homeless = chance (0 à 1) que le dragon n'ait pas de place
--   eggCost = or demandé par l'œuf, hatcheryFull = la couveuse ne peut pas le recevoir
-- memo (facultatif) : table vide à partager entre plusieurs appels sur les mêmes données. La recherche d'un
-- emplacement parcourt toute la grille (5 ms sur une île pleine) : elle n'est alors faite qu'une fois.
-- À jeter dès que data change : après une construction, une vente ou un terrain acheté, il rendrait
-- l'ancienne réponse.
function EggHome.For(data, egg, memo)
	memo = memo or {}
	local odds, eggCost, before, full = nil, 0, data.eggs, false
	if egg.kind == "gold" then
		local def = Config.Dragons[egg.species]
		if not def or not def.eggCost then
			return nil
		end
		odds, eggCost = { { species = egg.species, chance = 1 } }, def.eggCost
	elseif egg.kind == "gem" then
		odds = Config.GemEgg.odds
	elseif egg.kind == "breeding" then
		local a = egg.a or (data.breeding and data.breeding.a)
		local b = egg.b or (data.breeding and data.breeding.b)
		if not (Config.Dragons[a] and Config.Dragons[b]) then
			return nil
		end
		odds = Config.BreedOdds(a, b)
	elseif egg.kind == "hatchery" then
		before = {}
		for _, e in ipairs(data.eggs) do
			if e.id == egg.id then
				odds = { { species = e.species, chance = 1 } }
				break
			end
			table.insert(before, e) -- les œufs rangés avant lui ont leur place d'abord
		end
		if not odds then
			return nil
		end
	else
		return nil
	end
	if egg.kind ~= "hatchery" then
		full = #data.eggs >= Config.HatcheryCapacityFor(data)
	end

	local function space()
		if memo.space == nil then
			memo.space = hasSpace(data)
		end
		return memo.space
	end

	local free, ids = freeSpots(data)
	local out = { list = {}, homeless = 0, eggCost = eggCost, hatcheryFull = full }
	for _, o in ipairs(odds) do
		local waiting = {}
		for _, e in ipairs(before) do
			table.insert(waiting, e.species)
		end
		table.insert(waiting, o.species)
		local entry = { species = o.species, chance = o.chance, habitats = {}, freeNow = false }
		entry.home = lodge(data, waiting)[#waiting]
		for _, id in ipairs(ids) do
			if fits(data, o.species, id) then
				table.insert(entry.habitats, id)
				entry.freeNow = entry.freeNow or free[id] > 0
			end
		end
		if not entry.home then
			entry.buy = cheapest(data, o.species, eggCost, space)
			out.homeless += o.chance
		end
		table.insert(out.list, entry)
	end
	return out
end

return EggHome
