-- Dragon Haven : interface du joueur (style « simulateur » Roblox) + animation des dragons.
-- Modules enfants : UI (thème), MenuKit (briques des menus), un module par menu (…View), Placement (construction),
-- Arena (combat), animations et sons. Liste complète dans docs/ARCHITECTURE.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local DragonRig = require(Shared:WaitForChild("DragonRig"))
local UI = require(script:WaitForChild("UI"))
local Layout = require(script:WaitForChild("Layout")) -- tailles et places selon l'écran (module pur)
local Placement = require(script:WaitForChild("Placement"))
require(script:WaitForChild("EggIdle")) -- flottement des œufs tagués DH_IdleEgg
require(script:WaitForChild("IslandLabels")) -- textes et comptes à rebours des panneaux d'île
require(script:WaitForChild("DecorSpin")) -- moulin, moulinets et cubes arcanes qui tournent (tag DH_Spin)
local Hatch = require(script:WaitForChild("Hatch")) -- animation d'éclosion plein écran
local FarmView = require(script:WaitForChild("FarmView")) -- menus de la ferme, des aliments et du nourrissage
local SanctuaryView = require(script:WaitForChild("SanctuaryView")) -- menu du sanctuaire de croisement
local ShopView = require(script:WaitForChild("ShopView")) -- menu de la boutique
local ProfileView = require(script:WaitForChild("ProfileView")) -- fiche publique d'un joueur
local VisitView = require(script:WaitForChild("VisitView")) -- visite des îles des autres joueurs
local LeaderboardView = require(script:WaitForChild("LeaderboardView")) -- classements mondiaux
local Arena = require(script:WaitForChild("Arena")) -- arène de combat plein écran
local MenuKit = require(script:WaitForChild("MenuKit")) -- briques communes des menus
local MenuNav = require(script:WaitForChild("MenuNav")) -- menus à la manette
local DragonView = require(script:WaitForChild("DragonView")) -- liste et fiche de mes dragons
local HatcheryView = require(script:WaitForChild("HatcheryView")) -- couveuse et placement d'un œuf
local BuildView = require(script:WaitForChild("BuildView")) -- construire, habitat, terrains
local BookView = require(script:WaitForChild("BookView")) -- livre des dragons
local BattleView = require(script:WaitForChild("BattleView")) -- équipe et campagne
local QuestView = require(script:WaitForChild("QuestView")) -- quêtes et succès
local GuideView = require(script:WaitForChild("GuideView")) -- objectif, « Go », avis « prêt »
local SettingsView = require(script:WaitForChild("SettingsView")) -- réglages de la musique et des sons
local Sfx = require(script:WaitForChild("Sfx")) -- effets sonores
local Audio = require(script:WaitForChild("Audio"))
local Music = require(script:WaitForChild("Music"))
local Ambience = require(script:WaitForChild("Ambience")) -- sons de l'endroit où l'on se trouve
local Remotes = Shared:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local StateRemote = Remotes:WaitForChild("State")
local NotifyRemote = Remotes:WaitForChild("Notify")

local C = UI.C
local D = UI.D -- palette « boutique » : fenêtres bleu nuit, tuiles, contours
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local bounce, fmtBig, showToast = UI.bounce, UI.fmtBig, UI.showToast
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
-- la barre de niveau ouvre le profil
label({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(22, 22), Text = "👤", TextSize = 16, ZIndex = 2, Parent = xpBar })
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

-- Barre de voyage, sous le niveau (remplie par VisitView)
local travelBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(360, 42),
	BackgroundTransparency = 1,
	Parent = gui,
})

-- Colonne de gauche : monnaies + boutons de menu
local leftStack = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Size = UDim2.fromOffset(180, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })

local currencyParts = {} -- morceaux des compteurs, redimensionnés selon l'écran

local function currency(order, emoji, color)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(180, 46),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = leftStack,
	})
	local back = new("Frame", {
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
	local symbol = label({ Size = UDim2.fromScale(1, 1), Text = emoji, TextSize = 26, ZIndex = 3, Parent = icon })
	-- au doigt : pastille « + » qui dit que le compteur se touche
	local plus = new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C.green,
		Visible = false,
		ZIndex = 4,
		Parent = icon,
	}, { corner(9), outline(2, D.edge) })
	label({ Size = UDim2.fromScale(1, 1), Text = "+", TextSize = 18, ZIndex = 5, Parent = plus })
	local value = label({
		Position = UDim2.fromOffset(56, 7),
		Size = UDim2.new(1, -62, 0, 32),
		Text = "…",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		Stroke = 2,
		ZIndex = 2,
		Parent = holder,
	})
	table.insert(currencyParts, { holder = holder, back = back, icon = icon, symbol = symbol, plus = plus, value = value })
	return value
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

