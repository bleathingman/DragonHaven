-- Dragon Haven : briques communes des menus (lignes, tuiles, titres, boutons, confirmation, textes qui
-- changent avec le temps, réserve de modèles 3D). Les tailles de ces briques se règlent ici.
-- Le script principal fournit la fenêtre à MenuKit.Init(content, topBar).
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local UI = require(script.Parent:WaitForChild("UI"))
local Layout = require(script.Parent:WaitForChild("Layout"))

local MenuKit = {}

local C, D = UI.C, UI.D
local TEXT, MUTED = C.white, C.muted -- texte sur fond sombre
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local makeButton, viewport = UI.makeButton, UI.viewport

local content, topBar, panel -- fenêtre du script principal
local side -- colonne fixe à gauche du contenu (aperçu d'une fiche, rayons de la boutique)
local topHeight, sideWidth = 0, 0
-- mise en page de l'écran (module Layout), donnée par le script principal ; une valeur par défaut existe dès
-- le chargement, pour que les briques ne tombent jamais sur nil
local layout = Layout.compute(1280, 720, "KeyboardAndMouse")
local rowOrder = 0
local dynamicTexts = {}
local rowGrid -- grille à 2 colonnes en cours de remplissage : { frame, order, height, count }
local backFn -- « retour » de la vue affichée (bouton B de la manette)

-- Place la barre fixe, la colonne et le contenu sous l'en-tête
local function placeFrames()
	local margin = layout and layout.compact and 6 or 12 -- téléphone : on ne perd pas de hauteur
	local top = (layout and layout.header or 62) + margin
	local under = topHeight > 0 and topHeight + 6 or 0
	local left = sideWidth > 0 and sideWidth + 10 or 0
	topBar.Position = UDim2.fromOffset(12, top)
	topBar.Size = UDim2.new(1, -24, 0, topHeight)
	side.Position = UDim2.fromOffset(12, top + under)
	side.Size = UDim2.new(0, sideWidth, 1, -(top + margin) - under)
	side.Visible = sideWidth > 0
	content.Position = UDim2.fromOffset(12 + left, top + under)
	content.Size = UDim2.new(1, -24 - left, 1, -(top + margin) - under)
end

function MenuKit.Init(contentFrame, topBarFrame, panelFrame)
	content, topBar, panel = contentFrame, topBarFrame, panelFrame
	side = new("Frame", { Name = "Side", BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = panel })
end

function MenuKit.setLayout(value)
	layout = value
	placeFrames()
end

function MenuKit.layout()
	return layout
end

function MenuKit.useTopBar(height)
	topHeight = height
	placeFrames()
	return topBar
end

-- Colonne fixe de la largeur donnée, à gauche du contenu qui défile ; à redemander à chaque affichage
function MenuKit.useSide(width)
	sideWidth = width
	placeFrames()
	return side
end

-- Hauteur d'un bouton : agrandie jusqu'à la taille d'un doigt sur les écrans tactiles
function MenuKit.tall(height)
	return math.max(height, layout.minButton)
end

function MenuKit.setBack(fn)
	backFn = fn
end

function MenuKit.nextOrder()
	rowOrder += 1
	return rowOrder
end

function MenuKit.dynamicText(lbl, fn)
	table.insert(dynamicTexts, { label = lbl, fn = fn })
	lbl.Text = fn()
end

function MenuKit.clear()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	topBar:ClearAllChildren()
	side:ClearAllChildren()
	topHeight, sideWidth = 0, 0
	placeFrames()
	rowOrder = 0
	dynamicTexts = {}
	rowGrid, backFn = nil, nil
end

-- Où poser une ligne de liste : dans le contenu, ou dans une grille à 2 colonnes (téléphone en paysage) que
-- remplissent les lignes qui se suivent. Renvoie le parent et le LayoutOrder.
function MenuKit.rowPlace(height)
	if layout.columns < 2 or sideWidth > 0 then
		return content, MenuKit.nextOrder()
	end
	if not rowGrid or rowGrid.order ~= rowOrder or rowGrid.height ~= height then
		local frame = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = MenuKit.nextOrder(),
			Parent = content,
		}, {
			new("UIGridLayout", {
				CellSize = UDim2.new(0.5, -5, 0, height),
				CellPadding = UDim2.fromOffset(8, 8),
				FillDirectionMaxCells = 2,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		rowGrid = { frame = frame, order = rowOrder, height = height, count = 0 }
	end
	rowGrid.count += 1
	return rowGrid.frame, rowGrid.count
end

-- Titre d'une ligne : réduit un peu plutôt que coupé
local function fitLabel(props, maxSize)
	props.TextScaled = true
	local lbl = label(props)
	new("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 13, Parent = lbl })
	return lbl
end

-- Ligne à deux niveaux (téléphone) : pastille, titre et sous-titre en haut, boutons sur toute la largeur en bas.
-- spec : title, subtitle (texte ou fonction), badge(row, size, position), buttons, selected ; make : brique de bouton
function MenuKit.card(spec, make)
	local buttons = spec.buttons or {}
	local height = #buttons > 0 and 122 or 68
	local parent, order
	if spec.full then -- toute la largeur, même en 2 colonnes
		parent, order = content, MenuKit.nextOrder()
	else
		parent, order = MenuKit.rowPlace(height)
	end
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = spec.selected and Color3.fromRGB(72, 74, 118) or D.tile,
		LayoutOrder = order,
		Parent = parent,
	}, { corner(16), outline(spec.selected and 4 or 3, spec.selected and D.gold or D.edge) })
	spec.badge(row, 48, UDim2.fromOffset(8, 9))
	fitLabel({
		Position = UDim2.fromOffset(64, 8),
		Size = UDim2.new(1, -72, 0, 20),
		Text = spec.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		Stroke = 2,
		Parent = row,
	}, 18)
	local subtitle = label({
		Position = UDim2.fromOffset(64, 30),
		Size = UDim2.new(1, -72, 0, 32),
		Text = "",
		TextSize = 14,
		TextColor3 = MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	if type(spec.subtitle) == "function" then
		MenuKit.dynamicText(subtitle, spec.subtitle)
	else
		subtitle.Text = spec.subtitle or ""
	end
	if #buttons > 0 then
		local holder = new("Frame", {
			Position = UDim2.fromOffset(8, 68),
			Size = UDim2.new(1, -16, 0, 46),
			BackgroundTransparency = 1,
			Parent = row,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		local n = #buttons
		for i, b in ipairs(buttons) do
			b.order = i
			b.size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0)
			b.textSize = math.min(b.textSize or 18, 20)
			local _, text = make(holder, b)
			if b.textFn then
				MenuKit.dynamicText(text, b.textFn)
			end
		end
	end
	return row
end

-- Texte sur fond sombre ; contour à partir de la taille 18 (titres)
function MenuKit.addText(text, color, size)
	size = size or 17
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = size,
		TextColor3 = color or MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = MenuKit.nextOrder(),
		ZIndex = 6,
		Stroke = size >= 18 and 2 or nil,
		Parent = content,
	})
end

-- Une ligne de gros boutons qui se partagent la largeur. specs : { text, color, enabled, onClick }
function MenuKit.addButtons(specs)
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundTransparency = 1,
		LayoutOrder = MenuKit.nextOrder(),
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

function MenuKit.addButtonRow(text, color, onClick)
	return MenuKit.addButtons({ { text = text, color = color, onClick = onClick } })
end

-- Briques « boutique de simulateur » (idees/UI 2.png) : titres de section en pastille, tuiles sombres,
-- cartes vedettes à rayons, cartes à rayures ; utilisées par tous les menus.

function MenuKit.lighter(c, k)
	return c:Lerp(C.white, k)
end
function MenuKit.darker(c, k)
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

function MenuKit.spin(frame)
	table.insert(spinners, frame)
end

-- Titre de section : pastille sombre entre deux traits
function MenuKit.sectionTitle(text, width)
	width = width or 190
	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		LayoutOrder = MenuKit.nextOrder(),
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

function MenuKit.hint(text, color)
	return label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		TextSize = 16,
		TextColor3 = color or MUTED,
		TextWrapped = true,
		LayoutOrder = MenuKit.nextOrder(),
		Parent = content,
	})
end

-- Pastille ronde en dégradé de la couleur donnée, avec un modèle 3D (fonction) ou une icône (emoji)
function MenuKit.iconBadge(parent, tint, model, icon, size, position, anchor)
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
	}, { corner(size), UI.gradient(MenuKit.lighter(tint, 0.35), MenuKit.darker(tint, 0.15)) })
	if model then
		viewport(circle, model())
	else
		label({ Size = UDim2.fromScale(1, 1), Text = icon or "", TextSize = math.floor(size * 0.52), Parent = circle })
	end
	return circle
