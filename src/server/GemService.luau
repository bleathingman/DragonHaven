-- Dragon Haven : dépenses en gemmes 💎 (gagnées par les niveaux, les quêtes et les succès).
-- Finir un minuteur tout de suite (œuf, croisement, culture), œuf exclusif (hybride au hasard),
-- échanges contre or ou nourriture, places en plus (couveuse, équipe de combat).
-- Le prix est toujours recalculé ici, au moment de l'achat : le client ne fait que l'afficher.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local DragonService = require(script.Parent:WaitForChild("DragonService"))

local GemService = {}
local Actions = {}
GemService.Actions = Actions

local rng = Random.new()

local function pay(data, cost)
	if data.gems < cost then
		return false
	end
	data.gems -= cost
	return true
end

local NOT_ENOUGH = "Not enough gems 💎. Complete quests to earn more!"

-- Finir l'incubation d'un œuf de la couveuse
function Actions.skipEgg(player, prof, t, eggId)
	local data = prof.data
	if type(eggId) ~= "number" then
		return false
	end
	for _, egg in ipairs(data.eggs) do
		if egg.id == eggId then
			if egg.readyAt <= t then
				return false, "This egg is already ready."
			end
			if not pay(data, Config.SkipCost(egg.readyAt - t)) then
				return false, NOT_ENOUGH
			end
			egg.readyAt = t
			PlotService.RenderHatchery(player, data, t)
			return true, "The egg is ready to hatch! 🥚"
		end
	end
	return false
end

-- Finir le croisement en cours
function Actions.skipBreed(player, prof, t)
	local data = prof.data
	local br = data.breeding
	if not br then
		return false
	end
	if br.readyAt <= t then
		return false, "The breeding is already finished."
	end
	if not pay(data, Config.SkipCost(br.readyAt - t)) then
		return false, NOT_ENOUGH
	end
	br.readyAt = t
	PlotService.RenderSanctuary(player, data, t)
	return true, "The breeding is finished! Collect your egg 💞"
end

-- Faire pousser tout de suite la culture d'une ferme
function Actions.skipCrop(player, prof, t, id)
	local data = prof.data
	if type(id) ~= "string" and type(id) ~= "number" then
		return false
	end
	id = tostring(id)
	local b = data.buildings[id]
	if not b or b.kind ~= "farm" or not b.crop then
		return false
	end
	if b.readyAt <= t then
		return false, "This crop is already ready."
	end
	if not pay(data, Config.SkipCost(b.readyAt - t)) then
		return false, NOT_ENOUGH
	end
	b.readyAt = t
	PlotService.UpdateBuilding(player, data, id, t)
	return true, "Ready to harvest! 🌾"
end

-- Œuf exclusif : une espèce hybride au hasard (Config.GemEgg.odds)
function Actions.buyGemEgg(player, prof, t)
	local data = prof.data
	local egg = Config.GemEgg
	if #data.eggs >= Config.HatcheryCapacityFor(data) then
		return false, "Your hatchery is full: sell an egg or add a nest with 💎."
	end
	if not pay(data, egg.cost) then
		return false, NOT_ENOUGH
	end
	local roll, acc = rng:NextNumber(), 0
	local species = egg.odds[#egg.odds].species
	for _, o in ipairs(egg.odds) do
		acc += o.chance
		if roll <= acc then
			species = o.species
			break
		end
	end
	local def = Config.Dragons[species]
	DragonService.AddEgg(data, species, t + def.hatchTime, "mystic")
	PlotService.RenderHatchery(player, data, t)
	return true, "✨ It's " .. Config.WithArticle(def.name) .. " egg! It went to your hatchery."
end

-- Or ou nourriture, selon le niveau du joueur
function Actions.buyPack(player, prof, t, packId)
	local data = prof.data
	local pack = type(packId) == "string" and Config.GemPackById[packId]
	if not pack then
		return false
	end
	if not pay(data, pack.gems) then
		return false, NOT_ENOUGH
	end
	local amount = Config.PackAmount(pack, Progression.PlayerLevel(data))
	if pack.gold then
		data.gold += amount
		return true, "+" .. amount .. " 💰"
	end
	data.food += amount
	return true, "+" .. amount .. " 🍖"
end

-- Place en plus dans la couveuse ou dans l'équipe de combat
function Actions.buySlot(player, prof, t, kind)
	local data = prof.data
	local upgrade = type(kind) == "string" and Config.SlotUpgrades[kind]
	if not upgrade then
		return false
	end
	local owned = data.slots[kind]
	local cost = upgrade.costs[owned + 1]
	if not cost then
		return false, "Already at the maximum."
	end
	if not pay(data, cost) then
		return false, NOT_ENOUGH
	end
	data.slots[kind] = owned + 1
	if kind == "eggs" then
		PlotService.RenderHatchery(player, data, t)
		return true, "Hatchery level " .. Config.HatcheryLevelFor(data) .. ": " .. Config.HatcheryCapacityFor(data) .. " nests! 🥚"
	end
	return true, "Your battle team can now have " .. Config.TeamSizeFor(data) .. " dragons! ⚔️"
end

return GemService
