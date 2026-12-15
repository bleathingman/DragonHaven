--!strict
-- Dragon Haven : apparence des œufs importés de Blender (couleurs, matériaux, lumière, particules).
-- Chaque œuf est un Model dont les MeshParts portent les noms fixés dans tools/blender (Shell, Glow, Decor…).
-- EggEffects.Apply(model, kind) : applique le style de l'élément ; recréable sans doublon.
-- Les textures de particules sont celles livrées avec Roblox (rbxasset://), aucun ID d'asset inventé.
-- Le flottement au repos est fait côté client (src/client/EggIdle.luau, tag "DH_IdleEgg").

local EggEffects = {}

local TEX = {
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
}

local M = Enum.Material
local rgb = Color3.fromRGB

type Look = { [string]: { any } } -- partie -> { Material, Color, Transparency? }
type Fx = { [string]: any }
type Style = { look: Look, light: { any }?, fx: { Fx }, spin: number? }

-- Tailles des particules données pour un œuf de ~2 studs ; mises à l'échelle selon la taille réelle.
local STYLES: { [string]: Style } = {
	Ember = {
		-- v2 : coque volcanique cramoisie, magma, pointes d'obsidienne, deux ornements en flamme dorés
		look = { Shell = { M.Basalt, rgb(85, 18, 20) }, Glow = { M.Neon, rgb(255, 185, 50) }, LavaEdge = { M.Neon, rgb(255, 80, 10) },
			Spikes = { M.Glass, rgb(20, 15, 22) }, Flames = { M.Neon, rgb(255, 175, 45) } },
		light = { "Glow", rgb(255, 110, 30) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(255, 210, 90), rgb(255, 70, 20) }, size = { 0.13, 0 },
				rate = 10, life = { 1, 1.8 }, speed = { 0.6, 1.2 }, accel = Vector3.new(0, 0.7, 0), shape = "Sphere", light = 1 },
			{ part = "Flames", tex = TEX.fire, color = { rgb(255, 220, 90), rgb(255, 90, 20) }, size = { 0.18, 0.04 },
				transp = { 0.4, 1 }, rate = 8, life = { 0.35, 0.6 }, speed = { 0.3, 0.6 }, dir = "Top", light = 1 },
		},
	},
	-- Les 9 autres : V2 au niveau de l'Ember (tools/blender/make_<nom>_egg.py), noms de pièces identiques.
	Aqua = {
		look = { Shell = { M.SmoothPlastic, rgb(20, 70, 170) }, Glow = { M.Neon, rgb(90, 235, 255) },
			Crests = { M.SmoothPlastic, rgb(200, 240, 255) }, Pearls = { M.SmoothPlastic, rgb(240, 245, 255) } },
		light = { "Glow", rgb(110, 220, 255) },
		fx = {
			{ part = "Shell", tex = TEX.glow, color = { rgb(200, 245, 255) }, size = { 0.1, 0.14 }, transp = { 0.2, 0.7 },
				rate = 5, life = { 1.6, 2.4 }, speed = { 0.3, 0.6 }, accel = Vector3.new(0, 0.4, 0), shape = "Sphere", light = 0.4 },
		},
	},
	Verdant = {
		look = { Shell = { M.SmoothPlastic, rgb(60, 140, 45) }, Glow = { M.Neon, rgb(200, 255, 80) },
			Leaves = { M.SmoothPlastic, rgb(70, 170, 50) }, Flowers = { M.SmoothPlastic, rgb(255, 140, 190) } },
		light = { "Glow", rgb(190, 255, 110) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(250, 240, 120), rgb(170, 240, 110) }, size = { 0.09, 0.03 },
				rate = 5, life = { 2, 3 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, 0.15, 0), shape = "Sphere", light = 0.6 },
		},
	},
	Terra = {
		look = { Shell = { M.Sandstone, rgb(175, 130, 80) }, Core = { M.Slate, rgb(55, 35, 22) },
			Crystals = { M.Glass, rgb(255, 170, 40), 0.1 }, Pebbles = { M.Slate, rgb(125, 118, 110) } },
		light = { "Crystals", rgb(255, 170, 60) },
		fx = {
			{ part = "Pebbles", tex = TEX.smoke, color = { rgb(150, 120, 90) }, size = { 0.3, 0.6 }, transp = { 0.7, 1 },
				rate = 3, life = { 1.5, 2 }, speed = { 0.2, 0.4 }, dir = "Top", light = 0 },
			{ part = "Crystals", tex = TEX.sparkle, color = { rgb(255, 200, 90) }, size = { 0, 0.15, 0 },
				rate = 4, life = { 0.6, 1 }, speed = { 0, 0 }, light = 1 },
		},
	},
	Volt = {
		look = { Shell = { M.SmoothPlastic, rgb(25, 25, 80) }, Glow = { M.Neon, rgb(255, 225, 40) },
			Bolts = { M.Neon, rgb(255, 240, 120) }, Rivets = { M.Metal, rgb(205, 115, 55) } },
		light = { "Glow", rgb(255, 230, 90) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(255, 250, 170) }, size = { 0.12, 0 },
				rate = 16, life = { 0.15, 0.3 }, speed = { 1.5, 3 }, drag = 5, shape = "Sphere", light = 1 },
		},
	},
	Frost = {
		look = { Shell = { M.Ice, rgb(150, 205, 240) }, Glow = { M.Neon, rgb(200, 245, 255) },
			Snowflakes = { M.SmoothPlastic, rgb(245, 250, 255) }, Shards = { M.Glass, rgb(170, 235, 255), 0.15 } },
		light = { "Glow", rgb(170, 230, 255) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(255, 255, 255) }, size = { 0.07, 0.05 },
				rate = 6, life = { 2, 3 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, -0.4, 0), spread = 180, light = 0.3 },
			{ part = "Shards", tex = TEX.smoke, color = { rgb(215, 240, 255) }, size = { 0.4, 0.8 }, transp = { 0.75, 1 },
				rate = 3, life = { 2, 2.5 }, speed = { 0.1, 0.2 }, dir = "Top", light = 0 },
		},
	},
	Zephyr = {
		look = { Shell = { M.SmoothPlastic, rgb(110, 210, 180) }, Glow = { M.Neon, rgb(220, 255, 250) },
			Wisps = { M.Neon, rgb(235, 255, 255) }, Feathers = { M.SmoothPlastic, rgb(248, 250, 252) } },
		spin = 50,
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(235, 255, 250) }, size = { 0.08, 0 },
				rate = 10, life = { 1, 1.5 }, speed = { 0.8, 1.2 }, dir = "Top", spread = 30, shape = "Cylinder", light = 0.6 },
		},
	},
	Solstice = {
		look = { Shell = { M.SmoothPlastic, rgb(245, 235, 210) }, Glow = { M.Neon, rgb(255, 200, 70) },
			Rays = { M.Foil, rgb(255, 195, 70) }, Halo = { M.Neon, rgb(255, 225, 120) }, Gems = { M.Glass, rgb(255, 210, 100) } },
		light = { "Glow", rgb(255, 225, 140) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(255, 225, 120) }, size = { 0, 0.14, 0 },
				rate = 8, life = { 1.5, 2.5 }, speed = { 0.2, 0.5 }, accel = Vector3.new(0, 0.2, 0), shape = "Sphere", light = 1 },
		},
	},
	Umbral = {
		look = { Shell = { M.SmoothPlastic, rgb(28, 14, 40) }, Glow = { M.Neon, rgb(150, 40, 255) },
			Crescents = { M.SmoothPlastic, rgb(80, 35, 120) }, Spikes = { M.Glass, rgb(25, 15, 35) } },
		light = { "Glow", rgb(150, 60, 255) },
		fx = {
			{ part = "Shell", tex = TEX.smoke, color = { rgb(45, 15, 70) }, size = { 0.3, 0.7 }, transp = { 0.4, 1 },
				rate = 5, life = { 1.5, 2 }, speed = { 0.3, 0.6 }, dir = "Top", light = 0 },
			{ part = "Glow", tex = TEX.sparkle, color = { rgb(190, 110, 255) }, size = { 0, 0.12, 0 },
				rate = 5, life = { 0.8, 1.2 }, speed = { 0.2, 0.4 }, light = 1 },
		},
	},
	Astral = {
		look = { Shell = { M.SmoothPlastic, rgb(35, 28, 100) }, Glow = { M.Neon, rgb(110, 240, 255) },
			Ring = { M.Neon, rgb(150, 225, 255) }, Crystals = { M.Glass, rgb(255, 110, 220) }, Stars = { M.Neon, rgb(255, 240, 170) } },
		light = { "Glow", rgb(170, 120, 255) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(130, 240, 255), rgb(255, 130, 230) }, size = { 0, 0.16, 0 },
				rate = 10, life = { 1, 1.6 }, speed = { 0.05, 0.15 }, shape = "Sphere", light = 1 },
		},
	},
}
EggEffects.Styles = STYLES

