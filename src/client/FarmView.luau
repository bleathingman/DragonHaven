-- Dragon Haven : menus de la ferme, de l'inventaire d'aliments et du nourrissage.
-- Le script principal du client fournit ses briques (fenêtre, lignes, boutons…) à FarmView.Init(kit).
-- Rien n'est décidé ici : le client demande (startFood, collectFood, feed…), le serveur vérifie tout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local FoodBuilder = require(Shared:WaitForChild("FoodBuilder"))
local BuildingBuilder = require(Shared:WaitForChild("BuildingBuilder"))
local UI = require(script.Parent:WaitForChild("UI"))
local HarvestFx = require(script.Parent:WaitForChild("HarvestFx"))

local FarmView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local fmtNum, fmtBig = UI.fmtNum, UI.fmtBig
local TEXT, MUTED = C.white, Color3.fromRGB(190, 195, 225)
local DARK_BAR = Color3.fromRGB(22, 22, 36)
local LEFT = Enum.TextXAlignment.Left

local kit -- briques du script principal
local tierTab = {} -- ferme -> palier affiché dans la liste des aliments
local feedAmount = "level" -- quantité donnée d'un clic : 1, 10, 100 ou "level" (jusqu'au niveau suivant)

function FarmView.Init(k)
	kit = k
end

----------------------------------------------------------------------
-- Briques
----------------------------------------------------------------------

local function foodModel(foodId)
	return kit.pooledModel("food:" .. foodId, function()
		return FoodBuilder.Build(foodId)
	end)
end

function FarmView.FarmModel(tier)
	return kit.pooledModel("farm:" .. tier, function()
		return (BuildingBuilder.Build("farm", nil, tier))
	end)
end

local function tile(height, props)
	props = props or {}
	return new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = props.color or D.tile,
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	}, { corner(16), outline(props.stroke and 4 or 3, props.stroke or D.edge) })
end

-- Pastille carrée avec le modèle 3D de l'aliment ; verrouillée : assombrie, cadenas
local function foodIcon(parent, food, size, position, locked)
	local holder = new("Frame", { Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
		{ corner(14), outline(3, D.edge) })
	local top = locked and Color3.fromRGB(70, 74, 104) or food.color:Lerp(C.white, 0.45)
	local bottom = locked and Color3.fromRGB(44, 46, 70) or food.color:Lerp(Color3.new(0, 0, 0), 0.35)
	-- le dégradé est sur un fond à part : posé sur le parent, il masque le ViewportFrame
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, Parent = holder }, { corner(14), UI.gradient(top, bottom) })
	local vf = UI.viewport(holder, foodModel(food.id))
	if locked then
		vf.ImageColor3 = Color3.fromRGB(95, 95, 125)
		label({ Size = UDim2.fromScale(1, 1), Text = "🔒", TextSize = math.floor(size * 0.42), ZIndex = 3, Parent = holder })
	end
	return holder
end

local function text(parent, str, size, position, area, color, stroke)
	return label({
		Position = position,
		Size = area,
		Text = str,
		TextSize = size,
		TextColor3 = color or TEXT,
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = stroke,
		Parent = parent,
	})
end

-- Barre de progression ; renvoie le remplissage et son texte
local function bar(parent, position, size, top, bottom)
	local back = new("Frame", { Position = position, Size = size, BackgroundColor3 = DARK_BAR, Parent = parent }, { corner(10), outline(2, D.edge) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.white, Parent = back }, { corner(10), UI.gradient(top, bottom) })
	local lbl = label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = 14, Stroke = 2, ZIndex = 2, Parent = back })
	return fill, lbl
end