local menuFaces = {} -- icône et nom de chaque bouton, redimensionnés avec la grille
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
	local icon = label({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 44), Text = emoji, TextSize = 36, Parent = button })
	local name = label({ Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 22), Text = text, TextSize = 16, Stroke = 2, Parent = button })
	table.insert(menuFaces, { icon = icon, name = name })
	bounce(button)
	return button
end

local shopButton = menuButton(1, "🛒", "Shop", C.gold)
local dragonsButton = menuButton(2, "🐉", "Dragons", C.blue)
local buildButton = menuButton(3, "🔨", "Build", C.orange)
local bookButton = menuButton(4, "📖", "Book", C.purple)
local battleButton = menuButton(5, "⚔️", "Battle", C.red)
local questsButton = menuButton(6, "📜", "Quests", C.green)
-- pastille rouge d'un bouton de menu : nombre de choses qui attendent ; renvoie de quoi le mettre à jour
local function menuBadge(button)
	local badge = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 3,
		Parent = button,
	}, { corner(14), outline(3, D.edge) })
	local text = label({ Size = UDim2.fromScale(1, 1), Text = "", Font = UI.TITLE_FONT, TextSize = 17, Stroke = 2, ZIndex = 4, Parent = badge })
	return function(n)
		badge.Visible = n > 0
		text.Text = tostring(n)
	end
end
local questsBadge = menuBadge(questsButton) -- récompenses à réclamer (quêtes, bonus du jour, succès)

-- Bouton discret des réglages du son (sa place vient de Layout)
local settingsButton = new("TextButton", {
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = D.panel,
	AutoButtonColor = false,
	Text = "",
	Parent = gui,
}, { corner(12), outline(3, D.edge) })
label({ Size = UDim2.fromScale(1, 1), Text = "⚙️", TextSize = 24, Parent = settingsButton })
bounce(settingsButton)

----------------------------------------------------------------------
-- Fenêtre principale (réutilisée par tous les menus) : style « boutique », fenêtre bleu nuit,
-- en-tête en dégradé de la couleur du menu, à rayures
----------------------------------------------------------------------

local panelScale = new("UIScale", {})
local panelFit = 1 -- échelle du panneau pour cet écran (voir applyLayout)
local panel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.55),
	Size = UDim2.fromScale(0.9, 0.74),
	BackgroundColor3 = D.panel,
	Active = true, -- un toucher sur la fenêtre ne pilote pas le personnage
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, {
	corner(20),
	outline(4, D.edge),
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
-- 30 de haut ; réduit seulement si le titre ne tient pas en largeur (téléphone en portrait)
local titleLabel = label({
	Position = UDim2.fromOffset(20, 13),
	Size = UDim2.new(1, -90, 0, 36),
	Font = UI.TITLE_FONT,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Stroke = 3,
	ZIndex = 7,
	Parent = header,
})
new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 16, Parent = titleLabel })
-- place facultative à droite du titre (soldes de la boutique sur téléphone), vidée à chaque affichage
local headerExtra = new("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -58, 0.5, 0),
	Size = UDim2.fromOffset(0, 34),
	BackgroundTransparency = 1,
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

-- Échelles du HUD ; les places et les tailles viennent de Layout (voir applyLayout)
local leftScale = new("UIScale", { Parent = leftStack })
local levelScale = new("UIScale", { Parent = levelBox })
local travelScale = new("UIScale", { Parent = travelBar })
----------------------------------------------------------------------
-- Contenu des menus
----------------------------------------------------------------------

-- Barre fixe facultative entre l'en-tête et le contenu (soldes et rayons de la boutique) : la vue la
-- demande à chaque affichage avec useTopBar(hauteur) ; sinon le contenu reprend toute la place.
local topBar = new("Frame", {
	Position = UDim2.fromOffset(12, 74),
	Size = UDim2.new(1, -24, 0, 0),
	BackgroundTransparency = 1,
	ZIndex = 6,
	Parent = panel,
})
MenuKit.Init(content, topBar, panel)

local currentView = nil

----------------------------------------------------------------------
-- Navigation
----------------------------------------------------------------------

local function render()
	local selected = MenuNav.remember()
	headerExtra:ClearAllChildren()
	headerExtra.Size = UDim2.fromOffset(0, 34)
	titleLabel.Size = UDim2.new(1, -90, 0, 36)
	MenuKit.render(state and currentView or nil)
	MenuNav.select(selected)
end

local function rerenderKeepScroll()
	local pos = content.CanvasPosition
	render()
	content.CanvasPosition = pos
end

-- En-tête en dégradé de la couleur du menu (la bande du bas en continue la fin)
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
	GuiService.SelectedObject = nil -- nouveau menu : nouvelle sélection de départ
	if not Arena.IsOpen() then -- pendant un combat, sa musique reste
		Music.Set(view == SanctuaryView.Render and "sanctuary" or "day")
	end
	if not panel.Visible then
		Sfx.Play("menuOpen")
		panel.Visible = true
		panelScale.Scale = panelFit * 0.6
		TweenService:Create(panelScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = panelFit }):Play()
	end
	content.CanvasPosition = Vector2.zero
	render()
