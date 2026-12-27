-- Dragon Haven : animation d'éclosion plein écran (client, purement visuelle).
-- Hatch.Play(species) est appelé après la réussite de l'action serveur "placeEgg" :
-- l'œuf tremble, se fissure, flash, la coquille s'ouvre et le dragon apparaît avec son nom.
-- (avec sons : craquements à chaque secousse, scintillement à l'ouverture, jingle à la révélation)
-- Rien n'est envoyé au serveur ici : l'éclosion elle-même est déjà validée côté serveur.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local EggEffects = require(Shared:WaitForChild("EggEffects"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local new, C = UI.new, UI.C

local Hatch = {}

local current -- animation en cours (une seule à la fois)

local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function backOut(x)
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

local function setTransparency(inst, a)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = math.max(d.Transparency, a)
		end
	end
	if inst:IsA("BasePart") then
		inst.Transparency = a
	end
end

-- Secousses : rafales de plus en plus fortes avant l'ouverture (début, durée, amplitude en degrés)
local BURSTS = { { 0.5, 0.45, 5 }, { 1.25, 0.5, 8 }, { 1.95, 0.6, 12 } }
local OPEN_AT = 2.65
local CRACK_AT = 1.25

local function shakeAngle(t)
	for _, b in BURSTS do
		local u = (t - b[1]) / b[2]
		if u >= 0 and u <= 1 then
			return math.rad(b[3]) * math.sin(u * math.pi) * math.sin(t * 38)
		end
	end
	return 0
end

-- onDone (facultatif) : appelé à la fermeture, sauf si une autre éclosion remplace celle-ci
function Hatch.Play(species, onDone)
	local def = Config.Dragons[species]
	if not def then
		return
	end
	if current then
		current(true)
	end

	local kind = Config.EggKind(species)
	if not EggEffects.Styles[kind] then -- œuf d'hybride pas encore dans la place : celui de l'élément
		kind = Config.ElementEggKind(species)
	end
	local accent = EggEffects.CrackColor(kind)
	local rarity = Config.Rarities[def.rarity]

	------------------------------------------------------------------
	-- Interface
	------------------------------------------------------------------
	local gui = new("ScreenGui", {
		Name = "DH_Hatch",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local dim = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(12, 10, 30),
		BackgroundTransparency = 1,
		Active = true, -- bloque les clics vers le monde pendant l'animation
		Parent = gui,
	})
	tween(dim, 0.35, { BackgroundTransparency = 0.15 })

	-- Rayons tournants derrière l'œuf (style simulateur), révélés à l'ouverture
	local rays = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(1.1, 1.1),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local rayParts = {}
	for i = 1, 12 do
		local r = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.07, 1),
			Rotation = i * 15,
			BackgroundColor3 = accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = rays,
		}, {
			new("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
		table.insert(rayParts, r)
	end

	local stage = new("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.62, 0.62),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 175),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.6, -1, 0.8),
		Parent = gui,
	})
	local stageScale = new("UIScale", { Scale = 0.3, Parent = stage })
	tween(stageScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local world = new("WorldModel", { Parent = stage })
	local camera = new("Camera", { FieldOfView = 35, Parent = stage })
	stage.CurrentCamera = camera

	local flash = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = gui,
	})

	------------------------------------------------------------------
	-- Scène : œuf au centre, dragon prêt (caché) posé au même sol
	------------------------------------------------------------------
	local egg = DragonBuilder.BuildEgg(species)
	egg:PivotTo(CFrame.identity)
	egg.Parent = world
	local _, eggSize = egg:GetBoundingBox()
	local floorY = -eggSize.Y / 2

	local dragon = DragonBuilder.Build(species, 1)
	dragon:PivotTo(CFrame.identity)
	local dcf, dsize = dragon:GetBoundingBox()
	local dragonBase = dragon:GetScale()
	-- pivot du dragon tel que le bas de sa boîte soit au niveau du bas de l'œuf
	local dragonPivot = CFrame.new(-dcf.Position.X, floorY + dsize.Y / 2 - dcf.Position.Y, -dcf.Position.Z)
	local DRAGON_YAW = CFrame.Angles(0, math.rad(-25), 0)

	-- Cadrage : de face (côté -Z, où regardent l'œuf et le dragon). Serré sur l'œuf pendant
	-- les secousses, puis on recule à l'ouverture pour montrer le dragon en entier.
	local function frame(h)
		local targetY = floorY + h / 2
		local dist = (h / 2) / math.tan(math.rad(camera.FieldOfView / 2)) * 1.25
		return CFrame.lookAt(Vector3.new(0, targetY + h * 0.12, -dist), Vector3.new(0, targetY, 0))
	end
	local eggCam = frame(eggSize.Y * 1.3)
	local wideCam = frame(math.max(eggSize.Y * 1.3, dsize.Y, math.max(dsize.X, dsize.Z) * 0.9))
	camera.CFrame = eggCam

	------------------------------------------------------------------
	-- Confettis (cadres UI)
	------------------------------------------------------------------
	local confetti = {}
	local function burst()
		local colors = { accent, rarity.color, C.white, C.gold }
		for i = 1, 36 do
			local s = math.random(8, 16)
			local f = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(s, s * 0.6),
				BackgroundColor3 = colors[(i % #colors) + 1],
				BorderSizePixel = 0,
				ZIndex = 4,
				Parent = gui,
			})
			local a = math.random() * math.pi * 2
			local v = 0.35 + math.random() * 0.55
			table.insert(confetti, {
				f = f,
				x = 0.5,
				y = 0.45,
				vx = math.cos(a) * v * 0.6,
				vy = math.sin(a) * v - 0.35,
				spin = math.random(-400, 400),
			})
		end
	end

	------------------------------------------------------------------
	-- Texte final
	------------------------------------------------------------------
	local title = UI.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.79),
		Size = UDim2.fromScale(0.8, 0.09),
		Text = def.name .. " hatched!",
		Font = UI.TITLE_FONT,
		TextScaled = true,
		Stroke = 4,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})
	local titleScale = new("UIScale", { Scale = 0.2, Parent = title })
	local sub = UI.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.86),
		Size = UDim2.fromScale(0.6, 0.045),
		Text = rarity.name,
		TextColor3 = rarity.color,
		TextScaled = true,
		Stroke = 3,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})
	local okHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.93),
		Size = UDim2.fromOffset(170, 50),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})

	------------------------------------------------------------------
	-- Boucle d'animation
	------------------------------------------------------------------
	local t0 = os.clock()
	local last = t0
	local cracked, opened, revealed, closing = false, false, false, false
	local nextBurst = 1 -- prochaine rafale de secousses (son de craquement à chaque rafale)
	local top, bottom
	local top0, bottom0 = CFrame.identity, CFrame.identity
	local conn

	local function close(replaced)
		if closing then
			return
		end
		closing = true
		if current == close then
			current = nil
		end
		tween(dim, 0.3, { BackgroundTransparency = 1 })
		tween(stageScale, 0.3, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, r in rayParts do
			tween(r, 0.25, { BackgroundTransparency = 1 })
		end
		title.Visible, sub.Visible, okHolder.Visible = false, false, false
		task.delay(0.35, function()
			if conn then
				conn:Disconnect()
			end
			gui:Destroy()
			if onDone and not replaced then
				onDone()
			end
		end)
	end
	current = close

	UI.makeButton(okHolder, { text = "Awesome!", size = UDim2.fromScale(1, 1), textSize = 24, onClick = function()
		close()
	end })

	conn = RunService.PreRender:Connect(function()
		local now = os.clock()
		local t, dt = now - t0, math.min(now - last, 0.1)
		last = now

		if not opened then
			-- l'œuf bascule autour de sa base
			if BURSTS[nextBurst] and t >= BURSTS[nextBurst][1] then
				Sfx.Play("crack", 0.9 + 0.12 * (nextBurst - 1)) -- de plus en plus aigu
				nextBurst += 1
			end
			local a = shakeAngle(t)
			local hop = (t > BURSTS[3][1]) and math.abs(math.sin(t * 19)) * 0.08 or 0
			egg:PivotTo(CFrame.new(0, floorY + hop, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, -floorY, 0))
			if not cracked and t >= CRACK_AT then
				cracked = true
				EggEffects.AddCracks(egg, kind)
			end
			if t >= OPEN_AT then
				opened = true
				Sfx.Play("crack", 1.25)
				Sfx.Play("twinkle")
				flash.BackgroundTransparency = 0
				tween(flash, 0.7, { BackgroundTransparency = 1 })
				egg:PivotTo(CFrame.identity)
				top, bottom = EggEffects.BuildHalves(egg)
				egg:Destroy()
				if top then
					top0 = top.CFrame
					top.Parent = world
				end
				if bottom then
					bottom0 = bottom.CFrame
					bottom.Parent = world
				end
				dragon:ScaleTo(dragonBase * 0.3)
				dragon:PivotTo(dragonPivot * DRAGON_YAW)
				dragon.Parent = world
				for _, r in rayParts do
					tween(r, 0.5, { BackgroundTransparency = 0.15 })
				end
				burst()
			end
		else
			local u = t - OPEN_AT
			camera.CFrame = eggCam:Lerp(wideCam, 1 - (1 - math.clamp(u / 0.5, 0, 1)) ^ 2)
			-- coquilles : le haut s'envole en tournant, le bas retombe, puis elles s'effacent
			local fade = math.clamp((u - 0.5) / 0.5, 0, 1)
			local h = math.min(u, 1)
			if top then
				-- tourne autour de son propre centre en gardant l'orientation d'origine du kit
				local p = top0.Position + Vector3.new(0.6 * h, 2.4 * h - 1.2 * h * h, 0.3 * h)
				top.CFrame = CFrame.new(p) * CFrame.Angles(0.5 * h, 0, -1.6 * h) * top0.Rotation
				top.Transparency = fade
			end
			if bottom then
				local p = bottom0.Position + Vector3.new(0, -0.6 * h * h, 0)
				bottom.CFrame = CFrame.new(p) * CFrame.Angles(0, 0, 0.25 * h) * bottom0.Rotation
				bottom.Transparency = fade
			end
			if fade >= 1 and top then
				top:Destroy()
				if bottom then
					bottom:Destroy()
				end
				top, bottom = nil, nil
			end

			-- le dragon grandit puis flotte doucement
			local g = math.clamp(u / 0.6, 0, 1)
			dragon:ScaleTo(dragonBase * (0.3 + 0.7 * backOut(g)))
			local bob = u > 0.6 and math.sin((u - 0.6) * 2.4) * 0.12 or 0
			local sway = u > 0.6 and math.sin((u - 0.6) * 1.1) * math.rad(10) or 0
			dragon:PivotTo(dragonPivot * CFrame.new(0, bob, 0) * DRAGON_YAW * CFrame.Angles(0, sway, 0))

			if not revealed and u >= 0.55 then
				revealed = true
				Sfx.Play("fanfare")
				title.Visible, sub.Visible, okHolder.Visible = true, true, true
				tween(titleScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			if u >= 7 then
				close()
			end
		end

		rays.Rotation += dt * 20
		for i = #confetti, 1, -1 do
			local c = confetti[i]
			c.vy += 1.1 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.f.Position = UDim2.fromScale(c.x, c.y)
			c.f.Rotation += c.spin * dt
			if c.y > 1.1 then
				c.f:Destroy()
				table.remove(confetti, i)
			end
		end
	end)
end

----------------------------------------------------------------------
-- Évolution : le dragon passe au stade suivant (Baby → Juvenile → Adult).
-- Appelé par le client après la réussite de l'action serveur "feed" ; purement visuel.
----------------------------------------------------------------------
function Hatch.Evolve(species, level, displayName, onDone)
	local def = Config.Dragons[species]
	if not def then
		return
	end
	if current then
		current(true)
	end
	local stageDef = Config.Stage(level)
	local accent = (Config.DragonColors(species))
	local rarity = Config.Rarities[def.rarity]

	local gui = new("ScreenGui", {
		Name = "DH_Evolve",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local dim = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(12, 10, 30),
		BackgroundTransparency = 1,
		Active = true,
		Parent = gui,
	})
	tween(dim, 0.35, { BackgroundTransparency = 0.15 })
	local rays = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(1.1, 1.1),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local rayParts = {}
	for i = 1, 12 do
		table.insert(rayParts, new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.07, 1),
			Rotation = i * 15,
			BackgroundColor3 = accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = rays,
		}, {
			new("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		}))
	end
	local stage = new("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.62, 0.62),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 175),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.6, -1, 0.8),
		Parent = gui,
	})
	local stageScale = new("UIScale", { Scale = 0.3, Parent = stage })
	tween(stageScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local world = new("WorldModel", { Parent = stage })
	local camera = new("Camera", { FieldOfView = 35, Parent = stage })
	stage.CurrentCamera = camera
	local flash = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = gui,
	})

	-- Ancien et nouveau modèle, centrés sur l'origine ; cadrage assez large pour le plus grand
	local function centered(model)
		model:PivotTo(CFrame.identity)
		local cf = model:GetBoundingBox()
		local pivot = CFrame.new(-cf.Position)
		model:PivotTo(pivot)
		return pivot
	end
	local before = DragonBuilder.Build(species, math.max(1, level - 1))
	local after = DragonBuilder.Build(species, level)
	local beforePivot, afterPivot = centered(before), centered(after)
	local _, size = after:GetBoundingBox()
	local fit = math.max(size.X, size.Y, size.Z)
	local dist = (fit / 2) / math.tan(math.rad(camera.FieldOfView / 2)) * 1.35
	camera.CFrame = CFrame.lookAt(Vector3.new(0, fit * 0.15, -dist), Vector3.zero)
	before.Parent = world

	local originals = {}
	for _, p in before:GetDescendants() do
		if p:IsA("BasePart") then
			originals[p] = p.Color
		end
	end

	local title = UI.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.79),
		Size = UDim2.fromScale(0.85, 0.08),
		Text = displayName .. " grew into " .. Config.WithArticle(stageDef.name) .. "!",
		Font = UI.TITLE_FONT,
		TextScaled = true,
		Stroke = 4,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})
	local titleScale = new("UIScale", { Scale = 0.2, Parent = title })
	local sub = UI.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.86),
		Size = UDim2.fromScale(0.6, 0.045),
		Text = "Level " .. level .. " · " .. rarity.name .. " " .. def.name,
		TextColor3 = rarity.color,
		TextScaled = true,
		Stroke = 3,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})
	local okHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.93),
		Size = UDim2.fromOffset(170, 50),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = false,
		Parent = gui,
	})

	local confetti = {}
	local function burst()
		local colors = { accent, rarity.color, C.white, C.gold }
		for i = 1, 30 do
			local s = math.random(8, 16)
			local f = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(s, s * 0.6),
				BackgroundColor3 = colors[(i % #colors) + 1],
				BorderSizePixel = 0,
				ZIndex = 4,
				Parent = gui,
			})
			local a = math.random() * math.pi * 2
			local v = 0.35 + math.random() * 0.55
			table.insert(confetti, { f = f, x = 0.5, y = 0.45, vx = math.cos(a) * v * 0.6, vy = math.sin(a) * v - 0.35, spin = math.random(-400, 400) })
		end
	end

	local SWAP_AT = 2.1
	local t0, last = os.clock(), os.clock()
	local swapped, revealed, closing = false, false, false
	local afterBase = after:GetScale()
	local conn
	local function close(replaced)
		if closing then
			return
		end
		closing = true
		if current == close then
			current = nil
		end
		tween(dim, 0.3, { BackgroundTransparency = 1 })
		tween(stageScale, 0.3, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, r in rayParts do
			tween(r, 0.25, { BackgroundTransparency = 1 })
		end
		title.Visible, sub.Visible, okHolder.Visible = false, false, false
		task.delay(0.35, function()
			if conn then
				conn:Disconnect()
			end
			gui:Destroy()
			if onDone and not replaced then
				onDone()
			end
		end)
	end
	current = close
	UI.makeButton(okHolder, { text = "Awesome!", size = UDim2.fromScale(1, 1), textSize = 24, onClick = function()
		close()
	end })

	conn = RunService.PreRender:Connect(function()
		local now = os.clock()
		local t, dt = now - t0, math.min(now - last, 0.1)
		last = now
		if not swapped then
			-- l'ancien stade tourne de plus en plus vite et clignote en blanc
			local u = math.clamp(t / SWAP_AT, 0, 1)
			local spin = t * (1 + 6 * u * u)
			before:PivotTo(beforePivot * CFrame.Angles(0, spin, 0))
			local pulse = (math.sin(t * (6 + 22 * u)) + 1) / 2 * u
			for p, c in originals do
				p.Color = c:Lerp(Color3.new(1, 1, 1), pulse)
			end
			if t >= SWAP_AT then
				swapped = true
				Sfx.Play("twinkle", 1.1)
				flash.BackgroundTransparency = 0
				tween(flash, 0.8, { BackgroundTransparency = 1 })
				before:Destroy()
				after.Parent = world
				for _, r in rayParts do
					tween(r, 0.5, { BackgroundTransparency = 0.15 })
				end
				burst()
			end
		else
			local u = t - SWAP_AT
			local g = math.clamp(u / 0.6, 0, 1)
			after:ScaleTo(afterBase * (0.6 + 0.4 * backOut(g)))
			after:PivotTo(afterPivot * CFrame.Angles(0, math.rad(-25) + math.sin(u * 1.1) * math.rad(12), 0))
			if not revealed and u >= 0.5 then
				revealed = true
				Sfx.Play("fanfare")
				title.Visible, sub.Visible, okHolder.Visible = true, true, true
				tween(titleScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			if u >= 7 then
				close()
			end
		end
		rays.Rotation += dt * 20
		for i = #confetti, 1, -1 do
			local c = confetti[i]
			c.vy += 1.1 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.f.Position = UDim2.fromScale(c.x, c.y)
			c.f.Rotation += c.spin * dt
			if c.y > 1.1 then
				c.f:Destroy()
				table.remove(confetti, i)
			end
		end
	end)
end

-- Une éclosion ou une évolution est à l'écran
function Hatch.IsActive()
	return current ~= nil
end

return Hatch
