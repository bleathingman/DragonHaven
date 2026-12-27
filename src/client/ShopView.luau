-- Dragon Haven : menu de la boutique (Dragon Haven Shop). Quatre rayons, uniquement des articles qui
-- existent déjà dans le jeu et sont payés avec les monnaies du jeu (or 💰, gemmes 💎).
-- Parcours : carte → fiche (détails, prix, solde avant / après) → confirmation → réponse du serveur.
-- Rien n'est décidé ici : prix affichés d'après Config, mais recalculés et vérifiés par le serveur
-- (buyEgg, buyGemEgg, buyPack, buySlot, expand, et build via le mode construction).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local BuildingBuilder = require(Shared:WaitForChild("BuildingBuilder"))
local FoodBuilder = require(Shared:WaitForChild("FoodBuilder"))
local UI = require(script.Parent:WaitForChild("UI"))
local Layout = require(script.Parent:WaitForChild("Layout"))

local ShopView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local TEXT, MUTED = C.white, C.muted
local LEFT = Enum.TextXAlignment.Left
local HEADER = Color3.fromRGB(38, 158, 150) -- turquoise du toit de la boutique

local TABS = {
	{ id = "supplies", text = "🥚 Dragons", hint = "Eggs go to your hatchery." },
	{ id = "resources", text = "🍖 Resources", hint = "Trade gems for gold and food. Amounts grow with your level." },
	{ id = "buildings", text = "🔨 Build", hint = "Pick a building, then place it on your island." },
	{ id = "special", text = "✨ Special", hint = "Rare finds from distant lands." },
}

local kit
local tab = "supplies"
local shown = nil -- id de l'article dont la fiche est ouverte
local listScroll = Vector2.zero -- position de la liste, retrouvée en quittant une fiche
local buying = false
local openedAt = 0 -- heure d'ouverture de la fiche : un double toucher n'achète pas

function ShopView.Init(k)
	kit = k
end

----------------------------------------------------------------------
-- Articles : { id, name, short, description, facts, icon | model, color, price, currency, blocked, buy }
-- blocked : raison (texte) qui empêche l'achat en dehors du prix ; tag : petit badge
----------------------------------------------------------------------

local function eggProducts(state, level)
	local list = {}
	local used, capacity = #state.eggs, Config.HatcheryCapacityFor(state)
	local nests = used .. " / " .. capacity .. " nests used"
	for _, species in ipairs(Config.DragonOrder) do
		local def = Config.Dragons[species]
		if def.eggCost then
			local minLevel = Config.SpeciesMinLevel(species)
			local rarity = Config.Rarities[def.rarity]
			table.insert(list, {
				id = "egg:" .. species, name = def.name .. " Egg", short = Config.ElementEmojis(species) .. " " .. rarity.name,
				shortColor = rarity.color, description = def.description, model = kit.eggModel(species), color = (Config.DragonColors(species)),
				facts = {
					{ "Element", Config.ElementNames(species) }, { "Rarity", rarity.name },
					{ "Hatches in", Config.FormatTime(def.hatchTime) }, { "Income", UI.fmtNum(Config.GoldPerMinute(species, 1)) .. " 💰 / min" }, { "Hatchery", nests },
				},
				price = def.eggCost, currency = "gold", egg = { kind = "gold", species = species },
				locked = level < minLevel and minLevel or nil,
				blocked = used >= capacity and "Your hatchery is full: place or sell an egg, or add a nest." or nil,
				buy = function()
					return kit.act("buyEgg", species)
				end,
			})
		end
	end
	for _, kind in ipairs({ "eggs", "team" }) do
		local upgrade = Config.SlotUpgrades[kind]
		local owned = state.slots and state.slots[kind] or 0
		local cost = upgrade.costs[owned + 1]
		local nest = kind == "eggs"
		local current = nest and capacity or Config.TeamSizeFor(state)
		local max = (nest and Config.HatcheryCapacity or Config.TeamSize) + #upgrade.costs
		table.insert(list, {
			id = "slot:" .. kind, name = upgrade.name, short = current .. " / " .. max .. (nest and " nests" or " dragons"), icon = upgrade.icon,
			description = nest and "One more nest: your hatchery tower grows and can hold one more egg at a time." or "Bring one more dragon to every battle.",
			color = nest and C.pink or C.red, facts = { { "Now", tostring(current) }, { "After", tostring(math.min(max, current + 1)) }, { "Maximum", tostring(max) } },
			price = cost, currency = "gems", owned = cost == nil and "MAX" or nil,
			buy = function()
				return kit.act("buySlot", kind)
			end,
		})
	end
	return list