end

local function closeView()
	if panel.Visible then
		Sfx.Play("menuClose")
	end
	if not Arena.IsOpen() then
		Music.Set("day")
	end
	panel.Visible = false
	currentView = nil
	MenuKit.closeModal()
	MenuKit.clear()
	headerExtra:ClearAllChildren()
end
closeButton.Activated:Connect(closeView)
MenuNav.Init(panel, content, closeView)

----------------------------------------------------------------------
-- Mise en page selon l'écran (module Layout) : ordinateur inchangé ; au doigt, menus en haut à droite et
-- monnaies en haut à gauche ; sur téléphone, fenêtre presque plein écran et HUD caché dessous.
----------------------------------------------------------------------

local screenLayout -- dernier Layout.compute
local unsaved = false -- le serveur dit que la partie n'est pas enregistrée

local function updateHud()
	local hidden = screenLayout.hideHud and panel.Visible
	leftStack.Visible = not hidden
	levelBox.Visible = not hidden
	travelBar.Visible = not hidden
	menuGrid.Visible = not hidden
	settingsButton.Visible = not hidden
	-- fenêtre presque plein écran : le stick et le bouton de saut se dessineraient par-dessus
	GuiService.TouchControlsEnabled = not hidden
end

local function placeCurrencies(hud)
	local money = hud.currency
	local w, h = money.pillW, money.pillH
	local icon = math.min(h, 46)
	for _, part in ipairs(currencyParts) do
		part.holder.Size = UDim2.fromOffset(w, h)
		part.icon.Size = UDim2.fromOffset(icon, icon)
		part.icon.Position = UDim2.fromOffset(0, (h - icon) / 2)
		part.back.Position = UDim2.fromOffset(icon / 2 - 3, (h - 32) / 2)
		part.back.Size = UDim2.new(1, -(icon / 2 - 3), 0, 32)
		part.value.Position = UDim2.fromOffset(icon + (money.row and 4 or 10), (h - 32) / 2)
		part.value.Size = UDim2.new(1, -(icon + (money.row and 8 or 16)), 0, 32)
		part.value.TextSize = money.textSize
		part.value.TextScaled = money.minTextSize ~= nil
		local limit = part.value:FindFirstChildOfClass("UITextSizeConstraint")
		if not limit then
			limit = new("UITextSizeConstraint", { Parent = part.value })
		end
		limit.MaxTextSize = money.textSize
		limit.MinTextSize = money.minTextSize or 1
		part.symbol.TextSize = icon > 44 and 26 or 24
		part.plus.Position = UDim2.new(1, 3, 1, 3)
		part.plus.Visible = money.plus
	end
end