local function seq(values: { any }, make: (any) -> any, kind: string): any
	if #values == 1 then
		values = { values[1], values[1] }
	end
	local keys = {}
	for i, v in values do
		local t = (i - 1) / (#values - 1)
		table.insert(keys, kind == "color" and ColorSequenceKeypoint.new(t, v) or NumberSequenceKeypoint.new(t, v))
	end
	return make(keys)
end

local REF_HEIGHT = 2.08 -- hauteur de la coque d'un œuf de référence

function EggEffects.Apply(model: Model, kind: string): boolean
	local style = STYLES[kind]
	if not style then
		return false
	end
	model:SetAttribute("EggKind", kind)
	-- envoyé d'un bloc au client (streaming) : l'animation de repos voit toutes les pièces d'un coup
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local shell = model:FindFirstChild("Shell")
	local scale = (shell and shell:IsA("BasePart")) and shell.Size.Y / REF_HEIGHT or 1

	for partName, l in style.look do
		local p = model:FindFirstChild(partName)
		if p and p:IsA("BasePart") then
			p.Material, p.Color, p.Transparency = l[1], l[2], l[3] or 0
			p.CastShadow = partName == "Shell"
		end
	end

	for _, d in model:GetDescendants() do -- retire les effets d'un passage précédent
		if d.Name:sub(1, 6) == "EggFX_" then
			d:Destroy()
		end
	end

	if style.light then
		local host = model:FindFirstChild(style.light[1])
		if host then
			local pl = Instance.new("PointLight")
			pl.Name = "EggFX_Light"
			pl.Color = style.light[2]
			pl.Brightness = 1.2
			pl.Range = 7 * scale
			pl.Parent = host
		end
	end

	for i, fx in style.fx do
		local host = model:FindFirstChild(fx.part)
		if not (host and host:IsA("BasePart")) then
			continue
		end
		local e = Instance.new("ParticleEmitter")
		e.Name = "EggFX_" .. i
		e.Texture = fx.tex
		e.Color = seq(fx.color, ColorSequence.new, "color")
		local sizes = {}
		for _, s in fx.size do
			table.insert(sizes, s * scale)
		end
		e.Size = seq(sizes, NumberSequence.new, "number")
		e.Transparency = seq(fx.transp or { 0, 1 }, NumberSequence.new, "number")
		e.Rate = fx.rate
		e.Lifetime = NumberRange.new(fx.life[1], fx.life[2])
		e.Speed = NumberRange.new(fx.speed[1] * scale, fx.speed[2] * scale)
		e.Acceleration = (fx.accel or Vector3.zero) * scale
		e.Drag = fx.drag or 0
		e.SpreadAngle = Vector2.new(fx.spread or 0, fx.spread or 0)
		e.LightEmission = fx.light or 0
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.EmissionDirection = Enum.NormalId[fx.dir or "Top"]
		if fx.shape then
			e.Shape = Enum.ParticleEmitterShape[fx.shape]
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		end
		e.Parent = host
	end
	return true
end

----------------------------------------------------------------------
-- Version fissurée et éclosion (kit commun : ReplicatedStorage.DragonHavenAssets.EggCrackKit,
-- pièces Cracks / TopShell / BottomShell, centré sur l'origine, à l'échelle d'un œuf dont le corps
-- (Glow ou Core) mesure BODY_HEIGHT studs).
----------------------------------------------------------------------
local BODY_HEIGHT = 2.6

local function crackKit(): Model?
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("DragonHavenAssets")
	return assets and assets:FindFirstChild("EggCrackKit") :: Model?
end

-- Rapport de taille entre cet œuf et l'œuf de référence du kit
local function bodyScale(model: Model): number
	local core = model:FindFirstChild("Glow") or model:FindFirstChild("Core")
	if core and core:IsA("BasePart") then
		local ref = model:GetAttribute("EggKind") == "Terra" and BODY_HEIGHT * 0.98 or BODY_HEIGHT
		return core.Size.Y / ref
	end
	return 1
end

-- Couleur des fissures : la couleur lumineuse de l'œuf
function EggEffects.CrackColor(kind: string): Color3
	local style = STYLES[kind]
	local glow = style and (style.look.Glow or style.look.Crystals)
	return glow and glow[2] or Color3.fromRGB(255, 220, 120)
end

-- Copie une pièce du kit, mise à l'échelle et placée par rapport au pivot de l'œuf
local function kitPart(model: Model, name: string): BasePart?
	local kit = crackKit()
	local src = kit and kit:FindFirstChild(name)
	if not (src and src:IsA("BasePart")) then
		return nil
	end
	local s = bodyScale(model)
	local rel = kit:GetPivot():ToObjectSpace(src.CFrame)
	local p = src:Clone()
	p.Size = src.Size * s
	p.CFrame = model:GetPivot() * CFrame.new(rel.Position * s) * rel.Rotation
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	return p
end

-- Ajoute les fissures lumineuses à un œuf (œuf prêt à éclore). Renvoie false si déjà fait ou kit absent.
function EggEffects.AddCracks(model: Model, kind: string?): boolean
	if model:FindFirstChild("Cracks") then
		return false
	end
	local p = kitPart(model, "Cracks")
	if not p then
		return false
	end
	p.Material = Enum.Material.Neon
	p.Color = EggEffects.CrackColor(kind or model:GetAttribute("EggKind") or "")
	p.CastShadow = false
	p.Parent = model
	return true
end

-- Les deux demi-coquilles, aux couleurs de la coque de l'œuf (non parentées)
function EggEffects.BuildHalves(model: Model): (BasePart?, BasePart?)
	local shell = model:FindFirstChild("Shell")
	local top, bottom = kitPart(model, "TopShell"), kitPart(model, "BottomShell")
	for _, p in { top, bottom } do
		if p and shell and shell:IsA("BasePart") then
			p.Color, p.Material = shell.Color, shell.Material
		end
	end
	return top, bottom
end

return EggEffects
