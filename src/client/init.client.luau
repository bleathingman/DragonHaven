-- Dragon Haven : interface du joueur (style « simulateur » Roblox) + animation des dragons.
-- Modules enfants : UI (thème et briques d'interface), Placement (mode construction sur la grille).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local DragonRig = require(Shared:WaitForChild("DragonRig"))
local UI = require(script:WaitForChild("UI"))
local Placement = require(script:WaitForChild("Placement"))
require(script:WaitForChild("EggIdle")) -- flottement des œufs tagués DH_IdleEgg
require(script:WaitForChild("IslandLabels")) -- textes et comptes à rebours des panneaux d'île
local Hatch = require(script:WaitForChild("Hatch")) -- animation d'éclosion plein écran
local Arena = require(script:WaitForChild("Arena")) -- arène de combat plein écran
local Remotes = Shared:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local StateRemote = Remotes:WaitForChild("State")
local NotifyRemote = Remotes:WaitForChild("Notify")

local C = UI.C
local new, label, corner, outline, shade = UI.new, UI.label, UI.corner, UI.outline, UI.shade
local makeButton, bounce, viewport = UI.makeButton, UI.bounce, UI.viewport
local fmtNum, fmtBig, showToast = UI.fmtNum, UI.fmtBig, UI.showToast
local gui = UI.gui

local state = nil
local function now()
	return workspace:GetServerTimeNow()
end

----------------------------------------------------------------------
-- HUD
----------------------------------------------------------------------

-- Niveau + barre d'XP (haut, centre)
local levelBox = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(290, 50),
	BackgroundTransparency = 1,
	Parent = gui,
})
local xpBar = new("Frame", {
	Position = UDim2.fromOffset(30, 10),
	Size = UDim2.new(1, -30, 0, 30),
	BackgroundColor3 = Color3.fromRGB(45, 40, 72),
	Parent = levelBox,
}, { corner(15), outline(3) })
local xpFill = new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = C.white,
	Parent = xpBar,
}, {
	corner(15),
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(220, 165, 255), Color3.fromRGB(135, 65, 220)) }),
})
local xpText = label({
	Position = UDim2.fromOffset(18, 0),
	Size = UDim2.new(1, -18, 1, 0),
	Text = "",
	TextSize = 17,
	Stroke = 2,
	ZIndex = 2,
	Parent = xpBar,
})
local star = new("Frame", {
	Size = UDim2.fromOffset(50, 50),
	BackgroundColor3 = C.white,
	ZIndex = 3,
	Parent = levelBox,
}, {
	corner(25),
	outline(3),
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 232, 95), Color3.fromRGB(255, 155, 20)) }),
})
local levelNumber = label({ Size = UDim2.fromScale(1, 1), Text = "1", Font = UI.TITLE_FONT, TextSize = 26, Stroke = 2, ZIndex = 4, Parent = star })

-- Colonne de gauche : monnaies + boutons de menu
local leftStack = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Size = UDim2.fromOffset(180, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })

local function currency(order, emoji, color)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(180, 46),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = leftStack,
	})
	new("Frame", {
		Position = UDim2.fromOffset(20, 7),
		Size = UDim2.new(1, -20, 0, 32),
		BackgroundColor3 = Color3.fromRGB(30, 30, 50),
		BackgroundTransparency = 0.2,
		Parent = holder,
	}, { corner(16), outline(3) })
	local icon = new("Frame", {
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = color,
		ZIndex = 2,
		Parent = holder,
	}, { corner(23), outline(3), shade() })
	label({ Size = UDim2.fromScale(1, 1), Text = emoji, TextSize = 26, ZIndex = 3, Parent = icon })
	return label({
		Position = UDim2.fromOffset(56, 7),
		Size = UDim2.new(1, -62, 0, 32),
		Text = "…",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		Stroke = 2,
		ZIndex = 2,
		Parent = holder,
	})
end

local goldLabel = currency(1, "💰", C.gold)
local foodLabel = currency(2, "🍖", C.orange)

-- Boutons de menu carrés, 2 par ligne
local menuGrid = new("Frame", {
	Size = UDim2.fromOffset(180, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = 3,
	Parent = leftStack,
}, {
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(82, 82),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function menuButton(order, emoji, text, color)
	local button = new("TextButton", {
		BackgroundColor3 = color,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		Parent = menuGrid,
	}, { corner(18), outline(3), shade() })
	label({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 44), Text = emoji, TextSize = 36, Parent = button })
	label({ Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 22), Text = text, TextSize = 16, Stroke = 2, Parent = button })
	bounce(button)
	return button
end

local shopButton = menuButton(1, "🥚", "Shop", C.gold)
local dragonsButton = menuButton(2, "🐉", "Dragons", C.blue)
local buildButton = menuButton(3, "🔨", "Build", C.orange)
local bookButton = menuButton(4, "📖", "Book", C.purple)
local battleButton = menuButton(5, "⚔️", "Battle", C.red)

----------------------------------------------------------------------
-- Fenêtre principale (réutilisée par tous les menus)
----------------------------------------------------------------------

local panelScale = new("UIScale", {})
local panel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.55),
	Size = UDim2.fromScale(0.9, 0.74),
	BackgroundColor3 = C.body,
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, {
	corner(20),
	outline(4),
	new("UISizeConstraint", { MaxSize = Vector2.new(580, 600) }),
	panelScale,
})
local header = new("Frame", {
	Size = UDim2.new(1, 0, 0, 62),
	BackgroundColor3 = C.blue,
	ZIndex = 5,
	Parent = panel,
}, { corner(20) })
-- Bande qui masque les coins arrondis du bas de l'en-tête
local headerFill = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundColor3 = C.blue,
	BorderSizePixel = 0,
	ZIndex = 5,
	Parent = header,
})
new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 3),
	BackgroundColor3 = C.outline,
	BorderSizePixel = 0,
	ZIndex = 6,
	Parent = header,
})
local titleLabel = label({
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.new(1, -90, 1, 0),
	Font = UI.TITLE_FONT,
	TextSize = 30,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Stroke = 3,
	ZIndex = 7,
	Parent = header,
})
local closeButton = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -12, 0, 12),
	Size = UDim2.fromOffset(50, 50),
	BackgroundColor3 = C.red,
	AutoButtonColor = false,
	Text = "",
	ZIndex = 8,
	Parent = panel,
}, { corner(14), outline(3), shade() })
label({ Size = UDim2.fromScale(1, 1), Text = "X", Font = UI.TITLE_FONT, TextSize = 30, Stroke = 2, ZIndex = 9, Parent = closeButton })
bounce(closeButton)