local function placeMenuGrid(hud)
	local grid = hud.grid
	local layoutObject = menuGrid:FindFirstChildOfClass("UIGridLayout")
	layoutObject.CellSize = UDim2.fromOffset(grid.cell, grid.cell)
	layoutObject.CellPadding = UDim2.fromOffset(grid.gap, grid.gap)
	menuGrid.Parent = grid.corner and gui or leftStack
	menuGrid.Position = grid.corner and UDim2.fromOffset(grid.rect.x, grid.rect.y) or UDim2.new()
	menuGrid.Size = UDim2.fromOffset(grid.corner and grid.rect.w or 180, 0)
	local small = grid.cell < 72
	for _, face in ipairs(menuFaces) do
		face.icon.Position = UDim2.fromOffset(0, small and 3 or 6)
		face.icon.Size = UDim2.new(1, 0, 0, small and 32 or 44)
		face.icon.TextSize = small and 26 or 36
		face.name.Position = UDim2.new(0, 0, 1, small and -22 or -28)
		face.name.Size = UDim2.new(1, 0, 0, small and 18 or 22)
		face.name.TextSize = small and 14 or 16
	end
end

local rebuildWaiting -- champ en cours de saisie : le menu sera reconstruit quand elle finit

-- Reconstruit le menu ouvert, sans couper la frappe d'un champ de texte (sauf si l'écran change de type :
-- la vue affichée ne tiendrait plus dans la fenêtre ; le texte tapé est gardé par la vue)
local function rebuildForLayout(now)
	if not (panel.Visible and currentView) then
		return
	end
	local box = UserInputService:GetFocusedTextBox()
	if not box or now then
		rerenderKeepScroll()
	elseif rebuildWaiting ~= box then -- un champ détruit pendant l'attente ne prévient pas : le suivant réarme
		rebuildWaiting = box
		box.FocusLost:Once(function()
			-- après le clic qui a fait perdre le focus (sinon le bouton visé serait détruit avant d'agir)
			task.delay(0.3, function()
				rebuildWaiting = nil
				rebuildForLayout()
			end)
		end)
	end
end

local function applyLayout()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		-- l'écran n'est pas encore mesuré : la fenêtre de la caméra, sinon une taille courante
		local camera = workspace.CurrentCamera
		size = camera and camera.ViewportSize or Vector2.zero
		if size.X <= 1 or size.Y <= 1 then
			size = Vector2.new(1280, 720)
		end
	end
	local L = Layout.compute(size.X, size.Y, UserInputService.PreferredInput.Name, unsaved)
	local turned = screenLayout ~= nil and screenLayout.kind ~= L.kind
	screenLayout = L
	MenuKit.setLayout(L)

	panelFit = L.scale
	panelScale.Scale = panelFit
	panel.Size = UDim2.fromOffset(L.panelW, L.panelH)
	panel.Position = UDim2.fromScale(L.panelX, L.panelY)
	header.Size = UDim2.new(1, 0, 0, L.header)
	titleLabel.Position = UDim2.fromOffset(20, math.floor((L.header - 36) / 2))
	-- téléphone : le X reste dans l'en-tête, la fenêtre touchant presque les bords de l'écran
	closeButton.Position = L.compact and UDim2.new(1, -28, 0, L.header / 2) or UDim2.new(1, -12, 0, 12)
	closeButton.Size = L.compact and UDim2.fromOffset(46, 46) or UDim2.fromOffset(50, 50)

	local hud = L.hud
	local money = hud.currency
	leftScale.Scale = money.scale
	leftStack.AnchorPoint = Vector2.new(0, money.middle and 0.5 or 0)
	leftStack.Position = money.middle and UDim2.new(0, money.rect.x, 0.5, 0) or UDim2.fromOffset(money.rect.x, money.rect.y)
	local list = leftStack:FindFirstChildOfClass("UIListLayout")
	list.FillDirection = money.row and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
	list.Padding = UDim.new(0, money.gap)
	leftStack.AutomaticSize = money.row and Enum.AutomaticSize.None or Enum.AutomaticSize.Y
	leftStack.Size = money.row and UDim2.fromOffset(money.rect.w, money.pillH) or UDim2.fromOffset(180, 0)
	placeCurrencies(hud)
	placeMenuGrid(hud)

	settingsButton.Position = UDim2.fromOffset(L.settings.x, L.settings.y)

	local level = hud.level
	local levelHeight = L.compact and 44 or 50
	levelScale.Scale = level.scale
	levelBox.Position = UDim2.fromOffset(level.rect.x + level.rect.w / 2, level.rect.y)
	levelBox.AnchorPoint = Vector2.new(0.5, 0)
	levelBox.Size = UDim2.fromOffset(level.rect.w / level.scale, levelHeight)
	star.Size = UDim2.fromOffset(levelHeight, levelHeight)
	levelNumber.TextSize = L.compact and 24 or 26
	xpBar.Position = UDim2.fromOffset(L.compact and 26 or 30, L.compact and 7 or 10)

	local travel = hud.travel
	travelScale.Scale = travel.scale
	travelBar.Position = UDim2.fromOffset(travel.rect.x + travel.rect.w / 2, travel.rect.y)
	travelBar.Size = UDim2.fromOffset(travel.rect.w / travel.scale, travel.rect.h / travel.scale)
	travelBar:SetAttribute("Compact", travel.compact)

	UI.placeToast(L.toast)
	updateHud()
	rebuildForLayout(turned)
end
applyLayout()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyLayout)
panel:GetPropertyChangedSignal("Visible"):Connect(updateHud)

