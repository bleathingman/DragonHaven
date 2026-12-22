-- Dragon Haven : production d'aliments dans les fermes.
-- Une ferme a un palier (b.level, Config.FarmTiers) et des emplacements indépendants :
--   b.jobs["<emplacement>"] = { food, qty, startedAt, readyAt }
-- Emplacement absent = libre ; prêt quand l'heure du serveur dépasse readyAt. Rien ne tourne en boucle :
-- la production avance aussi hors ligne, l'état se déduit des heures enregistrées.
-- Le client n'envoie que des identifiants : prix, durée et quantité viennent de Config, ici.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local FarmService = {}
local Actions = {}
FarmService.Actions = Actions

local function getFarm(data, id)
	if type(id) ~= "string" and type(id) ~= "number" then
		return nil
	end
	id = tostring(id)
	local b = data.buildings[id]
	if not b or b.kind ~= "farm" then
		return nil
	end
	b.jobs = b.jobs or {}
	return b, id
end

-- Emplacement valide de cette ferme → sa clé dans b.jobs, sinon nil
local function slotKey(b, slot)
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.FarmTier(b).slots then
		return nil
	end
	return tostring(math.floor(slot))
end

-- Lancer une production
function Actions.startFood(player, prof, t, id, slot, foodId)
	local data = prof.data
	local b
	b, id = getFarm(data, id)
	local food = type(foodId) == "string" and Config.FoodById[foodId]
	if not b or not food then
		return false
	end
	local key = slotKey(b, slot)
	if not key then
		return false, "This slot is not available."
	end
	if b.jobs[key] then
		return false, "This slot is already growing something."
	end
	if food.tier > (b.level or 1) then
		return false, "You need a " .. Config.FarmTiers[food.tier].name .. " to grow this."
	end
	local minLevel = Config.FoodMinLevel(food)
	if Progression.PlayerLevel(data) < minLevel then
		return false, "Reach level " .. minLevel .. " to grow this."
	end
	if data.gold < food.cost then
		return false, "Not enough gold."
	end
	data.gold -= food.cost
	b.jobs[key] = { food = food.id, qty = food.qty, startedAt = t, readyAt = t + food.time }
	QuestService.Track(player, data, "planted")
	PlotService.UpdateBuilding(player, data, id, t)
	return true, food.icon .. " " .. food.name .. " planted!"
end

-- Récolte un emplacement prêt. L'emplacement est vidé avant l'ajout à l'inventaire, sans attente entre
-- les deux : la même production ne peut pas être récoltée deux fois.
local function collectSlot(player, data, b, key)
	local job = b.jobs[key]
	b.jobs[key] = nil
	InventoryService.Add(data, job.food, job.qty)
	local food = Config.FoodById[job.food]
	Progression.AddXp(player, data, food.xp)
	QuestService.Track(player, data, "harvests")
	return { food = job.food, qty = job.qty }
end

local function gainText(gains)
	local parts = {}
	for _, g in ipairs(gains) do
		table.insert(parts, "+" .. g.qty .. " " .. Config.FoodById[g.food].icon .. " " .. Config.FoodById[g.food].name)
	end
	return table.concat(parts, "  ")
end

function Actions.collectFood(player, prof, t, id, slot)
	local data = prof.data
	local b
	b, id = getFarm(data, id)
	local key = b and slotKey(b, slot)
	local job = key and b.jobs[key]
	if not job then
		return false
	end
	if job.readyAt > t then
		return false, "Not ready yet: " .. Config.FormatTime(job.readyAt - t)
	end
	local gains = { collectSlot(player, data, b, key) }
	PlotService.UpdateBuilding(player, data, id, t)
	return true, gainText(gains), { gains = gains }
end

-- Récolte tout ce qui est prêt dans la ferme (touche E devant la ferme)
function Actions.harvest(player, prof, t, id)
	local data = prof.data
	local b
	b, id = getFarm(data, id)
	if not b then
		return false
	end
	local gains = {}
	for slot = 1, Config.FarmTier(b).slots do
		local key = tostring(slot)
		local job = b.jobs[key]
		if job and job.readyAt <= t then
			table.insert(gains, collectSlot(player, data, b, key))
		end
	end
	if #gains == 0 then
		return false, "Nothing to harvest yet."
	end
	PlotService.UpdateBuilding(player, data, id, t)
	return true, gainText(gains), { gains = gains }
end

-- Finir une production tout de suite, en gemmes
function Actions.skipFood(player, prof, t, id, slot)
	local data = prof.data
	local b
	b, id = getFarm(data, id)
	local key = b and slotKey(b, slot)
	local job = key and b.jobs[key]
	if not job then
		return false
	end
	if job.readyAt <= t then
		return false, "This food is already ready."
	end
	local cost = Config.SkipCost(job.readyAt - t)
	if data.gems < cost then
		return false, "Not enough gems 💎. Complete quests to earn more!"
	end
	data.gems -= cost
	job.readyAt = t
	PlotService.UpdateBuilding(player, data, id, t)
	return true, "Ready to harvest! 🌾"
end

-- Nombre de productions prêtes sur toute l'île (message à l'arrivée du joueur)
function FarmService.ReadyCount(data, t)
	local n = 0
	for _, b in pairs(data.buildings) do
		if b.kind == "farm" then
			n += (Config.FarmStatus(b, t))
		end
	end
	return n
end

return FarmService