-- Pastilles côte à côte qui se partagent la largeur : { texte, couleur }
local function pillRow(items)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content })
	for i, item in ipairs(items) do
		UI.pill({
			Position = UDim2.new((i - 1) / #items, i == 1 and 2 or 5, 0, 2),
			Size = UDim2.new(1 / #items, -8, 0, 30),
			Text = item[1],
			TextSize = 16,
			TextColor3 = item[2],
			Color = D.edge,
			StrokeThickness = 2,
			Parent = row,
		})
	end
end

-- Rangée de choix (onglets de palier, quantités) : { id, text, color }
local function choices(items, current, onPick)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, item in ipairs(items) do
		UI.makeButton(row, {
			text = item.text,
			textSize = 17,
			order = i,
			size = UDim2.new(1 / #items, -8, 0, 44),
			color = item.id == current and item.color or Color3.fromRGB(78, 82, 120),
			onClick = function()
				if item.id ~= current then
					onPick(item.id)
				end
			end,
		})
	end
end

-- Point visé par les aliments récoltés : le personnage du joueur
local function characterPosition()
	local character = Players.LocalPlayer.Character
	return character and character:GetPivot().Position + Vector3.new(0, 1, 0)
end

local function playGains(farmId, res)
	local model = res and res.ok and type(res.data) == "table" and kit.findBuildingModel(farmId)
	if model then
		for _, g in ipairs(res.data.gains or {}) do
			HarvestFx.Fly(g.food, 6, model:GetPivot().Position, characterPosition)
		end
	end
end

-- Récolte tout ce qui est prêt dans une ferme (aussi appelé par la touche E devant la ferme)
function FarmView.Harvest(farmId)
	playGains(farmId, kit.act("harvest", farmId))
end

----------------------------------------------------------------------
-- Ferme
----------------------------------------------------------------------

local function firstFreeSlot(b)
	for slot = 1, Config.FarmTier(b).slots do
		if not (b.jobs and b.jobs[tostring(slot)]) then
			return slot
		end
	end
	return nil
end

local function slotCard(farmId, b, slot)
	local slots = Config.FarmTier(b).slots
	if slot > slots then
		-- emplacement d'un palier supérieur
		local card = tile(52, { color = Color3.fromRGB(34, 36, 58) })
		for _, tier in ipairs(Config.FarmTiers) do
			if tier.slots >= slot then
				text(card, "🔒 Slot " .. slot .. " · " .. tier.name, 17, UDim2.fromOffset(18, 0), UDim2.new(1, -30, 1, 0), MUTED)
				break
			end
		end
		return
	end
	local job = b.jobs and b.jobs[tostring(slot)]
	local food = job and Config.FoodById[job.food]
	if not food then
		local card = tile(60)
		text(card, "🌱 Slot " .. slot .. " is empty", 19, UDim2.fromOffset(18, 8), UDim2.new(1, -30, 0, 24), TEXT, 2)
		text(card, "Pick a food below to start growing.", 15, UDim2.fromOffset(18, 32), UDim2.new(1, -30, 0, 20), MUTED)
		return
	end
	local ready = job.readyAt <= kit.now()
	local card = tile(92, ready and { color = Color3.fromRGB(56, 82, 70), stroke = D.limeTop } or nil)
	foodIcon(card, food, 68, UDim2.fromOffset(12, 12))
	local right = 122
	text(card, food.name .. " ×" .. job.qty, 19, UDim2.fromOffset(92, 12), UDim2.new(1, -(92 + right), 0, 26), TEXT, 2)
	local fill, status = bar(card, UDim2.fromOffset(92, 48), UDim2.new(1, -(92 + right), 0, 24), D.limeTop, D.limeBottom)
	kit.dynamicText(status, function()
		local left = job.readyAt - kit.now()
		local total = math.max(1, job.readyAt - job.startedAt)
		fill.Size = UDim2.fromScale(math.clamp(1 - left / total, 0, 1), 1)
		if left <= 0 and not ready then
			ready = true
			task.defer(kit.rerender) -- le bouton 💎 devient « Collect »
		end
		return left > 0 and ("⏱ " .. Config.FormatTime(left)) or "✅ Ready!"
	end)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 50),
		BackgroundTransparency = 1, Parent = card,
	})
	if ready then
		UI.bigButton(holder, {
			text = "Collect", size = UDim2.fromScale(1, 1), textSize = 21,
			onClick = function()
				playGains(farmId, kit.act("collectFood", farmId, slot))
			end,
		})
	else
		local _, price = UI.makeButton(holder, {
			text = "💎", size = UDim2.fromScale(1, 1), textSize = 20, color = kit.gemColor,
			onClick = function()
				kit.act("skipFood", farmId, slot)
			end,
		})
		kit.dynamicText(price, function()
			return "⏩ " .. Config.SkipCost(math.max(1, job.readyAt - kit.now())) .. " 💎"
		end)
	end
end

local function foodCard(farmId, b, food)
	local state = kit.getState()
	local levelOk = kit.playerLevel() >= Config.FoodMinLevel(food)
	local locked = (b.level or 1) < food.tier or not levelOk
	local card = tile(126, locked and { color = Color3.fromRGB(34, 36, 58) } or nil)
	foodIcon(card, food, 66, UDim2.fromOffset(12, 10), locked)
	local dim = locked and MUTED or TEXT
	text(card, food.name, 20, UDim2.fromOffset(90, 8), UDim2.new(1, -100, 0, 24), dim, 2)
	local description = text(card, food.description, 14, UDim2.fromOffset(90, 33), UDim2.new(1, -100, 0, 34), MUTED)
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	text(card, string.format("⏱ %s   📦 %d   🍖 %d", Config.FormatTime(food.time), food.qty, food.value), 16,
		UDim2.fromOffset(14, 84), UDim2.new(1, -150, 0, 32), dim)
	local free = firstFreeSlot(b)
	local spec
	if locked then
		spec = { text = levelOk and "🌾 Upgrade farm" or ("⭐ Level " .. Config.FoodMinLevel(food)), enabled = false, textSize = 15 }
	elseif not free then
		spec = { text = "Slots full", enabled = false, textSize = 17 }
	else
		spec = {
			text = "💰 " .. food.cost,
			color = C.gold,
			textSize = 20,
			enabled = state.gold >= food.cost,
			onClick = function()
				kit.act("startFood", farmId, free, food.id)
			end,
		}
	end
	spec.size = UDim2.fromOffset(124, 42)
	UI.makeButton(card, spec).Position = UDim2.new(1, -136, 0, 76)