-- Demande une action au serveur et renvoie sa réponse entière ({ ok, message, data }), ou nil
local function request(name, ...)
	local ok, res = pcall(ActionRemote.InvokeServer, ActionRemote, name, ...)
	if not ok or type(res) ~= "table" then
		return nil
	end
	return res
end

-- Son de chaque action acceptée par le serveur (un refus : `deny`, joué par la notification d'erreur)
local ACTION_SOUNDS = {
	build = "place", move = "place", upgrade = "upgrade", expand = "unlockLand",
	collect = "coins", sellBuilding = "coins", sellDragon = "coins", sellEgg = "coins",
	startFood = "plant", harvest = "harvest", collectFood = "harvest", feed = "feed",
	claimQuest = "questClaim", claimDailyBonus = "questClaim", claimAchievement = "questClaim",
	buyEgg = "purchase",
	buyPack = "gemsSpent", buySlot = "gemsSpent", buyGemEgg = "gemsSpent",
	skipFood = "gemsSpent", skipEgg = "gemsSpent", skipBreed = "gemsSpent",
}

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
	if res.ok and ACTION_SOUNDS[name] then
		Sfx.Play(ACTION_SOUNDS[name])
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
-- Menus (un module par menu)
----------------------------------------------------------------------

-- Briques données aux menus qui ont leur propre module
local viewKit = {
	panel = panel,
	topBar = MenuKit.useTopBar,
	render = render,
	addRow = MenuKit.addRow,
	layout = MenuKit.layout,
	tall = MenuKit.tall,
	rowPlace = MenuKit.rowPlace,
	card = MenuKit.card,
	useSide = MenuKit.useSide,
	showcase = MenuKit.showcase,
	confirmGems = MenuKit.confirmGems,
	setBack = MenuKit.setBack,
	openShop = function(tabId)
		ShopView.Open(tabId)
	end,
	-- place à droite du titre, de la largeur donnée ; le titre se resserre d'autant
	headerSpace = function(width)
		headerExtra.Size = UDim2.fromOffset(width, 34)
		titleLabel.Size = UDim2.new(1, -90 - width, 0, 36)
		return headerExtra
	end,
	eggModel = MenuKit.eggModel,
	closeView = closeView,
	stopPlacement = Placement.Stop,
	startBuild = BuildView.Start,
	isView = function(view)
		return panel.Visible and currentView == view
	end,
	isOpen = function()
		return panel.Visible
	end,
	openHatchery = HatcheryView.Open,
	mark = MenuKit.mark,
	homeNotice = GuideView.HomeNotice,
	readyRows = GuideView.ReadyRows,
	content = content,
	nextOrder = MenuKit.nextOrder,
	pooledModel = MenuKit.pooledModel,
	dynamicText = MenuKit.dynamicText,
	rerender = function()
		if panel.Visible and currentView then
			rerenderKeepScroll()
		end
	end,
	act = function(...)
		local _, res = act(...)
		return res
	end,
	tryAct = act, -- true si le serveur accepte
	request = request, -- sans message affiché
	userId = player.UserId,
	now = now,
	getState = getState,
	playerLevel = playerLevel,
	openView = openView,
	setTitle = function(title)
		titleLabel.Text = title
	end,
	setHeader = setHeader,
	openDragons = DragonView.Open,
	openBuilding = BuildView.OpenBuilding,
	findBuildingModel = BuildView.FindModel,
	addText = MenuKit.addText,
	addButtons = MenuKit.addButtons,
	addButtonRow = MenuKit.addButtonRow,
	addPreview = MenuKit.addPreview,
	addStats = MenuKit.addStats,
	sectionTitle = MenuKit.sectionTitle,
	hint = MenuKit.hint,
	iconBadge = MenuKit.iconBadge,
	darkRow = MenuKit.darkRow,
	confirmButton = MenuKit.confirmButton,
	lighter = MenuKit.lighter,
	darker = MenuKit.darker,
	spin = MenuKit.spin,
	manageSection = BuildView.ManageSection,
	dragonModel = MenuKit.dragonModel,
	dragonRow = DragonView.Row,
	sortedDragonIds = DragonView.SortedIds,
	sourceText = MenuKit.SOURCE_TEXT,
	showToast = showToast,
	gemColor = MenuKit.GEM_COLOR,
	evolve = function(species, level, name, onDone)
		closeView()
		Hatch.Evolve(species, level, name, function()
			if not panel.Visible then
				onDone()
			end
		end)
	end,
}
FarmView.Init(viewKit)
SanctuaryView.Init(viewKit)
ShopView.Init(viewKit)
ProfileView.Init(viewKit)
VisitView.Init(viewKit, travelBar)
LeaderboardView.Init(viewKit)
DragonView.Init(viewKit)
HatcheryView.Init(viewKit)
BuildView.Init(viewKit)
BookView.Init(viewKit)
BattleView.Init(viewKit)
QuestView.Init(viewKit)
SettingsView.Init(viewKit)
GuideView.Init(viewKit, { dragons = menuBadge(dragonsButton), build = menuBadge(buildButton) })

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
	ShopView.Open()
end))
questsButton.Activated:Connect(menuAction(QuestView.Open))
-- Zone à toucher posée sur un élément du HUD, qui s'enfonce quand on appuie
local function hitArea(target, fn)
	local hit = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 5,
		Parent = target,
	})
	-- le niveau a déjà son échelle d'écran : c'est alors sa barre qui s'enfonce
	local pressed = target:FindFirstChildOfClass("UIScale") and target:FindFirstChildOfClass("Frame") or target
	local press = new("UIScale", { Parent = pressed })
	local function to(value)
		TweenService:Create(press, TweenInfo.new(0.08), { Scale = value }):Play()
	end
	hit.MouseButton1Down:Connect(function()
		to(0.9)
	end)
	hit.MouseButton1Up:Connect(function()
		to(1)
	end)
	hit.MouseLeave:Connect(function()
		to(1)
	end)
	hit.Activated:Connect(menuAction(fn))
