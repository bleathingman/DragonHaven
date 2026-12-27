-- Dragon Haven : thème et briques d'interface (style « simulateur » Roblox), partagés par les scripts client.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UI = {}

UI.FONT = Enum.Font.FredokaOne
UI.TITLE_FONT = Enum.Font.LuckiestGuy
local C = {
	outline = Color3.fromRGB(28, 28, 45),
	body = Color3.fromRGB(232, 238, 252),
	card = Color3.fromRGB(255, 255, 255),
	cardSelected = Color3.fromRGB(238, 222, 255),
	cardStroke = Color3.fromRGB(196, 204, 226),
	text = Color3.fromRGB(40, 42, 64),
	muted = Color3.fromRGB(190, 195, 225), -- texte discret sur fond sombre
	white = Color3.new(1, 1, 1),
	green = Color3.fromRGB(85, 205, 90),
	blue = Color3.fromRGB(60, 150, 255),
	red = Color3.fromRGB(240, 70, 70),
	gold = Color3.fromRGB(255, 190, 40),
	orange = Color3.fromRGB(255, 140, 50),
	purple = Color3.fromRGB(170, 95, 240),
	pink = Color3.fromRGB(255, 105, 170),
	brown = Color3.fromRGB(170, 120, 70),
	disabled = Color3.fromRGB(160, 165, 182),
}
UI.C = C
local TOAST_COLORS = { ok = C.green, err = C.red, level = C.purple, warn = C.orange }

function UI.new(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = UI.new

function UI.corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end

function UI.outline(thickness, color)
	return new("UIStroke", {
		Color = color or C.outline,
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Dégradé clair → foncé (effet « bouton 3D »)
function UI.shade()
	return new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185)),
	})
end

-- TextLabel avec la police du jeu ; props.Stroke = épaisseur du contour du texte
function UI.label(props)
	local stroke = props.Stroke
	props.Stroke = nil
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	props.Font = props.Font or UI.FONT
	props.TextColor3 = props.TextColor3 or C.white
	local lbl = new("TextLabel", props)
	if stroke then
		new("UIStroke", { Color = C.outline, Thickness = stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = lbl })
	end
	return lbl
end
local label = UI.label

-- Petit rebond au survol / au clic
function UI.bounce(button)
	local scale = new("UIScale", { Parent = button })
	local function to(value)
		TweenService:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		to(1.06)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.92)
	end)
	button.MouseButton1Up:Connect(function()
		to(1.06)
	end)
end

-- spec : text, color, enabled, onClick(button, textLabel), width, height, size, textSize, order
-- Style boutique : dégradé de la couleur (clair en haut), contour sombre, reflet en haut
function UI.makeButton(parent, spec)
	local enabled = spec.enabled ~= false
	local color = enabled and (spec.color or C.green) or C.disabled
	local button = new("TextButton", {
		Size = spec.size or UDim2.fromOffset(spec.width or 100, spec.height or 44),
		BackgroundColor3 = C.white,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = spec.order or 0,
		Parent = parent,
	}, {
		UI.corner(12),
		UI.outline(3, UI.D.edge),
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(color:Lerp(C.white, 0.22), color:Lerp(Color3.new(0, 0, 0), 0.12)),
		}),
	})
	new("Frame", {
		Position = UDim2.new(0, 5, 0, 3),
		Size = UDim2.new(1, -10, 0.3, 0),
		BackgroundColor3 = C.white,
		BackgroundTransparency = enabled and 0.75 or 0.88,
		BorderSizePixel = 0,
		Parent = button,
	}, { UI.corner(9) })
	local text = label({
		Size = UDim2.fromScale(1, 1),
		Text = spec.text,
		TextSize = spec.textSize or 18,
		TextWrapped = true,
		TextColor3 = enabled and C.white or Color3.fromRGB(235, 235, 240),
		Stroke = 2,
		Parent = button,
	})
	button:SetAttribute("Disabled", not enabled or nil)
	if enabled then
		UI.bounce(button)
	end
	button.Activated:Connect(function()
		if enabled and spec.onClick then
			Sfx.Play("click")
			spec.onClick(button, text)
		elseif not enabled and spec.why then
			UI.showToast(spec.why, "warn") -- bouton grisé : dire pourquoi
		end
	end)
	return button, text
end

-- Aperçu 3D d'un modèle dans un ViewportFrame ; wide : bâtiment large et plat, vu de plus haut et de plus loin
-- margin (facultatif) : recul de la caméra, pour un modèle large dans un cadre étroit
function UI.viewport(parent, model, wide, margin)
	local vf = new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 175),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -0.6),
		Parent = parent,
	})
	local camera = new("Camera", { FieldOfView = 40, Parent = vf })
	vf.CurrentCamera = camera
	local cf, size = model:GetBoundingBox()
	model.Parent = vf
	-- Vue de 3/4 avant, cadrée serrée sur la plus grande dimension du modèle
	local dist = (math.max(size.X, size.Y, size.Z) * (wide and 1.75 or 1.05) + 1) * (margin or 1)
	camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.75, wide and 0.75 or 0.4, -1).Unit * dist, cf.Position)
	return vf