end

local function resourceProducts(_, level)
	local list = {}
	for _, pack in ipairs(Config.GemPacks) do
		local amount = Config.PackAmount(pack, level)
		local food = pack.foodId and Config.FoodById[pack.foodId]
		local gain = "+" .. amount .. " " .. (food and food.icon or "💰")
		table.insert(list, {
			id = "pack:" .. pack.id, name = pack.name, short = gain, shortColor = D.gold, icon = pack.icon, gain = gain,
			model = food and function()
				return kit.pooledModel("food:" .. food.id, function()
					return FoodBuilder.Build(food.id)
				end)
			end or nil,
			description = food and food.description .. " Goes straight to your food inventory." or "Gold for eggs, buildings and new land.",
			color = food and food.color or C.gold, facts = { { "You get", gain }, { "Your level", "⭐ " .. level } },
			price = pack.gems, currency = "gems",
			buy = function()
				return kit.act("buyPack", pack.id)
			end,
		})
	end
	return list
end

local function buildingProducts(state, level)
	local list = {}
	for _, element in ipairs(Config.ElementOrder) do
		local e = Config.Elements[element]
		local row = Config.HabitatLevels[1]
		table.insert(list, {
			id = "habitat:" .. element, name = e.name .. " Habitat", short = "Home for " .. e.emoji .. " dragons", icon = e.emoji, color = e.color,
			preview = function()
				return (BuildingBuilder.Build("habitat", element, 1))
			end,
			description = "A home for " .. e.name .. " dragons. They earn gold here, even while you are away.",
			facts = { { "Dragons", row.capacity .. " slots" }, { "Gold storage", row.goldCap .. " 💰" }, { "Size", "5 × 5 tiles" } },
			price = e.habitatCost, currency = "gold", locked = level < e.minLevel and e.minLevel or nil, place = true,
			buy = function()
				kit.startBuild("habitat", element)
			end,
		})
	end
	local farm = Config.FarmTiers[1]
	table.insert(list, {
		id = "farm", name = farm.name, short = "Grows food 🍖", icon = "🌾", color = farm.color,
		preview = function()
			return (BuildingBuilder.Build("farm", nil, 1))
		end,
		description = "Plant berries, apples and roots, then harvest them to feed your dragons. Can be upgraded twice.",
		facts = { { "Production", farm.slots .. " slot" }, { "Size", "5 × 5 tiles" } },
		price = Config.BuildCost("farm", nil, state), currency = "gold", place = true,
		buy = function()
			kit.startBuild("farm")
		end,
	})
	-- terrains : ceux qu'on peut acheter maintenant (les parcelles suivantes d'une île viennent après elle)
	for _, zone in ipairs(Config.Zones) do
		local needs = zone.requires and Config.ZoneById[zone.requires]
		if not Config.ZoneUnlocked(state, zone) and not (needs and not Config.ZoneUnlocked(state, needs)) then
			local isle = zone.island and Config.Islands[zone.island]
			local tiles = (zone.x1 - zone.x0) .. " × " .. (zone.z1 - zone.z0) .. " tiles"
			table.insert(list, {
				id = "land:" .. zone.id, name = zone.name, short = "New land · " .. tiles, icon = isle and isle.emoji or "🏝️", color = C.green,
				description = isle and string.format("%s habitats built on the %s make +%d%% gold.", Config.Elements[isle.element].name, isle.name, math.floor(isle.bonus * 100))
					or "More room on your island for habitats and farms.",
				facts = { { "Size", tiles }, { "Type", isle and isle.name or "Main island" } },
				price = zone.cost, currency = "gold", locked = level < (zone.minLevel or 1) and zone.minLevel or nil,
				buy = function()
					return kit.act("expand", zone.id)
				end,
			})
		end
	end
	return list
end