end

function MenuKit.dragonBadge(parent, species, model, size, position, anchor)
	return MenuKit.iconBadge(parent, (Config.DragonColors(species)), model, nil, size, position, anchor)
end

-- Tuile sombre : pastille, titre, sous-titre (texte ou fonction), boutons à droite (specs de UI.bigButton)
function MenuKit.darkRow(spec)
	local buttons = spec.buttons or {}
	if layout.stacked then
		return MenuKit.card({
			title = spec.title, subtitle = spec.subtitle, buttons = buttons,
			badge = function(row, size, position)
				MenuKit.dragonBadge(row, spec.species, spec.model, size, position)
			end,
		}, UI.bigButton)
	end
	local buttonsWidth = 0
	for _, b in ipairs(buttons) do
		buttonsWidth += b.size.X.Offset + 8
	end
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 76),
		BackgroundColor3 = D.tile,
		LayoutOrder = MenuKit.nextOrder(),
		Parent = content,
	}, { corner(16), outline(3, D.edge) })
	MenuKit.dragonBadge(row, spec.species, spec.model, 58, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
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
		MenuKit.dynamicText(subtitle, spec.subtitle)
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


-- spec : title, subtitle (texte ou fonction), color, icon (emoji) ou model (fonction), selected, buttons
function MenuKit.addRow(spec)
	local buttons = spec.buttons or {}
	if layout.stacked then
		return MenuKit.card({
			title = spec.title, subtitle = spec.subtitle, buttons = buttons, selected = spec.selected, full = spec.full,
			badge = function(row, size, position)
				MenuKit.iconBadge(row, spec.color or C.blue, spec.model, spec.icon, size, position)
			end,
		}, makeButton)
	end
	local buttonsWidth = 0
	for _, b in ipairs(buttons) do
		buttonsWidth += (b.width or 100) + 8
	end
	-- tuile sombre ; sélectionnée : plus claire, cerclée d'or
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 80),
		BackgroundColor3 = spec.selected and Color3.fromRGB(72, 74, 118) or D.tile,
		LayoutOrder = MenuKit.nextOrder(),
		Parent = content,
	}, { corner(16), outline(spec.selected and 4 or 3, spec.selected and D.gold or D.edge) })

	MenuKit.iconBadge(row, spec.color or C.blue, spec.model, spec.icon, 62, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))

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
		MenuKit.dynamicText(subtitle, spec.subtitle)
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
		b.height = MenuKit.tall(44)
		local _, text = makeButton(holder, b)
		if b.textFn then
			MenuKit.dynamicText(text, b.textFn) -- texte qui change avec le temps (prix en gemmes d'un minuteur)
		end
	end
	return row
end

-- Délai pendant lequel une confirmation est ignorée : un double toucher rapide ne valide rien
local GUARD = 0.5

-- Bouton à double clic : le premier clic affiche confirmText, le second lance onConfirm
function MenuKit.confirmButton(spec, confirmText, onConfirm)
	local confirming = false
	local armedAt = 0
	local idleText = spec.text
	spec.onClick = function(_, text)
		if confirming then
			if os.clock() - armedAt >= GUARD then
				onConfirm()
			end
			return
		end
		confirming, armedAt = true, os.clock()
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
-- Confirmation d'une dépense de gemmes : la seule brique, utilisée partout où des gemmes partent en un toucher
----------------------------------------------------------------------

local modal -- cadre ouvert, ou nil

function MenuKit.closeModal()
	if modal then
		modal:Destroy()
		modal = nil
		return true
	end
	return false
end

function MenuKit.modal()
	return modal
end

-- what : ce qu'on paie ; price() : prix actuel en gemmes, nil quand il n'y a plus rien à payer
function MenuKit.confirmGems(what, price, onConfirm)
	MenuKit.closeModal()
	local cost = price()
	if not cost then
		return
	end
	-- fond sombre qui bloque tout ce qui est derrière
	local shade = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 8, 16),
		BackgroundTransparency = 0.4,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 30,
		Parent = UI.gui,
	})
	modal = shade
	local box = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.min(360, UI.gui.AbsoluteSize.X - 24), 196),
		BackgroundColor3 = D.panel,
		Active = true,
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
		Parent = shade,
	}, { corner(20), outline(4, D.edge) })
	fitLabel({
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.new(1, -32, 0, 28),
		Text = what,
		Font = UI.TITLE_FONT,
		Stroke = 3,
		Parent = box,
	}, 24)
	local amount = label({
		Position = UDim2.fromOffset(16, 52),
		Size = UDim2.new(1, -32, 0, 66),
		Text = "💎 " .. cost,
		TextSize = 44,
		TextColor3 = Color3.fromRGB(140, 220, 255),
		Stroke = 3,
		Parent = box,
	})
	local openedAt = os.clock()
	local cancel = makeButton(box, {
		text = "Cancel", color = Color3.fromRGB(110, 115, 150), textSize = 22, size = UDim2.new(0.5, -20, 0, 52),
		onClick = function()
			MenuKit.closeModal()
		end,
	})
	cancel.Position = UDim2.new(0, 14, 1, -66)
	local yes, yesText = makeButton(box, {
		text = "Spend 💎", color = MenuKit.GEM_COLOR, textSize = 22, size = UDim2.new(0.5, -20, 0, 52),
		onClick = function()
			if os.clock() - openedAt < GUARD then
				return
			end
			MenuKit.closeModal()
			onConfirm()
		end,
	})
	yes.Position = UDim2.new(0.5, 6, 1, -66)
	yesText.TextTransparency = 0.6
	task.delay(GUARD, function()
		if yesText.Parent then
			yesText.TextTransparency = 0
		end
	end)
	task.spawn(function()
		while modal == shade do
			task.wait(0.5)
			local now = price()
			if modal ~= shade then
				return
			elseif not now then
				MenuKit.closeModal() -- minuteur fini entre-temps : plus rien à payer
			else
				amount.Text = "💎 " .. now
			end
		end
	end)