local content = new("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 74),
	Size = UDim2.new(1, -24, 1, -86),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollBarImageColor3 = C.outline,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 5,
	Parent = panel,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 8),
	}),
})

----------------------------------------------------------------------
-- Contenu des menus
----------------------------------------------------------------------

local rowOrder = 0
local dynamicTexts = {}
local currentView = nil

local function nextOrder()
	rowOrder += 1
	return rowOrder
end

local function dynamicText(lbl, fn)
	table.insert(dynamicTexts, { label = lbl, fn = fn })
	lbl.Text = fn()
end

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	rowOrder = 0
	dynamicTexts = {}
end

local function addText(text, color, size)
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = size or 17,
		TextColor3 = color or C.muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
		ZIndex = 6,
		Parent = content,
	})
end

-- Une ligne de gros boutons qui se partagent la largeur. specs : { text, color, enabled, onClick }
local function addButtons(specs)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local n = #specs
	for i, spec in ipairs(specs) do
		spec.size = UDim2.new(1 / n, -(10 * (n - 1) / n) - (i == n and 6 or 0), 0, 50)
		spec.textSize = spec.textSize or 22
		spec.order = i
		makeButton(holder, spec)
	end
	return holder
end

local function addButtonRow(text, color, onClick)
	return addButtons({ { text = text, color = color, onClick = onClick } })
end

