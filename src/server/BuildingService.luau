-- Dragon Haven : actions sur les bâtiments et le terrain (construction, déplacement, amélioration,
-- vente, extensions, or des habitats). Productions des fermes : FarmService. Tout est validé ici.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("Grid"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local BuildingService = {}
local Actions = {}
BuildingService.Actions = Actions

local function getBuilding(data, id, kind)
	if type(id) ~= "string" and type(id) ~= "number" then
		return nil
	end
	id = tostring(id)
	local b = data.buildings[id]
	if not b or (kind and b.kind ~= kind) then
		return nil
	end
	return b, id
end

-- Fige l'or produit jusqu'à maintenant (à appeler avant de changer les dragons d'un habitat)
function BuildingService.Settle(data, id, t)
	local b = id and data.buildings[id]
	if b and b.kind == "habitat" then
		b.stored = Config.HabitatGold(data, id, t)
		b.since = t
	end
end

function Actions.build(player, prof, t, kind, element, gx, gz, rot)
	local data = prof.data
	if kind ~= "habitat" and kind ~= "farm" then
		return false
	end
	if kind == "habitat" and not (type(element) == "string" and Config.Elements[element]) then
		return false
	end
	if kind == "habitat" and Progression.PlayerLevel(data) < Config.Elements[element].minLevel then
		return false, "Reach level " .. Config.Elements[element].minLevel .. " to build this habitat."
	end
	local cost = Config.BuildCost(kind, element, data)
	local ok, reason = Grid.CanPlace(data, kind, gx, gz, rot)
	if not ok then
		return false, reason
	end
	if data.gold < cost then
		return false, "Not enough gold."
	end
	data.gold -= cost
	local id = tostring(data.nextBuildingId)
	data.nextBuildingId += 1
	local b = { kind = kind, x = gx, z = gz, rot = rot, level = 1 }
	if kind == "habitat" then
		b.element = element
		b.stored = 0
		b.since = t
	else
		b.jobs = {}
		b.free = cost == 0 or nil -- ferme gratuite : rien à la revente
	end
	data.buildings[id] = b
	-- XP seulement quand l'île dépasse son record de bâtiments : sinon construire/vendre
	-- la même ferme en boucle achèterait des niveaux (et leurs récompenses) avec de l'or.
	local count = 0
	for _ in pairs(data.buildings) do
		count += 1
	end
	if count > (data.maxBuildings or 0) then
		data.maxBuildings = count
		Progression.AddXp(player, data, 10)
	end
	PlotService.RenderBuilding(player, data, id, t)
	return true, kind == "habitat" and (Config.Elements[element].name .. " Habitat built!") or (Config.BuildingTitle(b) .. " built!")
end

function Actions.move(player, prof, t, id, gx, gz, rot)
	local data = prof.data
	local b
	b, id = getBuilding(data, id)
	if not b then
		return false
	end
	local ok, reason = Grid.CanPlace(data, b.kind, gx, gz, rot, id)
	if not ok then
		return false, reason
	end
	if b.x == gx and b.z == gz and b.rot == rot then
		return true, "Building moved!" -- reposé au même endroit : rien à reconstruire
	end
	if b.kind == "habitat" then
		BuildingService.Settle(data, id, t) -- l'or produit jusqu'ici, avant un éventuel changement d'île (bonus)
	end
	b.x, b.z, b.rot = gx, gz, rot
	PlotService.RenderBuilding(player, data, id, t)
	return true, "Building moved!"
end

function Actions.upgrade(player, prof, t, id)
	local data = prof.data
	local b
	b, id = getBuilding(data, id)
	if not b then
		return false
	end
	local cost, minLevel = Config.UpgradeInfo(b)
	if not cost then
		return false, "Max level reached."
	end
	if Progression.PlayerLevel(data) < minLevel then
		return false, "You need to be level " .. minLevel .. "."
	end
	if data.gold < cost then
		return false, "Not enough gold."
	end
	BuildingService.Settle(data, id, t)
	data.gold -= cost
	b.level += 1
	-- Même règle que build : XP seulement au-delà du record d'améliorations de l'île. Sinon construire,
	-- améliorer et vendre le même habitat en boucle achèterait des niveaux avec de l'or.
	local upgrades = Config.UpgradeCount(data)
	if upgrades > (data.maxUpgrades or 0) then
		data.maxUpgrades = upgrades
		Progression.AddXp(player, data, 15 * b.level)
	end
	PlotService.RenderBuilding(player, data, id, t)
	if b.kind == "farm" then
		-- les productions en cours (b.jobs) continuent dans le nouveau bâtiment
		local names = {}
		for _, food in ipairs(Config.Foods) do
			if food.tier == b.level then
				table.insert(names, food.icon .. " " .. food.name)
			end
		end
		return true, Config.BuildingTitle(b) .. " unlocked: " .. table.concat(names, ", ") .. "!"
	end
	return true, Config.BuildingTitle(b) .. " upgraded to level " .. b.level .. "!"
end

function Actions.sellBuilding(player, prof, t, id)
	local data = prof.data
	local b
	b, id = getBuilding(data, id)
	if not b then
		return false
	end
	if b.kind == "habitat" and #Config.HabitatDragons(data, id) > 0 then
		return false, "Release the dragons living in this habitat first."
	end
	local value = Config.BuildingSellValue(b)
	if b.kind == "habitat" then
		value += math.floor(Config.HabitatGold(data, id, t)) -- l'or stocké est récolté
	end
	data.buildings[id] = nil
	data.gold += value
	PlotService.RemoveBuilding(player, id)
	return true, "Building sold: +" .. value .. " 💰"
end

function Actions.expand(player, prof, t, zoneId)
	local data = prof.data
	local zone = type(zoneId) == "string" and Config.ZoneById[zoneId]
	if not zone or zone.cost == 0 then
		return false
	end
	if data.expansions[zone.id] then
		return false, "You already own this land."
	end
	if Progression.PlayerLevel(data) < (zone.minLevel or 1) then
		return false, "You need to be level " .. zone.minLevel .. "."
	end
	-- parcelles d'une île bonus : l'île (sa 1re parcelle) d'abord
	if zone.requires and not data.expansions[zone.requires] then
		return false, "Unlock " .. Config.ZoneById[zone.requires].name .. " first."
	end
	if data.gold < zone.cost then
		return false, "Not enough gold."
	end
	data.gold -= zone.cost
	data.expansions[zone.id] = true
	Progression.AddXp(player, data, 25)
	PlotService.RenderZones(player, data)
	local isle = zone.island and Config.Islands[zone.island]
	if isle and not zone.requires then
		return true, isle.emoji .. " Welcome to the " .. isle.name .. "! " .. Config.Elements[isle.element].name
			.. " habitats built here make +" .. math.floor(isle.bonus * 100) .. "% gold."
	end
	return true, "New land: " .. zone.name .. "! 🏝️"
end

function Actions.collect(player, prof, t, id)
	local data = prof.data
	local b
	b, id = getBuilding(data, id, "habitat")
	if not b then
		return false
	end
	BuildingService.Settle(data, id, t)
	local amount = math.floor(b.stored)
	if amount < 1 then
		return false, "Nothing to collect yet."
	end
	b.stored -= amount
	data.gold += amount
	-- XP sur le total récolté : le reste d'une petite récolte compte pour la suivante
	local before = data.stats.goldCollected or 0
	Progression.AddXp(player, data, (before + amount) // Config.GoldPerXp - before // Config.GoldPerXp)
	QuestService.Track(player, data, "goldCollected", amount)
	PlotService.UpdateBuilding(player, data, id, t)
	return true, "+" .. amount .. " 💰"
end

return BuildingService
