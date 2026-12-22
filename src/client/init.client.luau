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
require(script:WaitForChild("DecorSpin")) -- moulin, moulinets et cubes arcanes qui tournent (tag DH_Spin)
local Hatch = require(script:WaitForChild("Hatch")) -- animation d'éclosion plein écran
local FarmView = require(script:WaitForChild("FarmView")) -- menus de la ferme, des aliments et du nourrissage
local Arena = require(script:WaitForChild("Arena")) -- arène de combat plein écran
local Remotes = Shared:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local StateRemote = Remotes:WaitForChild("State")
local NotifyRemote = Remotes:WaitForChild("Notify")

local C = UI.C
local D = UI.D -- palette « boutique » : fenêtres bleu nuit, tuiles, contours
local TEXT, MUTED = C.white, Color3.fromRGB(190, 195, 225) -- texte sur fond sombre
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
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
		BackgroundColor3 = C.white,
		ZIndex = 2,
		Parent = holder,
	}, { corner(23), outline(3, D.edge), UI.gradient(color:Lerp(C.white, 0.22), color:Lerp(Color3.new(0, 0, 0), 0.15)) })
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
local gemsLabel = currency(3, "💎", Color3.fromRGB(90, 200, 255))

-- Boutons de menu carrés, 2 par ligne
local menuGrid = new("Frame", {
	Size = UDim2.fromOffset(180, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = 4,
	Parent = leftStack,
}, {
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(82, 82),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function menuButton(order, emoji, text, color)
	-- bouton carré à rayures, dégradé de sa couleur (style boutique)
	local button = new("TextButton", {
		BackgroundColor3 = C.white,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		Parent = menuGrid,
	}, {
		corner(18),
		outline(4, D.edge),
		UI.gradient(color:Lerp(C.white, 0.22), color:Lerp(Color3.new(0, 0, 0), 0.15)),
	})
	UI.stripes(button, 18)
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
local questsButton = menuButton(6, "📜", "Quests", C.green)
-- pastille rouge : nombre de récompenses à réclamer (quêtes, bonus du jour, succès)
local questsBadge = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -6, 0, 6),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = C.red,
	Visible = false,
	ZIndex = 3,
	Parent = questsButton,
}, { corner(14), outline(3, D.edge) })
local questsBadgeText = label({ Size = UDim2.fromScale(1, 1), Text = "", Font = UI.TITLE_FONT, TextSize = 17, Stroke = 2, ZIndex = 4, Parent = questsBadge })

----------------------------------------------------------------------
-- Fenêtre principale (réutilisée par tous les menus) : style « boutique », fenêtre bleu nuit,
-- en-tête en dégradé de la couleur du menu, à rayures
----------------------------------------------------------------------

local panelScale = new("UIScale", {})
local panelFit = 1 -- échelle du panneau pour cet écran (voir fitScreen)
local panel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.55),
	Size = UDim2.fromScale(0.9, 0.74),
	BackgroundColor3 = D.panel,
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, {
	corner(20),
	outline(4, D.edge),
	new("UISizeConstraint", { MaxSize = Vector2.new(580, 600) }),
	panelScale,
})
local headerGradient = UI.gradient(C.white, C.white)
local header = new("Frame", {
	Size = UDim2.new(1, 0, 0, 62),
	BackgroundColor3 = C.white,
	ZIndex = 5,
	Parent = panel,
}, { corner(20), headerGradient })
-- Bande qui masque les coins arrondis du bas de l'en-tête
local headerFillGradient = UI.gradient(C.white, C.white)
local headerFill = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundColor3 = C.white,
	BorderSizePixel = 0,
	ZIndex = 5,
	Parent = header,
}, { headerFillGradient })
UI.stripes(header, 20).ZIndex = 5
new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 4),
	BackgroundColor3 = D.edge,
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
	BackgroundColor3 = C.white,
	AutoButtonColor = false,
	Text = "",
	ZIndex = 8,
	Parent = panel,
}, { corner(14), outline(4, D.edge), UI.gradient(Color3.fromRGB(255, 115, 105), Color3.fromRGB(205, 40, 45)) })
label({ Size = UDim2.fromScale(1, 1), Text = "X", Font = UI.TITLE_FONT, TextSize = 30, Stroke = 2, ZIndex = 9, Parent = closeButton })
bounce(closeButton)

local content = new("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 74),
	Size = UDim2.new(1, -24, 1, -86),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollBarImageColor3 = Color3.fromRGB(120, 125, 170),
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

-- Petits écrans (téléphones) : HUD et panneau, dessinés pour 600 px de haut et 480 px de large, sont réduits
-- pour rester entiers ; le panneau prend alors presque tout l'écran. Rien ne change sur PC.
local leftScale = new("UIScale", { Parent = leftStack })
local levelScale = new("UIScale", { Parent = levelBox })
local menuScale = new("UIScale", { Parent = menuGrid })
local function fitScreen()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	panelFit = math.clamp(math.min(size.Y / 600, size.X / 480), 0.6, 1)
	local small = panelFit < 1
	panel.Size = small and UDim2.fromScale(0.94 / panelFit, 0.92 / panelFit) or UDim2.fromScale(0.9, 0.74)
	panel.Position = UDim2.fromScale(0.5, small and 0.52 or 0.55)
	panelScale.Scale = panelFit
	local hud = math.clamp(math.min((size.Y - 12) / 440, size.X / 480), 0.5, 1)
	leftScale.Scale = hud
	-- téléphone en paysage : le joystick occupe le bas à gauche, les menus passent donc en haut à droite (3 × 2)
	local corners = small and size.X > size.Y
	leftStack.AnchorPoint = Vector2.new(0, corners and 0 or 0.5)
	leftStack.Position = UDim2.new(0, 14, corners and 0 or 0.5, corners and 8 or 0)
	menuGrid.Parent = corners and gui or leftStack
	menuGrid.AnchorPoint = Vector2.new(corners and 1 or 0, 0)
	menuGrid.Position = corners and UDim2.new(1, -14, 0, 8) or UDim2.new()
	menuGrid.Size = UDim2.fromOffset(corners and 268 or 180, 0)
	menuScale.Scale = corners and hud or 1
	levelScale.Scale = panelFit
end
fitScreen()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScreen)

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

-- Texte sur fond sombre ; contour à partir de la taille 18 (titres)
local function addText(text, color, size)
	size = size or 17
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = size,
		TextColor3 = color or MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
		ZIndex = 6,
		Stroke = size >= 18 and 2 or nil,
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

-- Briques « boutique de simulateur » (idees/UI 2.png) : titres de section en pastille, tuiles sombres,
-- cartes vedettes à rayons, cartes à rayures ; utilisées par tous les menus.

local function lighter(c, k)
	return c:Lerp(C.white, k)
end
local function darker(c, k)
	return c:Lerp(Color3.new(0, 0, 0), k)
end

