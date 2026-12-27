-- Dragon Haven : mode placement (construire ou déplacer un bâtiment sur la grille de l'île).
-- Le client affiche un aperçu et pré-vérifie la position avec le module Grid partagé ;
-- le serveur refait toutes les vérifications à la confirmation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("Grid"))
local BuildingBuilder = require(Shared:WaitForChild("BuildingBuilder"))
local UI = require(script.Parent:WaitForChild("UI"))

local player = Players.LocalPlayer
local C = UI.C
local new, label = UI.new, UI.label

local Placement = {}

local VALID_COLOR = Color3.fromRGB(80, 235, 110)
local INVALID_COLOR = Color3.fromRGB(245, 70, 70)

----------------------------------------------------------------------
-- Commandes (Input Action System)
----------------------------------------------------------------------

local inputs = new("Folder", { Name = "DH_Inputs", Parent = ReplicatedStorage })

local function action(context, name, actionType, keyCodes)
	local a = new("InputAction", { Name = name, Type = actionType, Parent = context })
	for _, keyCode in ipairs(keyCodes) do
		new("InputBinding", { Name = keyCode.Name, KeyCode = keyCode, Parent = a })
	end
	return a
end

-- Touches qui ne doivent pas déclencher autre chose pendant le placement (ex. A = saut à la manette)
local keysContext = new("InputContext", { Name = "PlacementKeys", Priority = 2000, Sink = true, Enabled = false, Parent = inputs })
local rotateAction = action(keysContext, "Rotate", Enum.InputActionType.Bool, { Enum.KeyCode.R, Enum.KeyCode.ButtonY })
local cancelAction = action(keysContext, "Cancel", Enum.InputActionType.Bool, { Enum.KeyCode.Q, Enum.KeyCode.ButtonB })
local padConfirmAction = action(keysContext, "ConfirmPad", Enum.InputActionType.Bool, { Enum.KeyCode.ButtonA })

-- Pointeur et clic : sans « Sink » pour ne pas bloquer la caméra ni les déplacements tactiles
local pointerContext = new("InputContext", { Name = "PlacementPointer", Priority = 2000, Sink = false, Enabled = false, Parent = inputs })
local pointerAction = action(pointerContext, "Pointer", Enum.InputActionType.ViewportPosition, { Enum.KeyCode.MousePosition, Enum.KeyCode.Touch })
local clickAction = action(pointerContext, "Click", Enum.InputActionType.Bool, { Enum.KeyCode.MouseLeftButton })

----------------------------------------------------------------------
-- Barre d'outils en bas de l'écran
----------------------------------------------------------------------