end

-- Retour (bouton B) : ferme la confirmation, sinon le « retour » de la vue ; false s'il n'y a ni l'un ni l'autre
function MenuKit.back()
	if MenuKit.closeModal() then
		return true
	end
	if backFn then
		backFn()
		return true
	end
	return false
end

-- Modèles 3D des menus : quand le menu ouvert est reconstruit (nouvel état du serveur), les modèles
-- de la version précédente sont repris dans ses ViewportFrames et réutilisés s'ils servent encore,
-- au lieu de reconstruire chaque dragon. Clé : ce qui définit le modèle (espèce, niveau…).
local POOL_ATTR = "DH_PoolKey"
local modelPool = {} -- clé -> { Model }

function MenuKit.pooledModel(key, build)
	local list = modelPool[key]
	local model = list and table.remove(list)
	if not model then
		model = build()
		model:SetAttribute(POOL_ATTR, key)
	end
	return model
end

local function harvestModels()
	for _, holder in ipairs({ content, side }) do
		for _, d in ipairs(holder:GetDescendants()) do
			local key = d:IsA("Model") and d:GetAttribute(POOL_ATTR)
			if key and d.Parent and d.Parent:IsA("ViewportFrame") then
				d.Parent = nil
				modelPool[key] = modelPool[key] or {}
				table.insert(modelPool[key], d)
			end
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