-- Rayons de la carte vedette (tournent tant qu'ils sont affichés)
local spinners = {}
RunService.Heartbeat:Connect(function(dt)
	for i = #spinners, 1, -1 do
		local f = spinners[i]
		if f.Parent then
			f.Rotation += dt * 14
		else
			table.remove(spinners, i)
		end
	end
end)

-- Titre de section : pastille sombre entre deux traits
local function sectionTitle(text, width)
	width = width or 190
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	})
	for _, side in ipairs({ 0, 1 }) do
		new("Frame", {
			AnchorPoint = Vector2.new(side, 0.5),
			Position = UDim2.fromScale(side, 0.5),
			Size = UDim2.new(0.5, -(width / 2 + 9), 0, 3),
			BackgroundColor3 = Color3.fromRGB(85, 90, 140),
			BorderSizePixel = 0,
			Parent = holder,
		}, { corner(2) })
	end
	UI.pill({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, 32),
		Text = text,
		TextSize = 18,
		Color = D.edge,
		Transparency = 0.1,
		Parent = holder,
	})
end

local function hint(text, color)
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		TextSize = 16,
		TextColor3 = color or MUTED,
		TextWrapped = true,
		LayoutOrder = nextOrder(),
		Parent = content,
	})
end

-- Pastille ronde en dégradé de la couleur donnée, avec un modèle 3D (fonction) ou une icône (emoji)
local function iconBadge(parent, tint, model, icon, size, position, anchor)
	local circle = new("Frame", {
		AnchorPoint = anchor or Vector2.zero,
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Parent = parent,
	}, { outline(3, D.edge), corner(size) })
	-- le dégradé est sur un fond à part : posé sur le parent, il masque le ViewportFrame
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		Parent = circle,
	}, { corner(size), UI.gradient(lighter(tint, 0.35), darker(tint, 0.15)) })
	if model then
		viewport(circle, model())
	else
		label({ Size = UDim2.fromScale(1, 1), Text = icon or "", TextSize = math.floor(size * 0.52), Parent = circle })
	end
	return circle
end

local function dragonBadge(parent, species, model, size, position, anchor)
	return iconBadge(parent, (Config.DragonColors(species)), model, nil, size, position, anchor)
end

