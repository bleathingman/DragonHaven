-- Dragon Haven : inventaire des aliments (data.inventory = { [id de Config.Foods] = quantité }).
-- Seul module qui modifie ces quantités : elles restent entières, positives et limitées aux aliments
-- connus. Le client n'y a pas accès : récoltes, nourrissage et échanges passent par ici.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))

local InventoryService = {}

InventoryService.Max = 1e9 -- plafond par aliment

local function validCount(n)
	return type(n) == "number" and n == n and n >= 1 and n < math.huge and n % 1 == 0
end

-- Ajoute n unités ; renvoie false si l'aliment ou la quantité n'est pas valide
function InventoryService.Add(data, foodId, n)
	if not Config.FoodById[foodId] or not validCount(n) then
		return false
	end
	data.inventory[foodId] = math.min(InventoryService.Max, Config.FoodCount(data, foodId) + n)
	return true
end

-- Retire n unités, ou rien du tout s'il n'y en a pas assez
function InventoryService.Take(data, foodId, n)
	if not Config.FoodById[foodId] or not validCount(n) then
		return false
	end
	local owned = Config.FoodCount(data, foodId)
	if owned < n then
		return false
	end
	data.inventory[foodId] = owned > n and owned - n or nil
	return true
end

-- Paie une valeur nutritive avec les aliments les moins nourrissants (Config.PlanFood).
-- Renvoie ce qui a été pris, ou nil (et rien n'est pris) s'il n'y a pas assez.
function InventoryService.PayValue(data, value)
	local plan = Config.PlanFood(data, value)
	if not plan then
		return nil
	end
	for foodId, n in pairs(plan) do
		InventoryService.Take(data, foodId, n)
	end
	return plan
end

return InventoryService