end

----------------------------------------------------------------------
-- Style « boutique de simulateur » (idees/UI 2.png) : fenêtres bleu nuit, en-tête violet,
-- cartes en dégradé à rayures, pastilles sombres, badges en dégradé, gros boutons vert pomme.
----------------------------------------------------------------------

local D = {
	panel = Color3.fromRGB(30, 32, 52), -- fond des fenêtres
	tile = Color3.fromRGB(48, 50, 80), -- tuiles intérieures
	edge = Color3.fromRGB(14, 14, 24), -- contours
	headerTop = Color3.fromRGB(160, 100, 245),
	headerBottom = Color3.fromRGB(115, 60, 210),
	gold = Color3.fromRGB(255, 222, 50),
	limeTop = Color3.fromRGB(165, 245, 80),
	limeBottom = Color3.fromRGB(70, 200, 40),
}
UI.D = D

-- Dégradé vertical (haut → bas)
function UI.gradient(top, bottom, rotation)
	return new("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(top, bottom) })
end

-- Rayures diagonales claires par-dessus une carte (texture des cartes de boutique)
local STRIPES = (function()
	local kps = { NumberSequenceKeypoint.new(0, 1) }
	local n = 4
	for i = 0, n - 1 do
		local a = (i + 0.35) / n
		local b = (i + 0.65) / n
		table.insert(kps, NumberSequenceKeypoint.new(a, 1))
		table.insert(kps, NumberSequenceKeypoint.new(a + 0.001, 0.86))
		table.insert(kps, NumberSequenceKeypoint.new(b, 0.86))
		table.insert(kps, NumberSequenceKeypoint.new(b + 0.001, 1))
	end
	table.insert(kps, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(kps)
end)()
function UI.stripes(parent, radius)
	return new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = parent,
	}, { UI.corner(radius or 14), new("UIGradient", { Rotation = 35, Transparency = STRIPES }) })
end

-- Rayons de soleil tournants (à faire tourner par l'appelant via .Rotation) ; à mettre dans un
-- CanvasGroup pour qu'ils restent dans la carte
function UI.rays(parent, color, count, alpha)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.6, 1.6),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	count = count or 10
	for i = 1, count do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.09, 1),
			Rotation = i * 180 / count,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = holder,
		}, {
			new("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, alpha or 0.7),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	return holder
end

-- Pastille sombre avec texte (titres de section, minuteurs, « Lv 5 »)
function UI.pill(props)
	local text = props.Text
	props.Text = nil
	local frame = new("Frame", {
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Position = props.Position or UDim2.new(),
		Size = props.Size or UDim2.fromOffset(120, 30),
		BackgroundColor3 = props.Color or D.tile,
		BackgroundTransparency = props.Transparency or 0.15,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	}, { UI.corner(100), UI.outline(props.StrokeThickness or 3, D.edge) })
	local lbl = label({
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextSize = props.TextSize or 18,
		TextColor3 = props.TextColor3 or C.white,
		Font = props.Font,
		Stroke = 2,
		ZIndex = (props.ZIndex or 1) + 1,
		Parent = frame,
	})
	return frame, lbl
end

-- Badge en dégradé (« Good Value », « 78% OFF! ») ; colors : liste de 2 couleurs ou plus
function UI.badge(parent, text, colors, size)
	local keypoints = {}
	for i, c in ipairs(colors) do
		table.insert(keypoints, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), c))
	end
	local frame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = size or UDim2.fromOffset(150, 28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = parent,
	}, {
		UI.corner(100),
		UI.outline(3, D.edge),
		new("UIGradient", { Color = ColorSequence.new(keypoints) }),
	})
	label({ Size = UDim2.fromScale(1, 1), Text = text, TextSize = 16, Stroke = 2, ZIndex = 2, Parent = frame })
	return frame
end
UI.RAINBOW = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 190, 60),
	Color3.fromRGB(120, 230, 90),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(200, 110, 255),
}