local function specialProducts(state)
	local egg = Config.GemEgg
	return { {
		id = "mystic", name = egg.name, short = "A random hybrid dragon", shortColor = D.gold, model = kit.eggModel(nil), color = Color3.fromRGB(120, 80, 230), featured = true,
		description = "One random hybrid dragon. Until now, only breeding could bring them to your island!", odds = egg.odds,
		facts = { { "Hatchery", #state.eggs .. " / " .. Config.HatcheryCapacityFor(state) .. " nests used" } },
		price = egg.cost, currency = "gems", egg = { kind = "gem" },
		blocked = #state.eggs >= Config.HatcheryCapacityFor(state) and "Your hatchery is full: place or sell an egg, or add a nest." or nil,
		buy = function()
			return kit.act("buyGemEgg")
		end,
	} }
end

local PRODUCTS = { supplies = eggProducts, resources = resourceProducts, buildings = buildingProducts, special = specialProducts }

local function symbol(currency)
	return currency == "gems" and "💎" or "💰"
end

local function balance(state, currency)
	return math.floor(currency == "gems" and (state.gems or 0) or state.gold)
end

----------------------------------------------------------------------
-- Barre fixe : soldes et rayons
----------------------------------------------------------------------

local lastBalance = {} -- monnaie -> dernier solde affiché (le compteur rebondit quand il change)

-- Soldes : sur parent, en trois parts égales ; le compteur rebondit quand il change
local function balances(state, parent, textSize)
	for i, item in ipairs({ { "gold", "💰", state.gold, D.gold }, { "food", "🍖", Config.InventoryValue(state), Color3.fromRGB(255, 190, 120) },
		{ "gems", "💎", state.gems or 0, Color3.fromRGB(140, 220, 255) } }) do
		local pill = UI.pill({
			Position = UDim2.new((i - 1) / 3, i == 1 and 2 or 5, 0, 2), Size = UDim2.new(1 / 3, -8, 1, -4),
			Text = item[2] .. " " .. UI.fmtBig(item[3]), TextSize = textSize, TextColor3 = item[4], Color = D.edge, StrokeThickness = 2, Parent = parent,
		})
		local value = math.floor(item[3])
		if lastBalance[item[1]] and lastBalance[item[1]] ~= value then
			local scale = new("UIScale", { Scale = 1.14, Parent = pill })
			TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		lastBalance[item[1]] = value
	end
end

-- Soldes et rayons. Ordinateur et tablette : barre fixe. Téléphone en paysage : soldes dans l'en-tête, rayons
-- en colonne à gauche (la fiche d'un article y met son aperçu à la place). Portrait : rayons sur 2 × 2.
local function topBar(state, product)
	local L = kit.layout()
	local tabs = Layout.shopTabs(L) -- places des rayons (testées dans LayoutTests)
	local parent
	if L.split then
		balances(state, kit.headerSpace(270), 16)
		if product then
			return
		end
		parent = kit.useSide(tabs.width)
	else
		parent = kit.topBar(tabs.barHeight)
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Parent = parent })
		balances(state, row, L.kind == "portrait" and 16 or 20)
	end
	for i, t in ipairs(TABS) do
		local r = tabs.rects[i]
		local position, size = UDim2.fromOffset(r.x, r.y), UDim2.fromOffset(r.w, r.h)
		UI.makeButton(parent, {
			text = t.text, textSize = tabs.textSize, size = size, color = t.id == tab and HEADER or Color3.fromRGB(78, 82, 120),
			onClick = function()
				tab, shown = t.id, nil
				kit.content.CanvasPosition = Vector2.zero
				kit.render()
			end,
		}).Position = position
	end
end

----------------------------------------------------------------------
-- Cartes
----------------------------------------------------------------------

-- Vignette : dégradé de la couleur, avec le modèle 3D ou une icône ; assombrie si verrouillée
local function thumbnail(parent, p, size, position, dimmed)
	local holder = new("Frame", { Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
		{ corner(16), outline(3, D.edge) })
	local top, bottom = p.color:Lerp(C.white, 0.4), p.color:Lerp(Color3.new(0, 0, 0), 0.3)
	if dimmed then
		top, bottom = Color3.fromRGB(80, 84, 112), Color3.fromRGB(48, 50, 74)
	end
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, Parent = holder }, { corner(16), UI.gradient(top, bottom) })
	if p.model then
		local vf = UI.viewport(holder, p.model(), p.preview ~= nil)
		vf.ImageColor3 = dimmed and Color3.fromRGB(120, 120, 145) or C.white
	else
		label({ Size = UDim2.fromScale(1, 1), Text = p.icon, TextSize = math.floor(size * 0.55), TextTransparency = dimmed and 0.35 or 0, Parent = holder })
	end
	return holder
