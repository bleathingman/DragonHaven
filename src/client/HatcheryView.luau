-- Dragon Haven : couveuse (œufs en attente, revente, nids) et placement d'un œuf dans un habitat.
-- Rien n'est décidé ici : le client demande (placeEgg, sellEgg, skipEgg, buySlot), le serveur vérifie tout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local Hatch = require(script.Parent:WaitForChild("Hatch"))

local HatcheryView = {}

local C = UI.C
local TEXT = C.white

local kit -- briques du script principal

function HatcheryView.Init(k)
	kit = k
end

-- Bouton « 💎 N » qui finit tout de suite un minuteur (prix mis à jour avec le temps restant) ;
-- Ajouté en tête des boutons d'une ligne ; si le minuteur est déjà fini, les boutons restent tels quels.
local function withSkip(buttons, readyAt, what, action, ...)
	if readyAt <= kit.now() then
		return buttons
	end
	local args = table.pack(...)
	table.insert(buttons, 1, {
		text = "💎",
		textFn = function()
			local left = readyAt - kit.now()
			return left > 0 and ("💎 " .. Config.SkipCost(left)) or "✅"
		end,
		color = kit.gemColor,
		width = 84,
		onClick = function()
			kit.confirmGems(what, function()
				local left = readyAt - kit.now()
				return left > 0 and Config.SkipCost(left) or nil
			end, function()
				kit.act(action, table.unpack(args, 1, args.n))
			end)
		end,
	})
	return buttons
end

local function placeView(eggId)
	local state = kit.getState()
	-- œuf désigné par son identifiant : la liste peut changer pendant que ce menu est ouvert
	local egg
	for _, e in ipairs(state.eggs) do
		if e.id == eggId then
			egg = e
		end
	end
	if not egg then
		kit.addText("This egg is gone.")
		kit.addButtonRow("← Back", C.blue, HatcheryView.Open)
		return
	end
	local def = Config.Dragons[egg.species]
	kit.setBack(HatcheryView.Open)
	kit.addText("Choose a habitat for " .. def.name .. " " .. Config.ElementEmojis(egg.species) .. ":", TEXT)
	local found, free = false, false
	for _, id in ipairs(Config.SortedBuildingIds(state, "habitat")) do
		local b = state.buildings[id]
		if Config.CanLiveIn(egg.species, b.element) then
			found = true
			local e = Config.Elements[b.element]
			local count = #Config.HabitatDragons(state, id)
			local capacity = Config.HabitatStats(b).capacity
			local hasRoom = count < capacity
			free = free or hasRoom
			kit.addRow({
				title = e.name .. " Habitat · Lv " .. b.level,
				subtitle = string.format("%d/%d dragons", count, capacity),
				color = e.color,
				icon = e.emoji,
				buttons = {
					{
						text = hasRoom and "Choose" or "Full",
						color = C.blue,
						enabled = hasRoom,
						onClick = function()
							local species = egg.species
							if kit.tryAct("placeEgg", eggId, id) then
								-- le panneau se ferme pendant l'animation et revient s'il reste des œufs
								kit.closeView()
								Hatch.Play(species, function()
									local latest = kit.getState() -- l'état a pu changer pendant l'animation
									if latest and #latest.eggs > 0 and not kit.isOpen() then
										HatcheryView.Open()
									end
								end)
							end
						end,
					},
				},
			})
		end
	end
	if not found then
		kit.addText("No matching habitat on your island.", C.orange)
	end
	if not free then
		kit.homeNotice({ kind = "hatchery", id = eggId })
	end
	kit.addButtonRow("← Back", C.blue, HatcheryView.Open)
end

-- Un habitat compatible a-t-il encore une place pour ce dragon ?
local function hasHabitatRoom(species)
	local state = kit.getState()
	for _, id in ipairs(Config.SortedBuildingIds(state, "habitat")) do
		local b = state.buildings[id]
		if Config.CanLiveIn(species, b.element) and #Config.HabitatDragons(state, id) < Config.HabitatStats(b).capacity then
			return true
		end
	end
	return false
end

local function hatcheryView()
	local state = kit.getState()
	-- niveau de la couveuse : un nid par niveau, nid suivant en gemmes
	local level = Config.HatcheryLevelFor(state)
	local owned = state.slots and state.slots.eggs or 0
	local cost = Config.SlotUpgrades.eggs.costs[owned + 1]
	local gems = state.gems or 0
	kit.addRow({
		full = true,
		title = "Hatchery · Lv " .. level,
		subtitle = cost and string.format("%d/%d nests · next level: +1 nest", level, Config.HatcheryMaxLevel)
			or string.format("%d/%d nests · max level!", level, Config.HatcheryMaxLevel),
		color = C.pink,
		icon = "🏰",
		buttons = cost and { -- au maximum : rien à acheter, pas de bouton
			{
				text = "💎 " .. cost,
				color = kit.gemColor,
				width = 100,
				enabled = gems >= cost,
				why = "Not enough gems: finish quests 📜 to earn more",
				onClick = function()
					kit.confirmGems("Add a nest?", function()
						return cost
					end, function()
						kit.act("buySlot", "eggs")
					end)
				end,
			},
		},
	})

	kit.sectionTitle(string.format("Eggs %d/%d", #state.eggs, Config.HatcheryCapacityFor(state)))
	if #state.eggs == 0 then
		kit.addText("Your hatchery is empty. Buy an egg at the shop 🥚 or start a breeding 💞.")
		kit.addButtonRow("🛒 Go to the shop", C.gold, function()
			kit.openShop("supplies")
		end)
	end
	local noRoom -- premier œuf sans place
	for _, egg in ipairs(state.eggs) do
		local def = Config.Dragons[egg.species]
		local readyAt = egg.readyAt
		local room = hasHabitatRoom(egg.species)
		local buttons = {
			{
				text = "Place",
				color = C.blue,
				width = 90,
				onClick = function()
					if readyAt > kit.now() then
						kit.showToast("This egg is not ready yet.", "err")
						return
					end
					kit.openView("Place " .. def.name, C.blue, function()
						placeView(egg.id)
					end)
				end,
			},
		}
		-- plus de place pour ce dragon : on peut revendre l'œuf (moitié du prix de base)
		if not room then
			noRoom = noRoom or egg.id
			local value = Config.EggSellValue(egg.species, egg.source)
			table.insert(buttons, kit.confirmButton({ text = "Sell", color = C.red, width = 90 }, "+" .. value .. " 💰?", function()
				kit.act("sellEgg", egg.id)
			end))
		end
		local row = kit.addRow({
			title = def.name .. " Egg",
			subtitle = function()
				local left = readyAt - kit.now()
				local text = left > 0 and ("Hatches in " .. Config.FormatTime(left)) or "Ready to hatch!"
				return room and text or (text .. " · no room for it")
			end,
			color = (Config.DragonColors(egg.species)),
			model = kit.eggModel(egg.species),
			buttons = withSkip(buttons, readyAt, "Hatch the " .. def.name .. " egg now?", "skipEgg", egg.id),
		})
		kit.mark(row, "egg:" .. egg.id)
	end
	if noRoom then
		kit.homeNotice({ kind = "hatchery", id = noRoom })
		kit.hint("💡 You can also upgrade a habitat, or sell the egg: half its base price, " .. Config.BreedSellValue .. " 💰 if bred.")
	end
end

function HatcheryView.Open()
	kit.openView("🥚 Hatchery", C.pink, hatcheryView)
end

return HatcheryView