-- Gros bouton vert pomme (ou d'une autre couleur : spec.top / spec.bottom)
function UI.bigButton(parent, spec)
	local enabled = spec.enabled ~= false
	local top = enabled and (spec.top or D.limeTop) or Color3.fromRGB(150, 150, 165)
	local bottom = enabled and (spec.bottom or D.limeBottom) or Color3.fromRGB(105, 105, 120)
	local button = new("TextButton", {
		AnchorPoint = spec.anchor or Vector2.zero,
		Position = spec.position or UDim2.new(),
		Size = spec.size or UDim2.fromOffset(200, 60),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = spec.order or 0,
		Parent = parent,
	}, { UI.corner(16), UI.outline(4, D.edge), UI.gradient(top, bottom) })
	-- reflet clair en haut du bouton
	new("Frame", {
		Position = UDim2.new(0, 6, 0, 4),
		Size = UDim2.new(1, -12, 0.32, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		Parent = button,
	}, { UI.corner(12) })
	local text = label({
		Size = UDim2.fromScale(1, 1),
		Text = spec.text,
		Font = spec.font or UI.FONT,
		TextSize = spec.textSize or 26,
		Stroke = 3,
		Parent = button,
	})
	button:SetAttribute("Disabled", not enabled or nil)
	if enabled then
		UI.bounce(button)
	end
	button.Activated:Connect(function()
		if enabled and spec.onClick then
			Sfx.Play("click")
			spec.onClick(button, text)
		end
	end)
	return button, text
end

function UI.fmtNum(n)
	if n == math.floor(n) then
		return tostring(n)
	end
	return string.format("%.1f", n)
end

function UI.fmtBig(n)
	n = math.floor(n)
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fk", n / 1e3)
	end
	return tostring(n)
end

----------------------------------------------------------------------
-- ScreenGui principal et notifications
----------------------------------------------------------------------

UI.gui = new("ScreenGui", {
	Name = "DragonHavenUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
})

local toastScale = new("UIScale", {})
local toast = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 66),
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = C.green,
	Visible = false,
	ZIndex = 20,
	Parent = UI.gui,
}, {
	UI.corner(14),
	UI.outline(3),
	UI.shade(),
	toastScale,
	new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
})
local toastText = label({
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	Text = "",
	TextSize = 21,
	Stroke = 2,
	ZIndex = 21,
	Parent = toast,
})
-- Place de la notification (Layout.toast) : sous la barre de voyage, ou en bas sur téléphone
function UI.placeToast(place)
	toast.AnchorPoint = Vector2.new(0.5, place.anchorY)
	toast.Position = UDim2.new(0.5, 0, 0, place.y)
end

-- Zone à toucher posée sur la notification, seulement quand elle mène quelque part
local toastAction
local toastEnd -- à prévenir quand la notification quitte l'écran : true si vue jusqu'au bout
local function endToast(seen)
	local done = toastEnd
	toastEnd = nil
	if done then
		done(seen)
	end
end
local toastHit = new("TextButton", {
	Position = UDim2.fromOffset(-18, 0),
	Size = UDim2.new(1, 36, 1, 0),
	BackgroundTransparency = 1,
	Selectable = false,
	Text = "",
	Visible = false,
	ZIndex = 22,
	Parent = toast,
})
toastHit.Activated:Connect(function()
	local action = toastAction
	toastAction = nil
	toastHit.Visible = false
	toast.Visible = false
	endToast(true)
	if action then
		action()
	end
end)

-- Une notification est à l'écran (un avis moins pressé attend son tour)
function UI.toastBusy()
	return toast.Visible
end

local toastId = 0
-- onClick (facultatif) : la notification se touche et reste un peu plus longtemps
-- onEnd(seen) (facultatif) : seen est faux si une autre notification l'a remplacée
function UI.showToast(message, kind, onClick, onEnd)
	endToast(false)
	toastEnd = onEnd
	if kind == "err" or kind == "warn" then -- refus : un son doux, au même endroit pour tous
		Sfx.Play("deny")
	end
	toastId += 1
	toastAction = onClick
	toastHit.Visible = onClick ~= nil
	local id = toastId
	toastText.Text = message
	toast.BackgroundColor3 = TOAST_COLORS[kind] or C.green
	-- message plus large que l'écran (téléphones) : sur plusieurs lignes, jamais réduit
	local width = TextService:GetTextSize(message, 21, UI.FONT, Vector2.new(4000, 46)).X + 36
	local room = UI.gui.AbsoluteSize.X - 24
	local wrap = width > room
	local height = 46
	if wrap then
		local lines = TextService:GetTextSize(message, 18, UI.FONT, Vector2.new(room - 36, 1000)).Y
		height = math.max(64, lines + 16)
	end
	-- largeur fixe quand elle se touche : la zone à toucher ne peut pas suivre une taille automatique
	local fixed = wrap or onClick ~= nil
	toast.AutomaticSize = fixed and Enum.AutomaticSize.None or Enum.AutomaticSize.X
	toast.Size = UDim2.fromOffset(fixed and math.min(width, room) or 0, height)
	toastText.AutomaticSize = fixed and Enum.AutomaticSize.None or Enum.AutomaticSize.X
	toastText.Size = fixed and UDim2.new(1, 0, 0, height) or UDim2.fromOffset(0, height)
	toastText.TextWrapped = wrap
	toastText.TextSize = wrap and 18 or 21
	toast.Visible = true
	toastScale.Scale = 0.6
	TweenService:Create(toastScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(onClick and 6 or 2.8, function()
		if toastId == id then
			toast.Visible = false
			endToast(true)
		end
	end)
end

return UI