-- spec : title, subtitle (texte ou fonction), color, icon (emoji) ou model (fonction), selected, buttons
local function addRow(spec)
	local buttons = spec.buttons or {}
	local buttonsWidth = 0
	for _, b in ipairs(buttons) do
		buttonsWidth += (b.width or 100) + 8
	end
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 80),
		BackgroundColor3 = spec.selected and C.cardSelected or C.card,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(16), outline(2, spec.selected and C.purple or C.cardStroke) })

	local tint = spec.color or C.blue
	local iconBox = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(62, 62),
		BackgroundColor3 = tint:Lerp(C.white, 0.55),
		Parent = row,
	}, { corner(14), outline(2, tint:Lerp(C.outline, 0.35)) })
	if spec.model then
		viewport(iconBox, spec.model())
	else
		label({ Size = UDim2.fromScale(1, 1), Text = spec.icon or "", TextSize = 32, Parent = iconBox })
	end

	local textWidth = -(84 + buttonsWidth + 6)
	label({
		Position = UDim2.fromOffset(84, 13),
		Size = UDim2.new(1, textWidth, 0, 26),
		Text = spec.title,
		TextSize = 21,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	local subtitle = label({
		Position = UDim2.fromOffset(84, 42),
		Size = UDim2.new(1, textWidth, 0, 22),
		Text = "",
		TextSize = 15,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	if type(spec.subtitle) == "function" then
		dynamicText(subtitle, spec.subtitle)
	else
		subtitle.Text = spec.subtitle or ""
	end

	local holder = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(buttonsWidth, 46),
		BackgroundTransparency = 1,
		Parent = row,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, b in ipairs(buttons) do
		b.order = i
		makeButton(holder, b)
	end
	return row
end

-- Bouton à double clic : le premier clic affiche confirmText, le second lance onConfirm
local function confirmButton(spec, confirmText, onConfirm)
	local confirming = false
	local idleText = spec.text
	spec.onClick = function(_, text)
		if confirming then
			onConfirm()
			return
		end
		confirming = true
		text.Text = confirmText
		task.delay(3, function()
			if text.Parent then
				confirming = false
				text.Text = idleText
			end
		end)
	end
	return spec
end

----------------------------------------------------------------------
-- Navigation
----------------------------------------------------------------------

-- Modèles 3D des menus : quand le menu ouvert est reconstruit (nouvel état du serveur), les modèles
-- de la version précédente sont repris dans ses ViewportFrames et réutilisés s'ils servent encore,
-- au lieu de reconstruire chaque dragon. Clé : ce qui définit le modèle (espèce, niveau…).
local POOL_ATTR = "DH_PoolKey"
local modelPool = {} -- clé -> { Model }

local function pooledModel(key, build)
	local list = modelPool[key]
	local model = list and table.remove(list)
	if not model then
		model = build()
		model:SetAttribute(POOL_ATTR, key)
	end
	return model
end

local function harvestModels()
	for _, d in ipairs(content:GetDescendants()) do
		local key = d:IsA("Model") and d:GetAttribute(POOL_ATTR)
		if key and d.Parent and d.Parent:IsA("ViewportFrame") then
			d.Parent = nil
			modelPool[key] = modelPool[key] or {}
			table.insert(modelPool[key], d)
		end
	end
end

local function dropPool()
	for _, list in pairs(modelPool) do
		for _, model in ipairs(list) do
			model:Destroy()
		end
	end
	table.clear(modelPool)
end

local function render()
	harvestModels()
	clearContent()
	if currentView and state then
		currentView()
	end
	dropPool() -- modèles qui ne servent plus
end

local function rerenderKeepScroll()
	local pos = content.CanvasPosition
	render()
	content.CanvasPosition = pos
end

local function openView(title, color, view)
	titleLabel.Text = title
	header.BackgroundColor3 = color
	headerFill.BackgroundColor3 = color
	currentView = view
	if not panel.Visible then
		panel.Visible = true
		panelScale.Scale = 0.6
		TweenService:Create(panelScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	content.CanvasPosition = Vector2.zero
	render()
end

local function closeView()
	panel.Visible = false
	currentView = nil
	clearContent()
end
closeButton.Activated:Connect(closeView)

-- Demande une action au serveur et renvoie sa réponse entière ({ ok, message, data }), ou nil
local function request(name, ...)
	local ok, res = pcall(ActionRemote.InvokeServer, ActionRemote, name, ...)
	if not ok or type(res) ~= "table" then
		return nil
	end
	return res
end

local function act(name, ...)
	local res = request(name, ...)
	if not res then
		showToast("Connection error", "err")
		return false
	end
	if res.message then
		showToast(res.message, res.ok and "ok" or "err")
	end
	return res.ok
end

local function playerLevel()
	return (Config.LevelFromXp(state.xp))
end

local function getState()
	return state
end

----------------------------------------------------------------------
-- Menus
----------------------------------------------------------------------

local hatcheryView, openBuilding, openDragons -- définis plus bas

local function dragonModel(species, level)
	return function()
		return pooledModel("dragon:" .. species .. ":" .. level, function()
			return DragonBuilder.Build(species, level)
		end)
	end
end

local function eggModel(species)
	return function()
		return pooledModel("egg:" .. tostring(species), function()
			return DragonBuilder.BuildEgg(species)
		end)
	end
end

local function sortedDragonIds(filter)
	local ids = {}
	for id, dragon in pairs(state.dragons) do
		if not filter or filter(dragon) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return tonumber(a) < tonumber(b)
	end)
	return ids
end

local dragonDetailsView -- défini plus bas

local function openDragon(id)
	local dragon = state.dragons[id]
	if not dragon then
		return
	end
	openView("🐉 " .. Config.DragonDisplayName(dragon), (Config.DragonColors(dragon.species)), function()
		dragonDetailsView(id)
	end)
end

-- Nourrir : si le dragon change de stade, l'animation d'évolution se lance
local function feedDragon(id)
	local dragon = state.dragons[id]
	if not dragon then
		return
	end
	local species, level, name = dragon.species, dragon.level, Config.DragonDisplayName(dragon)
	if act("feed", id) and Config.StageIndex(level + 1) > Config.StageIndex(level) then
		-- le panneau se ferme pendant l'animation, puis la fiche du dragon revient
		closeView()
		Hatch.Evolve(species, level + 1, name, function()
			if not panel.Visible then
				openDragon(id)
			end
		end)
	end
end

local function dragonRow(id)
	local dragon = state.dragons[id]
	local def = Config.Dragons[dragon.species]
	local feedCost = Config.FeedCost[dragon.level]
	local buttons = {}
	if feedCost then
		table.insert(buttons, {
			text = "🍖 " .. feedCost,
			width = 90,
			color = C.green,
			enabled = state.food >= feedCost,
			onClick = function()
				feedDragon(id)
			end,
		})
	else
		table.insert(buttons, { text = "MAX", width = 90, enabled = false })
	end
	table.insert(buttons, {
		text = "Info",
		width = 70,
		color = C.blue,
		onClick = function()
			openDragon(id)
		end,
	})
	addRow({
		title = Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
		subtitle = string.format("%s %s · %s · %s 💰/min", Config.ElementEmojis(dragon.species), Config.Rarities[def.rarity].name,
			Config.Stage(dragon.level).name, fmtNum(Config.GoldPerMinute(dragon.species, dragon.level))),
		color = (Config.DragonColors(dragon.species)),
		model = dragonModel(dragon.species, dragon.level),
		buttons = buttons,
	})
end

local function shopView()
	addText(string.format("Eggs go to your hatchery (%d/%d slots used).", #state.eggs, Config.HatcheryCapacity))
	local level = playerLevel()
	for _, species in ipairs(Config.DragonOrder) do
		local def = Config.Dragons[species]
		if def.eggCost then
			local minLevel = Config.SpeciesMinLevel(species)
			local unlocked = level >= minLevel
			addRow({
				title = def.name .. " Egg",
				subtitle = string.format("%s %s · hatches in %s · %s 💰/min", Config.ElementEmojis(species), Config.Rarities[def.rarity].name,
					Config.FormatTime(def.hatchTime), fmtNum(Config.GoldPerMinute(species, 1))),
				color = (Config.DragonColors(species)),
				model = eggModel(species),
				buttons = {
					{
						text = unlocked and ("💰 " .. def.eggCost) or ("⭐ Lv " .. minLevel),
						color = C.gold,
						width = 110,
						enabled = unlocked and state.gold >= def.eggCost and #state.eggs < Config.HatcheryCapacity,
						onClick = function()
							act("buyEgg", species)
						end,
					},
				},
			})
		end
	end
	addText("💡 Hybrid and legendary dragons can only be obtained by breeding at the sanctuary 💞.")
end

local function dragonsView()
	local ids = sortedDragonIds()
	if #ids == 0 then
		addText("You don't have any dragons yet. Buy an egg at the shop!")
		return
	end
	addText(#ids .. " dragon(s). Feed them so they grow and make more gold.")
	for _, id in ipairs(ids) do
		dragonRow(id)
	end
end

----------------------------------------------------------------------
-- Fiche d'un dragon : stats, description, surnom, libération
----------------------------------------------------------------------

-- Grand aperçu 3D (carte de la hauteur donnée)
local function addPreview(height, model, tint)
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = (tint or C.blue):Lerp(C.white, 0.6),
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(16), outline(2, C.cardStroke) })
	viewport(card, model)
	return card
end

local STAT_LABELS = {
	{ "hp", "❤️ Health" },
	{ "attack", "⚔️ Attack" },
	{ "defense", "🛡️ Defense" },
	{ "speed", "💨 Speed" },
}

local function addStats(stats)
	local lines = {}
	for _, s in ipairs(STAT_LABELS) do
		table.insert(lines, s[2] .. " " .. stats[s[1]])
	end
	addText(table.concat(lines, "   "), C.text, 18)
end

local SOURCE_TEXT = { starter = "starter dragon", shop = "egg shop", breeding = "breeding", legacy = "early days" }

dragonDetailsView = function(id)
	local dragon = state.dragons[id]
	if not dragon then
		addText("This dragon is no longer here.")
		addButtonRow("← Back", C.blue, openDragons)
		return
	end
	local def = Config.Dragons[dragon.species]
	local rarity = Config.Rarities[def.rarity]
	local stage = Config.Stage(dragon.level)
	addPreview(220, dragonModel(dragon.species, dragon.level)(), (Config.DragonColors(dragon.species)))
	local title = Config.DragonDisplayName(dragon)
	if dragon.nickname then
		title ..= "  (" .. def.name .. ")"
	end
	addText(title, C.text, 24)
	local rarityLabel = addText(rarity.name .. " · " .. Config.ElementNames(dragon.species), rarity.color:Lerp(C.text, 0.55), 18)
	rarityLabel.Font = UI.TITLE_FONT
	-- Stade : prochain palier
	local nextStage = Config.Stages[Config.StageIndex(dragon.level) + 1]
	addText(string.format("Level %d/%d · %s%s · %s 💰/min", dragon.level, Config.MaxLevel, stage.name,
		nextStage and (" (" .. nextStage.name .. " at Lv " .. nextStage.minLevel .. ")") or "",
		fmtNum(Config.GoldPerMinute(dragon.species, dragon.level))), C.text, 17)
	addStats(Config.DragonStats(dragon.species, dragon.level))
	addText(def.description, C.muted, 16)
	if dragon.born and dragon.born > 0 then
		addText("Hatched " .. os.date("%b %d, %Y", math.floor(dragon.born)) .. " · from " .. (SOURCE_TEXT[dragon.source] or dragon.source), C.muted, 15)
	end

	local feedCost = Config.FeedCost[dragon.level]
	addButtons({
		feedCost and {
			text = "🍖 Feed (" .. feedCost .. ")",
			color = C.green,
			enabled = state.food >= feedCost,
			onClick = function()
				feedDragon(id)
			end,
		} or { text = "Max level", enabled = false },
		confirmButton({ text = "Release", color = C.red }, "+" .. Config.SellValue(dragon) .. " 💰?", function()
			if act("sellDragon", id) then
				openDragons()
			end
		end),
	})

	-- Surnom (filtré par le serveur, visible par tous au-dessus du dragon)
	local nameRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	})
	local box = new("TextBox", {
		Size = UDim2.new(1, -130, 1, -6),
		Position = UDim2.fromOffset(0, 3),
		BackgroundColor3 = C.card,
		Text = dragon.nickname or "",
		PlaceholderText = "Give it a name…",
		ClearTextOnFocus = false,
		Font = UI.FONT,
		TextSize = 20,
		TextColor3 = C.text,
		PlaceholderColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = nameRow,
	}, { corner(12), outline(2, C.cardStroke), new("UIPadding", { PaddingLeft = UDim.new(0, 12) }) })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) and utf8.len(box.Text) > Config.NicknameMaxLength then
			box.Text = box.Text:sub(1, utf8.offset(box.Text, Config.NicknameMaxLength + 1) - 1)
		end
	end)
	makeButton(nameRow, {
		text = "✏️ Rename",
		color = C.purple,
		size = UDim2.new(0, 120, 1, -6),
		textSize = 18,
		onClick = function()
			act("renameDragon", id, box.Text)
		end,
	}).Position = UDim2.new(1, -120, 0, 3)

	addButtonRow("← My Dragons", C.blue, openDragons)
end

----------------------------------------------------------------------
-- Livre des dragons
----------------------------------------------------------------------

local bookSpeciesView -- défini plus bas

-- Silhouette : toutes les pièces en noir (espèce pas encore découverte)
local function silhouette(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(25, 22, 35)
			d.Material = Enum.Material.SmoothPlastic
		elseif d:IsA("Light") then
			d:Destroy()
		end
	end
	return model
end

local function speciesHint(species)
	local def = Config.Dragons[species]
	if def.eggCost then
		return "Egg shop · Lv " .. Config.SpeciesMinLevel(species)
	end
	return "Breeding"
end

local function bookView()
	local found, total = Config.BookProgress(state)
	addText(string.format("Discovered %d / %d species", found, total), C.text, 22)
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = Color3.fromRGB(45, 40, 72),
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(11), outline(2) })
	new("Frame", {
		Size = UDim2.fromScale(total > 0 and found / total or 0, 1),
		BackgroundColor3 = C.purple,
		Parent = bar,
	}, { corner(11) })

	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(126, 160),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, species in ipairs(Config.DragonOrder) do
		local def = Config.Dragons[species]
		local entry = state.book and state.book[species]
		local rarity = Config.Rarities[def.rarity]
		local card = new("TextButton", {
			BackgroundColor3 = entry and C.card or Color3.fromRGB(205, 210, 228),
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = grid,
		}, { corner(14), outline(3, entry and rarity.color:Lerp(C.outline, 0.25) or C.cardStroke) })
		local holder = new("Frame", {
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 0, 96),
			BackgroundTransparency = 1,
			Parent = card,
		})
		local model = pooledModel("book:" .. species .. ":" .. tostring(entry ~= nil), function()
			local m = DragonBuilder.Build(species, Config.Stages[#Config.Stages].minLevel)
			return if entry then m else silhouette(m)
		end)
		viewport(holder, model)
		label({
			Position = UDim2.fromOffset(4, 104),
			Size = UDim2.new(1, -8, 0, 24),
			Text = entry and def.name or "???",
			TextSize = 18,
			TextColor3 = C.text,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = card,
		})
		label({
			Position = UDim2.fromOffset(4, 128),
			Size = UDim2.new(1, -8, 0, 22),
			Text = entry and (Config.ElementEmojis(species) .. " " .. rarity.name) or speciesHint(species),
			TextSize = 14,
			TextColor3 = entry and rarity.color:Lerp(C.text, 0.4) or C.muted,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = card,
		})
		bounce(card)
		card.Activated:Connect(function()
			if entry then
				openView("📖 " .. def.name, C.purple, function()
					bookSpeciesView(species)
				end)
			else
				showToast("Not discovered yet · " .. speciesHint(species), "warn")
			end
		end)
	end
end

local function openBook()
	openView("📖 Dragon Book", C.purple, bookView)
end

bookSpeciesView = function(species)
	local def = Config.Dragons[species]
	local entry = state.book and state.book[species]
	local rarity = Config.Rarities[def.rarity]
	if not entry then
		addText("You haven't discovered this species yet.")
		addButtonRow("← Dragon Book", C.purple, openBook)
		return
	end
	-- Les 3 stades côte à côte
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 170),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local n = #Config.Stages
	for i, stage in ipairs(Config.Stages) do
		local card = new("Frame", {
			Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0),
			BackgroundColor3 = (Config.DragonColors(species)):Lerp(C.white, 0.6),
			LayoutOrder = i,
			Parent = row,
		}, { corner(14), outline(2, C.cardStroke) })
		local holder = new("Frame", { Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, Parent = card })
		viewport(holder, dragonModel(species, stage.minLevel)())
		label({
			Position = UDim2.new(0, 0, 1, -28),
			Size = UDim2.new(1, 0, 0, 24),
			Text = stage.name .. " · Lv " .. stage.minLevel .. "+",
			TextSize = 15,
			TextColor3 = C.text,
			Parent = card,
		})
	end
	addText(def.name, C.text, 26).Font = UI.TITLE_FONT
	addText(rarity.name .. " · " .. Config.ElementNames(species), rarity.color:Lerp(C.text, 0.55), 18)
	addText(def.description, C.muted, 17)
	addText("Base stats (Lv 1):", C.text, 17)
	addStats(Config.DragonStats(species, 1))
	local when = entry.at and entry.at > 0 and os.date("%b %d, %Y", math.floor(entry.at)) or "before the Dragon Book"
	addText(string.format("First discovered %s · from %s · hatched ×%d", when, SOURCE_TEXT[entry.via] or tostring(entry.via), entry.count or 1), C.muted, 15)
	addButtonRow("← Dragon Book", C.purple, openBook)
