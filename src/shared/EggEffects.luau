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
		-- coque de basalte percée de fissures où se voit le cœur Glow, grande flamme au sommet
		look = { Shell = { M.Basalt, rgb(62, 52, 58) }, Glow = { M.Neon, rgb(255, 100, 24) },
			Flame = { M.Neon, rgb(255, 128, 36) }, FlameCore = { M.Neon, rgb(255, 214, 80) } },
		light = { "Flame", rgb(255, 140, 50) },
		fx = {
			{ part = "Flame", tex = TEX.sparkle, color = { rgb(255, 210, 90), rgb(255, 70, 20) }, size = { 0.13, 0 },
				rate = 10, life = { 1, 1.8 }, speed = { 0.6, 1.2 }, accel = Vector3.new(0, 0.7, 0), dir = "Top", spread = 40, light = 1 },
			{ part = "Flame", tex = TEX.fire, color = { rgb(255, 220, 90), rgb(255, 90, 20) }, size = { 0.2, 0.04 },
				transp = { 0.4, 1 }, rate = 8, life = { 0.35, 0.6 }, speed = { 0.3, 0.6 }, dir = "Top", light = 1 },
		},
	},
	-- Style V3 (« simulateur » : œuf lisse + un gros élément 3D lisible, tools/blender/make_<nom>_egg_v3.py).
	-- Le cœur Glow est caché dans la coque (sauf œufs fissurés) ; il sert d'échelle au kit de fissures.
	Aqua = {
		-- moitié basse = œuf, moitié haute = vague qui garde la forme de l'œuf
		look = { Shell = { M.SmoothPlastic, rgb(62, 150, 228) }, Glow = { M.Neon, rgb(140, 235, 255) },
			Wave = { M.SmoothPlastic, rgb(96, 214, 236) }, Foam = { M.SmoothPlastic, rgb(236, 250, 255) },
			Seashell = { M.SmoothPlastic, rgb(255, 160, 150) } },
		light = { "Wave", rgb(110, 220, 255) },
		fx = {
			{ part = "Wave", tex = TEX.glow, color = { rgb(200, 245, 255) }, size = { 0.1, 0.14 }, transp = { 0.2, 0.7 },
				rate = 5, life = { 1.6, 2.4 }, speed = { 0.3, 0.6 }, accel = Vector3.new(0, 0.4, 0), shape = "Sphere", light = 0.4 },
		},
	},
	Verdant = {
		look = { Shell = { M.SmoothPlastic, rgb(168, 222, 140) }, Glow = { M.Neon, rgb(200, 255, 140) },
			Moss = { M.SmoothPlastic, rgb(86, 168, 72) }, Stem = { M.SmoothPlastic, rgb(205, 160, 100) },
			Leaves = { M.SmoothPlastic, rgb(132, 214, 88) }, Flower = { M.SmoothPlastic, rgb(255, 150, 190) } },
		light = { "Glow", rgb(190, 255, 110) },
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(250, 240, 120), rgb(170, 240, 110) }, size = { 0.09, 0.03 },
				rate = 5, life = { 2, 3 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, 0.15, 0), shape = "Sphere", light = 0.6 },
		},
	},
	Terra = {
		look = { Shell = { M.SmoothPlastic, rgb(212, 178, 124) }, Glow = { M.Neon, rgb(255, 190, 90) },
			Crystals = { M.Glass, rgb(240, 132, 32), 0.1 }, Pebbles = { M.Slate, rgb(150, 118, 86) } },
		light = { "Crystals", rgb(255, 170, 60) },
		fx = {
			{ part = "Pebbles", tex = TEX.smoke, color = { rgb(150, 120, 90) }, size = { 0.3, 0.6 }, transp = { 0.7, 1 },
				rate = 3, life = { 1.5, 2 }, speed = { 0.2, 0.4 }, dir = "Top", light = 0 },
			{ part = "Crystals", tex = TEX.sparkle, color = { rgb(255, 200, 90) }, size = { 0, 0.15, 0 },
				rate = 4, life = { 0.6, 1 }, speed = { 0, 0 }, light = 1 },
		},
	},
	Volt = {
		look = { Shell = { M.SmoothPlastic, rgb(54, 60, 132) }, Glow = { M.Neon, rgb(255, 236, 120) },
			Bolt = { M.Neon, rgb(255, 214, 60) }, Cloud = { M.SmoothPlastic, rgb(132, 124, 168) } },
		light = { "Bolt", rgb(255, 230, 90) },
		fx = {
			{ part = "Bolt", tex = TEX.sparkle, color = { rgb(255, 250, 170) }, size = { 0.12, 0 },
				rate = 16, life = { 0.15, 0.3 }, speed = { 1.5, 3 }, drag = 5, shape = "Sphere", light = 1 },
		},
	},
	Frost = {
		look = { Shell = { M.SmoothPlastic, rgb(176, 222, 248) }, Glow = { M.Neon, rgb(200, 245, 255) },
			Snow = { M.SmoothPlastic, rgb(236, 244, 255) }, Icicles = { M.Glass, rgb(160, 222, 255), 0.15 },
			Crystal = { M.Neon, rgb(130, 210, 255) } },
		light = { "Crystal", rgb(170, 230, 255) },
		fx = {
			{ part = "Snow", tex = TEX.sparkle, color = { rgb(255, 255, 255) }, size = { 0.07, 0.05 },
				rate = 6, life = { 2, 3 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, -0.4, 0), spread = 180, light = 0.3 },
		},
	},
	Zephyr = {
		look = { Shell = { M.SmoothPlastic, rgb(140, 224, 196) }, Glow = { M.Neon, rgb(190, 255, 240) },
			Wings = { M.SmoothPlastic, rgb(236, 255, 248) }, Gust = { M.Neon, rgb(190, 242, 255), 0.25 } },
		light = { "Glow", rgb(190, 255, 240) },
		spin = 50,
		fx = {
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(235, 255, 250) }, size = { 0.08, 0 },
				rate = 10, life = { 1, 1.5 }, speed = { 0.8, 1.2 }, dir = "Top", spread = 30, shape = "Cylinder", light = 0.6 },
		},
	},
	Solstice = {
		look = { Shell = { M.SmoothPlastic, rgb(248, 226, 184) }, Glow = { M.Neon, rgb(255, 236, 160) },
			Rays = { M.SmoothPlastic, rgb(255, 196, 64) }, Halo = { M.Neon, rgb(255, 232, 150) } },
		light = { "Glow", rgb(255, 220, 130) },
		fx = {
			{ part = "Halo", tex = TEX.sparkle, color = { rgb(255, 225, 120) }, size = { 0, 0.14, 0 },
				rate = 6, life = { 1.2, 2 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, 0.2, 0), light = 1 },
		},
	},
	Umbral = {
		-- la fissure est découpée dans la coque : le cœur Glow s'y voit
		look = { Shell = { M.SmoothPlastic, rgb(66, 46, 116) }, Glow = { M.Neon, rgb(176, 96, 255) },
			Horns = { M.SmoothPlastic, rgb(52, 30, 78) } },
		light = { "Glow", rgb(170, 90, 255) },
		fx = {
			{ part = "Shell", tex = TEX.smoke, color = { rgb(60, 25, 95) }, size = { 0.3, 0.7 }, transp = { 0.5, 1 },
				rate = 4, life = { 1.5, 2 }, speed = { 0.3, 0.6 }, dir = "Top", light = 0 },
			{ part = "Shell", tex = TEX.sparkle, color = { rgb(190, 110, 255) }, size = { 0, 0.12, 0 },
				rate = 5, life = { 0.8, 1.2 }, speed = { 0.2, 0.4 }, shape = "Sphere", light = 1 },
		},
	},
	Astral = {
		look = { Shell = { M.SmoothPlastic, rgb(72, 62, 168) }, Glow = { M.Neon, rgb(150, 190, 255) },
			Ring = { M.Neon, rgb(110, 236, 240), 0.2 }, Star = { M.SmoothPlastic, rgb(255, 226, 130) } },
		light = { "Glow", rgb(140, 200, 255) },
		fx = {
			{ part = "Ring", tex = TEX.sparkle, color = { rgb(130, 240, 255), rgb(255, 230, 150) }, size = { 0, 0.14, 0 },
				rate = 8, life = { 1, 1.6 }, speed = { 0.05, 0.15 }, light = 1 },
		},
	},
	-- Œufs des hybrides (champ egg de Config.Dragons), même style V3
	Vaporis = {
		look = { Shell = { M.SmoothPlastic, rgb(72, 86, 108) }, Glow = { M.Neon, rgb(150, 240, 236) },
			Fins = { M.SmoothPlastic, rgb(70, 204, 200) }, Band = { M.SmoothPlastic, rgb(250, 172, 140) },
			Horns = { M.SmoothPlastic, rgb(232, 214, 192) }, Steam = { M.SmoothPlastic, rgb(245, 248, 252) } },
		light = { "Glow", rgb(150, 240, 236) },
		fx = {
			{ part = "Steam", tex = TEX.smoke, color = { rgb(250, 252, 255) }, size = { 0.25, 0.6 }, transp = { 0.4, 1 },
				rate = 4, life = { 1.2, 1.8 }, speed = { 0.4, 0.7 }, dir = "Top", light = 0 },
		},
	},
	Magmor = {
		look = { Shell = { M.SmoothPlastic, rgb(150, 72, 52) }, Glow = { M.Neon, rgb(255, 150, 50) },
			Plates = { M.Slate, rgb(122, 120, 128) }, Magma = { M.Neon, rgb(255, 136, 36) }, Spikes = { M.Slate, rgb(92, 88, 98) } },
		light = { "Magma", rgb(255, 120, 30) },
		fx = {
			{ part = "Magma", tex = TEX.sparkle, color = { rgb(255, 210, 90), rgb(255, 70, 20) }, size = { 0.12, 0 },
				rate = 8, life = { 1, 1.6 }, speed = { 0.3, 0.6 }, accel = Vector3.new(0, 0.7, 0), light = 1 },
		},
	},
	Cinderbloom = {
		-- fissures creusées dans l'écorce : le cœur Glow s'y voit
		look = { Shell = { M.SmoothPlastic, rgb(132, 84, 56) }, Glow = { M.Neon, rgb(255, 196, 70) },
			Petals = { M.SmoothPlastic, rgb(255, 128, 48) }, Hearts = { M.Neon, rgb(255, 214, 80) },
			Leaves = { M.SmoothPlastic, rgb(100, 182, 66) } },
		light = { "Glow", rgb(255, 190, 90) },
		fx = {
			{ part = "Hearts", tex = TEX.fire, color = { rgb(255, 220, 90), rgb(255, 90, 20) }, size = { 0.14, 0.03 },
				transp = { 0.4, 1 }, rate = 6, life = { 0.4, 0.7 }, speed = { 0.3, 0.6 }, dir = "Top", light = 1 },
		},
	},
	Mirescale = {
		look = { Shell = { M.SmoothPlastic, rgb(116, 132, 64) }, Glow = { M.Neon, rgb(240, 240, 150) },
			Mud = { M.SmoothPlastic, rgb(112, 76, 50) }, Scales = { M.SmoothPlastic, rgb(238, 128, 62) },
			Antennae = { M.SmoothPlastic, rgb(92, 112, 54) }, Bulbs = { M.Neon, rgb(250, 236, 130) } },
		light = { "Bulbs", rgb(250, 236, 130) },
		fx = {
			{ part = "Bulbs", tex = TEX.sparkle, color = { rgb(250, 240, 140) }, size = { 0, 0.1, 0 },
				rate = 4, life = { 1.5, 2.5 }, speed = { 0.1, 0.3 }, spread = 180, light = 0.8 },
		},
	},
	Lilyfin = {
		look = { Shell = { M.SmoothPlastic, rgb(66, 174, 170) }, Glow = { M.Neon, rgb(170, 255, 235) },
			Pad = { M.SmoothPlastic, rgb(118, 198, 88) }, Lotus = { M.SmoothPlastic, rgb(255, 160, 198) },
			Heart = { M.Neon, rgb(255, 228, 140) }, Fin = { M.SmoothPlastic, rgb(255, 182, 212) } },
		light = { "Heart", rgb(255, 230, 200) },
		fx = {
			{ part = "Lotus", tex = TEX.glow, color = { rgb(220, 250, 255) }, size = { 0.08, 0.12 }, transp = { 0.2, 0.8 },
				rate = 4, life = { 1.6, 2.4 }, speed = { 0.2, 0.4 }, accel = Vector3.new(0, 0.3, 0), dir = "Top", spread = 40, light = 0.4 },
		},
	},
	Mossboulder = {
		look = { Shell = { M.SmoothPlastic, rgb(140, 142, 152) }, Glow = { M.Neon, rgb(190, 255, 150) },
			Moss = { M.SmoothPlastic, rgb(76, 136, 60) }, Mushrooms = { M.SmoothPlastic, rgb(232, 98, 58) },
			Fern = { M.SmoothPlastic, rgb(150, 212, 92) }, Flower = { M.SmoothPlastic, rgb(176, 120, 226) } },
		fx = {
			{ part = "Moss", tex = TEX.sparkle, color = { rgb(220, 250, 140) }, size = { 0.08, 0.03 },
				rate = 4, life = { 2, 3 }, speed = { 0.1, 0.3 }, accel = Vector3.new(0, 0.15, 0), dir = "Top", spread = 60, light = 0.5 },
		},
	},
	Prismora = {
		look = { Shell = { M.SmoothPlastic, rgb(200, 178, 240) }, Glow = { M.Neon, rgb(255, 235, 255) },
			CrystalsWarm = { M.Glass, rgb(255, 168, 206), 0.15 }, CrystalsCool = { M.Glass, rgb(140, 208, 255), 0.15 },
			Band = { M.Foil, rgb(255, 206, 92) }, Gems = { M.Neon, rgb(132, 236, 196) } },
		light = { "CrystalsCool", rgb(235, 220, 255) },
		spin = 30,
		fx = {
			{ part = "CrystalsCool", tex = TEX.sparkle, color = { rgb(140, 220, 255), rgb(255, 170, 220) }, size = { 0, 0.16, 0 },
				rate = 8, life = { 1, 1.6 }, speed = { 0.2, 0.5 }, spread = 180, light = 1 },
			{ part = "CrystalsWarm", tex = TEX.sparkle, color = { rgb(255, 200, 120), rgb(255, 150, 210) }, size = { 0, 0.12, 0 },
				rate = 6, life = { 1, 1.6 }, speed = { 0.2, 0.5 }, spread = 180, light = 1 },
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
		return core.Size.Y / BODY_HEIGHT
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