end

function FarmView.Farm(farmId)
	local state = kit.getState()
	local b = state.buildings[farmId]
	if not b or b.kind ~= "farm" then
		kit.addText("This farm no longer exists.")
		return
	end
	local tier = Config.FarmTier(b)
	local ready, busy = Config.FarmStatus(b, kit.now())
	pillRow({
		{ "Tier " .. b.level .. "/" .. #Config.FarmTiers, tier.color:Lerp(TEXT, 0.35) },
		{ "⭐ Lv " .. kit.playerLevel(), TEXT },
		{ "💰 " .. fmtBig(state.gold), D.gold },
	})
	kit.sectionTitle("Production " .. busy .. "/" .. tier.slots, 200)
	for slot = 1, Config.FarmTiers[#Config.FarmTiers].slots do
		slotCard(farmId, b, slot)
	end
	if ready > 1 then
		kit.addButtonRow("🌾 Collect all", C.green, function()
			FarmView.Harvest(farmId)
		end)
	end

	kit.sectionTitle("Foods", 140)
	local shown = tierTab[farmId] or b.level
	local tabs = {}
	for i, row in ipairs(Config.FarmTiers) do
		table.insert(tabs, { id = i, text = (i > b.level and "🔒 " or "") .. row.short, color = row.color })
	end
	choices(tabs, shown, function(id)
		tierTab[farmId] = id
		kit.rerender()
	end)
	for _, food in ipairs(Config.Foods) do
		if food.tier == shown then
			foodCard(farmId, b, food)
		end
	end
	kit.hint("📦 harvest   🍖 growth given by each food")
	kit.manageSection(farmId, b)
end

----------------------------------------------------------------------
-- Inventaire
----------------------------------------------------------------------

function FarmView.Inventory()
	local state = kit.getState()
	pillRow({ { "🍖 " .. fmtBig(Config.InventoryValue(state)) .. " total food value", TEXT } })
	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		LayoutOrder = kit.nextOrder(), Parent = kit.content,
	}, {
		-- 3 colonnes, une par rangée de palier, quelle que soit la largeur
		new("UIGridLayout", {
			CellSize = UDim2.new(1 / 3, -8, 0, 146), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, food in ipairs(Config.Foods) do
		local n = Config.FoodCount(state, food.id)
		local tier = Config.FarmTiers[food.tier]
		local card = new("Frame", { BackgroundColor3 = n > 0 and D.tile or Color3.fromRGB(34, 36, 58), LayoutOrder = i, Parent = grid },
			{ corner(14), outline(3, n > 0 and tier.color or D.edge) })
		foodIcon(card, food, 70, UDim2.new(0.5, -35, 0, 10)).BackgroundTransparency = 1
		label({ Position = UDim2.fromOffset(4, 84), Size = UDim2.new(1, -8, 0, 26), Text = "×" .. fmtBig(n), TextSize = 21,
			TextColor3 = n > 0 and TEXT or MUTED, Stroke = 2, Parent = card })
		label({ Position = UDim2.fromOffset(3, 110), Size = UDim2.new(1, -6, 0, 30), Text = food.name, TextSize = 14, TextWrapped = true,
			TextColor3 = n > 0 and TEXT or MUTED, Parent = card })
	end
	kit.addButtons({
		{ text = "🐉 Feed dragons", color = C.blue, textSize = 19, onClick = kit.openDragons },
		{ text = "🌾 My farm", color = C.green, textSize = 19, onClick = function()
			local farms = Config.SortedBuildingIds(kit.getState(), "farm")
			if farms[1] then
				kit.openBuilding(farms[1])
			else
				kit.showToast("Build a farm first! 🔨", "warn")
			end
		end },
	})
end

function FarmView.OpenInventory()
	kit.openView("🍖 Food", C.orange, FarmView.Inventory)
end

----------------------------------------------------------------------
-- Nourrir un dragon
----------------------------------------------------------------------

-- Barre de croissance vers le niveau suivant (fiche du dragon et menu de nourrissage)
function FarmView.GrowthBar(dragon)
	local need = Config.FeedCost[dragon.level]
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content })
	local fill, lbl = bar(row, UDim2.fromOffset(2, 2), UDim2.new(1, -4, 0, 26), Color3.fromRGB(255, 205, 110), Color3.fromRGB(240, 120, 40))
	local growth = dragon.growth or 0
	fill.Size = UDim2.fromScale(need and math.clamp(growth / need, 0, 1) or 1, 1)
	lbl.TextSize = 16
	lbl.Text = need and string.format("🍖 %s / %s to level %d", fmtNum(growth), fmtNum(need), dragon.level + 1) or "✨ Max level"
end

local function feedCount(dragon, food, owned)
	if feedAmount == "level" then
		local _, _, used = Config.FeedResult(dragon.level, dragon.growth or 0, food, owned, dragon.level + 1)
		return used
	end
	local _, _, used = Config.FeedResult(dragon.level, dragon.growth or 0, food, math.min(owned, feedAmount))
	return used
end

local function feed(dragonId, food, count)
	local dragon = kit.getState().dragons[dragonId]
	if not dragon then
		return
	end
	local species, name, habitat = dragon.species, Config.DragonDisplayName(dragon), dragon.habitat
	local res = kit.act("feed", dragonId, food.id, count)
	local data = res and res.ok and res.data
	if type(data) ~= "table" then
		return
	end
	if Config.StageIndex(data.to) > Config.StageIndex(data.from) then
		-- nouveau stade : le panneau se ferme pendant l'animation, puis revient
		kit.evolve(species, data.to, name, function()
			FarmView.OpenFeed(dragonId)
		end)
		return
	end
	-- les aliments volent du joueur vers le dragon, s'il est affiché sur l'île
	local building = habitat and kit.findBuildingModel(habitat)
	local model = building and building:FindFirstChild("Dragon" .. dragonId)
	local from = characterPosition()
	if model and from then
		HarvestFx.Fly(food.id, math.min(data.used, 5), from, function()
			return model.Parent and model:GetPivot().Position or nil
		end)
	end
end

function FarmView.Feed(dragonId)
	local state = kit.getState()
	local dragon = state.dragons[dragonId]
	if not dragon then
		kit.addText("This dragon is no longer here.")
		return
	end
	kit.addPreview(150, kit.dragonModel(dragon.species, dragon.level)(), (Config.DragonColors(dragon.species)))
	local stage = Config.Stage(dragon.level)
	kit.addText(Config.DragonDisplayName(dragon) .. " · " .. stage.name .. " · Lv " .. dragon.level .. "/" .. Config.MaxLevel, TEXT, 21)
	FarmView.GrowthBar(dragon)
	if dragon.level >= Config.MaxLevel then
		kit.addText("This dragon is fully grown! 🎉", TEXT, 18)
		kit.addButtonRow("← My Dragons", C.blue, kit.openDragons)
		return
	end
	local favorite = Config.FarmTiers[Config.StageIndex(dragon.level)]
	kit.hint("💖 " .. stage.name .. " dragons love " .. favorite.short .. " foods: +" .. math.floor((Config.FavoriteFoodBonus - 1) * 100 + 0.5) .. "% growth")
	choices({
		{ id = 1, text = "×1", color = C.purple },
		{ id = 10, text = "×10", color = C.purple },
		{ id = 100, text = "×100", color = C.purple },
		{ id = "level", text = "Level up", color = C.purple },
	}, feedAmount, function(id)
		feedAmount = id
		kit.rerender()
	end)
	local any = false
	for _, food in ipairs(Config.Foods) do
		local owned = Config.FoodCount(state, food.id)
		if owned > 0 then
			any = true
			local loved = Config.IsFavoriteFood(food, dragon.level)
			local count = feedCount(dragon, food, owned)
			local card = tile(80, loved and { stroke = Color3.fromRGB(255, 120, 180) } or nil)
			foodIcon(card, food, 60, UDim2.fromOffset(10, 10))
			text(card, (loved and "💖 " or "") .. food.name, 19, UDim2.fromOffset(82, 12), UDim2.new(1, -206, 0, 26), TEXT, 2)
			text(card, string.format("×%s · 🍖 %d each", fmtBig(owned), Config.FoodGrowth(food, dragon.level)), 15,
				UDim2.fromOffset(82, 42), UDim2.new(1, -206, 0, 22), MUTED)
			UI.makeButton(card, {
				text = "Feed ×" .. count,
				color = C.green,
				textSize = 18,
				size = UDim2.fromOffset(112, 48),
				onClick = function()
					feed(dragonId, food, count)
				end,
			}).Position = UDim2.new(1, -124, 0, 16)
		end
	end
	if not any then
		kit.addText("You have no food left. Grow some at your farm! 🌾", C.orange, 18)
	end
	kit.addButtonRow("← My Dragons", C.blue, kit.openDragons)
end

function FarmView.OpenFeed(dragonId)
	kit.openView("🍖 Feed", C.green, function()
		FarmView.Feed(dragonId)
	end)
end

return FarmView