function MenuKit.dragonModel(species, level)
	return function()
		return MenuKit.pooledModel("dragon:" .. species .. ":" .. level, function()
			return DragonBuilder.Build(species, level)
		end)
	end
end

function MenuKit.eggModel(species)
	return function()
		return MenuKit.pooledModel("egg:" .. tostring(species), function()
			return DragonBuilder.BuildEgg(species)
		end)
	end
end

MenuKit.GEM_COLOR = Color3.fromRGB(60, 170, 240)

-- Grand aperçu 3D : carte vedette en dégradé de la couleur donnée, rayons qui tournent derrière
local function previewCard(parent, size, order, model, tint)
	tint = tint or C.blue
	local card = new("CanvasGroup", {
		Size = size,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, { corner(18) })
	new("UIStroke", { Color = D.edge, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
	-- dégradé sur un fond à part : sur le CanvasGroup, il teinterait aussi le dragon
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BorderSizePixel = 0,
		Parent = card,
	}, { corner(18), UI.gradient(MenuKit.lighter(tint, 0.3), MenuKit.darker(tint, 0.3)) })
	local rays = UI.rays(card, Color3.fromRGB(255, 250, 230), 10, 0.6)
	rays.Size = UDim2.fromScale(1.1, 1.1)
	MenuKit.spin(rays)
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = card })
	viewport(holder, model)
	return card