end
-- niveau : sa propre fiche ; or et gemmes : échanges de la boutique ; nourriture : inventaire
hitArea(levelBox, function()
	ProfileView.Open(player)
end)
hitArea(goldLabel.Parent, function()
	ShopView.Open("resources")
end)
hitArea(gemsLabel.Parent, function()
	ShopView.Open("resources")
end)
hitArea(foodLabel.Parent, FarmView.OpenInventory)
dragonsButton.Activated:Connect(menuAction(DragonView.Open))
buildButton.Activated:Connect(menuAction(BuildView.Open))
bookButton.Activated:Connect(menuAction(BookView.Open))
battleButton.Activated:Connect(menuAction(BattleView.Open))
settingsButton.Activated:Connect(menuAction(SettingsView.Open))

----------------------------------------------------------------------
-- Interactions avec l'île (ProximityPrompts)
----------------------------------------------------------------------

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if not state or Placement.IsActive() or Arena.IsOpen() then
		return
	end
	local action = prompt:GetAttribute("DH_Action")
	if action == "leaderboard" then -- monument de l'île centrale : pour tout le monde
		LeaderboardView.Open()
		return
	end
	if prompt:GetAttribute("DH_Owner") ~= player.UserId then
		return
	end
	local key = prompt:GetAttribute("DH_Slot")
	if action == "shop" then
		ShopView.Open()
	elseif action == "hatchery" then
		HatcheryView.Open()
	elseif action == "sanctuary" then
		SanctuaryView.Open()
	elseif action == "collect" then
		act("collect", key)
	elseif action == "expand" then
		BuildView.OpenExpand(key)
	elseif action == "building" then
		local b = state.buildings[key]
		if b and b.kind == "farm" and Config.FarmStatus(b, now()) > 0 then
			FarmView.Harvest(key)
		else
			BuildView.OpenBuilding(key)
		end
	elseif action == "farmMenu" then
		BuildView.OpenBuilding(key)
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