end

-- Modèle d'un de mes bâtiments dans le monde (pour le masquer pendant un déplacement)
local function findBuildingModel(id)
	local plots = workspace:FindFirstChild("DragonHaven") and workspace.DragonHaven:FindFirstChild("Plots")
	for _, plot in ipairs(plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local folder = plot:FindFirstChild("Dynamic") and plot.Dynamic:FindFirstChild("Buildings")
			return folder and folder:FindFirstChild("Building" .. id)
		end
	end
	return nil
end

local function startBuild(kind, element)
	local cost = Config.BuildCost(kind, element)
	local name = kind == "habitat" and (Config.Elements[element].name .. " Habitat") or "Farm"
	closeView()
	Placement.Start({
		kind = kind,
		element = element,
		level = 1,
		cost = cost,
		title = "🔨 " .. name .. " · 💰 " .. cost,
		getData = getState,
		onConfirm = function(gx, gz, rot)
			return act("build", kind, element or "", gx, gz, rot)
		end,
	})
end

local function startMove(id)
	local b = state.buildings[id]
	if not b then
		return
	end
	closeView()
	Placement.Start({
		kind = b.kind,
		element = b.element,
		level = b.level,
		rot = b.rot,
		buildingId = id,
		original = findBuildingModel(id),
		title = "📦 Move: " .. Config.BuildingTitle(b),
		getData = getState,
		onConfirm = function(gx, gz, rot)
			return act("move", id, gx, gz, rot)
		end,
	})
end

local function buildView()
	addText("Pick a building, then place it on your island.")
	local level = playerLevel()
	for _, element in ipairs(Config.ElementOrder) do
		local e = Config.Elements[element]
		local unlocked = level >= e.minLevel
		addRow({
			title = e.name .. " Habitat",
			subtitle = "For " .. e.emoji .. " dragons · " .. Config.HabitatLevels[1].capacity .. " slots",
			color = e.color,
			icon = e.emoji,
			buttons = {
				{
					text = unlocked and ("💰 " .. e.habitatCost) or ("⭐ Lv " .. e.minLevel),
					color = C.gold,
					width = 110,
					enabled = unlocked and state.gold >= e.habitatCost,
					onClick = function()
						startBuild("habitat", element)
					end,
				},
			},
		})
	end
	addRow({
		title = "Farm",
		subtitle = "Grows food 🍖 for your dragons",
		color = C.brown,
		icon = "🌾",
		buttons = {
			{
				text = "💰 " .. Config.FarmCost,
				color = C.gold,
				enabled = state.gold >= Config.FarmCost,
				onClick = function()
					startBuild("farm")
				end,
			},
		},
	})
	addText("💡 Out of space? Unlock new land 🔒 at the edges of your island.")
end

-- Amélioration, déplacement et vente d'un bâtiment (commun aux habitats et aux fermes)
local function manageSection(id, b)
	addText("Building · level " .. b.level .. "/" .. Config.MaxBuildingLevel(b.kind), C.text, 20)
	local cost, minLevel = Config.UpgradeInfo(b)
	if cost then
		local nextLevel = b.level + 1
		local subtitle
		if b.kind == "habitat" then
			local row = Config.HabitatLevels[nextLevel]
			subtitle = string.format("Lv %d: %d slots · holds %d 💰", nextLevel, row.capacity, row.goldCap)
		else
			subtitle = string.format("Lv %d: harvests ×%s", nextLevel, fmtNum(Config.FarmLevels[nextLevel].foodMult))
		end
		local levelOk = playerLevel() >= minLevel
		addRow({
			title = "Upgrade",
			subtitle = subtitle,
			color = C.purple,
			icon = "⬆️",
			buttons = {
				{
					text = levelOk and ("💰 " .. cost) or ("⭐ Lv " .. minLevel),
					color = C.gold,
					width = 110,
					enabled = levelOk and state.gold >= cost,
					onClick = function()
						act("upgrade", id)
					end,
				},
			},
		})
	else
		addText("✨ Max level reached.")
	end
	addButtons({
		{
			text = "📦 Move",
			color = C.blue,
			onClick = function()
				startMove(id)
			end,
		},
		-- ferme plantée : la culture est perdue à la vente, on le dit avant de confirmer
		confirmButton({ text = "Sell", color = C.red }, "+" .. Config.BuildingSellValue(b) .. " 💰" .. (b.crop and ", crop lost?" or "?"), function()
			if act("sellBuilding", id) then
				closeView()
			end
		end),
	})
end

local function habitatView(id)
	local b = state.buildings[id]
	if not b or b.kind ~= "habitat" then
		addText("This habitat no longer exists.")
		return
	end
	local stats = Config.HabitatStats(b)
	addRow({
		title = "Stored gold",
		subtitle = function()
			return string.format("%d / %d 💰 · +%s/min", math.floor(Config.HabitatGold(state, id, now())), stats.goldCap, fmtNum(math.floor(Config.HabitatRate(state, id) * 600) / 10))
		end,
		color = C.gold,
		icon = "💰",
		buttons = {
			{
				text = "Collect",
				color = C.gold,
				width = 110,
				onClick = function()
					act("collect", id)
				end,
			},
		},
	})
	local ids = Config.HabitatDragons(state, id)
	addText(string.format("Dragons (%d/%d)", #ids, stats.capacity), C.text, 20)
	if #ids == 0 then
		addText("No dragons here yet. Buy an egg 🥚, then place it from your hatchery!")
	end
	for _, dragonId in ipairs(ids) do
		dragonRow(dragonId)
	end
	manageSection(id, b)
end

local function farmView(id)
	local b = state.buildings[id]
	if not b or b.kind ~= "farm" then
		addText("This farm no longer exists.")
		return
	end
	if b.crop then
		local crop = Config.CropById[b.crop]
		local readyAt = b.readyAt
		addRow({
			title = crop.name,
			subtitle = function()
				local left = readyAt - now()
				return left > 0 and ("Ready in " .. Config.FormatTime(left)) or "Ready to harvest!"
			end,
			color = crop.color,
			icon = crop.icon,
			buttons = {
				{
					text = "Harvest",
					width = 110,
					onClick = function()
						act("harvest", id)
					end,
				},
			},
		})
	else
		addText("Choose what to plant:")
		for _, crop in ipairs(Config.Crops) do
			addRow({
				title = crop.name,
				subtitle = "+" .. Config.HarvestFood(b, crop) .. " 🍖 in " .. Config.FormatTime(crop.time),
				color = crop.color,
				icon = crop.icon,
				buttons = {
					{
						text = "💰 " .. crop.cost,
						color = C.gold,
						enabled = state.gold >= crop.cost,
						onClick = function()
							if act("plant", id, crop.id) then
								closeView()
							end
						end,
					},
				},
			})
		end
	end
	manageSection(id, b)
end

openBuilding = function(id)
	local b = state.buildings[id]
	if not b then
		return
	end
	if b.kind == "habitat" then
		openView(Config.BuildingTitle(b), Config.Elements[b.element].color, function()
			habitatView(id)
		end)
	else
		openView(Config.BuildingTitle(b), C.green, function()
			farmView(id)
		end)
	end
end

local function expandView(zoneId)
	local zone = Config.ZoneById[zoneId]
	if not zone then
		addText("This land doesn't exist.")
		return
	end
	if Config.ZoneUnlocked(state, zone) then
		addText("✨ You already own this land. Build on it with the 🔨 Build menu!")
		return
	end
	local levelOk = playerLevel() >= (zone.minLevel or 1)
	addRow({
		title = zone.name,
		subtitle = string.format("%d × %d tiles · level %d required", zone.x1 - zone.x0, zone.z1 - zone.z0, zone.minLevel or 1),
		color = C.green,
		icon = "🏝️",
		buttons = {
			{
				text = levelOk and ("💰 " .. zone.cost) or ("⭐ Lv " .. zone.minLevel),
				color = C.gold,
				width = 120,
				enabled = levelOk and state.gold >= zone.cost,
				onClick = function()
					if act("expand", zoneId) then
						closeView()
					end
				end,
			},
		},
	})
	addText("Expand your island to build more habitats and farms.")
end

local function placeView(eggId)
	-- œuf désigné par son identifiant : la liste peut changer pendant que ce menu est ouvert
	local egg
	for _, e in ipairs(state.eggs) do
		if e.id == eggId then
			egg = e
		end
	end
	if not egg then
		addText("This egg is gone.")
		addButtonRow("← Back", C.blue, function()
			openView("🥚 Hatchery", C.pink, hatcheryView)
		end)
		return
	end
	local def = Config.Dragons[egg.species]
	addText("Choose a habitat for " .. def.name .. " " .. Config.ElementEmojis(egg.species) .. ":", C.text)
	local found = false
	for _, id in ipairs(Config.SortedBuildingIds(state, "habitat")) do
		local b = state.buildings[id]
		if Config.CanLiveIn(egg.species, b.element) then
			found = true
			local e = Config.Elements[b.element]
			local count = #Config.HabitatDragons(state, id)
			local capacity = Config.HabitatStats(b).capacity
			local hasRoom = count < capacity
			addRow({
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
							if act("placeEgg", eggId, id) then
								-- le panneau se ferme pendant l'animation et revient s'il reste des œufs
								closeView()
								Hatch.Play(species, function()
									if state and #state.eggs > 0 and not panel.Visible then
										openView("🥚 Hatchery", C.pink, hatcheryView)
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
		local names = {}
		for _, el in ipairs(def.elements) do
			table.insert(names, Config.Elements[el].emoji .. " " .. Config.Elements[el].name)
		end
		addText("No matching habitat. Build a " .. table.concat(names, " or ") .. " habitat from the 🔨 Build menu!", C.orange)
	end
	addButtonRow("← Back", C.blue, function()
		openView("🥚 Hatchery", C.pink, hatcheryView)
	end)
end

hatcheryView = function()
	addText(string.format("Eggs: %d/%d", #state.eggs, Config.HatcheryCapacity), C.text, 20)
	if #state.eggs == 0 then
		addText("Your hatchery is empty. Buy an egg at the shop 🥚 or start a breeding 💞.")
	end
	for _, egg in ipairs(state.eggs) do
		local def = Config.Dragons[egg.species]
		local readyAt = egg.readyAt
		addRow({
			title = def.name .. " Egg",
			subtitle = function()
				local left = readyAt - now()
				return left > 0 and ("Hatches in " .. Config.FormatTime(left)) or "Ready to hatch!"
			end,
			color = (Config.DragonColors(egg.species)),
			model = eggModel(egg.species),
			buttons = {
				{
					text = "Place",
					color = C.blue,
					onClick = function()
						if readyAt > now() then
							showToast("This egg is not ready yet.", "err")
							return
						end
						openView("Place " .. def.name, C.blue, function()
							placeView(egg.id)
						end)
					end,
				},
			},
		})
	end
end

local breedSelection = {}

-- Derniers croisements (les plus récents d'abord) : parents, résultat, date
local function breedHistorySection()
	local history = state.breedHistory
	if type(history) ~= "table" or #history == 0 then
		return
	end
	addText("📜 Recent breedings", C.text, 20)
	for i = #history, 1, -1 do
		local h = history[i]
		local def = Config.Dragons[h.result]
		local a, b = Config.Dragons[h.a], Config.Dragons[h.b]
		if def and a and b then
			addRow({
				title = def.name .. (h.new and "  ✨ New!" or ""),
				subtitle = a.name .. " + " .. b.name .. " · " .. os.date("%b %d, %H:%M", math.floor(h.at)),
				color = (Config.DragonColors(h.result)),
				model = dragonModel(h.result, 1),
			})
		end
	end
end

local function breedView()
	local br = state.breeding
	if br then
		local readyAt = br.readyAt
		-- parents affichés avant le compte à rebours (le résultat, lui, reste secret)
		local parents = (br.a and br.b and Config.Dragons[br.a] and Config.Dragons[br.b])
			and (Config.Dragons[br.a].name .. " + " .. Config.Dragons[br.b].name .. " · ") or ""
		addRow({
			title = "Mystery egg",
			subtitle = function()
				local left = readyAt - now()
				return parents .. (left > 0 and ("Ready in " .. Config.FormatTime(left)) or "Ready! Collect it.")
			end,
			color = C.purple,
			model = eggModel(nil),
			buttons = {
				{
					text = "Collect",
					color = C.purple,
					width = 120,
					onClick = function()
						act("collectBreed")
					end,
				},
			},
		})
		addText("One breeding at a time. The egg will go to your hatchery.")
		breedHistorySection()
		return
	end

	local minLevel = Config.BreedMinLevel
	for i = #breedSelection, 1, -1 do
		local dragon = state.dragons[breedSelection[i]]
		if not dragon or dragon.level < minLevel then
			table.remove(breedSelection, i)
		end
	end
	local a, b = breedSelection[1], breedSelection[2]
	local function nameOf(id)
		local dragon = state.dragons[id]
		return Config.DragonDisplayName(dragon) .. " (Lv " .. dragon.level .. ")"
	end
	if a then
		addText(nameOf(a) .. "  +  " .. (b and nameOf(b) or "?"), C.text, 20)
	else
		addText("Pick 2 dragons of level " .. minLevel .. " or higher.", C.text, 20)
	end
	if a and b then
		local parts = {}
		for _, o in ipairs(Config.BreedOdds(state.dragons[a].species, state.dragons[b].species)) do
			local pct = o.chance * 100
			table.insert(parts, Config.Dragons[o.species].name .. " " .. (pct < 1 and string.format("%.1f", pct) or tostring(math.floor(pct + 0.5))) .. "%")
		end
		addText("Possible results: " .. table.concat(parts, ", "))
		addButtonRow("💞 Start breeding · " .. Config.BreedFoodCost .. " 🍖", C.purple, function()
			if act("breed", a, b) then
				table.clear(breedSelection)
			end
		end)
	end

	local ids = sortedDragonIds(function(dragon)
		return dragon.level >= minLevel
	end)
	if #ids < 2 then
		addText("You need at least 2 dragons of level " .. minLevel .. "+. Feed them 🍖 from the Dragons menu!", C.orange)
	end
	for _, id in ipairs(ids) do
		local dragon = state.dragons[id]
		local def = Config.Dragons[dragon.species]
		local selected = table.find(breedSelection, id) ~= nil
		addRow({
			title = Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
			subtitle = Config.ElementEmojis(dragon.species) .. " " .. Config.Rarities[def.rarity].name,
			color = (Config.DragonColors(dragon.species)),
			model = dragonModel(dragon.species, dragon.level),
			selected = selected,
			buttons = {
				{
					text = selected and "Remove" or "Choose",
					color = selected and C.red or C.purple,
					onClick = function()
						local idx = table.find(breedSelection, id)
						if idx then
							table.remove(breedSelection, idx)
						else
							table.insert(breedSelection, id)
							if #breedSelection > 2 then
								table.remove(breedSelection, 1)
							end
						end
						rerenderKeepScroll()
					end,
				},
			},
		})
	end
	breedHistorySection()
end

----------------------------------------------------------------------
-- Combat : équipe et campagne (le combat lui-même se joue dans Arena)
----------------------------------------------------------------------

local teamEditing = false
local openBattle -- défini plus bas

local function startBattle(stageId)
	local res = request("startBattle", stageId)
	if not res or not res.ok then
		showToast(res and res.message or "Connection error", "err")
		return
	end
	closeView()
	Arena.Start({
		stage = Config.CampaignById[stageId],
		battle = res.data.battle,
		send = function(moveId)
			return request("battleMove", moveId)
		end,
		forfeit = function()
			request("forfeitBattle")
		end,
		onDone = function()
			if not panel.Visible then
				openBattle()
			end
		end,
	})
end

local function battleView()
	local team, isAuto = Config.BattleTeam(state)
	local function setTeam(ids)
		act("setTeam", ids)
	end

	addText("🛡️ Your team", C.text, 20)
	if #team == 0 then
		addText("You need a dragon to battle. Buy an egg at the shop!", C.orange)
	elseif isAuto then
		addText("Your strongest dragons fight, in this order. Tap ✏️ to pick your own team!")
	else
		addText("Your dragons fight in this order. When one faints, the next one comes in.")
	end
	for slot, id in ipairs(team) do
		local dragon = state.dragons[id]
		local stats = Config.DragonStats(dragon.species, dragon.level)
		local buttons = {}
		if slot > 1 then
			table.insert(buttons, {
				text = "▲",
				width = 50,
				color = C.blue,
				onClick = function()
					local ids = table.clone(team)
					ids[slot], ids[slot - 1] = ids[slot - 1], ids[slot]
					setTeam(ids)
				end,
			})
		end
		table.insert(buttons, {
			text = "Remove",
			width = 90,
			color = C.red,
			enabled = #team > 1,
			onClick = function()
				local ids = table.clone(team)
				table.remove(ids, slot)
				setTeam(ids)
			end,
		})
		addRow({
			title = slot .. ". " .. Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
			subtitle = string.format("%s ❤️ %d  ⚔️ %d  🛡️ %d  💨 %d", Config.ElementEmojis(dragon.species), stats.hp, stats.attack, stats.defense, stats.speed),
			color = (Config.DragonColors(dragon.species)),
			model = dragonModel(dragon.species, dragon.level),
			buttons = buttons,
		})
	end
	local teamButtons = {
		{
			text = teamEditing and "✅ Done" or "✏️ Change team",
			color = C.blue,
			onClick = function()
				teamEditing = not teamEditing
				rerenderKeepScroll()
			end,
		},
	}
	if not isAuto then
		table.insert(teamButtons, {
			text = "⭐ Strongest",
			color = C.purple,
			onClick = function()
				setTeam({})
			end,
		})
	end
	if #team > 0 then
		addButtons(teamButtons)
	end
	if teamEditing then
		for _, id in ipairs(sortedDragonIds()) do
			if not table.find(team, id) then
				local dragon = state.dragons[id]
				addRow({
					title = Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
					subtitle = Config.ElementEmojis(dragon.species) .. " " .. Config.Rarities[Config.Dragons[dragon.species].rarity].name,
					color = (Config.DragonColors(dragon.species)),
					model = dragonModel(dragon.species, dragon.level),
					buttons = {
						{
							text = "Add",
							width = 90,
							color = C.green,
							enabled = #team < Config.TeamSize,
							onClick = function()
								local ids = table.clone(team)
								table.insert(ids, id)
								setTeam(ids)
							end,
						},
					},
				})
			end
		end
		if #team >= Config.TeamSize then
			addText("Your team is full (" .. Config.TeamSize .. " dragons). Remove one to add another.", C.orange)
		end
	end

	-- Campagne : les combats ouverts, puis le prochain (verrouillé)
	addText("🗺️ Campaign", C.text, 20)
	local campaign = state.campaign or {}
	for _, stage in ipairs(Config.Campaign) do
		local unlocked = Config.StageUnlocked(state, stage)
		local cleared = campaign[stage.id] ~= nil
		local names = {}
		for _, e in ipairs(stage.enemies) do
			table.insert(names, Config.Dragons[e[1]].name .. " " .. e[2])
		end
		local enemies = table.concat(names, " · ")
		local boss = stage.enemies[#stage.enemies]
		local subtitle
		if cleared then
			local repGold = math.floor(stage.gold * Config.BattleRepeatReward)
			local repXp = math.floor(stage.xp * Config.BattleRepeatReward)
			subtitle = function()
				local left = (campaign[stage.id] or 0) + Config.BattleRepeatCooldown - now()
				if left > 0 then
					return "Reward in " .. Config.FormatTime(math.ceil(left)) .. " · " .. enemies
				end
				return "💰 " .. repGold .. "  " .. repXp .. " XP · " .. enemies
			end
		else
			subtitle = "💰 " .. stage.gold .. "  " .. stage.xp .. " XP · " .. enemies
		end
		addRow({
			title = (stage.boss and "👑 " or "") .. stage.index .. ". " .. stage.name .. (cleared and "  ✅" or ""),
			subtitle = subtitle,
			color = unlocked and (Config.DragonColors(boss[1])) or C.disabled,
			icon = "🔒",
			model = unlocked and dragonModel(boss[1], boss[2]) or nil,
			buttons = {
				{
					text = unlocked and (cleared and "Replay" or "⚔️ Fight") or "🔒",
					width = 100,
					color = cleared and C.blue or C.red,
					enabled = unlocked and #team > 0,
					onClick = function()
						startBattle(stage.id)
					end,
				},
			},
		})
		if not unlocked then
			local left = #Config.Campaign - stage.index
			if left > 0 then
				addText("🔒 " .. left .. " more battle" .. (left > 1 and "s" or "") .. " after this one.")
			end
			break
		end
	end
end

openBattle = function()
	openView("⚔️ Battle", C.red, battleView)
end

local function openShop()
	openView("🥚 Egg Shop", C.gold, shopView)
end

openDragons = function()
	openView("🐉 My Dragons", C.blue, dragonsView)
end

local function openBuild()
	openView("🔨 Build", C.orange, buildView)
end

-- Ouvrir un menu annule le placement en cours
local function menuAction(fn)
	return function()
		if state then
			Placement.Stop()
			fn()
		end
	end
end
shopButton.Activated:Connect(menuAction(openShop))
dragonsButton.Activated:Connect(menuAction(openDragons))
buildButton.Activated:Connect(menuAction(openBuild))
bookButton.Activated:Connect(menuAction(openBook))
battleButton.Activated:Connect(menuAction(openBattle))

----------------------------------------------------------------------
-- Interactions avec l'île (ProximityPrompts)
----------------------------------------------------------------------

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("DH_Owner") ~= player.UserId or not state or Placement.IsActive() or Arena.IsOpen() then
		return
	end
	local action = prompt:GetAttribute("DH_Action")
	local key = prompt:GetAttribute("DH_Slot")
	if action == "shop" then
		openShop()
	elseif action == "hatchery" then
		openView("🥚 Hatchery", C.pink, hatcheryView)
	elseif action == "sanctuary" then
		openView("💞 Breeding", C.purple, breedView)
	elseif action == "collect" then
		act("collect", key)
	elseif action == "expand" then
		local zone = Config.ZoneById[key]
		openView("🏝️ " .. (zone and zone.name or "Land"), C.green, function()
			expandView(key)
		end)
	elseif action == "building" then
		local b = state.buildings[key]
		if b and b.kind == "farm" and b.crop and b.readyAt <= now() then
			act("harvest", key)
		else
			openBuilding(key)
		end
	end
end)

-- On cache les prompts des îles des autres joueurs
local worldRoot = workspace:WaitForChild("DragonHaven")
local function checkPrompt(inst)
	if inst:IsA("ProximityPrompt") then
		local owner = inst:GetAttribute("DH_Owner")
		if owner and owner ~= player.UserId then
			inst.Enabled = false
		end
	end
end
for _, d in ipairs(worldRoot:GetDescendants()) do
	checkPrompt(d)
end
worldRoot.DescendantAdded:Connect(checkPrompt)

----------------------------------------------------------------------
-- État reçu du serveur
----------------------------------------------------------------------

local function applyState(data)
	state = data
	local level, into, need = Config.LevelFromXp(data.xp)
	goldLabel.Text = fmtBig(data.gold)
	foodLabel.Text = fmtBig(data.food)
	levelNumber.Text = tostring(level)
	xpText.Text = string.format("%d / %d XP", into, need)
	TweenService:Create(xpFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(into / need, 0, 1), 1) }):Play()
	if panel.Visible and currentView then
		rerenderKeepScroll()
	end
end

StateRemote.OnClientEvent:Connect(applyState)
NotifyRemote.OnClientEvent:Connect(function(message, kind)
	showToast(message, kind)
end)

task.spawn(function()
	while not state do
		local ok, res = pcall(ActionRemote.InvokeServer, ActionRemote, "sync")
		if ok and type(res) == "table" and res.data then
			applyState(res.data)
			break
		end
		task.wait(1)
	end
end)

-- Comptes à rebours dans les menus
task.spawn(function()
	while true do
		task.wait(0.5)
		if panel.Visible then
			for _, item in ipairs(dynamicTexts) do
				if item.label.Parent then
					item.label.Text = item.fn()
				end
			end
		end
	end
end)

----------------------------------------------------------------------
-- Animation des dragons (côté client uniquement)
----------------------------------------------------------------------

local animated = {}
local function onDragonAdded(model)
	if model:IsA("Model") then
		animated[model] = {
			base = model:GetPivot(),
			phase = math.random() * math.pi * 2,
			rig = DragonRig.Prepare(model), -- modèles Blender : ailes, tête, queue et pattes animées
		}
	end
end
CollectionService:GetInstanceAddedSignal("DH_Dragon"):Connect(onDragonAdded)
CollectionService:GetInstanceRemovedSignal("DH_Dragon"):Connect(function(model)
	animated[model] = nil
end)
for _, model in ipairs(CollectionService:GetTagged("DH_Dragon")) do
	onDragonAdded(model)
end

RunService.PreRender:Connect(function()
	local t = os.clock()
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position
	for model, info in pairs(animated) do
		if not model.Parent then
			animated[model] = nil
		else
			local basePos = info.base.Position
			if not camPos or (basePos - camPos).Magnitude < 250 then
				local a = t * 0.6 + info.phase
				local pos = basePos + Vector3.new(math.cos(a) * 2.2, math.sin(t * 2 + info.phase) * 0.6, math.sin(a) * 2.2)
				local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
				local cf = CFrame.lookAt(pos, pos + tangent)
				if info.rig then
					DragonRig.Pose(info.rig, cf, t, "fly")
				else
					model:PivotTo(cf)
				end
			end
		end
	end
end)