end

function MenuKit.addPreview(height, model, tint)
	return previewCard(content, UDim2.new(1, 0, 0, height), MenuKit.nextOrder(), model, tint)
end

-- Aperçu d'une fiche : à gauche et toujours visible si l'écran est large et bas, sinon en tête du contenu
function MenuKit.showcase(height, model, tint)
	if layout.split then
		local holder = MenuKit.useSide(math.floor(layout.contentW * 0.4))
		return previewCard(holder, UDim2.new(1, -4, 1, -4), 0, model, tint)
	end
	return MenuKit.addPreview(height, model, tint)
end

local STAT_LABELS = {
	{ "hp", "❤️ Health" },
	{ "attack", "⚔️ Attack" },
	{ "defense", "🛡️ Defense" },
	{ "speed", "💨 Speed" },
}

function MenuKit.addStats(stats)
	local lines = {}
	for _, s in ipairs(STAT_LABELS) do
		table.insert(lines, s[2] .. " " .. stats[s[1]])
	end
	MenuKit.addText(table.concat(lines, "   "), TEXT, 18)
end

MenuKit.SOURCE_TEXT = { starter = "starter dragon", shop = "egg shop", breeding = "breeding", mystic = "mystic egg", legacy = "early days" }

----------------------------------------------------------------------
-- Ligne montrée par « Go » : les vues la désignent (mark), reveal la fait voir
----------------------------------------------------------------------

local focusKey, focusUntil = nil, 0

local function glow(inst)
	local ring = new("Frame", {
		Name = "DH_Glow", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6),
		BackgroundTransparency = 1, ZIndex = 8, Parent = inst,
	}, { corner(14) })
	local stroke = new("UIStroke", { Color = D.gold, Thickness = 5, Parent = ring })
	TweenService:Create(stroke, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.75 }):Play()
	task.delay(math.max(0, focusUntil - os.clock()), ring.Destroy, ring)
end

-- Désigne une ligne ; reconstruite pendant qu'on la montre, elle garde son contour
function MenuKit.mark(inst, key)
	inst:SetAttribute("DH_Mark", key)
	if key == focusKey and os.clock() < focusUntil then
		glow(inst)
	end
end

local function findMark(key)
	for _, holder in ipairs({ content, side }) do
		for _, d in ipairs(holder:GetDescendants()) do
			if d:GetAttribute("DH_Mark") == key then
				return d
			end
		end
	end
	return nil
end

-- Fait défiler jusqu'à la première clé trouvée, l'entoure et, à la manette, la sélectionne
function MenuKit.reveal(keys)
	focusKey, focusUntil = nil, 0
	task.delay(0.35, function() -- la fenêtre a fini son « pop » : les positions sont justes
		for _, key in ipairs(keys) do
			local inst = findMark(key)
			if inst then
				focusKey, focusUntil = key, os.clock() + 4
				glow(inst)
				if inst:IsDescendantOf(content) then
					local top = inst.AbsolutePosition.Y - content.AbsolutePosition.Y
					local over = top + inst.AbsoluteSize.Y - content.AbsoluteSize.Y
					if over > 0 or top < 0 then
						content.CanvasPosition = Vector2.new(0, math.max(0, content.CanvasPosition.Y + math.min(top - 6, over + 6)))
					end
				end
				if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
					local button = inst:IsA("GuiButton") and inst or inst:FindFirstChildWhichIsA("GuiButton", true)
					if button then
						GuiService.SelectedObject = button
					end
				end
				return
			end
		end
	end)
end

-- Affiche une vue (ou rien) à la place de la précédente
function MenuKit.render(view)
	harvestModels()
	MenuKit.clear()
	if view then
		view()
	end
	dropPool() -- modèles qui ne servent plus
end

-- Comptes à rebours de la vue affichée
function MenuKit.updateTexts()
	for _, item in ipairs(dynamicTexts) do
		if item.label.Parent then
			item.label.Text = item.fn()
		end
	end
end

return MenuKit