-- Tuile sombre : pastille, titre, sous-titre (texte ou fonction), boutons à droite (specs de UI.bigButton)
local function darkRow(spec)
	local buttons = spec.buttons or {}
	local buttonsWidth = 0
	for _, b in ipairs(buttons) do
		buttonsWidth += b.size.X.Offset + 8
	end
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 76),
		BackgroundColor3 = D.tile,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(16), outline(3, D.edge) })
	dragonBadge(row, spec.species, spec.model, 58, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
	label({
		Position = UDim2.fromOffset(80, 12),
		Size = UDim2.new(1, -(88 + buttonsWidth), 0, 26),
		Text = spec.title,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = 2,
		Parent = row,
	})
	local subtitle = label({
		Position = UDim2.fromOffset(80, 40),
		Size = UDim2.new(1, -(88 + buttonsWidth), 0, 22),
		Text = "",
		TextSize = 15,
		TextColor3 = MUTED,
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
		Size = UDim2.fromOffset(buttonsWidth, 50),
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
		UI.bigButton(holder, b)
	end
	return row
end

local BLUE_TOP, BLUE_BOTTOM = Color3.fromRGB(110, 190, 255), Color3.fromRGB(40, 120, 230)
local RED_TOP, RED_BOTTOM = Color3.fromRGB(255, 115, 105), Color3.fromRGB(205, 40, 45)
local PURPLE_TOP, PURPLE_BOTTOM = D.headerTop, D.headerBottom


-- spec : title, subtitle (texte ou fonction), color, icon (emoji) ou model (fonction), selected, buttons
local function addRow(spec)
	local buttons = spec.buttons or {}
	local buttonsWidth = 0
	for _, b in ipairs(buttons) do
		buttonsWidth += (b.width or 100) + 8
	end
	-- tuile sombre ; sélectionnée : plus claire, cerclée d'or
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 80),
		BackgroundColor3 = spec.selected and Color3.fromRGB(72, 74, 118) or D.tile,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(16), outline(spec.selected and 4 or 3, spec.selected and D.gold or D.edge) })

	iconBadge(row, spec.color or C.blue, spec.model, spec.icon, 62, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))

	local textWidth = -(84 + buttonsWidth + 6)
	label({
		Position = UDim2.fromOffset(84, 13),
		Size = UDim2.new(1, textWidth, 0, 26),
		Text = spec.title,
		TextSize = 20,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = 2,
		Parent = row,
	})
	local subtitle = label({
		Position = UDim2.fromOffset(84, 42),
		Size = UDim2.new(1, textWidth, 0, 22),
		Text = "",
		TextSize = 15,
		TextColor3 = MUTED,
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
		local _, text = makeButton(holder, b)
		if b.textFn then
			dynamicText(text, b.textFn) -- texte qui change avec le temps (prix en gemmes d'un minuteur)
		end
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

-- En-tête en dégradé de la couleur du menu (la bande du bas en continue la fin)
-- Titre et couleur de l'en-tête du panneau
local function setHeader(title, color)
	titleLabel.Text = title
	local top = color:Lerp(C.white, 0.25)
	local bottom = color:Lerp(Color3.new(0, 0, 0), 0.2)
	headerGradient.Color = ColorSequence.new(top, bottom)
	headerFillGradient.Color = ColorSequence.new(top:Lerp(bottom, 42 / 62), bottom)
end

local function openView(title, color, view)
	setHeader(title, color)
	currentView = view
	if not panel.Visible then
		panel.Visible = true
		panelScale.Scale = panelFit * 0.6
		TweenService:Create(panelScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = panelFit }):Play()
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

-- Demande une action, affiche son message ; renvoie true si elle est acceptée, puis la réponse entière
local function act(name, ...)
	local res = request(name, ...)
	if not res then
		showToast("Connection error", "err")
		return false
	end
	if res.message then
		showToast(res.message, res.ok and "ok" or "err")
	end
	return res.ok, res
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

local function dragonRow(id)
	local dragon = state.dragons[id]
	local def = Config.Dragons[dragon.species]
	local buttons = {}
	if dragon.level < Config.MaxLevel then
		table.insert(buttons, {
			text = "🍖 Feed",
			width = 90,
			color = C.green,
			onClick = function()
				FarmView.OpenFeed(id)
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

local GEM_COLOR = Color3.fromRGB(60, 170, 240)
local shopTab = "eggs" -- onglet de la boutique : "eggs" ou "gems"

-- Bouton « 💎 N » qui finit tout de suite un minuteur (prix mis à jour avec le temps restant) ;
-- nil si c'est déjà prêt. Ajouté en tête des boutons d'une ligne.
local function withSkip(buttons, readyAt, action, ...)
	if readyAt <= now() then
		return buttons
	end
	local args = table.pack(...)
	table.insert(buttons, 1, {
		text = "💎",
		textFn = function()
			local left = readyAt - now()
			return left > 0 and ("💎 " .. Config.SkipCost(left)) or "✅"
		end,
		color = GEM_COLOR,
		width = 84,
		onClick = function()
			act(action, table.unpack(args, 1, args.n))
		end,
	})
	return buttons
end

-- Onglets en haut d'un menu : gros boutons, celui de l'onglet ouvert en vert
local function addTabs(tabs, current, onPick)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, tab in ipairs(tabs) do
		local selected = tab.id == current
		UI.bigButton(row, {
			text = tab.text,
			size = UDim2.new(1 / #tabs, -10, 0, 48),
			textSize = 22,
			order = i,
			top = not selected and Color3.fromRGB(95, 100, 140) or nil,
			bottom = not selected and Color3.fromRGB(60, 63, 95) or nil,
			onClick = function()
				if not selected then
					onPick(tab.id)
				end
			end,
		})
	end
end

-- Boutique en gemmes : œuf exclusif, échanges, places en plus
local function gemShopView()
	local gems = state.gems or 0
	local level = playerLevel()
	local full = #state.eggs >= Config.HatcheryCapacityFor(state)

	-- œuf exclusif : carte vedette à rayons
	sectionTitle("Exclusive Egg")
	local egg = Config.GemEgg
	local card = new("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 210),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(18) })
	new("UIStroke", { Color = D.gold, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BorderSizePixel = 0,
		Parent = card,
	}, { corner(18), UI.gradient(Color3.fromRGB(120, 110, 255), Color3.fromRGB(70, 30, 170)) })
	local rays = UI.rays(card, Color3.fromRGB(220, 240, 255), 10, 0.55)
	rays.Position = UDim2.new(0, 100, 0.5, 0)
	rays.Size = UDim2.fromScale(1.1, 1.1)
	table.insert(spinners, rays)
	local preview = new("Frame", {
		Position = UDim2.fromOffset(10, 14),
		Size = UDim2.fromOffset(180, 182),
		BackgroundTransparency = 1,
		Parent = card,
	})
	viewport(preview, eggModel(nil)())
	local tag = UI.badge(card, "EXCLUSIVE", UI.RAINBOW, UDim2.fromOffset(130, 28))
	tag.AnchorPoint = Vector2.zero
	tag.Position = UDim2.fromOffset(200, 12)
	label({
		Position = UDim2.fromOffset(200, 44),
		Size = UDim2.new(1, -212, 0, 40),
		Text = egg.name,
		TextColor3 = D.gold,
		Font = UI.TITLE_FONT,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Stroke = 3,
		Parent = card,
	})
	label({
		Position = UDim2.fromOffset(200, 84),
		Size = UDim2.new(1, -212, 0, 20),
		Text = "A random hybrid dragon, only from gems!",
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = 2,
		Parent = card,
	})
	-- chances de chaque espèce, en petites pastilles
	local odds = new("Frame", {
		Position = UDim2.fromOffset(200, 108),
		Size = UDim2.new(1, -212, 0, 50),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(74, 22),
			CellPadding = UDim2.fromOffset(4, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, o in ipairs(egg.odds) do
		UI.pill({
			Text = Config.ElementEmojis(o.species) .. " " .. math.floor(o.chance * 100 + 0.5) .. "%",
			TextSize = 13,
			TextColor3 = Config.Dragons[o.species].rarity == "Legendary" and D.gold or C.white,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			LayoutOrder = i,
			Parent = odds,
		})
	end
	UI.bigButton(card, {
		text = full and "Hatchery full" or ("💎 " .. egg.cost),
		anchor = Vector2.new(1, 1),
		position = UDim2.new(1, -12, 1, -12),
		size = UDim2.fromOffset(170, 44),
		font = UI.TITLE_FONT,
		textSize = full and 18 or 24,
		top = Color3.fromRGB(120, 215, 255),
		bottom = Color3.fromRGB(40, 140, 230),
		enabled = not full and gems >= egg.cost,
		onClick = function()
			act("buyGemEgg")
		end,
	})

	-- échanges contre or ou nourriture (montant selon le niveau)
	sectionTitle("Trade")
	for _, pack in ipairs(Config.GemPacks) do
		local amount = Config.PackAmount(pack, level)
		addRow({
			title = pack.name,
			subtitle = "+" .. fmtNum(amount) .. " " .. (pack.gold and "💰 gold" or (Config.FoodById[pack.foodId].icon .. " berries")) .. " (grows with your level)",
			color = pack.gold and C.gold or C.orange,
			icon = pack.icon,
			buttons = {
				{
					text = "💎 " .. pack.gems,
					color = GEM_COLOR,
					width = 100,
					enabled = gems >= pack.gems,
					onClick = function()
						act("buyPack", pack.id)
					end,
				},
			},
		})
	end

	-- places en plus
	sectionTitle("More Space")
	for _, kind in ipairs({ "eggs", "team" }) do
		local upgrade = Config.SlotUpgrades[kind]
		local owned = state.slots and state.slots[kind] or 0
		local cost = upgrade.costs[owned + 1]
		local now_, max_
		if kind == "eggs" then
			now_, max_ = Config.HatcheryCapacityFor(state), Config.HatcheryCapacity + #upgrade.costs
		else
			now_, max_ = Config.TeamSizeFor(state), Config.TeamSize + #upgrade.costs
		end
		addRow({
			title = upgrade.name,
			subtitle = (kind == "eggs" and "Nests in your hatchery: " or "Dragons in your battle team: ") .. now_ .. " / " .. max_,
			color = kind == "eggs" and C.pink or C.red,
			icon = upgrade.icon,
			buttons = {
				{
					text = cost and ("💎 " .. cost) or "MAX",
					color = GEM_COLOR,
					width = 100,
					enabled = cost ~= nil and gems >= cost,
					onClick = function()
						act("buySlot", kind)
					end,
				},
			},
		})
	end
	hint("💡 Earn gems 💎 from daily quests 📜, achievements and level-ups.")
end

local shopView -- défini plus bas (onglets)

local function eggShopView()
	addText(string.format("Eggs go to your hatchery (%d/%d slots used).", #state.eggs, Config.HatcheryCapacityFor(state)))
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
						enabled = unlocked and state.gold >= def.eggCost and #state.eggs < Config.HatcheryCapacityFor(state),
						onClick = function()
							act("buyEgg", species)
						end,
					},
				},
			})
		end
	end
	addText("💡 Hybrid and legendary dragons come from breeding at the sanctuary 💞, or from the 💎 Mystic Egg.")
end

shopView = function()
	addTabs({ { id = "eggs", text = "🥚 Eggs" }, { id = "gems", text = "💎 Gems" } }, shopTab, function(id)
		shopTab = id
		content.CanvasPosition = Vector2.zero
		render()
	end)
	if shopTab == "gems" then
		gemShopView()
	else
		eggShopView()
	end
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

-- Grand aperçu 3D : carte vedette en dégradé de la couleur donnée, rayons qui tournent derrière
local function addPreview(height, model, tint)
	tint = tint or C.blue
	local card = new("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(18) })
	new("UIStroke", { Color = D.edge, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
	-- dégradé sur un fond à part : sur le CanvasGroup, il teinterait aussi le dragon
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BorderSizePixel = 0,
		Parent = card,
	}, { corner(18), UI.gradient(lighter(tint, 0.3), darker(tint, 0.3)) })
	local rays = UI.rays(card, Color3.fromRGB(255, 250, 230), 10, 0.6)
	rays.Size = UDim2.fromScale(1.1, 1.1)
	table.insert(spinners, rays)
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = card })
	viewport(holder, model)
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
	addText(table.concat(lines, "   "), TEXT, 18)
end

local SOURCE_TEXT = { starter = "starter dragon", shop = "egg shop", breeding = "breeding", mystic = "mystic egg", legacy = "early days" }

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
	addText(title, TEXT, 24)
	local rarityLabel = addText(rarity.name .. " · " .. Config.ElementNames(dragon.species), rarity.color:Lerp(TEXT, 0.15), 18)
	rarityLabel.Font = UI.TITLE_FONT
	-- Stade : prochain palier
	local nextStage = Config.Stages[Config.StageIndex(dragon.level) + 1]
	addText(string.format("Level %d/%d · %s%s · %s 💰/min", dragon.level, Config.MaxLevel, stage.name,
		nextStage and (" (" .. nextStage.name .. " at Lv " .. nextStage.minLevel .. ")") or "",
		fmtNum(Config.GoldPerMinute(dragon.species, dragon.level))), TEXT, 17)
	addStats(Config.DragonStats(dragon.species, dragon.level))
	addText(def.description, MUTED, 16)
	if dragon.born and dragon.born > 0 then
		addText("Hatched " .. os.date("%b %d, %Y", math.floor(dragon.born)) .. " · from " .. (SOURCE_TEXT[dragon.source] or dragon.source), MUTED, 15)
	end

	FarmView.GrowthBar(dragon)
	addButtons({
		dragon.level < Config.MaxLevel and {
			text = "🍖 Feed",
			color = C.green,
			onClick = function()
				FarmView.OpenFeed(id)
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
		BackgroundColor3 = Color3.fromRGB(22, 24, 40),
		Text = dragon.nickname or "",
		PlaceholderText = "Give it a name…",
		ClearTextOnFocus = false,
		Font = UI.FONT,
		TextSize = 20,
		TextColor3 = TEXT,
		PlaceholderColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = nameRow,
	}, { corner(12), outline(3, D.edge), new("UIPadding", { PaddingLeft = UDim.new(0, 12) }) })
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
	addText(string.format("Discovered %d / %d species", found, total), TEXT, 22)
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = Color3.fromRGB(22, 22, 36),
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(12), outline(3, D.edge) })
	new("Frame", {
		Size = UDim2.fromScale(total > 0 and found / total or 0, 1),
		BackgroundColor3 = C.white,
		Parent = bar,
	}, { corner(12), UI.gradient(Color3.fromRGB(220, 165, 255), Color3.fromRGB(135, 65, 220)) })
	label({ Size = UDim2.fromScale(1, 1), Text = math.floor(total > 0 and found / total * 100 or 0) .. "%", TextSize = 15, Stroke = 2, ZIndex = 2, Parent = bar })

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
		-- découverte : carte à rayures dans la couleur de l'espèce ; sinon tuile sombre
		local card = new("TextButton", {
			BackgroundColor3 = entry and C.white or Color3.fromRGB(26, 28, 46),
			BackgroundTransparency = entry and 1 or 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = grid,
		}, { corner(14), outline(3, entry and D.edge or Color3.fromRGB(70, 74, 110)) })
		if entry then
			local tint = (Config.DragonColors(species))
			new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = C.white,
				Parent = card,
			}, { corner(14), UI.gradient(lighter(tint, 0.25), darker(tint, 0.35)) })
			UI.stripes(card, 14)
		end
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
			TextColor3 = TEXT,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2,
			Parent = card,
		})
		UI.pill({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 129),
			Size = UDim2.new(1, -14, 0, 22),
			Text = entry and (Config.ElementEmojis(species) .. " " .. rarity.name) or speciesHint(species),
			TextSize = 13,
			TextColor3 = entry and rarity.color:Lerp(TEXT, 0.15) or MUTED,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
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
		local tint = (Config.DragonColors(species))
		local card = new("Frame", {
			Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = i,
			Parent = row,
		}, { corner(14), outline(3, D.edge) })
		-- dégradé sur un fond à part (posé sur le parent, il masquerait le ViewportFrame)
		new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			Parent = card,
		}, { corner(14), UI.gradient(lighter(tint, 0.25), darker(tint, 0.35)) })
		UI.stripes(card, 14)
		local holder = new("Frame", { Size = UDim2.new(1, 0, 1, -30), BackgroundTransparency = 1, Parent = card })
		viewport(holder, dragonModel(species, stage.minLevel)())
		UI.pill({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -12, 0, 24),
			Text = stage.name .. " · Lv " .. stage.minLevel .. "+",
			TextSize = 14,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = card,
		})
	end
	addText(def.name, TEXT, 26).Font = UI.TITLE_FONT
	addText(rarity.name .. " · " .. Config.ElementNames(species), rarity.color:Lerp(TEXT, 0.15), 18)
	addText(def.description, MUTED, 17)
	addText("Base stats (Lv 1):", TEXT, 17)
	addStats(Config.DragonStats(species, 1))
	local when = entry.at and entry.at > 0 and os.date("%b %d, %Y", math.floor(entry.at)) or "before the Dragon Book"
	addText(string.format("First discovered %s · from %s · hatched ×%d", when, SOURCE_TEXT[entry.via] or tostring(entry.via), entry.count or 1), MUTED, 15)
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
	local cost = Config.BuildCost(kind, element, state)
	local name = kind == "habitat" and (Config.Elements[element].name .. " Habitat") or Config.FarmTiers[1].name
	closeView()
	Placement.Start({
		kind = kind,
		element = element,
		level = 1,
		cost = cost,
		title = "🔨 " .. name .. " · " .. (cost > 0 and ("💰 " .. cost) or "FREE"),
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
	local farmCost = Config.BuildCost("farm", nil, state)
	addRow({
		title = Config.FarmTiers[1].name,
		subtitle = "Grows food 🍖 for your dragons",
		color = C.brown,
		icon = "🌾",
		buttons = {
			{
				text = farmCost > 0 and ("💰 " .. farmCost) or "FREE",
				color = C.gold,
				width = 110,
				enabled = state.gold >= farmCost,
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
	sectionTitle("Building · Lv " .. b.level .. "/" .. Config.MaxBuildingLevel(b.kind), 220)
	local cost, minLevel = Config.UpgradeInfo(b)
	if cost then
		local nextLevel = b.level + 1
		local subtitle
		if b.kind == "habitat" then
			local row = Config.HabitatLevels[nextLevel]
			subtitle = string.format("Lv %d: %d slots · holds %d 💰", nextLevel, row.capacity, row.goldCap)
		else
			subtitle = Config.FarmTiers[nextLevel].slots .. " slots · 3 new foods · crops keep growing"
		end
		local levelOk = playerLevel() >= minLevel
		addRow({
			title = b.kind == "farm" and Config.FarmTiers[nextLevel].name or "Upgrade",
			subtitle = subtitle,
			color = b.kind == "farm" and Config.FarmTiers[nextLevel].color or C.purple,
			icon = "⬆️",
			model = b.kind == "farm" and function()
				return FarmView.FarmModel(nextLevel)
			end or nil,
			buttons = {
				{
					text = levelOk and ("💰 " .. fmtBig(cost)) or ("⭐ Lv " .. minLevel),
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
		confirmButton({ text = "Sell", color = C.red }, "+" .. Config.BuildingSellValue(b) .. " 💰" .. (b.jobs and next(b.jobs) and ", crops lost?" or "?"), function()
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
	local mult = Config.IslandGoldMult(b)
	local isle = Config.BuildingIsland(b)
	local bonusText = mult > 1 and string.format(" · %s +%d%%", isle.emoji, math.floor((mult - 1) * 100 + 0.5)) or ""
	addRow({
		title = "Stored gold",
		subtitle = function()
			return string.format("%d / %d 💰 · +%s/min%s", math.floor(Config.HabitatGold(state, id, now())), stats.goldCap,
				fmtNum(math.floor(Config.HabitatRate(state, id) * 600) / 10), bonusText)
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
	sectionTitle(string.format("Dragons %d/%d", #ids, stats.capacity))
	if #ids == 0 then
		addText("No dragons here yet. Buy an egg 🥚, then place it from your hatchery!")
	end
	for _, dragonId in ipairs(ids) do
		dragonRow(dragonId)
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
		-- en-tête repris à chaque affichage : il change quand la ferme est améliorée
		openView(Config.BuildingTitle(b), Config.FarmTier(b).color, function()
			local current = state.buildings[id]
			if current then
				setHeader(Config.BuildingTitle(current), Config.FarmTier(current).color)
			end
			FarmView.Farm(id)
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
	local isle = zone.island and Config.Islands[zone.island]
	local needs = zone.requires and Config.ZoneById[zone.requires]
	local waiting = needs and not Config.ZoneUnlocked(state, needs)
	addRow({
		title = (isle and not zone.requires) and (isle.emoji .. " " .. isle.name) or zone.name,
		subtitle = string.format("%d × %d tiles · level %d required", zone.x1 - zone.x0, zone.z1 - zone.z0, zone.minLevel or 1),
		color = C.green,
		icon = isle and isle.emoji or "🏝️",
		buttons = {
			{
				text = waiting and "🔒" or (levelOk and ("💰 " .. zone.cost) or ("⭐ Lv " .. zone.minLevel)),
				color = C.gold,
				width = 120,
				enabled = not waiting and levelOk and state.gold >= zone.cost,
				onClick = function()
					if act("expand", zoneId) then
						closeView()
					end
				end,
			},
		},
	})
	if waiting then
		addText("Unlock the " .. needs.name .. " first, then buy its other plots.", C.orange)
	elseif isle then
		local e = Config.Elements[isle.element]
		addText(string.format("%s %s habitats built on the %s make +%d%% gold!", e.emoji, e.name, isle.name, math.floor(isle.bonus * 100)))
		if not zone.requires then
			addText("Unlocking the island gives you its first plot. Its 3 other plots can be bought later.")
		end
	else
		addText("Expand your island to build more habitats and farms.")
	end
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
	addText("Choose a habitat for " .. def.name .. " " .. Config.ElementEmojis(egg.species) .. ":", TEXT)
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

-- Un habitat compatible a-t-il encore une place pour ce dragon ?
local function hasHabitatRoom(species)
	for _, id in ipairs(Config.SortedBuildingIds(state, "habitat")) do
		local b = state.buildings[id]
		if Config.CanLiveIn(species, b.element) and #Config.HabitatDragons(state, id) < Config.HabitatStats(b).capacity then
			return true
		end
	end
	return false
end

hatcheryView = function()
	-- niveau de la couveuse : un nid par niveau, nid suivant en gemmes
	local level = Config.HatcheryLevelFor(state)
	local owned = state.slots and state.slots.eggs or 0
	local cost = Config.SlotUpgrades.eggs.costs[owned + 1]
	local gems = state.gems or 0
	addRow({
		title = "Hatchery · Lv " .. level,
		subtitle = cost and string.format("%d/%d nests · next level: +1 nest", level, Config.HatcheryMaxLevel)
			or string.format("%d/%d nests · max level!", level, Config.HatcheryMaxLevel),
		color = C.pink,
		icon = "🏰",
		buttons = {
			{
				text = cost and ("💎 " .. cost) or "MAX",
				color = GEM_COLOR,
				width = 100,
				enabled = cost ~= nil and gems >= cost,
				onClick = function()
					act("buySlot", "eggs")
				end,
			},
		},
	})

	sectionTitle(string.format("Eggs %d/%d", #state.eggs, Config.HatcheryCapacityFor(state)))
	if #state.eggs == 0 then
		addText("Your hatchery is empty. Buy an egg at the shop 🥚 or start a breeding 💞.")
	end
	local noRoom = false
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
					if readyAt > now() then
						showToast("This egg is not ready yet.", "err")
						return
					end
					openView("Place " .. def.name, C.blue, function()
						placeView(egg.id)
					end)
				end,
			},
		}
		-- plus de place pour ce dragon : on peut revendre l'œuf (moitié du prix de base)
		if not room then
			noRoom = true
			local value = Config.EggSellValue(egg.species)
			table.insert(buttons, confirmButton({ text = "Sell", color = C.red, width = 90 }, "+" .. value .. " 💰?", function()
				act("sellEgg", egg.id)
			end))
		end
		addRow({
			title = def.name .. " Egg",
			subtitle = function()
				local left = readyAt - now()
				local text = left > 0 and ("Hatches in " .. Config.FormatTime(left)) or "Ready to hatch!"
				return room and text or (text .. " · no room for it")
			end,
			color = (Config.DragonColors(egg.species)),
			model = eggModel(egg.species),
			buttons = withSkip(buttons, readyAt, "skipEgg", egg.id),
		})
	end
	if noRoom then
		hint("💡 No room for a dragon? Build or upgrade a habitat, or sell its egg for half its base price.")
	end
end

local breedSelection = {}

-- Derniers croisements (les plus récents d'abord) : parents, résultat, date
local function breedHistorySection()
	local history = state.breedHistory
	if type(history) ~= "table" or #history == 0 then
		return
	end
	sectionTitle("📜 Recent Breedings", 220)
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
			buttons = withSkip({
				{
					text = "Collect",
					color = C.purple,
					width = 110,
					onClick = function()
						act("collectBreed")
					end,
				},
			}, readyAt, "skipBreed"),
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
		addText(nameOf(a) .. "  +  " .. (b and nameOf(b) or "?"), TEXT, 20)
	else
		addText("Pick 2 dragons of level " .. minLevel .. " or higher.", TEXT, 20)
	end
	if a and b then
		local parts = {}
		for _, o in ipairs(Config.BreedOdds(state.dragons[a].species, state.dragons[b].species)) do
			local pct = o.chance * 100
			table.insert(parts, Config.Dragons[o.species].name .. " " .. (pct < 1 and string.format("%.1f", pct) or tostring(math.floor(pct + 0.5))) .. "%")
		end
		addText("Possible results: " .. table.concat(parts, ", "))
		-- aliments pris dans l'inventaire : les moins nourrissants d'abord (même calcul que le serveur)
		local plan = Config.PlanFood(state, Config.BreedFoodCost)
		addButtons({
			{
				text = "💞 Start breeding · " .. Config.BreedFoodCost .. " 🍖",
				color = C.purple,
				enabled = plan ~= nil,
				onClick = function()
					if act("breed", a, b) then
						table.clear(breedSelection)
					end
				end,
			},
		})
		if plan then
			local uses = {}
			for _, food in ipairs(Config.Foods) do
				if plan[food.id] then
					table.insert(uses, plan[food.id] .. " " .. food.icon .. " " .. food.name)
				end
			end
			hint("Uses " .. table.concat(uses, " + "))
		else
			hint("Not enough food: grow more at your farm 🌾", C.orange)
		end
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
	local campaign = state.campaign or {}

	------------------------------------------------------------------
	-- Prochain combat : carte vedette
	------------------------------------------------------------------
	local nextStage
	for _, stage in ipairs(Config.Campaign) do
		if campaign[stage.id] == nil then
			nextStage = stage
			break
		end
	end
	sectionTitle(nextStage and "Next Battle" or "Campaign")
	if nextStage then
		local stage = nextStage
		local boss = stage.enemies[#stage.enemies]
		local tint = (Config.DragonColors(boss[1]))
		local card = new("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, 220),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Parent = content,
		}, { corner(18) })
		new("UIStroke", { Color = stage.boss and D.gold or D.edge, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
		-- fond : dégradé violet (rouge orangé pour un boss), rayons qui tournent derrière le dragon
		new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			BorderSizePixel = 0,
			Parent = card,
		}, {
			corner(18),
			stage.boss and UI.gradient(Color3.fromRGB(255, 120, 80), Color3.fromRGB(175, 35, 70))
				or UI.gradient(Color3.fromRGB(175, 95, 250), Color3.fromRGB(100, 45, 200)),
		})
		local rays = UI.rays(card, Color3.fromRGB(255, 245, 215), 10, 0.55)
		rays.Position = UDim2.new(0, 110, 0.5, 0)
		rays.Size = UDim2.fromScale(1.1, 1.1)
		table.insert(spinners, rays)
		-- le dragon le plus fort du combat, en grand
		local preview = new("Frame", {
			Position = UDim2.fromOffset(8, 14),
			Size = UDim2.fromOffset(200, 196),
			BackgroundTransparency = 1,
			Parent = card,
		})
		viewport(preview, dragonModel(boss[1], boss[2])())
		-- badge du numéro de combat
		local tag = UI.badge(card, stage.boss and "👑 BOSS " .. stage.index or "BATTLE " .. stage.index,
			stage.boss and UI.RAINBOW or { BLUE_TOP, BLUE_BOTTOM }, UDim2.fromOffset(stage.boss and 130 or 120, 28))
		tag.AnchorPoint = Vector2.new(0, 0)
		tag.Position = UDim2.fromOffset(214, 14)
		label({
			Position = UDim2.fromOffset(214, 46),
			Size = UDim2.new(1, -226, 0, 44),
			Text = stage.name,
			TextColor3 = D.gold,
			Font = UI.TITLE_FONT,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Stroke = 3,
			Parent = card,
		})
		-- adversaires : petites pastilles d'élément avec le niveau
		local foes = new("Frame", {
			Position = UDim2.fromOffset(214, 94),
			Size = UDim2.new(1, -226, 0, 34),
			BackgroundTransparency = 1,
			Parent = card,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		for i, e in ipairs(stage.enemies) do
			UI.pill({
				Size = UDim2.fromOffset(84, 30),
				Text = Config.ElementEmojis(e[1]) .. " Lv " .. e[2],
				TextSize = 15,
				Color = D.edge,
				Transparency = 0.35,
				StrokeThickness = 2,
				LayoutOrder = i,
				Parent = foes,
			})
		end
		local names = {}
		for _, e in ipairs(stage.enemies) do
			table.insert(names, Config.Dragons[e[1]].name)
		end
		label({
			Position = UDim2.fromOffset(214, 130),
			Size = UDim2.new(1, -226, 0, 20),
			Text = table.concat(names, " · "),
			TextSize = 14,
			TextColor3 = Color3.fromRGB(235, 225, 255),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2,
			Parent = card,
		})
		-- récompenses et gros bouton
		local _, rewardText = UI.pill({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 214, 1, -16),
			Size = UDim2.fromOffset(120, 40),
			Text = "",
			TextSize = 15,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = card,
		})
		rewardText.Text = "💰 " .. stage.gold .. "\n⭐ " .. stage.xp .. " XP"
		rewardText.TextColor3 = D.gold
		rewardText.LineHeight = 0.95
		local fight = UI.bigButton(card, {
			text = "⚔️ FIGHT!",
			anchor = Vector2.new(1, 1),
			position = UDim2.new(1, -14, 1, -14),
			size = UDim2.fromOffset(150, 56),
			font = UI.TITLE_FONT,
			textSize = 26,
			enabled = #team > 0,
			onClick = function()
				startBattle(stage.id)
			end,
		})
		if #team > 0 then
			local new_ = UI.badge(fight, "NEW!", UI.RAINBOW, UDim2.fromOffset(64, 24))
			new_.Position = UDim2.new(1, -8, 0, -4)
			new_.Rotation = 8
		end
		local left = #Config.Campaign - stage.index
		if left > 0 then
			hint("🔒 " .. left .. " more battle" .. (left > 1 and "s" or "") .. " to unlock after this one.")
		end
	else
		hint("🏆 You beat the whole campaign! Replay battles below for more rewards.", D.gold)
	end

	------------------------------------------------------------------
	-- Équipe : 3 cartes (vides comprises)
	------------------------------------------------------------------
	sectionTitle("Your Team")
	if #team == 0 then
		hint("You need a dragon to battle. Buy an egg at the shop!", C.orange)
	else
		local cards = new("Frame", {
			Size = UDim2.new(1, 0, 0, 214),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Parent = content,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		for slot = 1, Config.TeamSizeFor(state) do
			local id = team[slot]
			local dragon = id and state.dragons[id]
			if dragon then
				local tint = (Config.DragonColors(dragon.species))
				local stats = Config.DragonStats(dragon.species, dragon.level)
				local card = new("Frame", {
					Size = UDim2.new(1 / Config.TeamSizeFor(state), -7, 1, 0),
					BackgroundColor3 = C.white,
					LayoutOrder = slot,
					Parent = cards,
				}, { corner(16), outline(4, D.edge), UI.gradient(lighter(tint, 0.2), darker(tint, 0.35)) })
				UI.stripes(card, 16)
				local glow = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 10),
					Size = UDim2.fromOffset(96, 96),
					BackgroundColor3 = C.white,
					BackgroundTransparency = 0.6,
					Parent = card,
				}, { corner(48) })
				viewport(glow, dragonModel(dragon.species, dragon.level)())
				-- numéro d'ordre d'entrée
				local number = new("Frame", {
					Position = UDim2.fromOffset(6, 6),
					Size = UDim2.fromOffset(30, 30),
					BackgroundColor3 = C.white,
					ZIndex = 3,
					Parent = card,
				}, { corner(15), outline(3, D.edge), UI.gradient(Color3.fromRGB(255, 232, 95), Color3.fromRGB(255, 155, 20)) })
				label({ Size = UDim2.fromScale(1, 1), Text = tostring(slot), Font = UI.TITLE_FONT, TextSize = 20, Stroke = 2, ZIndex = 4, Parent = number })
				label({
					Position = UDim2.new(0, 6, 0, 108),
					Size = UDim2.new(1, -12, 0, 22),
					Text = Config.DragonDisplayName(dragon),
					TextSize = 18,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Stroke = 2,
					Parent = card,
				})
				UI.pill({
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 132),
					Size = UDim2.fromOffset(104, 24),
					Text = "Lv " .. dragon.level .. " " .. Config.ElementEmojis(dragon.species),
					TextSize = 14,
					Color = D.edge,
					Transparency = 0.35,
					StrokeThickness = 2,
					Parent = card,
				})
				local statLine = label({
					Position = UDim2.new(0, 4, 0, 158),
					Size = UDim2.new(1, -8, 0, 16),
					Text = string.format("❤️%d ⚔️%d 🛡️%d 💨%d", stats.hp, stats.attack, stats.defense, stats.speed),
					TextScaled = true,
					Stroke = 2,
					Parent = card,
				})
				new("UITextSizeConstraint", { MaxTextSize = 14, Parent = statLine })
				-- boutons : avancer d'une place, retirer
				local actions = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -8),
					Size = UDim2.new(1, -12, 0, 30),
					BackgroundTransparency = 1,
					Parent = card,
				}, {
					new("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, 8),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				})
				if slot > 1 then
					UI.bigButton(actions, {
						text = "◀",
						size = UDim2.fromOffset(44, 30),
						textSize = 16,
						order = 1,
						top = BLUE_TOP,
						bottom = BLUE_BOTTOM,
						onClick = function()
							local ids = table.clone(team)
							ids[slot], ids[slot - 1] = ids[slot - 1], ids[slot]
							setTeam(ids)
						end,
					})
				end
				UI.bigButton(actions, {
					text = "✖",
					size = UDim2.fromOffset(44, 30),
					textSize = 16,
					order = 2,
					top = RED_TOP,
					bottom = RED_BOTTOM,
					enabled = #team > 1,
					onClick = function()
						local ids = table.clone(team)
						table.remove(ids, slot)
						setTeam(ids)
					end,
				})
			else
				-- place libre : un clic ouvre la liste des dragons à ajouter
				local empty = new("TextButton", {
					Size = UDim2.new(1 / Config.TeamSizeFor(state), -7, 1, 0),
					BackgroundColor3 = D.tile,
					BackgroundTransparency = 0.2,
					AutoButtonColor = false,
					Text = "",
					LayoutOrder = slot,
					Parent = cards,
				}, { corner(16), outline(3, Color3.fromRGB(85, 90, 140)) })
				label({ Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 60), Text = "+", Font = UI.TITLE_FONT, TextSize = 60, TextColor3 = Color3.fromRGB(120, 125, 175), Parent = empty })
				label({ Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 24), Text = "Empty slot", TextSize = 17, TextColor3 = MUTED, Parent = empty })
				bounce(empty)
				empty.Activated:Connect(function()
					teamEditing = true
					rerenderKeepScroll()
				end)
			end
		end
		hint(isAuto and "Your strongest dragons fight, in this order. Change the team to pick your own!"
			or "Your dragons fight in this order. When one faints, the next one comes in.")
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Parent = content,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 12),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		UI.bigButton(row, {
			text = teamEditing and "✅ Done" or "✏️ Change Team",
			size = UDim2.new(isAuto and 0.6 or 0.5, -6, 0, 52),
			textSize = 22,
			order = 1,
			top = teamEditing and D.limeTop or BLUE_TOP,
			bottom = teamEditing and D.limeBottom or BLUE_BOTTOM,
			onClick = function()
				teamEditing = not teamEditing
				rerenderKeepScroll()
			end,
		})
		if not isAuto then
			UI.bigButton(row, {
				text = "⭐ Strongest",
				size = UDim2.new(0.5, -6, 0, 52),
				textSize = 22,
				order = 2,
				top = PURPLE_TOP,
				bottom = PURPLE_BOTTOM,
				onClick = function()
					setTeam({})
				end,
			})
		end
	end

	if teamEditing and #team > 0 then
		sectionTitle("Add a Dragon")
		if #team >= Config.TeamSizeFor(state) then
			hint("Your team is full (" .. Config.TeamSizeFor(state) .. " dragons). Remove one to add another.", C.orange)
		end
		for _, id in ipairs(sortedDragonIds()) do
			if not table.find(team, id) then
				local dragon = state.dragons[id]
				darkRow({
					title = Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
					subtitle = Config.ElementEmojis(dragon.species) .. " " .. Config.Rarities[Config.Dragons[dragon.species].rarity].name,
					species = dragon.species,
					model = dragonModel(dragon.species, dragon.level),
					buttons = {
						{
							text = "ADD",
							size = UDim2.fromOffset(96, 46),
							textSize = 22,
							enabled = #team < Config.TeamSizeFor(state),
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
	end

	------------------------------------------------------------------
	-- Combats gagnés, du plus récent au plus ancien
	------------------------------------------------------------------
	local cleared = {}
	for _, stage in ipairs(Config.Campaign) do
		if campaign[stage.id] ~= nil then
			table.insert(cleared, 1, stage)
		end
	end
	if #cleared > 0 then
		sectionTitle("Completed")
	end
	for _, stage in ipairs(cleared) do
		local boss = stage.enemies[#stage.enemies]
		local repGold = math.floor(stage.gold * Config.BattleRepeatReward)
		local repXp = math.floor(stage.xp * Config.BattleRepeatReward)
		darkRow({
			title = (stage.boss and "👑 " or "") .. stage.index .. ". " .. stage.name .. " ✅",
			subtitle = function()
				local left = (campaign[stage.id] or 0) + Config.BattleRepeatCooldown - now()
				if left > 0 then
					return "⏳ Reward in " .. Config.FormatTime(math.ceil(left))
				end
				return "Reward ready: 💰 " .. repGold .. "  ⭐ " .. repXp .. " XP"
			end,
			species = boss[1],
			model = dragonModel(boss[1], boss[2]),
			buttons = {
				{
					text = "REPLAY",
					size = UDim2.fromOffset(110, 46),
					textSize = 20,
					top = BLUE_TOP,
					bottom = BLUE_BOTTOM,
					enabled = #team > 0,
					onClick = function()
						startBattle(stage.id)
					end,
				},
			},
		})
	end
end

openBattle = function()
	openView("⚔️ Battle", C.red, battleView)
end

-- Tuile de quête / succès : pastille, titre, barre de progression, récompense, bouton Claim (ou ✅)
-- spec : icon, color, title, stars (texte), value, goal, valueText, reward, claimable, done, onClaim
local function progressTile(spec)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 96),
		BackgroundColor3 = spec.claimable and Color3.fromRGB(56, 82, 70) or D.tile,
		LayoutOrder = nextOrder(),
		Parent = content,
	}, { corner(16), outline(spec.claimable and 4 or 3, spec.claimable and D.limeTop or D.edge) })
	iconBadge(row, spec.done and Color3.fromRGB(110, 200, 120) or spec.color, nil, spec.icon, 64, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
	local right = 150
	label({
		Position = UDim2.fromOffset(86, 10),
		Size = UDim2.new(1, -(86 + right), 0, 26),
		Text = spec.title,
		TextSize = 19,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = 2,
		Parent = row,
	})
	if spec.stars then
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -right, 0, 10),
			Size = UDim2.fromOffset(90, 26),
			Text = spec.stars,
			TextSize = 20,
			TextColor3 = D.gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			Stroke = 2,
			Parent = row,
		})
	end
	local bar = new("Frame", {
		Position = UDim2.fromOffset(86, 42),
		Size = UDim2.new(1, -(86 + right), 0, 20),
		BackgroundColor3 = Color3.fromRGB(22, 22, 36),
		Parent = row,
	}, { corner(10), outline(2, D.edge) })
	local ratio = spec.goal and spec.goal > 0 and math.clamp(spec.value / spec.goal, 0, 1) or 1
	if ratio > 0 then
		new("Frame", {
			Size = UDim2.fromScale(ratio, 1),
			BackgroundColor3 = C.white,
			Parent = bar,
		}, { corner(10), UI.gradient(D.limeTop, D.limeBottom) })
	end
	label({
		Size = UDim2.fromScale(1, 1),
		Text = spec.valueText,
		TextSize = 14,
		Stroke = 2,
		ZIndex = 2,
		Parent = bar,
	})
	label({
		Position = UDim2.fromOffset(86, 66),
		Size = UDim2.new(1, -(86 + right), 0, 22),
		Text = spec.reward,
		TextSize = 15,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	if spec.done then
		UI.pill({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(124, 44),
			Text = "✅ Done",
			TextSize = 19,
			Color = D.edge,
			Transparency = 0.2,
			Parent = row,
		})
	else
		UI.bigButton(row, {
			text = "CLAIM",
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -14, 0.5, 0),
			size = UDim2.fromOffset(124, 50),
			textSize = 22,
			font = UI.TITLE_FONT,
			enabled = spec.claimable,
			onClick = spec.onClaim,
		})
	end
	return row
end

local function questsView()
	local t = now()
	local quests = state.quests
	local level = playerLevel()

	-- quêtes du jour (renouvelées à minuit UTC)
	sectionTitle("📜 Daily Quests", 240)
	local resetAt = (Config.Today(t) + 1) * 86400
	dynamicText(hint("", MUTED), function()
		return "🕛 New quests in " .. Config.FormatTime(math.max(0, resetAt - now()))
	end)
	if not quests or quests.day ~= Config.Today(t) or #quests.list == 0 then
		addText("New quests loading…", TEXT, 18)
	else
		local claimedCount = 0
		for i, q in ipairs(quests.list) do
			local def = Config.QuestById[q.id]
			if def then
				local progress = Config.QuestProgress(state, q)
				local complete = progress >= q.target
				if q.claimed then
					claimedCount += 1
				end
				progressTile({
					icon = def.icon,
					color = C.blue,
					title = Config.QuestText(q),
					value = progress,
					goal = q.target,
					valueText = fmtBig(progress) .. " / " .. fmtBig(q.target),
					reward = "Reward: 💎 " .. def.gems .. "  💰 " .. Config.QuestGold(level),
					claimable = complete and not q.claimed,
					done = q.claimed,
					onClaim = function()
						act("claimQuest", i)
					end,
				})
			end
		end
		-- bonus quand les 3 quêtes sont réclamées
		progressTile({
			icon = "🎁",
			color = C.purple,
			title = "Daily Bonus",
			value = claimedCount,
			goal = #quests.list,
			valueText = claimedCount .. " / " .. #quests.list .. " quests claimed",
			reward = "Reward: 💎 " .. Config.DailyBonusGems,
			claimable = claimedCount >= #quests.list and not quests.bonus,
			done = quests.bonus,
			onClaim = function()
				act("claimDailyBonus")
			end,
		})
	end

	-- succès : paliers permanents ; à réclamer d'abord, puis en cours, puis finis
	sectionTitle("🏆 Achievements", 240)
	local list = {}
	for i, ach in ipairs(Config.Achievements) do
		local tier, goal = Config.AchievementNext(state, ach)
		local value = Config.AchievementValue(state, ach)
		local rank = not goal and 3 or (value >= goal and 1 or 2)
		table.insert(list, { ach = ach, tier = tier, goal = goal, value = value, rank = rank, index = i })
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.index < b.index
	end)
	for _, item in ipairs(list) do
		local ach, goal = item.ach, item.goal
		local tiers = #ach.tiers
		local owned = item.tier - 1
		local shown = goal or ach.tiers[tiers]
		local goalText = ach.text:find("%%s") and fmtBig(shown) or shown
		progressTile({
			icon = ach.icon,
			color = C.gold,
			title = ach.name,
			stars = string.rep("★", owned) .. string.rep("☆", tiers - owned),
			value = item.value,
			goal = shown,
			valueText = goal and (fmtBig(item.value) .. " / " .. fmtBig(goal)) or "Completed!",
			reward = string.format(ach.text, goalText)
				.. (goal and ("  ·  💎 " .. Config.AchievementGems[item.tier]) or ""),
			claimable = goal ~= nil and item.value >= goal,
			done = goal == nil,
			onClaim = function()
				act("claimAchievement", ach.id)
			end,
		})
	end
	hint("💡 Gems 💎 finish timers, buy the Mystic Egg and more space at the shop 🥚.")
end

local function openQuests()
	openView("📜 Quests", C.green, questsView)
end

-- La boutique s'ouvre sur l'onglet donné (œufs par défaut)
local function openShop(tab)
	shopTab = tab or "eggs"
	openView("🥚 Shop", C.gold, shopView)
end

openDragons = function()
	openView("🐉 My Dragons", C.blue, dragonsView)
end

local function openBuild()
	openView("🔨 Build", C.orange, buildView)
end

FarmView.Init({
	content = content,
	nextOrder = nextOrder,
	pooledModel = pooledModel,
	dynamicText = dynamicText,
	rerender = function()
		if panel.Visible and currentView then
			rerenderKeepScroll()
		end
	end,
	act = function(...)
		local _, res = act(...)
		return res
	end,
	now = now,
	getState = getState,
	playerLevel = playerLevel,
	openView = openView,
	openDragons = openDragons,
	openBuilding = openBuilding,
	findBuildingModel = findBuildingModel,
	addText = addText,
	addButtons = addButtons,
	addButtonRow = addButtonRow,
	addPreview = addPreview,
	sectionTitle = sectionTitle,
	hint = hint,
	manageSection = manageSection,
	dragonModel = dragonModel,
	showToast = showToast,
	gemColor = GEM_COLOR,
	evolve = function(species, level, name, onDone)
		closeView()
		Hatch.Evolve(species, level, name, function()
			if not panel.Visible then
				onDone()
			end
		end)
	end,
})

-- Ouvrir un menu annule le placement en cours
local function menuAction(fn)
	return function()
		if state then
			Placement.Stop()
			fn()
		end
	end
end
shopButton.Activated:Connect(menuAction(function()
	openShop()
end))
questsButton.Activated:Connect(menuAction(openQuests))
-- un clic sur le compteur de gemmes ouvre l'onglet 💎 de la boutique
new("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 5,
	Parent = gemsLabel.Parent,
}).Activated:Connect(menuAction(function()
	openShop("gems")
end))
-- un clic sur le compteur de nourriture ouvre l'inventaire
new("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 5,
	Parent = foodLabel.Parent,
}).Activated:Connect(menuAction(FarmView.OpenInventory))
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
		if b and b.kind == "farm" and Config.FarmStatus(b, now()) > 0 then
			FarmView.Harvest(key)
		else
			openBuilding(key)
		end
	elseif action == "farmMenu" then
		openBuilding(key)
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
	foodLabel.Text = fmtBig(Config.InventoryValue(data))
	gemsLabel.Text = fmtBig(data.gems or 0)
	local claimable = Config.ClaimableCount(data, now())
	questsBadge.Visible = claimable > 0
	questsBadgeText.Text = tostring(claimable)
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
