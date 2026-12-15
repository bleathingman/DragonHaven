-- Dragon Haven : thème et briques d'interface (style « simulateur » Roblox), partagés par les scripts client.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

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
	muted = Color3.fromRGB(112, 118, 145),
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
function UI.makeButton(parent, spec)
	local enabled = spec.enabled ~= false
	local button = new("TextButton", {
		Size = spec.size or UDim2.fromOffset(spec.width or 100, spec.height or 44),
		BackgroundColor3 = enabled and (spec.color or C.green) or C.disabled,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = spec.order or 0,
		Parent = parent,
	}, { UI.corner(12), UI.outline(3), UI.shade() })
	local text = label({
		Size = UDim2.fromScale(1, 1),
		Text = spec.text,
		TextSize = spec.textSize or 18,
		TextWrapped = true,
		TextColor3 = enabled and C.white or Color3.fromRGB(235, 235, 240),
		Stroke = 2,
		Parent = button,
	})
	if enabled then
		UI.bounce(button)
	end
	button.Activated:Connect(function()
		if enabled and spec.onClick then
			spec.onClick(button, text)
		end
	end)
	return button, text
end

-- Aperçu 3D d'un modèle (dragon, œuf) dans un ViewportFrame
function UI.viewport(parent, model)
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
	local dist = math.max(size.X, size.Y, size.Z) * 1.05 + 1
	camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.75, 0.4, -1).Unit * dist, cf.Position)
	return vf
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
local toastId = 0
function UI.showToast(message, kind)
	toastId += 1
	local id = toastId
	toastText.Text = message
	toast.BackgroundColor3 = TOAST_COLORS[kind] or C.green
	toast.Visible = true
	toastScale.Scale = 0.6
	TweenService:Create(toastScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2.8, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

return UI