end

local function openProduct(id)
	listScroll = kit.content.CanvasPosition
	shown = id
	openedAt = os.clock()
	kit.content.CanvasPosition = Vector2.zero
	kit.render()
end

local function closeProduct()
	shown = nil
	kit.render()
	kit.content.CanvasPosition = listScroll
end

local function card(parent, order, p, state)
	local affordable = p.price and balance(state, p.currency) >= p.price
	local open = not p.locked and not p.owned
	local frame = new("TextButton", {
		BackgroundColor3 = open and D.tile or Color3.fromRGB(36, 38, 60), AutoButtonColor = false, Text = "", LayoutOrder = order, Parent = parent,
	}, { corner(16), outline(p.featured and 4 or 3, p.featured and D.gold or D.edge) })
	kit.mark(frame, p.id:match("^land:") and "land" or p.id)
	local compact = kit.layout().compact
	local thumb = compact and 64 or 72
	local left = compact and 80 or 90
	thumbnail(frame, p, thumb, UDim2.fromOffset(compact and 8 or 10, compact and 8 or 10), p.locked ~= nil)
	label({ Position = UDim2.fromOffset(left, compact and 6 or 10), Size = UDim2.new(1, -(left + 6), 0, 40), Text = p.name, TextSize = 17, TextWrapped = true, TextXAlignment = LEFT,
		TextColor3 = open and TEXT or MUTED, Stroke = 2, Parent = frame })
	label({ Position = UDim2.fromOffset(left, compact and 46 or 54), Size = UDim2.new(1, -(left + 6), 0, 32), Text = p.short, TextSize = 14, TextWrapped = true, TextXAlignment = LEFT,
		TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = open and p.shortColor or MUTED, Parent = frame })
	-- prix : couleur de la monnaie si achetable, gris sinon ; la carte entière ouvre la fiche
	local text = p.owned or (p.locked and "🔒 Level " .. p.locked) or (p.price == 0 and "FREE") or (symbol(p.currency) .. " " .. p.price)
	local buyable = open and affordable and not p.blocked
	local color = buyable and (p.currency == "gems" and kit.gemColor or C.gold) or Color3.fromRGB(98, 100, 124)
	local button, priceLabel = UI.makeButton(frame, {
		text = text, textSize = 19, size = UDim2.new(1, compact and -16 or -20, 0, kit.tall(38)), color = color,
		onClick = function()
			openProduct(p.id)
		end,
	})
	button.Position = UDim2.fromOffset(compact and 8 or 10, compact and 80 or 92)
	if open and not affordable then
		priceLabel.TextColor3 = Color3.fromRGB(255, 150, 140) -- pas assez : prix en rouge
	end
	UI.bounce(frame)
	frame.Activated:Connect(function()
		openProduct(p.id)
	end)
end

----------------------------------------------------------------------
-- Fiche et achat
----------------------------------------------------------------------

-- Petite animation d'achat par-dessus le menu : ne bloque rien
local function celebrate(text)
	local pop = label({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.min(420, kit.layout().panelW - 16), 60),
		Text = text, Font = UI.TITLE_FONT, TextSize = kit.layout().kind == "portrait" and 30 or 42, TextColor3 = D.gold, Stroke = 4, ZIndex = 30, Parent = kit.panel,
	})
	local scale = new("UIScale", { Scale = 0.4, Parent = pop })
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.7, function()
		local out = TweenInfo.new(0.4)
		TweenService:Create(pop, out, { TextTransparency = 1, Position = UDim2.fromScale(0.5, 0.42) }):Play()
		local stroke = pop:FindFirstChildWhichIsA("UIStroke")
		if stroke then
			TweenService:Create(stroke, out, { Transparency = 1 }):Play()
		end
		task.wait(0.45)
		pop:Destroy()
	end)
end

local function findProduct(state)
	for _, p in ipairs(PRODUCTS[tab](state, kit.playerLevel())) do
		if p.id == shown then
			return p
		end
	end
	return nil
end

local function confirm(p)
	if buying or os.clock() - openedAt < 0.5 then
		return
	end
	if p.place then
		shown = nil
		p.buy() -- ferme le menu et passe en mode construction ; l'or est retiré à la pose
		return
	end
	buying = true
	kit.rerender() -- bouton « … » pendant la réponse
	local res = p.buy()
	if res and res.ok and kit.isOpen() then
		celebrate(p.gain or "Purchased!")
	end
	task.wait(0.45) -- évite qu'un double clic achète deux fois
	buying = false
	kit.rerender()