-- Bandeau permanent quand la partie n'est pas enregistrée
local banner = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, 0),
	Size = UDim2.new(1, -16, 0, Layout.BANNER_HEIGHT - 2),
	BackgroundColor3 = C.orange,
	Visible = false,
	ZIndex = 25,
	Parent = gui,
}, { corner(10), outline(3, D.edge), new("UISizeConstraint", { MaxSize = Vector2.new(520, 40) }) })
label({ Size = UDim2.fromScale(1, 1), Text = "⚠️ Your progress is not being saved", TextSize = 16, Stroke = 2, ZIndex = 26, Parent = banner })

-- En attendant le premier état (le chargement peut prendre plus de 25 s)
local loading = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(300, 56),
	BackgroundColor3 = D.panel,
	ZIndex = 15,
	Parent = gui,
}, { corner(18), outline(4, D.edge) })
local spinner = label({ Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(36, 36), Text = "⏳", TextSize = 26, ZIndex = 16, Parent = loading })
label({ Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -60, 1, 0), Text = "Loading your island…", TextSize = 20, Stroke = 2, ZIndex = 16, Parent = loading })
TweenService:Create(spinner, TweenInfo.new(1.2, Enum.EasingStyle.Back, Enum.EasingDirection.InOut, -1), { Rotation = 180 }):Play()

local function applyState(data)
	state = data
	if loading then
		Audio.Load(data.settings) -- premier état reçu seulement : ensuite le choix du joueur fait foi ici
		loading:Destroy()
		loading = nil
	end
	if (data.saveOk == false) ~= unsaved then
		unsaved = data.saveOk == false
		banner.Visible = unsaved
		applyLayout() -- la fenêtre se resserre au-dessus du bandeau
	end
	local level, into, need = Config.LevelFromXp(data.xp)
	goldLabel.Text = fmtBig(data.gold)
	foodLabel.Text = fmtBig(Config.InventoryValue(data))
	gemsLabel.Text = fmtBig(data.gems or 0)
	questsBadge(Config.ClaimableCount(data, now()))
	levelNumber.Text = tostring(level)
	xpText.Text = string.format("%d / %d XP", into, need)
	TweenService:Create(xpFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(into / need, 0, 1), 1) }):Play()
	if panel.Visible and currentView then
		rerenderKeepScroll()
	end
	GuideView.Update()
end

StateRemote.OnClientEvent:Connect(applyState)
NotifyRemote.OnClientEvent:Connect(function(message, kind)
	showToast(message, kind)
	if string.find(message, "^⭐ Level") then -- passage de niveau (Progression)
		Sfx.Play("playerLevel")
	end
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
			MenuKit.updateTexts()
		end
	end
end)

----------------------------------------------------------------------
-- Animation des dragons (côté client uniquement)
----------------------------------------------------------------------

local animated = {}
local function onDragonAdded(model)
	if model:IsA("Model") then
		local info = {
			base = model:GetPivot(),
			phase = math.random() * math.pi * 2,
			rig = DragonRig.Prepare(model), -- modèles Blender : ailes, tête, queue et pattes animées
		}
		animated[model] = info
		-- espèce à profil : posée tout de suite, même hors de la distance d'animation
		if info.rig and info.rig.profile then
			info.ground = model:GetAttribute("GroundSpot") or (info.base.Position - Vector3.new(0, info.rig.foot, 0))
			local home = model.Parent
			if home and home:IsA("Model") then
				local at = home:GetPivot().Position
				DragonRig.Stagger(info.rig, model:GetAttribute("Spot") or 0, (at.X * 0.37 + at.Z * 0.61) % 60)
			end
			DragonRig.Island(info.rig, info.base, info.ground, os.clock())
		end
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
			if camPos and (basePos - camPos).Magnitude >= 250 then
				continue
			end
			if info.rig and info.rig.profile then
				DragonRig.Island(info.rig, info.base, info.ground, t)
			else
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

-- Réapparition pendant une scène (combat, sanctuaire) : Roblox ne donne pas le nouveau personnage à une caméra
-- Scriptable, qui resterait ensuite sur l'ancien
player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and character == player.Character then
		workspace.CurrentCamera.CameraSubject = humanoid
	end
end)

Music.Set("day")
Ambience.Start()
