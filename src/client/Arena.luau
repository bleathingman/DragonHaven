-- Dragon Haven : arène de combat plein écran (client).
-- Arena.Start(opts) ouvre l'arène d'un combat déjà lancé par le serveur ("startBattle") :
--   opts.stage   : étape de la campagne (Config.Campaign)
--   opts.battle  : état du combat (Battle.Snapshot envoyé par le serveur)
--   opts.send(moveId) -> réponse du serveur à "battleMove" ({ ok, message, data })
--   opts.forfeit()    : abandon ("forfeitBattle")
--   opts.onDone(result) : à la fermeture ; result = { winner, reward } ou { forfeit = true }
-- Le serveur décide de tout (dégâts, coups ennemis, fin) ; ici on ne fait qu'animer ses événements.
-- Style : « boutique de simulateur » (idees/UI 2.png) : fenêtres bleu nuit, en-tête violet, cartes
-- en dégradé à rayures, pastilles, badges, gros bouton vert ; île flottante et socles lumineux.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Battle = require(Shared:WaitForChild("Battle"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local DragonRig = require(Shared:WaitForChild("DragonRig"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Music = require(script.Parent:WaitForChild("Music"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local Layout = require(script.Parent:WaitForChild("Layout"))

local new, label, corner, outline, C, D = UI.new, UI.label, UI.corner, UI.outline, UI.C, UI.D

local Arena = {}

local current -- fermeture de l'arène ouverte (une seule à la fois)

local VIEW_ASPECT = 2 -- largeur / hauteur de la scène 3D
local DRAGON_SIZE = { 5.5, 6.5, 7.5 } -- plus grande dimension d'un dragon, par stade (bébé, jeune, adulte)
local SLOT_X = 7 -- écart au centre de chaque dragon (studs)
local HOVER = 1.6 -- hauteur de vol au-dessus des socles
local PEDESTAL_TOP = 0.8 -- dessus des socles : les dragons à profil qui ne volent pas s'y posent
local CAM_POS = Vector3.new(0, 7.5, -27)
local CAM_TARGET = Vector3.new(0, 3.4, 0)
local DESIGN_HEIGHT = 820 -- hauteur d'écran de référence de la mise en page (mise à l'échelle au-delà)
-- position à l'écran (fraction de la scène) des dégâts affichés au-dessus de chaque camp
local POP_X = { player = 0.3, enemy = 0.7 }

local STRIKE_TOP, STRIKE_BOTTOM = Color3.fromRGB(150, 165, 200), Color3.fromRGB(85, 95, 135)

local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function other(side)
	return side == "player" and "enemy" or "player"
end

local function darker(c, k)
	return c:Lerp(Color3.new(0, 0, 0), k)
end

local function lighter(c, k)
	return c:Lerp(Color3.new(1, 1, 1), k)
end

-- Barre de PV : vert pomme, puis jaune, puis rouge
local function hpGradient(ratio)
	if ratio > 0.5 then
		return D.limeTop, D.limeBottom
	elseif ratio > 0.2 then
		return Color3.fromRGB(255, 225, 80), Color3.fromRGB(240, 160, 30)
	end
	return Color3.fromRGB(255, 120, 110), Color3.fromRGB(215, 50, 50)
end

local function elementColor(species)
	local def = Config.Dragons[species]
	local info = def and Config.Elements[def.elements[1]]
	return info and info.color or C.purple
end

function Arena.IsOpen()
	return current ~= nil
end

-- Pendant le combat l’arène couvre tout l’écran : la caméra regarde le ciel vide, pour que le monde ne soit pas
-- dessiné derrière pour rien. Renvoie la fonction qui remet la caméra comme avant.
local function lookAway()
	local camera = workspace.CurrentCamera
	if not camera then
		return function() end
	end
	local kind, cframe = camera.CameraType, camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 20000, 0), Vector3.new(0, 21000, 1))
	return function()
		-- déjà reprise par le jeu : on n’y touche pas. Réapparition pendant le combat : voir le script principal
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame = cframe -- avant le type : la caméra par défaut repart de cette direction
			camera.CameraType = kind
		end
	end
end

function Arena.Start(opts)
	if current then
		current(true)
	end
	local stage = opts.stage
	local snap = opts.battle
	local bossSpecies = stage.enemies[#stage.enemies][1]
	local theme = elementColor(bossSpecies) -- couleur des cristaux de l'arène

	------------------------------------------------------------------
	-- Fond : ciel, rayons, nuages
	------------------------------------------------------------------
	local gui = new("ScreenGui", {
		Name = "DH_Arena",
		DisplayOrder = 40,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- Téléphone : tailles pensées pour l'écran (module Layout). Ailleurs : mise en page d'origine.
	-- « adapt(fn) » applique une mise en page et la rejoue quand l'écran change (rotation), sans rien
	-- reconstruire du combat.
	local screen, layout, m, phone, portrait, compact, fit
	local function measure()
		screen = UI.gui.AbsoluteSize
		if screen.X <= 1 or screen.Y <= 1 then
			screen = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		end
		layout = Layout.compute(screen.X, screen.Y, UserInputService.PreferredInput.Name)
		phone, portrait = layout.kind == "phone", layout.kind == "portrait"
		compact = phone or portrait
		m = Layout.arena(screen.X, screen.Y, layout.kind, math.max(#snap.player.fighters, #snap.enemy.fighters))
		local viewportHeight = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or DESIGN_HEIGHT
		fit = compact and 1 or math.clamp(viewportHeight / DESIGN_HEIGHT, 0.55, 1.25)
	end
	measure()
	local fitters = {}
	local function adapt(fn)
		table.insert(fitters, fn)
		fn()
	end
	-- cadre plein écran : sur téléphone il déborde sous l'encoche et la barre de Roblox
	local function fillScreen(frame)
		adapt(function()
			frame.Position = compact and UDim2.fromOffset(-200, -200) or UDim2.new()
			frame.Size = compact and UDim2.new(1, 400, 1, 400) or UDim2.fromScale(1, 1)
		end)
	end
	adapt(function()
		if compact then
			gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		else
			gui.IgnoreGuiInset = true
		end
		gui.ClipToDeviceSafeArea = not compact
	end)

	local bg = new("Frame", {
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		Active = true, -- bloque les clics vers le monde
		ClipsDescendants = true,
		Parent = gui,
	}, {
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 190, 255)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(165, 175, 250)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 90, 200)),
			}),
		}),
	})
	fillScreen(bg)
	tween(bg, 0.3, { BackgroundTransparency = 0 })
	local skyRays = UI.rays(bg, Color3.new(1, 1, 1), 12, 0.82)
	skyRays.Position = UDim2.fromScale(0.5, 0.47)
	local clouds = {}
	for i = 1, 6 do
		local cloud = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(math.random(), 0.08 + math.random() * 0.75),
			Size = UDim2.fromOffset(math.random(140, 260), math.random(40, 60)),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0.45,
			Parent = bg,
		}, { corner(100) })
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.4, 0.5),
			Size = UDim2.fromScale(0.45, 0.45),
			SizeConstraint = Enum.SizeConstraint.RelativeXX,
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0.45,
			Parent = cloud,
		}, { corner(100) })
		table.insert(clouds, { frame = cloud, speed = 0.004 + math.random() * 0.008, y = cloud.Position.Y.Scale, x = cloud.Position.X.Scale })
	end

	-- Mise en page dans un cadre à l'échelle de l'écran (taille de référence DESIGN_HEIGHT)
	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local rootScale = new("UIScale", { Parent = root })
	adapt(function()
		root.Size = UDim2.fromScale(1 / fit, 1 / fit)
		rootScale.Scale = fit
	end)
	rootScale.Scale = fit * 0.85
	tween(rootScale, 0.35, { Scale = fit }, Enum.EasingStyle.Back)

	------------------------------------------------------------------
	-- En-tête : titre du combat, badge, tours ; bouton de fuite
	------------------------------------------------------------------
	local header = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = C.white,
		Parent = root,
	}, { corner(18), outline(4, D.edge), UI.gradient(D.headerTop, D.headerBottom) })
	UI.stripes(header, 18)
	local title = label({
		Font = UI.TITLE_FONT,
		TextScaled = true,
		TextColor3 = stage.boss and D.gold or C.white,
		Stroke = 3,
		ZIndex = 2,
		Parent = header,
	})
	local tag = UI.badge(header, stage.boss and "👑 BOSS BATTLE " .. stage.index or "BATTLE " .. stage.index,
		stage.boss and UI.RAINBOW or { Color3.fromRGB(90, 185, 255), Color3.fromRGB(40, 120, 235) }, UDim2.fromOffset(stage.boss and 190 or 130, 28))
	tag.Position = UDim2.new(0.5, 0, 0, -2)
	tag.ZIndex = 3
	for _, d in tag:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 4
		end
	end
	local turnPill, turnText = UI.pill({ AnchorPoint = Vector2.new(0.5, 0), Text = "", Parent = root })
	adapt(function()
		header.Position = UDim2.new(0.5, 0, 0, compact and 4 or 22)
		header.Size = portrait and UDim2.new(1, -12, 0, 36) or (phone and UDim2.new(1, -2 * m.teamW - 24, 0, 36) or UDim2.fromOffset(520, 66))
		title.Position = UDim2.fromOffset(compact and 8 or 16, compact and 5 or 8)
		title.Size = compact and UDim2.new(1, -16, 1, -10) or UDim2.new(1, -32, 1, -10)
		title.Text = (compact and stage.boss and "👑 " or "") .. stage.name
		tag.Visible = not compact
		turnPill.Position = UDim2.new(0.5, 0, 0, compact and 44 or 96)
		turnPill.Size = compact and UDim2.fromOffset(116, 22) or UDim2.fromOffset(150, 30)
		turnText.TextSize = compact and m.text.turn or 17
	end)

	------------------------------------------------------------------
	-- Scène 3D : île flottante, socles lumineux, cristaux
	------------------------------------------------------------------
	local stageView = new("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 185),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, 0.7),
		Parent = root,
	}, { new("UIAspectRatioConstraint", { AspectRatio = VIEW_ASPECT }) })
	adapt(function()
		stageView.Position = portrait and UDim2.new(0.5, 0, 0, 342) or (phone and UDim2.fromScale(0.5, 0.42) or UDim2.fromScale(0.5, 0.48))
		stageView.Size = portrait and UDim2.fromOffset(screen.X * 1.15, screen.X * 0.575)
			or (phone and UDim2.fromOffset(screen.Y * 1.5, screen.Y * 0.75) or UDim2.fromScale(1, 0.58))
	end)
	local world = new("WorldModel", { Parent = stageView })
	local camera = new("Camera", { FieldOfView = 38, CFrame = CFrame.lookAt(CAM_POS, CAM_TARGET), Parent = stageView })
	stageView.CurrentCamera = camera
	local right = camera.CFrame.RightVector
	right = Vector3.new(right.X, 0, right.Z).Unit

	local function part(props)
		props.Anchored = true
		props.CanCollide = false
		props.Material = props.Material or Enum.Material.SmoothPlastic
		props.Parent = world
		return new("Part", props)
	end
	local function disc(radius, height, y, color, z)
		return part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, radius * 2, radius * 2),
			CFrame = CFrame.new(0, y, z or 3) * CFrame.Angles(0, 0, math.pi / 2),
			Color = color,
		})
	end
	-- île : herbe, bord de terre, dessous rocheux en cône
	disc(15, 1, -0.5, Color3.fromRGB(120, 205, 95))
	disc(15.4, 1.4, -1.2, Color3.fromRGB(150, 110, 75))
	disc(13.5, 2, -2.8, Color3.fromRGB(125, 95, 70))
	disc(10.5, 2.2, -4.8, Color3.fromRGB(110, 100, 95))
	disc(7, 2.4, -6.9, Color3.fromRGB(95, 88, 90))
	disc(3.5, 2.4, -9, Color3.fromRGB(85, 80, 85))
	-- rochers et cristaux sur l'arrière de l'île (couleur de l'élément du boss)
	local rng = Random.new(stage.index * 7919)
	for i = 0, 8 do
		local a = math.rad(200 + i * 17.5 + rng:NextNumber(-4, 4))
		local pos = Vector3.new(math.cos(a) * 13.6, 0, 3 + math.sin(a) * -13.6)
		if pos.Z > 4 then
			local s = rng:NextNumber(1.4, 2.6)
			part({
				Size = Vector3.new(s * 1.3, s, s * 1.1),
				CFrame = CFrame.new(pos + Vector3.new(0, s * 0.35, 0)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)),
				Color = Color3.fromRGB(150, 150, 160):Lerp(Color3.fromRGB(120, 115, 125), rng:NextNumber()),
			})
		end
	end
	for _, spot in ipairs({ { -9, 12, 3.2 }, { -5.5, 14.5, 2.4 }, { 5, 14.8, 2.8 }, { 9.5, 11.5, 3.6 }, { 0.5, 15.2, 1.9 } }) do
		local h = spot[3]
		local base = CFrame.new(spot[1], h / 2 - 0.2, spot[2])
		for k = 0, 2 do
			local tilt = CFrame.Angles(math.rad((k - 1) * 22), 0, math.rad((k - 1) * -18))
			local size = k == 1 and h or h * 0.6
			part({
				Size = Vector3.new(size * 0.32, size, size * 0.32),
				CFrame = base * tilt * CFrame.new(0, (size - h) / 2, 0) * CFrame.Angles(0, math.rad(45), 0),
				Color = lighter(theme, 0.15),
				Material = Enum.Material.Neon,
				Transparency = 0.15,
			})
		end
	end
	-- socles : pierre à deux étages, avec entre les deux un anneau lumineux de la couleur du
	-- dragon posé dessus (seul son bord dépasse)
	local slots = { player = -right * SLOT_X, enemy = right * SLOT_X }
	local rings = {}
	local function slab(slot, radius, height, top, color, material)
		return part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, radius * 2, radius * 2),
			CFrame = CFrame.new(slot + Vector3.new(0, top - height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = color,
			Material = material,
		})
	end
	for side, slot in pairs(slots) do
		slab(slot, 3.5, 0.5, 0.35, Color3.fromRGB(110, 110, 125))
		rings[side] = slab(slot, 3.25, 0.35, 0.68, C.white, Enum.Material.Neon)
		slab(slot, 2.95, 0.45, 0.8, Color3.fromRGB(170, 170, 184))
	end

	------------------------------------------------------------------
	-- Équipes : fenêtres bleu nuit, une tuile par dragon
	------------------------------------------------------------------
	local cards = { player = {}, enemy = {} }
	local function teamPanel(side)
		local isPlayer = side == "player"
		local padding = new("UIPadding", {})
		local list = new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center })
		local panel = new("Frame", {
			AnchorPoint = Vector2.new(isPlayer and 0 or 1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = D.panel,
			BackgroundTransparency = 0.08,
			Parent = root,
		}, { corner(18), outline(4, D.edge), padding, list })
		adapt(function()
			local x, y = compact and 6 or 18, compact and m.teamY or 22
			panel.Position = isPlayer and UDim2.fromOffset(x, y) or UDim2.new(1, -x, 0, y)
			panel.Size = UDim2.fromOffset(compact and m.teamW or 270, 0)
			local pad = UDim.new(0, compact and 6 or 10)
			padding.PaddingTop, padding.PaddingBottom, padding.PaddingLeft, padding.PaddingRight = pad, pad, pad, pad
			list.Padding = UDim.new(0, compact and 4 or 8)
		end)
		local teamPill, teamText = UI.pill({
			Text = isPlayer and "Your Team" or (stage.boss and "👑 Boss Team" or "Enemies"),
			Color = isPlayer and Color3.fromRGB(45, 95, 190) or Color3.fromRGB(170, 50, 60),
			Transparency = 0,
			LayoutOrder = 0,
			Parent = panel,
		})
		adapt(function()
			teamPill.Size = compact and UDim2.new(1, 0, 0, 22) or UDim2.fromOffset(170, 30)
			teamText.TextSize = compact and m.text.name or 18
		end)
		for i, f in ipairs(snap[side].fighters) do
			local tint = elementColor(f.species)
			local card = new("Frame", {
				BackgroundColor3 = D.tile,
				LayoutOrder = i,
				Parent = panel,
			}, { corner(14) })
			local stroke = outline(3, D.edge)
			stroke.Parent = card
			local badge = new("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = C.white,
				Parent = card,
			}, { corner(24), outline(3, D.edge), UI.gradient(lighter(tint, 0.3), darker(tint, 0.25)) })
			local badgeText = label({ Size = UDim2.fromScale(1, 1), Text = Config.ElementEmojis(f.species), TextScaled = true, Parent = badge })
			local inner = new("UIPadding", { Parent = badge })
			local nameText = label({
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Stroke = 2,
				Parent = card,
			})
			local levelPill = UI.pill({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -7, 0, 6),
				Size = UDim2.fromOffset(56, 22),
				Text = "Lv " .. f.level,
				TextSize = 14,
				Color = D.panel,
				StrokeThickness = 2,
				Parent = card,
			})
			local bar = new("Frame", {
				BackgroundColor3 = Color3.fromRGB(22, 22, 36),
				Parent = card,
			}, { corner(11), outline(2, D.edge) })
			local ratio = f.hp / f.maxHp
			local top, bottom = hpGradient(ratio)
			local fillGradient = UI.gradient(top, bottom)
			local fill = new("Frame", { Size = UDim2.fromScale(ratio, 1), BackgroundColor3 = C.white, Parent = bar }, { corner(11), fillGradient })
			local hpText = label({ Size = UDim2.fromScale(1, 1), Text = f.hp .. " / " .. f.maxHp, Stroke = 2, ZIndex = 2, Parent = bar })
			adapt(function()
				card.Size = compact and UDim2.new(1, 0, 0, m.cardH) or UDim2.fromOffset(250, 64)
				badge.Position = UDim2.new(0, compact and 4 or 7, 0.5, 0)
				badge.Size = compact and UDim2.fromOffset(28, 28) or UDim2.fromOffset(48, 48)
				local edge = UDim.new(0, compact and 4 or 8)
				inner.PaddingTop, inner.PaddingBottom, inner.PaddingLeft, inner.PaddingRight = edge, edge, edge, edge
				nameText.Position = compact and UDim2.fromOffset(36, 2) or UDim2.fromOffset(64, 6)
				nameText.Size = compact and UDim2.new(1, -40, 0, m.tight and 16 or 18) or UDim2.new(1, -126, 0, 22)
				nameText.Text = compact and ("L" .. f.level .. " " .. f.name) or f.name
				nameText.TextSize = compact and m.text.name or 18
				levelPill.Visible = not compact
				bar.Position = compact and UDim2.fromOffset(36, m.tight and 18 or 22) or UDim2.fromOffset(64, 34)
				bar.Size = compact and UDim2.new(1, -40, 0, m.tight and 14 or 15) or UDim2.new(1, -72, 0, 22)
				hpText.TextSize = compact and m.text.hp or 14
			end)
			-- voile gris quand le dragon est K.O.
			local veil = new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(10, 10, 18),
				BackgroundTransparency = 0.45,
				Visible = false,
				ZIndex = 5,
				Parent = card,
			}, { corner(14) })
			cards[side][i] = {
				frame = card,
				stroke = stroke,
				fill = fill,
				fillGradient = fillGradient,
				hpText = hpText,
				badge = badgeText,
				veil = veil,
				maxHp = f.maxHp,
			}
		end
	end
	teamPanel("player")
	teamPanel("enemy")

	local function setCardHp(side, index, hp, instant)
		local card = cards[side][index]
		if not card then
			return
		end
		local ratio = math.clamp(hp / card.maxHp, 0, 1)
		card.hpText.Text = hp .. " / " .. card.maxHp
		if instant then
			card.fill.Size = UDim2.fromScale(ratio, 1)
		else
			tween(card.fill, 0.35, { Size = UDim2.fromScale(ratio, 1) })
		end
		card.fill.Visible = ratio > 0
		local top, bottom = hpGradient(ratio)
		card.fillGradient.Color = ColorSequence.new(top, bottom)
		if hp <= 0 then
			card.veil.Visible = true
			card.badge.Text = "💀"
		end
	end

	local function setActiveCard(side, index)
		for i, card in ipairs(cards[side]) do
			local isActive = i == index
			card.stroke.Color = isActive and D.gold or D.edge
			card.stroke.Thickness = isActive and 4 or 3
			card.frame.BackgroundColor3 = isActive and Color3.fromRGB(70, 72, 115) or D.tile
		end
	end

	------------------------------------------------------------------
	-- Texte du déroulement, barre des coups, écran de fin
	------------------------------------------------------------------
	local logPadding = new("UIPadding", {})
	local logPill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = D.panel,
		BackgroundTransparency = 0.15,
		Parent = root,
	}, { corner(100), outline(3, D.edge), logPadding })
	local logLabel = label({ AutomaticSize = Enum.AutomaticSize.X, Text = "", Stroke = 2, Parent = logPill })
	adapt(function()
		local height = compact and m.log.h or 40
		logPill.Position = compact and UDim2.fromOffset(m.log.x + m.log.w / 2, m.log.y + m.log.h) or UDim2.new(0.5, 0, 1, -170)
		logPill.Size = UDim2.fromOffset(0, height)
		local edge = UDim.new(0, compact and 10 or 22)
		logPadding.PaddingLeft, logPadding.PaddingRight = edge, edge
		logLabel.Size = UDim2.fromOffset(0, height)
		logLabel.TextSize = compact and m.text.log or 22
	end)
	local function log(text, color)
		logLabel.Text = text
		logLabel.TextColor3 = color or C.white
	end

	local movePadding = new("UIPadding", {})
	local movePanel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = D.panel,
		BackgroundTransparency = 0.08,
		Parent = root,
	}, { corner(20), outline(4, D.edge), movePadding })
	-- téléphone en paysage : à gauche du bouton RUN ; portrait : grille 2 x 2 au-dessus
	local cardWidth, cardHeight, moveLayout
	adapt(function()
		movePanel.AutomaticSize = portrait and Enum.AutomaticSize.None or Enum.AutomaticSize.X
		movePanel.Position = compact and UDim2.fromOffset(m.moves.x + m.moves.w / 2, m.moves.y + m.moves.h) or UDim2.new(0.5, 0, 1, -16)
		movePanel.Size = compact and UDim2.fromOffset(portrait and m.moves.w or 0, m.moves.h) or UDim2.fromOffset(0, 136)
		local side = UDim.new(0, compact and 8 or 14)
		movePadding.PaddingLeft, movePadding.PaddingRight = side, side
		movePadding.PaddingTop = UDim.new(0, compact and 8 or 22)
		cardWidth = compact and m.moveW or 196
		cardHeight = compact and m.moveH or 96
		if moveLayout then
			moveLayout:Destroy()
		end
		if portrait then
			moveLayout = new("UIGridLayout", { CellSize = UDim2.fromOffset(cardWidth, cardHeight), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = movePanel })
		else
			moveLayout = new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, phone and 8 or 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = movePanel })
		end
	end)

	local resultLayer = new("Frame", {
		BackgroundColor3 = Color3.fromRGB(10, 10, 20),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})

	fillScreen(resultLayer)

	------------------------------------------------------------------
	-- Dragons dans la scène
	------------------------------------------------------------------
	local views = {} -- side -> vue du dragon actif { model, rig, base, forward, colors, transparency, ... }
	local rigWorks = true

	local function buildView(side, fighter)
		local model = DragonBuilder.Build(fighter.species, fighter.level)
		model:PivotTo(CFrame.identity)
		local _, size0 = model:GetBoundingBox()
		local target = DRAGON_SIZE[Config.StageIndex(fighter.level)] or DRAGON_SIZE[1]
		model:ScaleTo(model:GetScale() * target / math.max(size0.X, size0.Y, size0.Z))
		model:PivotTo(CFrame.identity)
		local c, size = model:GetBoundingBox()
		-- pivot qui met le bas de la boîte au sol, centrée sur l'emplacement
		local offset = Vector3.new(-c.Position.X, size.Y / 2 - c.Position.Y, -c.Position.Z)
		local slot = slots[side]
		local toFoe = (slots[other(side)] - slot).Unit
		-- tourné vers l'adversaire, un peu vers la caméra (les modèles regardent vers -Z)
		local look = (toFoe + Vector3.new(0, 0, -0.8)).Unit
		local base = CFrame.new(slot) * CFrame.lookAt(Vector3.zero, look) * CFrame.new(offset)
		model:PivotTo(base)
		model.Parent = world
		local colors, transparency = {}, {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				colors[p] = p.Color
				transparency[p] = p.Transparency
			end
		end
		rings[side].Color = elementColor(fighter.species)
		local view = {
			model = model,
			rig = DragonRig.Prepare(model),
			base = base,
			forward = toFoe,
			colors = colors,
			transparency = transparency,
			phase = math.random() * math.pi * 2,
			act = {}, -- avancements des animations de combat (profils), table réutilisée
		}
		views[side] = view
		return view
	end

	local function setFade(view, a)
		for p, t0 in view.transparency do
			p.Transparency = math.max(t0, a)
		end
	end

	local function setFlash(view, k)
		local hit = Color3.fromRGB(255, 70, 70)
		for p, c0 in view.colors do
			p.Color = k > 0 and c0:Lerp(hit, k) or c0
		end
	end

	local function poseView(view, t)
		local y = HOVER + math.sin(t * 2 + view.phase) * 0.25
		local offset = Vector3.zero
		local profile = view.rig and view.rig.profile
		local act = view.act
		act.attack, act.hit, act.faint, act.enter = nil, nil, nil, nil
		if view.lungeAt then
			local u = (t - view.lungeAt) / 0.45
			if u < 1 then
				act.attack = u
				offset += view.forward * math.sin(u * math.pi) * 2.6
			else
				view.lungeAt = nil
			end
		end
		if view.hitAt then
			local u = (t - view.hitAt) / 0.45
			if u < 1 then
				act.hit = u
				offset += right * math.sin(u * 45) * 0.35 * (1 - u) * (profile and profile.shake or 1)
				setFlash(view, 0.75 * (1 - u))
			else
				view.hitAt = nil
				setFlash(view, 0)
			end
		end
		if view.faintAt then
			-- chute de 0,7 s, posé au sol un instant, puis disparition (fin : BattleTimings.faint)
			local since = t - view.faintAt
			local u = math.clamp(since / 0.7, 0, 1)
			if profile then
				act.faint = u
			else
				y += (PEDESTAL_TOP - y) * u * u
			end
			-- le dernier dragon battu reste couché pendant la victoire de l'autre
			setFade(view, view.stays and 0 or math.clamp((since - 0.9) / 0.3, 0, 1))
		end
		local fall = 0
		if view.enterAt then
			local u = math.clamp((t - view.enterAt) / 0.5, 0, 1)
			act.enter = u
			fall = (1 - u) ^ 2 * 5
			y += fall
			setFade(view, 1 - u)
			if u >= 1 then
				view.enterAt = nil
			end
		end
		local pivot = CFrame.new(offset + Vector3.new(0, y, 0)) * view.base
		if profile and rigWorks then
			act.win = view.winAt and t - view.winAt
			if pcall(DragonRig.Battle, view.rig, CFrame.new(offset) * view.base, t, act, PEDESTAL_TOP, HOVER, fall) then
				return
			end
			rigWorks = false
		end
		if view.rig and rigWorks then
			if not pcall(DragonRig.Pose, view.rig, pivot, t, "fly") then
				rigWorks = false -- repli : modèle entier déplacé, sans animation des ailes
			end
		end
		if not view.rig or not rigWorks then
			view.model:PivotTo(pivot)
		end
	end

	local function removeView(side)
		local view = views[side]
		if view then
			view.model:Destroy()
			views[side] = nil
		end
	end

	-- Boule d'énergie de la couleur de l'élément, de l'attaquant vers la cible
	local projectiles = {}
	local function shoot(fromSide, element, duration)
		local info = Config.Elements[element]
		local ball = part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.4, 1.4, 1.4),
			Color = info and info.color or C.white,
			Material = Enum.Material.Neon,
		})
		local height = Vector3.new(0, HOVER + 3, 0)
		table.insert(projectiles, {
			part = ball,
			from = slots[fromSide] + height,
			to = slots[other(fromSide)] + height,
			t0 = os.clock(),
			duration = duration,
		})
	end

	-- Chiffre de dégâts qui monte au-dessus de la cible, avec un badge d'efficacité
	local function popDamage(side, damage, effectiveness)
		local holder = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(POP_X[side], 0.32),
			Size = UDim2.fromScale(0.3, 0.3),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Parent = stageView,
		})
		local number = label({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromScale(1, 0.62),
			Text = "-" .. damage,
			TextColor3 = effectiveness > 1.01 and D.gold or C.white,
			Font = UI.TITLE_FONT,
			TextScaled = true,
			Stroke = 4,
			ZIndex = 6,
			Parent = holder,
		})
		local badge
		if effectiveness > 1.01 then
			badge = UI.badge(holder, "SUPER EFFECTIVE!", { Color3.fromRGB(255, 200, 50), Color3.fromRGB(255, 110, 40) }, UDim2.fromOffset(190, 30))
		elseif effectiveness < 0.99 then
			badge = UI.badge(holder, "Not very effective…", { Color3.fromRGB(150, 155, 175), Color3.fromRGB(95, 100, 125) }, UDim2.fromOffset(190, 30))
		end
		if badge then
			badge.Position = UDim2.fromScale(0.5, 0.78)
			if compact then
				badge.Size = UDim2.fromOffset(150, 22)
				for _, d in badge:GetDescendants() do
					if d:IsA("TextLabel") then
						d.TextSize = m.text.badge
					end
				end
			end
			for _, d in badge:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 7
				end
			end
			badge.ZIndex = 6
		end
		local scale = new("UIScale", { Scale = 0.4, Parent = holder })
		tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(holder, 0.9, { Position = UDim2.fromScale(POP_X[side], 0.17) })
		task.delay(0.65, function()
			tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end)
		task.delay(1, function()
			holder:Destroy()
		end)
		return number
	end

	-- Gros « VS » au début du combat
	local function versus()
		local vs = label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromScale(0.22, 0.3),
			Text = "VS",
			TextColor3 = D.gold,
			Font = UI.TITLE_FONT,
			TextScaled = true,
			Stroke = 5,
			ZIndex = 8,
			Parent = stageView,
		})
		local scale = new("UIScale", { Scale = 2.4, Parent = vs })
		tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(1.1, function()
			tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(0.3, function()
				vs:Destroy()
			end)
		end)
	end

	------------------------------------------------------------------
	-- Déroulement
	------------------------------------------------------------------
	local busy, closing, auto = false, false, false
	local restoreCamera
	local conn
	local layoutConns = {}
	local refreshMoves -- défini plus bas
	local resultRays -- rayons de l'écran de fin (tournent dans la boucle)

	local function active(side)
		local s = snap[side]
		return s.fighters[s.active], s.active
	end

	local function close(replaced, result)
		if closing then
			return
		end
		closing = true
		if restoreCamera then
			restoreCamera() -- avant le fondu : le monde est là quand l’arène s’efface
		end
		GuiService.SelectedObject = nil
		if current == close then
			current = nil
		end
		Music.Set("day")
		Ambience.SetEnabled(true)
		tween(bg, 0.3, { BackgroundTransparency = 1 })
		tween(rootScale, 0.3, { Scale = fit * 0.8 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		resultLayer.Visible = false
		root.Visible = false
		task.delay(Config.BattleTimings.close, function()
			if conn then
				conn:Disconnect()
			end
			for _, c in layoutConns do
				c:Disconnect()
			end
			gui:Destroy()
			if opts.onDone and not replaced then
				opts.onDone(result or { forfeit = true })
			end
		end)
	end
	current = close
	-- après current : toute sortie du combat passe par close, qui les rétablit
	Music.Set(stage.boss and "boss" or "battle")
	Ambience.SetEnabled(false)
	task.delay(0.35, function() -- une fois le fond devenu opaque (fondu de 0,3 s)
		if not closing then
			restoreCamera = lookAway()
		end
	end)

	-- Tuile de récompense (icône, valeur, légende), comme les tuiles de la boutique
	local function rewardTile(parent, order, icon, value, caption)
		local tile = new("Frame", {
			Size = UDim2.fromOffset(150, 96),
			BackgroundColor3 = D.tile,
			BackgroundTransparency = 0.1,
			LayoutOrder = order,
			Parent = parent,
		}, { corner(14), outline(3, D.edge) })
		label({ Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 38), Text = icon, TextScaled = true, Parent = tile })
		label({ Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 28), Text = value, Font = UI.TITLE_FONT, TextSize = 26, TextColor3 = D.gold, Stroke = 3, Parent = tile })
		label({ Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 20), Text = caption, TextSize = 15, Stroke = 2, Parent = tile })
		return tile
	end

	local function showResult(winner, reward, turns)
		local won = winner == "player"
		auto = false
		movePanel.Visible = false
		logPill.Visible = false
		resultLayer.Visible = true
		tween(resultLayer, 0.3, { BackgroundTransparency = 0.45 })

		local panel = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = D.panel,
			ZIndex = 21,
			Parent = resultLayer,
		}, { corner(22), outline(5, D.edge) })
		local panelScale = new("UIScale", { Parent = panel })
		adapt(function()
			panel.Size = phone and UDim2.fromOffset(math.min(540, screen.X - 16), math.min(268, screen.Y - 8))
				or (portrait and UDim2.fromOffset(screen.X - 16, 490) or UDim2.fromOffset(560, 490))
			panelScale.Scale = fit
		end)
		panelScale.Scale = fit * 0.4
		tween(panelScale, 0.35, { Scale = fit }, Enum.EasingStyle.Back)

		-- en-tête coloré (violet : victoire ; rouge sombre : défaite)
		local headTop = won and D.headerTop or Color3.fromRGB(215, 75, 85)
		local headBottom = won and D.headerBottom or Color3.fromRGB(150, 35, 50)
		local head = new("Frame", {
			BackgroundColor3 = C.white,
			ZIndex = 22,
			Parent = panel,
		}, { corner(22), UI.gradient(headTop, headBottom) })
		new("Frame", { -- coins du bas de l'en-tête bien carrés
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundColor3 = C.white,
			BorderSizePixel = 0,
			ZIndex = 22,
			Parent = head,
		}, { UI.gradient(headTop:Lerp(headBottom, 0.66), headBottom) })
		new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = D.edge,
			BorderSizePixel = 0,
			ZIndex = 23,
			Parent = head,
		})
		local headText = label({
			Position = UDim2.fromOffset(22, 0),
			Size = UDim2.new(1, -44, 1, -4),
			Text = (stage.boss and "👑 " or "") .. stage.name,
			TextXAlignment = Enum.TextXAlignment.Left,
			Stroke = 3,
			ZIndex = 24,
			Parent = head,
		})

		-- carte vedette : rayons tournants, titre doré, dragon de tête
		-- (le dégradé est sur un fond à part : sur le CanvasGroup, il teinterait tout son contenu)
		local feature = new("CanvasGroup", {
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = panel,
		}, { corner(18) })
		new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			BorderSizePixel = 0,
			Parent = feature,
		}, {
			corner(18),
			UI.gradient(won and Color3.fromRGB(175, 95, 250) or Color3.fromRGB(110, 100, 135), won and Color3.fromRGB(105, 45, 205) or Color3.fromRGB(60, 55, 80)),
		})
		new("UIStroke", { Color = won and D.gold or D.edge, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = feature })
		resultRays = UI.rays(feature, won and Color3.fromRGB(255, 240, 200) or Color3.fromRGB(200, 200, 220), 10, won and 0.55 or 0.8)
		resultRays.Position = UDim2.fromScale(0.25, 0.5)
		resultRays.Size = UDim2.fromScale(1.1, 1.1)
		-- le dragon qui a fini le combat (ou le premier de l'équipe)
		local lead = active("player")
		local preview = new("Frame", {
			BackgroundTransparency = 1,
			Parent = feature,
		})
		local leadModel = DragonBuilder.Build(lead.species, lead.level)
		UI.viewport(preview, leadModel)
		local verdict = label({
			Text = won and "VICTORY!" or "DEFEAT",
			TextColor3 = won and D.gold or Color3.fromRGB(255, 120, 130),
			Font = UI.TITLE_FONT,
			TextScaled = true,
			Stroke = 4,
			Parent = feature,
		})
		local subtitle
		if won then
			if reward and reward.first then
				subtitle = "First victory! Next battle unlocked!"
			elseif reward and (reward.gold or 0) > 0 then
				subtitle = "Rematch reward collected."
			elseif reward and reward.wait then
				subtitle = "Already won! Next reward in " .. Config.FormatTime(reward.wait) .. "."
			else
				subtitle = "Well fought!"
			end
		elseif turns >= Config.BattleMaxTurns then
			subtitle = "Out of time! (" .. Config.BattleMaxTurns .. " turns)"
		else
			subtitle = "Your team was defeated."
		end
		local detail = label({
			Text = subtitle,
			TextWrapped = true,
			Stroke = 2,
			Parent = feature,
		})

		-- tuiles de récompense, ou conseil en cas de défaite
		local tiles = new("Frame", {
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = panel,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 14),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		if won and reward and (reward.gold or 0) > 0 then
			rewardTile(tiles, 1, "💰", "+" .. reward.gold, "Gold")
			rewardTile(tiles, 2, "⭐", "+" .. reward.xp, "XP")
		elseif won then
			rewardTile(tiles, 1, "⏳", reward and reward.wait and Config.FormatTime(reward.wait) or "-", "Next reward")
		else
			local tip = new("Frame", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundColor3 = D.tile,
				BackgroundTransparency = 0.1,
				Parent = tiles,
			}, { corner(14), outline(3, D.edge) })
			local tipText = label({
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -32, 1, 0),
				Text = "💡 Feed your dragons 🍖 to make them stronger, and use skills that are super effective!",
				TextWrapped = true,
				Stroke = 2,
				Parent = tip,
			})
			adapt(function()
				tipText.TextSize = compact and 15 or 19
			end)
		end

		local continueButton = UI.bigButton(panel, {
			text = "CONTINUE",
			anchor = Vector2.new(0.5, 1),
			top = not won and Color3.fromRGB(110, 190, 255) or nil,
			bottom = not won and Color3.fromRGB(40, 120, 230) or nil,
			font = UI.TITLE_FONT,
			textSize = 30,
			onClick = function()
				close(false, { winner = winner, reward = reward })
			end,
		})
		local first
		if won and reward and reward.first then
			first = UI.badge(panel, "FIRST WIN!", UI.RAINBOW, UDim2.fromOffset(150, 30))
		end
		adapt(function()
			-- paysage : la carte vedette à gauche, récompenses et bouton à droite
			local column = phone and math.floor(math.min(540, screen.X - 16) * 0.41) or 0
			local right = column + 20
			local middle = phone and UDim.new(0.5, right / 2 - 5) or UDim.new(0.5, 0)
			head.Size = UDim2.new(1, 0, 0, phone and 40 or 64)
			headText.TextSize = compact and 20 or 30
			feature.Position = phone and UDim2.fromOffset(10, 46) or UDim2.fromOffset(18, 80)
			feature.Size = phone and UDim2.new(0, column, 1, -54) or UDim2.new(1, -36, 0, 190)
			preview.Position = UDim2.fromOffset(6, phone and 2 or 6)
			preview.Size = phone and UDim2.new(1, -12, 1, -96) or UDim2.fromOffset(portrait and 130 or 190, 178)
			verdict.Position = phone and UDim2.new(0, 8, 1, -94) or UDim2.fromOffset(portrait and 136 or 200, 22)
			verdict.Size = phone and UDim2.new(1, -16, 0, 36) or UDim2.new(1, portrait and -144 or -214, 0, 70)
			detail.Position = phone and UDim2.new(0, 8, 1, -56) or UDim2.fromOffset(portrait and 136 or 200, 96)
			detail.Size = phone and UDim2.new(1, -16, 0, 52) or UDim2.new(1, portrait and -144 or -214, 0, portrait and 80 or 60)
			detail.TextSize = phone and 14 or (portrait and 17 or 21)
			tiles.AnchorPoint = Vector2.new(phone and 0 or 0.5, 0)
			tiles.Position = phone and UDim2.fromOffset(right, 50) or UDim2.new(0.5, 0, 0, 282)
			tiles.Size = phone and UDim2.new(1, -(right + 10), 0, 96) or UDim2.new(1, -36, 0, 96)
			if won then -- récompenses un peu plus étroites sur téléphone, pour tenir dans leur colonne
				for _, tile in tiles:GetChildren() do
					if tile:IsA("Frame") then
						tile.Size = UDim2.fromOffset(phone and 130 or (portrait and 144 or 150), 96)
					end
				end
			end
			continueButton.Position = UDim2.new(middle.Scale, middle.Offset, 1, phone and -12 or -18)
			continueButton.Size = phone and UDim2.fromOffset(220, 52) or UDim2.fromOffset(260, 62)
			if first then
				first.Position = UDim2.new(middle.Scale, middle.Offset, 1, phone and -84 or -82)
			end
		end)
		if layout.gamepad then
			GuiService.SelectedObject = continueButton
		end
		if won then
			Sfx.Play("fanfare")
		else
			Sfx.Play("defeat")
		end
	end

	-- Anime les événements d'un tour, dans l'ordre (cette fonction attend la fin des animations)
	-- Durées partagées avec le serveur : ne pas ajouter d'attente ici sans l'ajouter à Config.BattleTimings
	local function play(events, reward, turns)
		local T = Config.BattleTimings
		for i, ev in ipairs(events) do
			if closing then
				return
			end
			if ev.type == "attack" then
				local actor = snap[ev.side].fighters[ev.index]
				local targetSide = other(ev.side)
				log((ev.side == "enemy" and "Enemy " or "") .. actor.name .. " used " .. ev.moveName .. "!",
					ev.side == "enemy" and Color3.fromRGB(255, 185, 185) or C.white)
				local view = views[ev.side]
				if view then
					view.lungeAt = os.clock()
				end
				if ev.element then
					Sfx.Play("breath", 1.15)
					shoot(ev.side, ev.element, T.skill)
					task.wait(T.skill)
				else
					Sfx.Play("swing", 0.95 + math.random() * 0.15)
					task.wait(T.strike)
				end
				local targetView = views[targetSide]
				if targetView then
					targetView.hitAt = os.clock()
				end
				-- coup : trois variantes, hauteur un peu au hasard ; capacité : coup + explosion sourde
				Sfx.Play("hit" .. math.random(3), 0.92 + math.random() * 0.16)
				if ev.element then
					Sfx.Play("blast", 1.25)
				end
				if ev.effectiveness > 1.01 then
					Sfx.Play("crit", 1.1)
				end
				popDamage(targetSide, ev.damage, ev.effectiveness)
				setCardHp(targetSide, ev.targetIndex, ev.hp)
				snap[targetSide].fighters[ev.targetIndex].hp = ev.hp
				task.wait(T.hit)
			elseif ev.type == "faint" then
				local f = snap[ev.side].fighters[ev.index]
				log((ev.side == "enemy" and "Enemy " or "") .. f.name .. " fainted!", Color3.fromRGB(255, 150, 150))
				local view = views[ev.side]
				if view then
					view.faintAt = os.clock()
					view.stays = events[i + 1] ~= nil and events[i + 1].type == "end"
				end
				task.delay(0.2, Sfx.Play, "faint") -- 0,5 s de silence avant l'impact, qui tombe à la fin de la chute
				task.wait(T.faint)
				if not (view and view.stays) then
					removeView(ev.side)
				end
			elseif ev.type == "enter" then
				local f = snap[ev.side].fighters[ev.index]
				snap[ev.side].active = ev.index
				removeView(ev.side)
				local view = buildView(ev.side, f)
				view.enterAt = os.clock()
				Sfx.Wings(f.level)
				setActiveCard(ev.side, ev.index)
				log(ev.side == "player" and ("Go, " .. f.name .. "!") or ("Enemy sends out " .. f.name .. "!"))
				task.wait(T.enter)
			elseif ev.type == "end" then
				local view = views[ev.winner]
				if view then
					view.winAt = os.clock() -- pose de victoire (espèces à profil)
				end
				showResult(ev.winner, reward, turns)
			end
		end
	end

	local function applySnapshot(newSnap)
		snap = newSnap
		turnText.Text = "Turn " .. snap.turn .. " / " .. Config.BattleMaxTurns
		for _, side in ipairs({ "player", "enemy" }) do
			for i, f in ipairs(snap[side].fighters) do
				setCardHp(side, i, f.hp, true)
			end
			setActiveCard(side, snap[side].active)
		end
	end

	local doMove
	local refusals = 0 -- coups refusés de suite

	-- Mode Auto : prochain coup dans delay secondes
	local function autoNext(delay)
		task.delay(delay, function()
			if auto and not busy and not closing and not snap.over then
				doMove(Battle.BestMove(active("player"), active("enemy")).id)
			end
		end)
	end

	doMove = function(moveId)
		if busy or closing or snap.over then
			return
		end
		busy = true
		refreshMoves()
		local res = opts.send(moveId)
		if closing then
			return
		end
		if not res or not res.ok then
			if res and type(res.data) == "table" and res.data.gone then
				close(false) -- le serveur n'a plus ce combat (abandonné, serveur redémarré…)
				return
			end
			log(res and res.message or "Connection error", Color3.fromRGB(255, 150, 150))
			busy = false
			-- Auto réessaie après un refus ; au 3e de suite, il se coupe et rend la main au joueur
			refusals = auto and refusals + 1 or 0
			if refusals >= 3 then
				auto = false
				refusals = 0
			elseif auto then
				autoNext(math.max(0.5, res and type(res.data) == "table" and res.data.wait or 0))
			end
			refreshMoves()
			return
		end
		refusals = 0
		local ok, err = pcall(function()
			play(res.data.events, res.data.reward, res.data.battle.turn)
			if not closing then
				applySnapshot(res.data.battle)
			end
		end)
		if closing then
			return
		end
		if not ok then
			-- le tour est déjà joué sur le serveur : on rend le jeu au joueur plutôt qu'une arène bloquée
			warn("[DragonHaven] animation de combat :", err)
			close(false)
			return
		end
		busy = false
		refreshMoves()
		if auto and not snap.over then
			autoNext(0.25)
		end
	end

	-- Carte d'un coup (style cartes de boutique) : dégradé, rayures, icône dans un cercle,
	-- badge d'efficacité, dégâts estimés, voile de recharge
	local function moveCard(order, move, me, foe, canAct)
		local info = move.element and Config.Elements[move.element]
		local top = info and lighter(info.color, 0.2) or STRIKE_TOP
		local bottom = info and darker(info.color, 0.3) or STRIKE_BOTTOM
		local cd = me.cooldowns[move.id] or 0
		local usable = canAct and cd <= 0
		local button = new("TextButton", {
			Size = UDim2.fromOffset(cardWidth, cardHeight),
			BackgroundColor3 = C.white,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = order,
			Parent = movePanel,
		}, { corner(16), outline(4, D.edge), UI.gradient(top, bottom) })
		UI.stripes(button, 16)
		local circle = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, compact and 6 or 10, 0.5, compact and 0 or 4),
			Size = compact and UDim2.fromOffset(30, 30) or UDim2.fromOffset(56, 56),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0.55,
			Parent = button,
		}, { corner(28) })
		local circleInner = UDim.new(0, compact and 4 or 9)
		label({
			Size = UDim2.fromScale(1, 1),
			Text = info and info.emoji or "⚔️",
			TextScaled = true,
			Parent = circle,
		})
		new("UIPadding", { PaddingTop = circleInner, PaddingBottom = circleInner, PaddingLeft = circleInner, PaddingRight = circleInner, Parent = circle })
		label({
			Position = compact and UDim2.fromOffset(40, 6) or UDim2.fromOffset(72, 14),
			Size = compact and UDim2.new(1, -44, 0, 34) or UDim2.new(1, -80, 0, 40),
			Text = move.name,
			TextSize = compact and m.text.move or 19,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Stroke = 2,
			Parent = button,
		})
		local eff = Battle.Effectiveness(move, foe)
		local dmg = math.floor(Battle.BaseDamage(me, move, foe) + 0.5)
		UI.pill({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, compact and -6 or -8, 1, compact and -5 or -8),
			Size = compact and UDim2.fromOffset(76, 20) or UDim2.fromOffset(100, 26),
			Text = "≈" .. dmg .. " dmg",
			TextSize = compact and m.text.damage or 15,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = button,
		})
		local b
		if eff > 1.01 then
			b = UI.badge(button, "SUPER EFFECTIVE", { Color3.fromRGB(255, 205, 60), Color3.fromRGB(255, 115, 40) }, compact and UDim2.fromOffset(116, 18) or UDim2.fromOffset(150, 24))
		elseif eff < 0.99 then
			b = UI.badge(button, "WEAK", { Color3.fromRGB(160, 165, 185), Color3.fromRGB(100, 105, 130) }, compact and UDim2.fromOffset(60, 18) or UDim2.fromOffset(80, 24))
		end
		if b then
			b.Position = UDim2.new(0.5, 0, 0, 0)
			if compact then
				for _, d in b:GetDescendants() do
					if d:IsA("TextLabel") then
						d.TextSize = m.text.badge
					end
				end
			end
		end
		if not usable then
			local veil = new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(10, 10, 20),
				BackgroundTransparency = cd > 0 and 0.3 or 0.55,
				ZIndex = 8,
				Parent = button,
			}, { corner(16) })
			if cd > 0 then
				label({
					Size = UDim2.fromScale(1, 1),
					Text = "⏳ " .. cd,
					Font = UI.TITLE_FONT,
					TextSize = compact and 24 or 34,
					Stroke = 3,
					ZIndex = 9,
					Parent = veil,
				})
			end
		else
			UI.bounce(button)
			button.Activated:Connect(function()
				doMove(move.id)
			end)
			-- manette : la sélection revient sur le premier coup utilisable après chaque tour
			local selected = GuiService.SelectedObject
			if layout.gamepad and not (selected and selected:IsDescendantOf(gui)) then
				GuiService.SelectedObject = button
			end
		end
	end

	local runConfirm = false
	local runButton, runText
	refreshMoves = function()
		for _, c in movePanel:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if snap.over then
			return
		end
		local me, foe = active("player"), active("enemy")
		local canAct = not busy and not auto
		for i, move in ipairs(Battle.MovesFor(me.species)) do
			moveCard(i, move, me, foe, canAct)
		end
		-- interrupteur Auto
		local autoButton = new("TextButton", {
			Size = portrait and UDim2.fromOffset(cardWidth, cardHeight) or (phone and UDim2.fromOffset(m.autoW, m.moveH) or UDim2.fromOffset(120, 96)),
			BackgroundColor3 = C.white,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = 50,
			Parent = movePanel,
		}, {
			corner(16),
			outline(4, D.edge),
			UI.gradient(auto and D.limeTop or Color3.fromRGB(190, 130, 255), auto and D.limeBottom or Color3.fromRGB(120, 60, 215)),
		})
		UI.stripes(autoButton, 16)
		label({ Position = UDim2.fromOffset(0, compact and 6 or 10), Size = UDim2.new(1, 0, 0, compact and 28 or 40), Text = "🤖", TextScaled = true, Parent = autoButton })
		UI.pill({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, compact and -5 or -10),
			Size = compact and UDim2.fromOffset(58, 22) or UDim2.fromOffset(96, 28),
			Text = auto and (compact and "ON" or "AUTO ON") or "AUTO",
			TextSize = compact and m.text.auto or 16,
			Color = D.edge,
			Transparency = 0.3,
			StrokeThickness = 2,
			Parent = autoButton,
		})
		UI.bounce(autoButton)
		autoButton.Activated:Connect(function()
			auto = not auto
			refreshMoves()
			if auto then
				doMove(Battle.BestMove(active("player"), active("enemy")).id)
			end
		end)
		if runButton then
			runButton.BackgroundTransparency = busy and 0.4 or 0
		end
	end

	-- Bouton de fuite : gros bouton rouge en bas de l'écran, à confirmer
	runButton, runText = UI.bigButton(root, {
		text = "🏃 RUN",
		top = Color3.fromRGB(255, 110, 100),
		bottom = Color3.fromRGB(205, 40, 45),
		onClick = function()
			if busy or closing then
				return
			end
			if not runConfirm then
				runConfirm = true
				runText.Text = "SURE?"
				task.delay(3, function()
					if runConfirm and not closing then
						runConfirm = false
						runText.Text = "🏃 RUN"
					end
				end)
				return
			end
			opts.forfeit()
			close(false, { forfeit = true })
		end,
	})

	adapt(function()
		runButton.AnchorPoint = compact and Vector2.zero or Vector2.new(1, 1)
		runButton.Position = compact and UDim2.fromOffset(m.run.x, m.run.y) or UDim2.new(1, -18, 1, -16)
		runButton.Size = compact and UDim2.fromOffset(m.run.w, m.run.h) or UDim2.fromOffset(150, 64)
		runText.TextSize = compact and m.text.run or 24
	end)

	-- écran tourné ou autre appareil : on replace tout, sans reconstruire le combat
	local function relayout()
		if closing then
			return
		end
		measure()
		for _, fn in fitters do
			fn()
		end
		refreshMoves() -- les cartes de coup ont une autre taille
	end
	table.insert(layoutConns, UI.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
	table.insert(layoutConns, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(relayout))

	------------------------------------------------------------------
	-- Mise en place et boucle d'animation
	------------------------------------------------------------------
	buildView("player", active("player"))
	buildView("enemy", active("enemy"))
	applySnapshot(snap)
	Sfx.Wings(active("player").level)
	refreshMoves()
	log(stage.boss and "A boss appears! Choose your move." or "The battle begins! Choose your move.")
	versus()

	local last = os.clock()
	conn = RunService.PreRender:Connect(function()
		local t = os.clock()
		local dt = math.min(t - last, 0.1)
		last = t
		for _, view in views do
			poseView(view, t)
		end
		for i = #projectiles, 1, -1 do
			local p = projectiles[i]
			local u = (t - p.t0) / p.duration
			if u >= 1 then
				p.part:Destroy()
				table.remove(projectiles, i)
			else
				local pos = p.from:Lerp(p.to, u) + Vector3.new(0, math.sin(u * math.pi) * 1.5, 0)
				p.part.CFrame = CFrame.new(pos)
				p.part.Size = Vector3.one * (1.2 + 0.6 * math.sin(u * math.pi))
			end
		end
		skyRays.Rotation += dt * 4
		if resultRays then
			resultRays.Rotation += dt * 18
		end
		for _, c in clouds do
			c.x += c.speed * dt
			if c.x > 1.2 then
				c.x = -0.2
			end
			c.frame.Position = UDim2.fromScale(c.x, c.y)
		end
		-- anneaux des socles qui pulsent doucement
		local pulse = 0.2 + 0.15 * math.sin(t * 3)
		for _, ring in rings do
			ring.Transparency = pulse
		end
	end)
end

return Arena