end

-- Prix, solde avant et après, raison d'un refus éventuel et bouton de confirmation
local function purchase(p, state)
	if p.owned then
		kit.addButtons({ { text = "Maximum reached", enabled = false } })
		return
	end
	-- prix, solde, reste
	local have, mark = balance(state, p.currency), symbol(p.currency)
	local missing = math.max(0, p.price - have)
	local money = new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = D.edge, LayoutOrder = kit.nextOrder(), Parent = kit.content }, { corner(16) })
	for i, item in ipairs({ { "Price", p.price == 0 and "FREE" or (mark .. " " .. UI.fmtBig(p.price)), D.gold }, { "You have", mark .. " " .. UI.fmtBig(have), TEXT },
		{ missing > 0 and "Missing" or "After", mark .. " " .. UI.fmtBig(missing > 0 and missing or have - p.price), missing > 0 and Color3.fromRGB(255, 130, 120) or Color3.fromRGB(160, 240, 130) } }) do
		label({ Position = UDim2.new((i - 1) / 3, 0, 0, 7), Size = UDim2.new(1 / 3, 0, 0, 20), Text = item[1], TextSize = 15, TextColor3 = MUTED, Parent = money })
		label({ Position = UDim2.new((i - 1) / 3, 0, 0, 28), Size = UDim2.new(1 / 3, 0, 0, 26), Text = item[2], TextSize = 21, TextColor3 = item[3], Stroke = 2, Parent = money })
	end

	-- son dragon aura-t-il un habitat ? (l'achat reste possible)
	if p.egg and not p.locked then
		kit.homeNotice(p.egg)
	end

	local compact = kit.layout().compact
	local reason
	if p.locked then
		reason = "Reach level " .. p.locked .. " to unlock this."
	elseif p.blocked then
		reason = p.blocked
	elseif missing > 0 then
		reason = p.currency == "gems" and "Not enough gems. Complete quests 📜, achievements and level up to earn more."
			or "Not enough gold. Collect it from your habitats, or finish quests 📜."
	end
	-- téléphone : le bouton avant l'explication, pour rester visible sans défiler
	if reason and not compact then
		kit.addText(reason, C.orange, 17)
	end
	kit.addButtons({ {
		text = buying and "…" or (p.locked and "🔒 Level " .. p.locked) or (missing > 0 and "Not enough " .. mark) or (p.blocked and "Unavailable")
			or (p.place and "📦 Place on my island") or ("Buy for " .. mark .. " " .. p.price),
		color = p.currency == "gems" and kit.gemColor or C.green,
		enabled = not buying and reason == nil,
		onClick = function()
			confirm(p)
		end,
	} })
	if reason and compact then
		kit.addText(reason, C.orange, 16)
	end
	if p.blocked then -- couveuse pleine : la seule raison de blocage
		kit.addButtons({ { text = "🥚 Open hatchery", color = C.pink, onClick = kit.openHatchery } })
	end
	if p.place then
		kit.hint("You pay when you place the building.")
	end
end

local function productPage(p, state)
	local L = kit.layout()
	kit.setBack(closeProduct)
	-- bâtiment : assemblé à l'ouverture de la fiche seulement
	local shape = p.preview and setmetatable({ model = function()
		return kit.pooledModel("shop:" .. p.id, p.preview)
	end }, { __index = p }) or p
	local back = { text = "← Back", color = Color3.fromRGB(78, 82, 120), textSize = 17, onClick = closeProduct }
	if L.split then
		-- à gauche : aperçu, nom et retour, toujours visibles ; à droite : prix et achat
		local holder = kit.useSide(170)
		local size = math.clamp(L.contentH - 100, 70, 110)
		thumbnail(holder, shape, size, UDim2.new(0.5, -size / 2, 0, 2))
		label({ Position = UDim2.fromOffset(0, size + 6), Size = UDim2.new(1, 0, 0, 40), Text = p.name, Font = UI.TITLE_FONT, TextSize = 19, TextWrapped = true,
			Stroke = 2, Parent = holder })
		back.size = UDim2.new(1, -4, 0, 46)
		UI.makeButton(holder, back).Position = UDim2.new(0, 0, 1, -48)
		purchase(p, state)
		kit.addText(p.description, MUTED, 15)
	else
		back.text = "← Back to " .. (tab == "special" and "special offers" or "the shop")
		kit.addButtons({ back })
		-- en-tête : aperçu à gauche, nom et description à droite (en portrait, la description passe dessous)
		local narrow = L.kind == "portrait"
		local thumb = narrow and 100 or 132
		local hero = new("Frame", { Size = UDim2.new(1, 0, 0, thumb + 20), BackgroundColor3 = D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content },
			{ corner(18), outline(3, D.edge) })
		thumbnail(hero, shape, thumb, UDim2.fromOffset(10, 10))
		label({ Position = UDim2.fromOffset(thumb + 24, 10), Size = UDim2.new(1, -(thumb + 34), 0, narrow and thumb or 50), Text = p.name, Font = UI.TITLE_FONT,
			TextSize = 25, TextWrapped = true, TextXAlignment = LEFT, Stroke = 2, Parent = hero })
		if narrow then
			purchase(p, state)
			kit.addText(p.description, MUTED, 15)
		else
			label({ Position = UDim2.fromOffset(156, 62), Size = UDim2.new(1, -166, 0, 82), Text = p.description, TextSize = 15, TextWrapped = true,
				TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = MUTED, Parent = hero })
			purchase(p, state)
		end
	end

	local facts = table.clone(p.facts)
	local tile = new("Frame", { Size = UDim2.new(1, 0, 0, 12 + #facts * 26), BackgroundColor3 = D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content },
		{ corner(16), outline(3, D.edge) })
	for i, fact in ipairs(facts) do
		label({ Position = UDim2.fromOffset(16, 6 + (i - 1) * 26), Size = UDim2.new(0.5, -20, 0, 26), Text = fact[1], TextSize = 16, TextColor3 = MUTED, TextXAlignment = LEFT, Parent = tile })
		label({ Position = UDim2.new(0.5, 0, 0, 6 + (i - 1) * 26), Size = UDim2.new(0.5, -16, 0, 26), Text = fact[2], TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = tile })
	end
	if p.odds then
		kit.sectionTitle("Chances", 130)
		local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content },
			{ new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 32), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
		for i, o in ipairs(p.odds) do
			local def = Config.Dragons[o.species]
			UI.pill({ Text = Config.ElementEmojis(o.species) .. " " .. def.name .. " · " .. math.floor(o.chance * 100 + 0.5) .. "%", TextSize = 15,
				TextColor3 = Config.Rarities[def.rarity].color:Lerp(TEXT, 0.25), Color = D.edge, StrokeThickness = 2, LayoutOrder = i, Parent = grid })
		end
	end
end

----------------------------------------------------------------------
-- Menu
----------------------------------------------------------------------

function ShopView.Render()
	local state = kit.getState()
	local product = shown and findProduct(state)
	if shown and not product then
		shown = nil -- article qui n'existe plus (terrain acheté) : retour à la liste
	end
	topBar(state, product)
	if product then
		productPage(product, state)
		return
	end
	local current
	for _, t in ipairs(TABS) do
		if t.id == tab then
			current = t
		end
	end
	if not kit.layout().compact then
		kit.hint(current.hint) -- téléphone : la place va aux cartes
	end
	local products = PRODUCTS[tab](state, kit.playerLevel())
	local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content }, {
		new("UIGridLayout", { CellSize = UDim2.new((#products == 1 or kit.layout().kind == "portrait") and 1 or 0.5, -5, 0,
			kit.layout().compact and 134 or math.max(140, 92 + kit.tall(38) + 10)), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, p in ipairs(products) do
		card(grid, i, p, state)
	end
	if tab == "supplies" then
		kit.hint("💡 Hybrid dragons come from the Breeding Sanctuary 💞 or the Mystic Egg ✨")
	elseif tab == "special" or tab == "resources" then
		kit.hint("💡 Earn gems 💎 from daily quests 📜, achievements and level-ups.")
	end
end

-- startTab : "supplies" (par défaut), "resources", "buildings" ou "special"
function ShopView.Open(startTab)
	tab, shown = startTab or "supplies", nil
	table.clear(lastBalance)
	kit.openView("Dragon Haven Shop", HEADER, ShopView.Render)
end

return ShopView