local bar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.fromOffset(420, 118),
	BackgroundColor3 = UI.D.panel,
	Visible = false,
	ZIndex = 10,
	Parent = UI.gui,
}, { UI.corner(18), UI.outline(4, UI.D.edge) })
-- écran étroit (téléphone en portrait) : la barre est réduite pour ne pas dépasser
local barScale = new("UIScale", { Parent = bar })
local barTitle = label({
	Position = UDim2.fromOffset(14, 6),
	Size = UDim2.new(1, -28, 0, 26),
	Text = "",
	TextSize = 20,
	TextColor3 = C.white,
	Stroke = 2,
	ZIndex = 11,
	Parent = bar,
})
local barHint = label({
	Position = UDim2.fromOffset(14, 30),
	Size = UDim2.new(1, -28, 0, 20),
	Text = "",
	TextSize = 15,
	TextColor3 = Color3.fromRGB(190, 195, 225),
	ZIndex = 11,
	Parent = bar,
})
local barButtons = new("Frame", {
	Position = UDim2.fromOffset(0, 56),
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	ZIndex = 11,
	Parent = bar,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

----------------------------------------------------------------------
-- Session de placement
----------------------------------------------------------------------

local session = nil

local function findMyPlot()
	local plots = workspace:FindFirstChild("DragonHaven") and workspace.DragonHaven:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot
		end
	end
	return nil
end

local function line(parent, cf, size)
	new("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
		Color = C.white,
		Transparency = 0.45,
		Size = size,
		CFrame = cf,
		Parent = parent,
	})
end

-- Quadrillage des terrains débloqués
local function buildGridLines(origin, data)
	local folder = new("Folder", { Name = "DH_PlacementGrid" })
	local cell = Config.GridCell
	for _, zone in ipairs(Config.Zones) do
		if Config.ZoneUnlocked(data, zone) then
			local w, d = (zone.x1 - zone.x0) * cell, (zone.z1 - zone.z0) * cell
			local cx, cz = (zone.x0 + zone.x1) / 2 * cell, (zone.z0 + zone.z1) / 2 * cell
			local y = (zone.y or 0) + 0.08
			for z = zone.z0, zone.z1 do
				line(folder, origin * CFrame.new(cx, y, z * cell), Vector3.new(w, 0.05, 0.15))
			end
			for x = zone.x0, zone.x1 do
				line(folder, origin * CFrame.new(x * cell, y, cz), Vector3.new(0.15, 0.05, d))
			end
		end
	end
	folder.Parent = workspace
	return folder
end

-- Masque localement le bâtiment d'origine pendant qu'on le déplace
local function setOriginalHidden(model, hidden)
	if not model then
		return
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hidden and 1 or 0
		elseif d:IsA("BillboardGui") then
			d.Enabled = not hidden
		end
	end
end

local function makeGhost(kind, element, level)
	local model = BuildingBuilder.Build(kind, element, level)
	model.Name = "DH_PlacementGhost"
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Transparency = math.max(d.Transparency, 0.35)
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
			d.Enabled = false -- le fantôme ne fait ni particules ni lumière
		end
	end
	local highlight = new("Highlight", {
		FillColor = VALID_COLOR,
		FillTransparency = 0.35,
		OutlineColor = C.white,
		OutlineTransparency = 0.2,
		DepthMode = Enum.HighlightDepthMode.Occluded,
		Parent = model,
	})
	model.Parent = workspace
	return model, highlight
end

local function updateHint()
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		barHint.Text = "Tap your island to choose a spot"
	elseif preferred == Enum.PreferredInput.Gamepad then
		barHint.Text = "Aim with the camera · A place · Y rotate · B cancel"
	else
		barHint.Text = "Click: place · R: rotate · Q: cancel"
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)

-- Position de l'écran visée : la souris ou le doigt, ou le centre de l'écran à la manette
local function screenTarget()
	local camera = workspace.CurrentCamera
	local center = camera.ViewportSize / 2
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		return center
	end
	local pos = pointerAction:GetState()
	if typeof(pos) ~= "Vector2" or pos.Magnitude < 1 then
		return center
	end
	return pos
end

-- Vrai si la souris est sur un élément de notre interface (on ne place pas à travers un bouton)
local function pointerOverUi(pos)
	local inset = GuiService:GetGuiInset()
	for _, obj in ipairs(player.PlayerGui:GetGuiObjectsAtPosition(pos.X - inset.X, pos.Y - inset.Y)) do
		if obj:IsDescendantOf(UI.gui) and obj.Visible and (obj:IsA("GuiButton") or obj.BackgroundTransparency < 1) then
			return true
		end
	end
	return false
end

local function evaluate(s)
	local data = s.getData()
	local ok, reason = Grid.CanPlace(data, s.kind, s.gx, s.gz, s.rot, s.buildingId)
	if ok and s.cost and data.gold < s.cost then
		ok, reason = false, "Not enough gold."
	end
	s.valid, s.reason = ok, reason
	s.highlight.FillColor = ok and VALID_COLOR or INVALID_COLOR
end

-- Point visé sur le plan horizontal à la hauteur h de l'île (repère de l'île), ou nil
local function planeHit(origin: CFrame, ray: Ray, h: number): Vector3?
	local up = origin.UpVector
	local denom = ray.Direction:Dot(up)
	if denom >= -1e-3 then
		return nil
	end
	local dist = (origin.Position + up * h - ray.Origin):Dot(up) / denom
	return origin:PointToObjectSpace(ray.Origin + ray.Direction * dist)
end

