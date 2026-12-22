--!strict
-- Dragon Haven : effets du sanctuaire de croisement, côté client uniquement (purement visuels).
--  * runes, bassin et rayons d'énergie selon l'état du croisement (attribut BreedReadyAt du bâtiment) :
--    au repos (runes faibles), en cours (elles pulsent, énergie entre les parents et l'œuf), prêt (doré) ;
--  * dragons parents posés sur leur socle (tag DH_SanctuaryDragon) : respiration, tête, queue ;
--  * PlayStart : courte scène au lancement (les parents arrivent, l'énergie monte, l'œuf apparaît) ;
--  * Reveal : carte de l'œuf récolté. Les deux se passent d'un clic, d'un appui ou du bouton A.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config")) :: any
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder")) :: any
local DragonRig = require(Shared:WaitForChild("DragonRig"))
local SanctuaryBuilder = require(Shared:WaitForChild("SanctuaryBuilder")) :: any
local UI = require(script.Parent:WaitForChild("UI")) :: any
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local SanctuaryFx = {}

local MAX_DISTANCE = 160 -- studs : au-delà, rien n'est animé
local GOLD = Color3.fromRGB(255, 205, 80)
local EGG: Vector3 = SanctuaryBuilder.EggSpot

----------------------------------------------------------------------
-- Runes et énergie
----------------------------------------------------------------------

type Rune = { part: BasePart, color: Color3, phase: number, pool: boolean }
type Entry = { runes: { Rune }, ready: boolean, beams: { Beam }, sparkles: ParticleEmitter?, state: string, boost: number }
local sanctuaries: { [Model]: Entry } = {}

local function attachment(part: BasePart, world: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.Name = "DH_Energy"
	a.CFrame = part.CFrame:ToObjectSpace(world)
	a.Parent = part
	return a
end

-- Rayons et étincelles, créés à la première image où le bâtiment est reçu (streaming)
local function setup(model: Model, entry: Entry)
	local floor = model.PrimaryPart :: BasePart
	local pivot = model:GetPivot()
	local egg = attachment(floor, pivot * CFrame.new(EGG))
	for i, spot in SanctuaryBuilder.Pads :: { Vector3 } do
		local beam = Instance.new("Beam")
		beam.Name = "DH_EnergyBeam"
		beam.Attachment0 = attachment(floor, pivot * CFrame.new(spot + Vector3.new(-math.sign(spot.X) * 2.4, 2.2, 0)) * CFrame.Angles(0, 0, math.pi / 2))
		beam.Attachment1 = egg
		beam.Color = ColorSequence.new(SanctuaryBuilder.PadColors[i], Color3.new(1, 1, 1))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.35, 0.1), NumberSequenceKeypoint.new(1, 0.4),
		})
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.CurveSize0 = 1.6
		beam.Segments = 10
		beam.Enabled = false
		beam.Parent = floor
		table.insert(entry.beams, beam)
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "DH_EggSparkles"
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1, 1.6)
	e.Speed = NumberRange.new(1, 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Enabled = false
	e.Parent = egg
	entry.sparkles = e
	entry.ready = true
end

-- Couleurs et effets fixes d'un état ; les pulsations sont faites à chaque image
local function applyState(entry: Entry, state: string)
	entry.state = state
	for _, r in entry.runes do
		r.part.Color = if state == "ready" then GOLD else r.color
	end
	for _, beam in entry.beams do
		beam.Enabled = state == "breeding"
	end
	local e = entry.sparkles
	if e then
		e.Color = ColorSequence.new(if state == "ready" then GOLD else Color3.fromRGB(190, 150, 255))
		e.Rate = if state == "ready" then 9 else 6
		e.Enabled = state ~= "idle"
	end
end

local function addRune(entry: Entry, d: Instance)
	if d:IsA("BasePart") and (string.sub(d.Name, 1, 4) == "Rune" or d.Name == "Pool" or string.sub(d.Name, 1, 7) == "Channel") then
		local side = string.match(d.Name, "%d$")
		table.insert(entry.runes, { part = d, color = d.Color, phase = if side == "2" then math.pi else 0, pool = d.Name == "Pool" })
		if entry.state == "ready" then
			d.Color = GOLD
		end
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or sanctuaries[inst] then
		return
	end
	local entry: Entry = { runes = {}, ready = false, beams = {}, sparkles = nil, state = "", boost = 0 }
	sanctuaries[inst] = entry
	for _, d in inst:GetDescendants() do
		addRune(entry, d)
	end
	inst.DescendantAdded:Connect(function(d) -- pièces reçues plus tard (streaming)
		addRune(entry, d)
	end)
	inst.DescendantRemoving:Connect(function(d)
		for i, r in entry.runes do
			if r.part == d then
				r.part.Color = r.color -- couleur de repos, si la pièce revient avec le streaming
				table.remove(entry.runes, i)
				break
			end
		end
		if inst.PrimaryPart == nil or d == inst.PrimaryPart then
			entry.ready, entry.beams, entry.sparkles = false, {}, nil
		end
	end)
end
for _, inst in CollectionService:GetTagged("DH_Sanctuary") do
	add(inst)
end
CollectionService:GetInstanceAddedSignal("DH_Sanctuary"):Connect(add)
CollectionService:GetInstanceRemovedSignal("DH_Sanctuary"):Connect(function(inst)
	sanctuaries[inst :: Model] = nil
end)

----------------------------------------------------------------------
-- Dragons parents
----------------------------------------------------------------------

type Parent = { base: CFrame, rig: DragonRig.Rig?, pose: CFrame?, flying: boolean }
local parents: { [Model]: Parent } = {}

local function addParent(inst: Instance)
	if inst:IsA("Model") then
		parents[inst] = { base = inst:GetPivot(), rig = DragonRig.Prepare(inst), pose = nil, flying = false }
	end
end
for _, inst in CollectionService:GetTagged("DH_SanctuaryDragon") do
	addParent(inst)
end
CollectionService:GetInstanceAddedSignal("DH_SanctuaryDragon"):Connect(addParent)
CollectionService:GetInstanceRemovedSignal("DH_SanctuaryDragon"):Connect(function(inst)
	parents[inst :: Model] = nil
end)

RunService.PreRender:Connect(function()
	local t = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	for model, entry in sanctuaries do
		local floor = model.PrimaryPart
		if not floor or (floor.Position - camPos).Magnitude > MAX_DISTANCE then
			continue
		end
		if not entry.ready then
			setup(model, entry)
			entry.state = ""
		end
		local readyAt = model:GetAttribute("BreedReadyAt")
		local state = if type(readyAt) ~= "number" then "idle" elseif readyAt > serverNow then "breeding" else "ready"
		if state ~= entry.state then
			applyState(entry, state)
		end
		for _, r in entry.runes do
			local dim = if state == "idle" then 0.5 + 0.1 * math.sin(t * 1.2 + r.phase)
				elseif state == "ready" then 0.12 + 0.12 * math.sin(t * 2.4)
				else 0.3 + 0.28 * math.sin(t * 3.2 + r.phase)
			r.part.Transparency = math.clamp(dim - entry.boost + (if r.pool then 0.1 else 0), 0, 1)
		end
		for i, beam in entry.beams do
			local w = 0.9 + 0.3 * math.sin(t * 5 + i * math.pi) + entry.boost * 1.4
			beam.Width0, beam.Width1 = w, w * 0.5
			beam.CurveSize0 = 1.6 + 0.8 * math.sin(t * 2.1 + i)
		end
	end
	for model, info in parents do
		local base = info.pose or info.base
		if (base.Position - camPos).Magnitude < MAX_DISTANCE then
			if info.rig then
				DragonRig.Pose(info.rig, base, t, if info.flying then "fly" else "idle")
			elseif info.pose then
				model:PivotTo(base)
			end
		end
	end
end)

----------------------------------------------------------------------
-- Scènes
----------------------------------------------------------------------

local function myPlot(): Model?
	local root = workspace:FindFirstChild("DragonHaven")
	local plots = root and root:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
			return plot :: Model
		end
	end
	return nil
end

-- Surface plein écran qui passe la scène (souris, doigt, ou bouton A d'une manette)
local function skipLayer(text: string, dim: number, onSkip: () -> ()): ScreenGui
	local gui = UI.new("ScreenGui", {
		Name = "DH_SanctuaryScene", DisplayOrder = 45, IgnoreGuiInset = true, ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local button = UI.new("TextButton", {
		Name = "Skip", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 10, 30), BackgroundTransparency = dim,
		AutoButtonColor = false, Text = "", SelectionImageObject = UI.new("Frame", { BackgroundTransparency = 1 }), Parent = gui,
	})
	UI.label({
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.fromOffset(320, 30),
		Text = text, TextSize = 20, Stroke = 2, ZIndex = 5, Parent = gui,
	})
	button.Activated:Connect(onSkip)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end
	return gui
end

local playing = false

-- Scène de lancement (~4 s). onDone est toujours appelé, même si la scène ne peut pas être jouée.
function SanctuaryFx.PlayStart(onDone: () -> ())
	local plot = myPlot()
	local holder = plot and plot:FindFirstChild("Sanctuary")
	local building = holder and holder:FindFirstChild("SanctuaryBuilding") :: Model?
	local camera = workspace.CurrentCamera
	if playing or not plot or not building or not building.PrimaryPart or not camera or GuiService.ReducedMotionEnabled then
		onDone()
		return
	end
	playing = true

	-- parents et œuf viennent d'être créés par le serveur : on leur laisse le temps d'arriver
	local egg: Model? = nil
	local actors: { Parent } = {}
	local deadline = os.clock() + 1.5
	repeat
		local dyn = plot:FindFirstChild("Dynamic")
		egg = dyn and dyn:FindFirstChild("SanctuaryEgg") :: Model?
		table.clear(actors)
		for model, info in parents do
			if dyn and model:IsDescendantOf(dyn) then
				table.insert(actors, info)
			end
		end
		if egg and #actors == 2 then
			break
		end
		task.wait()
	until os.clock() > deadline
	if not egg or #actors < 2 then
		playing = false
		onDone()
		return
	end

	local eggModel = egg :: Model
	local eggScale = eggModel:GetScale()
	local origin = building:GetPivot()
	local entry = sanctuaries[building]
	local size = camera.ViewportSize
	-- recul suffisant pour voir les deux socles, même sur un téléphone en portrait
	local distance = math.max(22, 12.5 / (math.tan(math.rad(35)) * size.X / math.max(1, size.Y)))
	local oldType, oldFov, oldCFrame = camera.CameraType, camera.FieldOfView, camera.CFrame
	local shot = CFrame.lookAt((origin * CFrame.new(0, 4 + distance * 0.36, -distance)).Position, (origin * CFrame.new(0, 4.4, 0)).Position)

	local skipped = false
	local gui = skipLayer("Tap to skip", 1, function()
		skipped = true
	end)
	UI.gui.Enabled = false
	local prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 70

	local function hideEgg(hidden: boolean)
		for _, d in eggModel:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	hideEgg(true)
	-- le personnage est devant l'entrée : masqué (pour ce joueur) pendant la scène
	local function hideCharacter(hidden: boolean)
		local character = Players.LocalPlayer.Character
		for _, d in if character then character:GetDescendants() else {} do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end

	local start = os.clock()
	local twinkled, appeared = false, false
	while not skipped and eggModel.Parent do
		local t = os.clock() - start
		if t > 4.2 then
			break
		end
		hideCharacter(true)
		camera.CFrame = oldCFrame:Lerp(shot, TweenService:GetValue(math.clamp(t / 0.8, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut))
		-- 1. les parents arrivent en volant depuis les côtés
		local k = TweenService:GetValue(math.clamp(t / 1.7, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, a in actors do
			local localPos = origin:PointToObjectSpace(a.base.Position)
			local from = Vector3.new(math.sign(localPos.X) * 15, 11, 4)
			a.pose = if k < 1 then CFrame.new(origin:VectorToWorldSpace(from) * (1 - k)) * a.base else nil
			a.flying = k < 0.97
		end
		-- 2. l'énergie monte
		if entry then
			entry.boost = math.clamp((t - 1.6) / 1.2, 0, 1) * (if t > 3 then math.max(0, 1 - (t - 3) / 0.8) else 1) * 0.6
		end
		if t > 1.6 and not twinkled then
			twinkled = true
			Sfx.Play("twinkle")
		end
		-- 3. l'œuf apparaît
		if t > 2.8 then
			if not appeared then
				appeared = true
				hideEgg(false)
				if entry and entry.sparkles then
					entry.sparkles:Emit(28)
				end
			end
			eggModel:ScaleTo(eggScale * math.max(0.05, TweenService:GetValue(math.clamp((t - 2.8) / 0.5, 0, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out)))
		end
		RunService.PreRender:Wait()
	end

	-- remise en état, que la scène soit finie ou passée
	for _, a in actors do
		a.pose, a.flying = nil, false
	end
	hideCharacter(false)
	if entry then
		entry.boost = 0
	end
	if eggModel.Parent then
		hideEgg(false)
		eggModel:ScaleTo(eggScale)
	end
	gui:Destroy()
	camera.CameraType = oldType
	camera.FieldOfView = oldFov
	ProximityPromptService.Enabled = prompts
	UI.gui.Enabled = true
	playing = false
	onDone()
end

-- Carte de l'œuf récolté : modèle, nom, éléments, rareté. Se ferme d'un clic, ou seule après 5 s.
function SanctuaryFx.Reveal(species: string, isNew: boolean, onDone: () -> ())
	local def = Config.Dragons[species]
	if not def then
		onDone()
		return
	end
	local rarity = Config.Rarities[def.rarity]
	local closed = false
	local gui: ScreenGui
	local function close()
		if not closed then
			closed = true
			gui:Destroy()
			onDone()
		end
	end
	gui = skipLayer("Tap to continue", 0.35, close)
	local card = UI.new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(320, 350),
		BackgroundTransparency = 1, Interactable = false, Parent = gui,
	}, { UI.corner(22) })
	local c1, c2 = Config.DragonColors(species)
	UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = card },
		{ UI.corner(22), UI.gradient(c2:Lerp(UI.D.panel, 0.25), c1:Lerp(UI.D.panel, 0.6)) })
	UI.new("UIStroke", { Color = UI.D.gold, Thickness = 4, Parent = card })
	local rays = UI.rays(card, Color3.fromRGB(255, 250, 220), 10, 0.55)
	rays.Position = UDim2.fromScale(0.5, 0.42)
	local holder = UI.new("Frame", { Position = UDim2.fromOffset(50, 34), Size = UDim2.new(1, -100, 0, 200), BackgroundTransparency = 1, Parent = card })
	UI.viewport(holder, DragonBuilder.BuildEgg(species))
	UI.label({ Position = UDim2.fromOffset(10, 236), Size = UDim2.new(1, -20, 0, 40), Text = def.name .. " Egg", Font = UI.TITLE_FONT,
		TextScaled = true, TextColor3 = UI.D.gold, Stroke = 3, Parent = card })
	UI.label({ Position = UDim2.fromOffset(10, 278), Size = UDim2.new(1, -20, 0, 26), Text = Config.ElementEmojis(species) .. "  " .. rarity.name,
		TextSize = 21, TextColor3 = rarity.color, Stroke = 2, Parent = card })
	UI.label({ Position = UDim2.fromOffset(10, 308), Size = UDim2.new(1, -20, 0, 24), Text = "Sent to your hatchery 🥚", TextSize = 17, Stroke = 2, Parent = card })
	if isNew then
		local badge = UI.badge(card, "NEW DRAGON!", UI.RAINBOW, UDim2.fromOffset(160, 30))
		badge.Position = UDim2.new(0.5, 0, 0, 24)
	end
	local fit = math.clamp(math.min(gui.AbsoluteSize.Y / 480, gui.AbsoluteSize.X / 360), 0.6, 1)
	local scale = UI.new("UIScale", { Scale = fit * 0.5, Parent = card })
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	Sfx.Play("twinkle", 1.1)
	TweenService:Create(rays, TweenInfo.new(5, Enum.EasingStyle.Linear), { Rotation = 90 }):Play()
	task.delay(5, close)
end

return SanctuaryFx