local function step(dt)
	local s = session
	if not s then
		return
	end
	local camera = workspace.CurrentCamera
	local pos = screenTarget()
	local ray = camera:ViewportPointToRay(pos.X, pos.Y)
	local localPoint = planeHit(s.origin, ray, 0)
	-- îles bonus plus hautes ou plus basses : on vise leur sol si le rayon y tombe
	for _, key in ipairs(Config.IslandOrder) do
		local h = Config.Islands[key].height or 0
		local p = h ~= 0 and planeHit(s.origin, ray, h)
		if p and Grid.HeightAt(math.floor(p.X / Config.GridCell), math.floor(p.Z / Config.GridCell)) == h then
			localPoint = p
			break
		end
	end
	if localPoint then
		local gx, gz = Grid.SnapPoint(s.kind, s.rot, localPoint)
		local limit = Config.GridLimit
		gx, gz = math.clamp(gx, -limit, limit), math.clamp(gz, -limit, limit)
		if gx ~= s.gx or gz ~= s.gz or s.dirty then
			s.gx, s.gz, s.dirty = gx, gz, false
			evaluate(s)
		end
	end
	local target = s.origin * Grid.LocalCFrame(s.kind, s.gx, s.gz, s.rot)
	s.current = s.current and s.current:Lerp(target, math.min(1, dt * 18)) or target
	s.ghost:PivotTo(s.current)
end

function Placement.IsActive()
	return session ~= nil
end

function Placement.Stop()
	local s = session
	if not s then
		return
	end
	session = nil
	for _, conn in ipairs(s.connections) do
		conn:Disconnect()
	end
	keysContext.Enabled = false
	pointerContext.Enabled = false
	s.ghost:Destroy()
	s.gridLines:Destroy()
	setOriginalHidden(s.original, false)
	bar.Visible = false
	for _, c in ipairs(barButtons:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if s.onStop then
		s.onStop()
	end
end

local function rotate()
	local s = session
	if s then
		s.rot = (s.rot + 1) % 4
		s.dirty = true
	end
end

local function confirm()
	local s = session
	if not s or s.busy then
		return
	end
	evaluate(s)
	if not s.valid then
		UI.showToast(s.reason or "You can't place it here.", "err")
		return
	end
	s.busy = true
	local ok = s.onConfirm(s.gx, s.gz, s.rot)
	s.busy = false
	if ok and session == s then
		Placement.Stop()
	end
end

-- opts : kind, element, level, title, cost (construction), buildingId + original (déplacement),
--        rot, getData() -> données du joueur, onConfirm(gx, gz, rot) -> bool, onStop()
function Placement.Start(opts)
	Placement.Stop()
	local plot = findMyPlot()
	local origin = plot and Grid.PlotOrigin(plot)
	if not origin then
		UI.showToast("Your island isn't ready yet.", "err")
		return
	end
	local ghost, highlight = makeGhost(opts.kind, opts.element, opts.level)
	local s = {
		kind = opts.kind,
		rot = opts.rot or 0,
		gx = 0,
		gz = 0,
		dirty = true,
		cost = opts.cost,
		buildingId = opts.buildingId,
		original = opts.original,
		getData = opts.getData,
		onConfirm = opts.onConfirm,
		onStop = opts.onStop,
		origin = origin,
		ghost = ghost,
		highlight = highlight,
		gridLines = buildGridLines(origin, opts.getData()),
		connections = {},
	}
	session = s
	setOriginalHidden(s.original, true)

	barTitle.Text = opts.title or ""
	updateHint()
	UI.makeButton(barButtons, { text = "🔄 Rotate", color = C.blue, width = 120, height = 48, textSize = 20, order = 1, onClick = rotate })
	UI.makeButton(barButtons, { text = "✅ Place", color = C.green, width = 120, height = 48, textSize = 20, order = 2, onClick = confirm })
	UI.makeButton(barButtons, { text = "Cancel", color = C.red, width = 120, height = 48, textSize = 20, order = 3, onClick = Placement.Stop })
	barScale.Scale = math.min(1, (UI.gui.AbsoluteSize.X - 16) / 420)
	bar.Visible = true

	keysContext.Enabled = true
	pointerContext.Enabled = true
	table.insert(s.connections, RunService.PreRender:Connect(step))
	table.insert(s.connections, rotateAction.Pressed:Connect(rotate))
	table.insert(s.connections, cancelAction.Pressed:Connect(Placement.Stop))
	table.insert(s.connections, padConfirmAction.Pressed:Connect(confirm))
	table.insert(s.connections, clickAction.Pressed:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return -- au tactile, on confirme avec le bouton « Placer »
		end
		local pos = pointerAction:GetState()
		if typeof(pos) == "Vector2" and not pointerOverUi(pos) then
			confirm()
		end
	end))
	step(0)
end

return Placement
