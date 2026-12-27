-- Dragon Haven : modèles des bâtiments (habitats, couveuse ; fermes : FarmBuilder ;
-- sanctuaire : SanctuaryBuilder ; boutique : ShopBuilder ; monument : LeaderboardBuilder), en pièces simples.
-- Le modèle est centré sur (0, 0, 0) au niveau du sol ; l'avant (panneau) est du côté -Z.
-- Partagé : le serveur l'utilise pour l'île, le client pour l'aperçu de placement.
local Config = require(script.Parent:WaitForChild("Config"))
local DragonProfiles = require(script.Parent:WaitForChild("DragonProfiles"))
local Flowers = require(script.Parent:WaitForChild("Flowers"))
local FarmBuilder = require(script.Parent:WaitForChild("FarmBuilder"))
local LeaderboardBuilder = require(script.Parent:WaitForChild("LeaderboardBuilder"))
local SanctuaryBuilder = require(script.Parent:WaitForChild("SanctuaryBuilder"))
local ShopBuilder = require(script.Parent:WaitForChild("ShopBuilder"))

local BuildingBuilder = {}

local WOOD = Color3.fromRGB(150, 105, 65)
local GOLD = Color3.fromRGB(255, 200, 60)
local WHITE = Color3.fromRGB(250, 250, 255)
local HALF = 10 -- demi-taille du socle (5 cases de 4 studs = 20)
local FENCE = HALF - 0.25

-- Places des dragons dans un habitat (une par place de capacité)
BuildingBuilder.DragonSpots = {
	Vector3.new(-5, 6.7, 2.6),
	Vector3.new(5, 6.7, 2.6),
	Vector3.new(0, 7.7, -4),
	Vector3.new(-5.5, 9.2, -3),
	Vector3.new(5.5, 9.2, -3),
}

-- Hauteur de vol ajoutée selon la place, pour qu'ils ne se traversent pas en l'air. En entier pour un
-- adulte (grand), en partie pour les plus jeunes, qui restent près du sol. De moitié pour les espèces sans
-- profil : elles ne se posent jamais et sembleraient perdues loin au-dessus de leur habitat.
local LIFT = { 0, 6, 11, 6.5, 0.5 }
local LIFT_BY_STAGE = { Baby = 0.35, Juvenile = 0.7, Adult = 1 }

function BuildingBuilder.DragonSpot(slot: number, species: string, level: number?): Vector3?
	local spot = BuildingBuilder.DragonSpots[slot]
	local share = LIFT_BY_STAGE[Config.Stage(level).id] * (if DragonProfiles[species] then 1 else 0.5)
	return spot and spot + Vector3.new(0, LIFT[slot] * share, 0)
end

-- Où se posent les dragons à profil (x, z), même ordre que DragonSpots : plus près du centre, loin des
-- décors du fond et du bord, pour qu'un grand dragon au sol ne les traverse pas
BuildingBuilder.GroundSpots = {
	Vector2.new(-3.1, -1.5),
	Vector2.new(3.1, -1.5),
	Vector2.new(0, -4.4),
	Vector2.new(-3, -3.8),
	Vector2.new(3, -3.8),
}

local function newPart(parent, cf, props)
	local p = Instance.new(props.ClassName or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	if props.Size then
		p.Size = props.Size
	end
	for k, v in pairs(props) do
		if k ~= "ClassName" and k ~= "Shape" and k ~= "Size" then
			p[k] = v
		end
	end
	p.CFrame = cf
	p.Parent = parent
	return p
end
BuildingBuilder.NewPart = newPart

----------------------------------------------------------------------
-- Habitats : petite île ronde dans les matières de l'élément, grand décor au fond (+Z),
-- dragons au centre. Niveau 2 : décors en plus et bordure colorée ; niveau 3 : décor principal
-- agrandi, bordure lumineuse, particules.
----------------------------------------------------------------------

local TOP = 1.9 -- hauteur du sol de l'habitat (socle épais façon diorama)
BuildingBuilder.FloorHeight = TOP -- les dragons qui se posent s'en servent
local RADIUS = 9.6
local UP = CFrame.Angles(0, 0, math.pi / 2) -- un cylindre Roblox est couché sur X : on le met debout

local M = Enum.Material

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function merge(props, extra)
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return props
end

local function block(model, name, cf, size, color, material, extra)
	return newPart(model, cf, merge({ Name = name, Size = size, Color = color, Material = material }, extra))
end

-- Cylindre debout, centré sur cf
local function disc(model, name, cf, height, diameter, color, material, extra)
	return newPart(model, cf * UP, merge({
		Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		Color = color, Material = material,
	}, extra))
end

local function ball(model, name, pos, size, color, material, extra)
	if type(size) == "number" then
		size = Vector3.new(size, size, size)
	end
	return newPart(model, CFrame.new(pos), merge({
		Name = name, Shape = Enum.PartType.Ball, Size = size, Color = color, Material = material,
	}, extra))
end

-- Toit à deux pentes (deux WedgeParts dos à dos), arête le long de X, centré sur cf
local function roof(model, name, cf, w, h, d, color, material, extra)
	for _, s in ipairs({ -1, 1 }) do
		local turn = s == 1 and CFrame.Angles(0, math.pi, 0) or CFrame.identity
		newPart(model, cf * CFrame.new(0, 0, s * d / 4) * turn, merge({
			ClassName = "WedgePart", Name = name, Size = Vector3.new(w, h, d / 2), Color = color, Material = material,
		}, extra))
	end
end

-- Cristal : corps et pointe ; cf = pied du cristal (penché ou tourné à volonté)
local function crystal(model, cf, w, h, color, material, extra)
	local body = h * 0.72
	block(model, "Crystal", cf * CFrame.new(0, body / 2, 0), Vector3.new(w, body, w), color, material, extra)
	roof(model, "Crystal", cf * CFrame.new(0, body + (h - body) / 2, 0), w, h - body, w, color, material, extra)
end

-- Rocher anguleux posé en pos (tourné au hasard)
local function rock(model, rng, pos, s, color, material)
	return block(model, "Rock", CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6.28), rng:NextNumber(-0.35, 0.35)),
		Vector3.new(s * 1.25, s * 0.85, s), color, material)
end

local function glow(part, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 12
	light.Brightness = brightness or 1.2
	light.Shadows = false
	light.Parent = part
end

-- Particules (texture par défaut de Roblox) émises depuis une pièce
local function particles(part, spec)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(spec.color, spec.color2 or spec.color)
	e.LightEmission = spec.light or 0.6
	local size = spec.size or 0.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, spec.endSize or 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec.alpha or 0.15), NumberSequenceKeypoint.new(1, 1) })
	local life = spec.life or 2
	e.Lifetime = NumberRange.new(life, life * 1.5)
	e.Rate = spec.rate or 4
	local speed = spec.speed or 1
	e.Speed = NumberRange.new(speed, speed * 1.8)
	e.SpreadAngle = Vector2.new(spec.spread or 25, spec.spread or 25)
	e.Acceleration = spec.accel or Vector3.zero
	e.EmissionDirection = spec.dir or Enum.NormalId.Top
	e.Parent = part
	return e
end

-- Pièce invisible qui sert de zone d'émission
local function emitterArea(model, cf, size)
	return block(model, "Emitter", cf, size, WHITE, M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end

-- Groupe de pièces qui tourne côté client (module DecorSpin) : un sous-modèle tagué DH_Spin,
-- dont le pivot (une petite pièce invisible) est l'axe de rotation. axis est dans le repère du pivot,
-- speed en radians par seconde. On construit ensuite les pièces dans le groupe renvoyé.
local function spinner(model, name, cf, axis, speed)
	local group = Instance.new("Model")
	group.Name = name
	group.PrimaryPart = newPart(group, cf, {
		Name = "SpinCore", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
	})
	group:SetAttribute("SpinAxis", axis)
	group:SetAttribute("SpinSpeed", speed)
	group:AddTag("DH_Spin")
	group.Parent = model
	return group
end

-- Point du cercle d'angle a (0 = +X) au rayon r
local function onCircle(a, r, y)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

-- Bordure : rochers (par défaut) ou décor propre à l'élément, tout autour de l'île
local RIMS = {}

function RIMS.rock(model, rng, style)
	local n = 15
	for i = 1, n do
		local a = (i + rng:NextNumber(-0.25, 0.25)) / n * math.pi * 2
		local s = rng:NextNumber(1.5, 2.4)
		rock(model, rng, onCircle(a, RADIUS - 0.5, TOP + s * 0.1), s, style.rimColor, style.rimMat)
	end
end

-- Éclats penchés vers l'extérieur (glace, obsidienne)
local function outwardShards(model, rng, style, n, w, h0, h1, tilt)
	for i = 1, n do
		local a = (i + rng:NextNumber(-0.2, 0.2)) / n * math.pi * 2
		local h = rng:NextNumber(h0, h1)
		local cf = CFrame.new(onCircle(a, RADIUS - 0.7, TOP - 0.4)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -tilt)
		crystal(model, cf, w, h, style.rimColor, style.rimMat, style.rimExtra)
	end
end

function RIMS.shard(model, rng, style)
	outwardShards(model, rng, style, 14, 1.3, 2, 3.8, 0.45)
end

function RIMS.spike(model, rng, style)
	outwardShards(model, rng, style, 13, 1, 2.4, 4.4, 0.35)
end

function RIMS.cloud(model, rng)
	local n = 14
	for i = 1, n do
		local a = (i + rng:NextNumber(-0.2, 0.2)) / n * math.pi * 2
		local s = rng:NextNumber(2.6, 3.6)
		ball(model, "Cloud", onCircle(a, RADIUS - 0.2, TOP - 0.7), Vector3.new(s * 1.3, s * 0.75, s), WHITE, M.SmoothPlastic)
	end
end

-- Rambarde à rayures jaunes et noires
function RIMS.hazard(model)
	local n = 24
	local r = RADIUS - 0.35
	local seg = 2 * math.pi * r / n + 0.1
	for i = 1, n do
		local a = i / n * math.pi * 2
		block(model, "Rail", CFrame.new(onCircle(a, r, TOP + 0.3)) * CFrame.Angles(0, -a - math.pi / 2, 0),
			Vector3.new(seg, 0.6, 0.6), i % 2 == 0 and rgb(255, 210, 50) or rgb(40, 40, 48), M.SmoothPlastic)
	end
end

-- Île ronde : terre, bordure colorée (niveau 2+), sol de l'élément, bord décoré
local function platform(model, rng, style, level)
	local h = TOP - 0.3
	disc(model, "Ground", CFrame.new(0, h / 2, 0), h, RADIUS * 2, style.side, style.sideMat)
	disc(model, "Foot", CFrame.new(0, 0.3, 0), 0.6, RADIUS * 2 + 0.7, style.side:Lerp(Color3.new(0, 0, 0), 0.25), style.sideMat)
	if level >= 2 then
		disc(model, "Trim", CFrame.new(0, TOP - 0.24, 0), 0.26, RADIUS * 2 + 0.3, style.trim, level >= 3 and M.Neon or M.SmoothPlastic)
	end
	disc(model, "Floor", CFrame.new(0, TOP - 0.15, 0), 0.3, RADIUS * 2 - 0.9, style.top, style.topMat)
	RIMS[style.rim or "rock"](model, rng, style)
end

-- Panneau d'entrée (coin avant gauche) : poteau et planchette ; le nom s'affiche au-dessus
local function signPost(model, style)
	local post = block(model, "Sign", CFrame.new(-HALF + 2, 2.35, -FENCE), Vector3.new(0.5, 4.7, 0.5), WOOD, M.Wood)
	block(model, "SignBoard", CFrame.new(-HALF + 2, 3.9, -FENCE - 0.35), Vector3.new(2.6, 1.3, 0.2), style.trim, M.SmoothPlastic)
	return post
end

----------------------------------------------------------------------
-- Décors de chaque élément
----------------------------------------------------------------------

-- Arbre rond : tronc, racines, feuillage en boules
local function tree(model, pos, scale, leaf, leaf2)
	local h = 6 * scale
	disc(model, "Trunk", CFrame.new(pos + Vector3.new(0, h / 2, 0)), h, 1.6 * scale, WOOD, M.Wood)
	for k = 0, 2 do
		local a = k * 2.1 + 0.4
		block(model, "Root", CFrame.new(pos + onCircle(a, 0.9 * scale, 0.35 * scale)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.6),
			Vector3.new(1.4 * scale, 0.6 * scale, 0.6 * scale), WOOD, M.Wood)
	end
	for i, c in ipairs({ { 0, 6.8, 0, 5.2 }, { -1.9, 6, 0.6, 3.9 }, { 2, 6.2, -0.4, 4 }, { 0.3, 8.3, 0.3, 3.6 }, { 0.4, 6.4, 1.8, 3.4 } }) do
		ball(model, "Leaves", pos + Vector3.new(c[1], c[2], c[3]) * scale, c[4] * scale, i % 2 == 0 and leaf2 or leaf, M.Grass)
	end
end

local function flower(model, pos, color)
	-- même graine pour une même position : le fantôme du mode placement ressemble au vrai bâtiment
	Flowers.Place(model, CFrame.new(pos), nil, color, 0.9, Random.new(math.floor(pos.X * 31 + pos.Z * 17)))
end

local function mushroom(model, pos, scale)
	disc(model, "Stalk", CFrame.new(pos + Vector3.new(0, 0.5 * scale, 0)), scale, 0.6 * scale, rgb(245, 235, 215), M.SmoothPlastic)
	ball(model, "Cap", pos + Vector3.new(0, 1.1 * scale, 0), Vector3.new(1.9, 1, 1.9) * scale, rgb(230, 60, 55), M.SmoothPlastic)
	for _, d in ipairs({ { 0.45, 0.3 }, { -0.4, -0.35 } }) do
		ball(model, "Dot", pos + Vector3.new(d[1], 1.5, d[2]) * scale, 0.35 * scale, WHITE, M.SmoothPlastic)
	end
end

-- Sapin enneigé : étages de branches
local function pine(model, pos, scale)
	disc(model, "Trunk", CFrame.new(pos + Vector3.new(0, 0.6 * scale, 0)), 1.2 * scale, 0.6 * scale, WOOD, M.Wood)
	local y = 1.1 * scale
	for _, d in ipairs({ 3.4, 2.6, 1.8, 1 }) do
		disc(model, "Branches", CFrame.new(pos + Vector3.new(0, y + 0.55 * scale, 0)), 1.1 * scale, d * scale, rgb(40, 110, 75), M.Grass)
		disc(model, "Snow", CFrame.new(pos + Vector3.new(0, y + 1.15 * scale, 0)), 0.15 * scale, d * 0.75 * scale, WHITE, M.Snow)
		y += 0.95 * scale
	end
end

local DECOR = {}

DECOR.Fire = function(model, rng, level)
	local basalt, basalt2 = rgb(72, 50, 46), rgb(96, 66, 56)
	local lava = rgb(255, 120, 30)
	-- volcan au fond à droite : anneaux de basalte de plus en plus étroits, cratère de lave
	local n = level >= 3 and 9 or 7
	local cx, cz = 4.3, 6.1
	local y = TOP
	local d
	for i = 1, n do
		d = 8.6 - (i - 1) * (5.4 / (n - 1))
		local h = 1.05
		disc(model, "Volcano", CFrame.new(cx + (i % 2) * 0.12, y + h / 2, cz), h, d, i % 2 == 0 and basalt or basalt2, M.Basalt)
		y += h
	end
	local crater = disc(model, "Lava", CFrame.new(cx, y - 0.05, cz), 0.2, d - 0.8, lava, M.Neon)
	glow(crater, rgb(255, 130, 50), 20, 1.8)
	-- coulées de lave sur le flanc
	for _, side in ipairs({ { -1, -0.5 }, { -0.3, -1 } }) do
		local dir = Vector3.new(side[1], 0, side[2]).Unit
		local top = Vector3.new(cx, y - 0.1, cz) + dir * (d / 2 - 0.1)
		local foot = Vector3.new(cx, TOP + 0.05, cz) + dir * (4.3 + 0.4)
		block(model, "Lava", CFrame.lookAt((top + foot) / 2, foot) * CFrame.new(0, 0.12, 0), Vector3.new(0.9, 0.2, (top - foot).Magnitude), lava, M.Neon)
	end
	-- bassin de lave à gauche, entouré de basalte
	disc(model, "Lava", CFrame.new(-4.6, TOP + 0.03, 7), 0.12, 5, lava, M.Neon)
	for k = 0, 6 do
		rock(model, rng, Vector3.new(-4.6, TOP + 0.3, 7) + onCircle(k / 7 * math.pi * 2, 2.8, 0), rng:NextNumber(1, 1.5), basalt, M.Basalt)
	end
	-- orgues de basalte sur le côté gauche
	for _, c in ipairs({ { -7.4, -1.2, 4.2 }, { -7.9, 0.2, 3.2 }, { -6.6, 0.1, 2.4 }, { -7.2, 1.5, 2.8 } }) do
		disc(model, "Column", CFrame.new(c[1], TOP + c[3] / 2, c[2]), c[3], 1.4, basalt2, M.Basalt)
		disc(model, "ColumnTop", CFrame.new(c[1], TOP + c[3] + 0.02, c[2]), 0.05, 1.1, rgb(255, 140, 50), M.Neon)
	end
	-- fissures de lave dans le sol
	for k = 1, level >= 2 and 7 or 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		block(model, "Crack", CFrame.new(onCircle(a, rng:NextNumber(2.5, 7), TOP + 0.02)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Vector3.new(rng:NextNumber(1.4, 2.6), 0.06, 0.22), lava, M.Neon)
	end
	if level >= 2 then
		-- aiguilles d'obsidienne
		for _, p in ipairs({ { -7.4, -5.2, 3.8, 0.2 }, { 7.4, -4.8, 3.2, -0.25 }, { 7.9, 1, 2.6, -0.15 } }) do
			crystal(model, CFrame.new(p[1], TOP - 0.2, p[2]) * CFrame.Angles(0, p[4] * 4, p[4]), 1.3, p[3], rgb(48, 30, 40), M.SmoothPlastic)
		end
	end
	if level >= 3 then
		particles(crater, { color = rgb(255, 200, 80), color2 = rgb(255, 70, 20), speed = 6, rate = 12, life = 1.4, size = 0.4, accel = Vector3.new(0, -3, 0), spread = 35 })
	end
end

DECOR.Water = function(model, rng, level)
	local stone, moss = rgb(125, 135, 150), rgb(80, 160, 90)
	disc(model, "Pool", CFrame.new(0, TOP + 0.05, 0.6), 0.14, 12, rgb(45, 155, 235), M.Glass, { Transparency = 0.2 })
	for i = 0, 13 do
		local s = rng:NextNumber(1, 1.5)
		ball(model, "Pebble", onCircle(i / 14 * math.pi * 2, 6.2, TOP + 0.15) + Vector3.new(0, 0, 0.6), Vector3.new(s * 1.3, s * 0.7, s), stone, M.Slate)
	end
	-- falaise et cascade au fond
	local h = level >= 3 and 7.5 or 5
	for _, c in ipairs({ { -3.4, 8.2, 4.6, 0.9, 0.18 }, { 3.4, 8.2, 4.6, 0.8, -0.2 }, { 0, 9.1, 3.6, 1, 0 } }) do
		local ch = h * c[4]
		block(model, "Cliff", CFrame.new(c[1], TOP + ch / 2 - 0.2, c[2]) * CFrame.Angles(0, c[5], 0), Vector3.new(c[3], ch, 3), stone, M.Slate)
		block(model, "Moss", CFrame.new(c[1], TOP + ch - 0.05, c[2]) * CFrame.Angles(0, c[5], 0), Vector3.new(c[3] + 0.3, 0.5, 3.3), moss, M.Grass)
	end
	local fallH = h - 0.4
	block(model, "Waterfall", CFrame.new(0, TOP + fallH / 2, 7.45), Vector3.new(2.6, fallH, 0.3), rgb(140, 215, 255), M.Glass, { Transparency = 0.25 })
	local foam = ball(model, "Foam", Vector3.new(0, TOP + 0.3, 6.9), Vector3.new(3.4, 0.9, 1.4), WHITE, M.SmoothPlastic)
	if level >= 2 then
		for _, p in ipairs({ { -3, 2.2 }, { 3.6, -1.6 }, { -1.8, -3.2 } }) do
			disc(model, "LilyPad", CFrame.new(p[1], TOP + 0.15, p[2]), 0.08, 1.7, rgb(70, 175, 70), M.SmoothPlastic)
		end
		ball(model, "Lotus", Vector3.new(-3, TOP + 0.35, 2.2), Vector3.new(0.7, 0.45, 0.7), rgb(255, 150, 200), M.SmoothPlastic)
		for _, p in ipairs({ { -7.6, -4.2 }, { 7.6, -4 } }) do
			for k = 0, 2 do
				block(model, "Reed", CFrame.new(p[1] + k * 0.4 - 0.4, TOP + 1.2, p[2] + (k % 2) * 0.3) * CFrame.Angles(0, 0, (k - 1) * 0.15),
					Vector3.new(0.2, 2.4, 0.2), rgb(90, 160, 70), M.SmoothPlastic)
			end
		end
	end
	if level >= 3 then
		particles(foam, { color = WHITE, speed = 1.5, rate = 8, life = 1.5, size = 0.9, endSize = 1.6, alpha = 0.4, light = 0.2, spread = 60 })
		for _, p in ipairs({ { 7.2, 5.6 }, { -7.2, 5.6 } }) do
			for k = 0, 2 do
				local a = k * 2.1
				block(model, "Coral", CFrame.new(p[1] + math.cos(a) * 0.5, TOP + 1, p[2] + math.sin(a) * 0.5) * CFrame.Angles(math.sin(a) * 0.4, 0, math.cos(a) * 0.4),
					Vector3.new(0.5, 2.2 - k * 0.3, 0.5), k == 1 and rgb(255, 150, 90) or rgb(255, 110, 160), M.SmoothPlastic)
			end
		end
	end
end

DECOR.Nature = function(model, rng, level)
	local leaf, leaf2 = rgb(55, 145, 60), rgb(95, 185, 75)
	tree(model, Vector3.new(-5.6, TOP, 6.4), level >= 3 and 1.55 or 1.3, leaf, leaf2)
	for _, b in ipairs({ { 7.2, -5.2, 3 }, { 6.4, 7.2, 3.4 }, { -7.4, -4.6, 2.6 }, { 7.8, 0.6, 2.4 }, { -8, 0.2, 2.2 } }) do
		ball(model, "Bush", Vector3.new(b[1], TOP + b[3] * 0.35, b[2]), Vector3.new(b[3] * 1.2, b[3] * 0.85, b[3]), leaf2, M.Grass)
	end
	-- souche au centre-fond
	disc(model, "Stump", CFrame.new(1.2, TOP + 0.6, 8.2), 1.2, 2.4, WOOD, M.Wood)
	disc(model, "Rings", CFrame.new(1.2, TOP + 1.22, 8.2), 0.05, 2.1, rgb(215, 180, 120), M.Wood)
	if level >= 2 then
		local colors = { rgb(255, 120, 170), rgb(255, 220, 80), rgb(170, 120, 255), rgb(255, 255, 255) }
		for i, p in ipairs({ { -2.5, 7.8 }, { -1.6, 8.6 }, { 7.6, -2.4 }, { 7, -1.5 }, { -8, 1 }, { -7.4, 1.8 } }) do
			flower(model, Vector3.new(p[1], TOP, p[2]), colors[(i - 1) % #colors + 1])
		end
		mushroom(model, Vector3.new(-3.8, TOP, 8.4), 1)
		mushroom(model, Vector3.new(7.5, TOP, 4.4), 0.7)
	end
	if level >= 3 then
		tree(model, Vector3.new(5.8, TOP, 7), 1.05, leaf2, leaf)
		local area = emitterArea(model, CFrame.new(0, TOP + 3, 2), Vector3.new(14, 4, 12))
		particles(area, { color = rgb(220, 255, 120), speed = 0.3, rate = 5, life = 3, size = 0.25, light = 1, spread = 180 })
	end
end

DECOR.Earth = function(model, rng, level)
	local strata = { rgb(196, 128, 74), rgb(222, 170, 110), rgb(172, 104, 62) }
	-- mesas à strates au fond
	local function mesa(x, z, w, d, layers, turn)
		local y = TOP
		for i, h in ipairs(layers) do
			local shrink = 1 - (i - 1) * 0.08
			block(model, "Mesa", CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, turn + (i % 2) * 0.06, 0), Vector3.new(w * shrink, h, d * shrink), strata[(i - 1) % 3 + 1], M.Sandstone)
			y += h
		end
		return y
	end
	mesa(-4.6, 7.2, 5, 3.8, { 2, 1.8, 1.9, 1.6, 1.3 }, 0.15)
	local top = mesa(3.9, 7.5, 4.2, 3.5, level >= 3 and { 2, 1.9, 1.8, 1.8, 1.6, 1.4 } or { 1.9, 1.8, 1.7, 1.4 }, -0.2)
	mesa(-0.3, 8.8, 3.4, 2.6, { 1.8, 1.5, 1.2 }, 0.05)
	mesa(-7.6, -0.6, 2.6, 3.2, { 1.6, 1.3 }, 0.3)
	mesa(7.7, -1, 2.4, 3, { 1.4, 1.2, 0.9 }, -0.25)
	for _, b in ipairs({ { 7.4, -5, 2.2 }, { -7.6, -4.4, 1.8 }, { 7.8, 2.4, 1.5 } }) do
		rock(model, rng, Vector3.new(b[1], TOP + b[3] * 0.3, b[2]), b[3], rgb(150, 120, 95), M.Rock)
	end
	if level >= 2 then
		for _, c in ipairs({ { -7.2, -5.6, 0 }, { 6.6, -6.4, 1 } }) do
			for k = 0, 2 do
				local a = k * 2.1 + c[3]
				crystal(model, CFrame.new(c[1] + math.cos(a) * 0.6, TOP - 0.2, c[2] + math.sin(a) * 0.6) * CFrame.Angles(math.sin(a) * 0.35, a, math.cos(a) * 0.35),
					0.8, 2.6 - k * 0.5, rgb(255, 170, 60), M.Glass, { Transparency = 0.1 })
			end
		end
	end
	if level >= 3 then
		ball(model, "Boulder", Vector3.new(3.9, top + 1.1, 7.7), Vector3.new(2.8, 2.4, 2.6), rgb(140, 110, 90), M.Rock)
		local area = emitterArea(model, CFrame.new(0, TOP + 0.5, 1), Vector3.new(14, 0.5, 12))
		particles(area, { color = rgb(225, 190, 140), speed = 0.6, rate = 4, life = 3, size = 0.6, endSize = 1.2, alpha = 0.55, light = 0, spread = 70 })
	end
end

DECOR.Electric = function(model, rng, level)
	local metal, dark, copper, volt = rgb(95, 100, 118), rgb(52, 54, 66), rgb(210, 130, 65), rgb(255, 225, 70)
	-- grandes bobines électriques aux deux coins du fond
	local orbs = {}
	local h = level >= 3 and 8.2 or 7
	for _, x in ipairs({ -6.3, 6.3 }) do
		local z = 6.1
		disc(model, "CoilBase", CFrame.new(x, TOP + 0.5, z), 1, 3.6, dark, M.DiamondPlate)
		disc(model, "CoilBase", CFrame.new(x, TOP + 1.2, z), 0.4, 2.8, metal, M.Metal)
		disc(model, "Coil", CFrame.new(x, TOP + h / 2, z), h, 1.1, copper, M.Metal)
		for k = 1, 4 do
			disc(model, "CoilRing", CFrame.new(x, TOP + 1.2 + k * (h - 2.2) / 4, z), 0.35, 3 - k * 0.35, copper, M.Metal)
		end
		disc(model, "CoilTop", CFrame.new(x, TOP + h + 0.2, z), 0.4, 2.4, metal, M.Metal)
		local orb = ball(model, "Orb", Vector3.new(x, TOP + h + 1.3, z), 2.3, volt, M.Neon)
		table.insert(orbs, orb)
	end
	glow(orbs[1], volt, 18, 1.5)
	-- générateur au fond, relié aux bobines
	block(model, "Generator", CFrame.new(0, TOP + 1.5, 8.2), Vector3.new(4.4, 3, 2.6), metal, M.DiamondPlate)
	block(model, "Generator", CFrame.new(0, TOP + 3.25, 8.2), Vector3.new(3.4, 0.5, 2), dark, M.Metal)
	block(model, "Stripe", CFrame.new(0, TOP + 1.9, 6.88), Vector3.new(3.2, 0.45, 0.06), volt, M.Neon)
	block(model, "Stripe", CFrame.new(0, TOP + 1.1, 6.88), Vector3.new(3.2, 0.2, 0.06), volt, M.Neon)
	for _, x in ipairs({ -1.1, 1.1 }) do
		disc(model, "Terminal", CFrame.new(x, TOP + 3.8, 8.2), 0.7, 0.7, copper, M.Metal)
	end
	-- piles de batteries sur les côtés
	for _, b in ipairs({ { -7.6, -2.6 }, { 7.6, -2.2 }, { 7.4, -5.6 } }) do
		block(model, "Battery", CFrame.new(b[1], TOP + 1.2, b[2]), Vector3.new(1.6, 2.4, 1.6), dark, M.Metal)
		block(model, "Charge", CFrame.new(b[1], TOP + 1.6, b[2]), Vector3.new(1.65, 0.5, 1.65), volt, M.Neon)
		disc(model, "Cap", CFrame.new(b[1], TOP + 2.55, b[2]), 0.3, 0.7, copper, M.Metal)
	end
	-- pistes lumineuses au sol
	local function track(a, b)
		local mid, len = (a + b) / 2, (b - a).Magnitude + 0.3
		block(model, "Circuit", CFrame.lookAt(mid, b), Vector3.new(0.3, 0.06, len), volt, M.Neon)
	end
	local y = TOP + 0.03
	local paths = {
		{ Vector3.new(-6.3, y, 4.3), Vector3.new(-6.3, y, 0) }, { Vector3.new(-6.3, y, 0), Vector3.new(-2.5, y, 0) },
		{ Vector3.new(6.3, y, 4.3), Vector3.new(6.3, y, -1.5) }, { Vector3.new(6.3, y, -1.5), Vector3.new(2.5, y, -1.5) },
		{ Vector3.new(0, y, 6.8), Vector3.new(0, y, 2.5) },
	}
	if level >= 2 then
		table.insert(paths, { Vector3.new(-2.5, y, 0), Vector3.new(-2.5, y, -6) })
		table.insert(paths, { Vector3.new(2.5, y, -1.5), Vector3.new(2.5, y, -6.5) })
		table.insert(paths, { Vector3.new(-2.5, y, -6), Vector3.new(-6, y, -6) })
		-- paratonnerre sur le générateur
		block(model, "Rod", CFrame.new(0, TOP + 5.5, 8.2), Vector3.new(0.3, 4, 0.3), metal, M.Metal)
		ball(model, "RodTip", Vector3.new(0, TOP + 7.7, 8.2), 0.7, volt, M.Neon)
	end
	for _, p in ipairs(paths) do
		track(p[1], p[2])
		disc(model, "Pad", CFrame.new(p[2]), 0.07, 0.8, volt, M.Neon)
	end
	if level >= 3 then
		-- arc électrique entre les deux bobines
		local a, b = orbs[1].Position, orbs[2].Position
		local pts = { a }
		for k = 1, 5 do
			table.insert(pts, a:Lerp(b, k / 6) + Vector3.new(0, (k % 2 == 0 and -0.8 or 0.8) + 0.8, (k % 2 == 0 and 0.4 or -0.4)))
		end
		table.insert(pts, b)
		for k = 1, #pts - 1 do
			local mid = (pts[k] + pts[k + 1]) / 2
			block(model, "Arc", CFrame.lookAt(mid, pts[k + 1]), Vector3.new(0.28, 0.28, (pts[k + 1] - pts[k]).Magnitude + 0.2), rgb(255, 245, 160), M.Neon)
		end
		for _, orb in ipairs(orbs) do
			particles(orb, { color = rgb(255, 250, 180), speed = 5, rate = 12, life = 0.3, size = 0.3, light = 1, spread = 180 })
		end
	end
end

DECOR.Ice = function(model, rng, level)
	local ice = rgb(160, 220, 250)
	disc(model, "FrozenPond", CFrame.new(0, TOP + 0.02, 0.4), 0.1, 9.5, rgb(175, 222, 245), M.Ice, { Transparency = 0.05 })
	-- bouquet de cristaux au fond
	local big = level >= 3 and 9.5 or 7.2
	local cluster = {
		{ 0, 0, 2.1, big, 0, 0 }, { -2.1, 0.3, 1.5, big * 0.68, -0.35, 0.1 }, { 2, -0.2, 1.6, big * 0.62, 0.4, -0.1 },
		{ 0.6, 1.4, 1.3, big * 0.5, 0.15, 0.35 }, { -1, -1.3, 1.1, big * 0.4, -0.2, -0.4 }, { 3.4, 0.6, 1, big * 0.35, 0.5, 0.1 },
	}
	for _, c in ipairs(cluster) do
		crystal(model, CFrame.new(c[1], TOP - 0.2, 7.6 + c[2]) * CFrame.Angles(c[6], c[1], c[5]), c[3], c[4], ice, M.Glass, { Transparency = 0.15 })
	end
	local core = ball(model, "Glow", Vector3.new(0, TOP + 0.6, 7.6), 1.2, rgb(200, 245, 255), M.Neon, { Transparency = 0.3 })
	glow(core, rgb(150, 220, 255), 16, 1.2)
	for _, p in ipairs({ { -7, -5.4 }, { 7.2, -5 } }) do
		ball(model, "SnowMound", Vector3.new(p[1], TOP + 0.3, p[2]), Vector3.new(4.4, 2.2, 3.4), WHITE, M.Snow)
	end
	-- blocs de glace sur les côtés
	for _, c in ipairs({ { -7.8, 0.4, 2.2, 0.3 }, { 7.8, 0, 2.6, -0.4 }, { 7.3, 1.8, 1.6, 0.9 } }) do
		block(model, "IceBlock", CFrame.new(c[1], TOP + c[3] / 2 - 0.1, c[2]) * CFrame.Angles(0, c[4], 0), Vector3.new(c[3], c[3], c[3]), ice, M.Ice, { Transparency = 0.1 })
	end
	if level >= 2 then
		pine(model, Vector3.new(-6.4, TOP, 6.3), 1.3)
		pine(model, Vector3.new(6.6, TOP, 6.1), 1.1)
	end
	if level >= 3 then
		local area = emitterArea(model, CFrame.new(0, 13, 0), Vector3.new(18, 0.2, 18))
		particles(area, { color = WHITE, speed = 2, rate = 14, life = 5, size = 0.25, endSize = 0.2, light = 0.3, dir = Enum.NormalId.Bottom, spread = 15 })
	end
end

DECOR.Wind = function(model, rng, level)
	local stone, teal, teal2 = rgb(238, 238, 242), rgb(90, 200, 185), rgb(160, 235, 220)
	-- moulin à vent au fond à droite, ailes face à l'entrée
	local x, z = 5.6, 6.4
	rock(model, rng, Vector3.new(x, TOP + 0.4, z), 3.4, rgb(150, 140, 125), M.Slate)
	disc(model, "Tower", CFrame.new(x, TOP + 2.2, z), 4.4, 4, stone, M.Marble)
	disc(model, "Tower", CFrame.new(x, TOP + 5.9, z), 3, 3.2, stone, M.Marble)
	disc(model, "Band", CFrame.new(x, TOP + 4.45, z), 0.3, 4.2, teal, M.SmoothPlastic)
	block(model, "Door", CFrame.new(x, TOP + 1.2, z - 1.95), Vector3.new(1.2, 2.2, 0.2), WOOD, M.Wood)
	local y = TOP + 7.4
	for _, d in ipairs({ 4, 3, 2, 1 }) do
		disc(model, "Roof", CFrame.new(x, y + 0.4, z), 0.8, d, teal, M.SmoothPlastic)
		y += 0.8
	end
	local hub = Vector3.new(x, TOP + 6.2, z - 1.9)
	local sails = spinner(model, "Sails", CFrame.new(hub), Vector3.zAxis, -1.1)
	ball(sails, "Hub", hub, 1.1, WOOD, M.Wood)
	for k = 0, 3 do
		local turn = CFrame.new(hub) * CFrame.Angles(0, 0, k * math.pi / 2 + 0.3)
		block(sails, "Blade", turn * CFrame.new(0, 2.6, -0.15), Vector3.new(0.35, 5, 0.18), WOOD, M.Wood)
		block(sails, "Sail", turn * CFrame.new(0.7, 2.9, -0.18), Vector3.new(1.1, 4, 0.08), WHITE, M.Fabric)
	end
	-- tourbillon de pierre à gauche : blocs empilés qui tournent et s'élargissent
	local wx, wz = -5.8, 6.6
	rock(model, rng, Vector3.new(wx, TOP + 0.3, wz), 2.6, rgb(150, 140, 125), M.Slate)
	local n = level >= 3 and 12 or 9
	for k = 0, n - 1 do
		local s = 0.7 + k * 0.28
		block(model, "Swirl", CFrame.new(wx + math.sin(k * 0.7) * 0.25, TOP + 0.9 + k * 0.62, wz) * CFrame.Angles(0, k * 0.45, 0),
			Vector3.new(s, 0.5, s * 0.55), k % 2 == 0 and teal2 or WHITE, M.SmoothPlastic)
	end
	-- herbes hautes
	for _, p in ipairs({ { -7.4, -4.6 }, { 7.6, -3.6 }, { -7.9, 0.8 }, { 7.9, 1.6 } }) do
		for k = 0, 2 do
			block(model, "Grass", CFrame.new(p[1] + k * 0.35 - 0.35, TOP + 0.9, p[2]) * CFrame.Angles(0, 0, (k - 1) * 0.3), Vector3.new(0.25, 1.8, 0.25), rgb(110, 190, 110), M.SmoothPlastic)
		end
	end
	if level >= 2 then
		local colors = { rgb(255, 110, 130), rgb(255, 210, 80), rgb(110, 200, 255), rgb(150, 230, 120) }
		for _, p in ipairs({ { -7, -6 }, { 7.4, -6.2 }, { -1.6, 8.6 } }) do
			block(model, "Pole", CFrame.new(p[1], TOP + 1.6, p[2]), Vector3.new(0.22, 3.2, 0.22), WHITE, M.SmoothPlastic)
			local centre = CFrame.new(p[1], TOP + 3.2, p[2] - 0.2)
			local wheel = spinner(model, "Pinwheel", centre, Vector3.zAxis, -3.5)
			for k = 0, 3 do
				block(wheel, "Pinwheel", centre * CFrame.Angles(0, 0, k * math.pi / 2 + 0.6) * CFrame.new(0, 0.6, 0),
					Vector3.new(0.6, 1.2, 0.08), colors[k + 1], M.SmoothPlastic)
			end
		end
	end
	if level >= 3 then
		-- petits îlots flottants au-dessus du fond
		for _, f in ipairs({ { -2.6, 9.2, 8.6, 2.6 }, { 1.4, 11, 8.2, 1.9 } }) do
			local p = Vector3.new(f[1], f[2], f[3])
			disc(model, "Islet", CFrame.new(p), 0.5, f[4], rgb(150, 215, 140), M.Grass)
			rock(model, rng, p - Vector3.new(0, f[4] * 0.3, 0), f[4] * 0.7, rgb(140, 115, 90), M.Ground)
			ball(model, "Cloud", p - Vector3.new(0, f[4] * 0.6, 0), Vector3.new(f[4] * 1.3, f[4] * 0.5, f[4]), WHITE, M.SmoothPlastic)
		end
		local area = emitterArea(model, CFrame.new(0, TOP + 2, 1), Vector3.new(14, 3, 12))
		particles(area, { color = WHITE, speed = 2, rate = 6, life = 1.5, size = 0.3, endSize = 0.6, alpha = 0.4, light = 0.3, dir = Enum.NormalId.Right, spread = 10 })
	end
end

DECOR.Light = function(model, rng, level)
	local gold, marble = rgb(255, 205, 80), rgb(246, 242, 232)
	-- soleil gravé au sol
	disc(model, "Sun", CFrame.new(0, TOP + 0.03, 0), 0.06, 6.5, gold, M.Neon, { Transparency = 0.55 })
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		block(model, "Ray", CFrame.new(onCircle(a, 5.4, TOP + 0.03)) * CFrame.Angles(0, -a, 0), Vector3.new(3, 0.06, 0.45), gold, M.Neon, { Transparency = 0.45 })
	end
	-- colonnes en arc de cercle au fond
	local columns = { 35, 90, 145 }
	if level >= 2 then
		columns = { 20, 55, 90, 125, 160 }
	end
	local centre
	for _, deg in ipairs(columns) do
		local a = math.rad(deg)
		local p = onCircle(a, 8.3, TOP)
		local h = deg == 90 and 7.4 or 6
		block(model, "Plinth", CFrame.new(p + Vector3.new(0, 0.35, 0)), Vector3.new(2.3, 0.7, 2.3), marble, M.Marble)
		disc(model, "Column", CFrame.new(p + Vector3.new(0, 0.7 + h / 2, 0)), h, 1.5, marble, M.Marble)
		disc(model, "Ring", CFrame.new(p + Vector3.new(0, 1.2, 0)), 0.3, 1.8, gold, M.SmoothPlastic)
		block(model, "Capital", CFrame.new(p + Vector3.new(0, 0.95 + h, 0)), Vector3.new(2.3, 0.5, 2.3), level >= 2 and gold or marble, M.Marble)
		local orb = ball(model, "Orb", p + Vector3.new(0, 2 + h, 0), deg == 90 and 1.7 or 1.2, gold, M.Neon)
		if deg == 90 then
			centre = orb
		end
	end
	glow(centre, gold, 18, 1.3)
	if level >= 3 then
		-- auréole dorée au-dessus de la colonne centrale
		local c = centre.Position + Vector3.new(0, 0.2, 0)
		for k = 0, 14 do
			local a = k / 15 * math.pi * 2
			block(model, "Halo", CFrame.new(c) * CFrame.Angles(0, 0, a) * CFrame.new(2.8, 0, 0), Vector3.new(0.4, 1.2, 0.3), gold, M.Neon)
		end
		local area = emitterArea(model, CFrame.new(0, TOP + 0.5, 1), Vector3.new(14, 0.5, 12))
		particles(area, { color = rgb(255, 240, 170), speed = 1, rate = 8, life = 3, size = 0.2, light = 1, spread = 10 })
	end
end

DECOR.Shadow = function(model, rng, level)
	local obsidian, purple, pale = rgb(30, 24, 40), rgb(150, 70, 255), rgb(195, 160, 255)
	local pool = disc(model, "Gloom", CFrame.new(0, TOP + 0.03, 0.4), 0.06, 8.5, purple, M.Neon, { Transparency = 0.65 })
	-- failles lumineuses
	for k = 1, level >= 2 and 5 or 3 do
		local a = rng:NextNumber(0, math.pi * 2)
		block(model, "Rift", CFrame.new(onCircle(a, rng:NextNumber(4.8, 7), TOP + 0.03)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Vector3.new(rng:NextNumber(1.6, 2.8), 0.06, 0.2), purple, M.Neon)
	end
	-- croissant de lune sur un socle d'obsidienne, au fond
	local z = 8.3
	block(model, "Pedestal", CFrame.new(0, TOP + 0.8, z), Vector3.new(3.4, 1.6, 2.8), obsidian, M.Slate)
	block(model, "Pedestal", CFrame.new(0, TOP + 2.2, z), Vector3.new(2.4, 1.2, 2), obsidian, M.Slate)
	block(model, "Pedestal", CFrame.new(0, TOP + 3.1, z), Vector3.new(1.6, 0.6, 1.4), obsidian, M.Slate)
	local r = level >= 3 and 4 or 3.2
	local c = Vector3.new(r * 0.55, TOP + 3.2 + r, z)
	for k = 0, 12 do
		local t = k / 12
		local a = math.pi / 2 + t * math.pi
		local w = 0.25 + 1.1 * math.sin(t * math.pi) * r / 2.5
		block(model, "Moon", CFrame.new(c) * CFrame.Angles(0, 0, a) * CFrame.new(r - w / 2, 0, 0), Vector3.new(w, r * 0.27, 0.6), pale, M.Neon)
	end
	local moonLight = emitterArea(model, CFrame.new(c - Vector3.new(r * 0.6, 0, 0)), Vector3.new(0.5, 0.5, 0.5))
	glow(moonLight, purple, 18, 1.4)
	for _, p in ipairs({ { -6.6, 5.8, 5.6 }, { 6.6, 5.8, 4.8 }, { -7.8, 0.5, 3 }, { 7.8, 0.2, 3.4 } }) do
		crystal(model, CFrame.new(p[1], TOP - 0.2, p[2]) * CFrame.Angles(0, 0.6, 0.12), 1.6, p[3], obsidian, M.Slate)
	end
	if level >= 2 then
		for _, p in ipairs({ { -7.2, 4, -4.8 }, { 7.2, 4.6, -4.4 }, { -3.4, 5.4, 8 } }) do
			ball(model, "DarkOrb", Vector3.new(p[1], TOP + p[2], p[3]), 0.9, purple, M.Neon)
		end
	end
	if level >= 3 then
		particles(pool, { color = rgb(120, 50, 200), color2 = rgb(30, 10, 50), speed = 0.8, rate = 8, life = 2.5, size = 0.8, endSize = 1.4, alpha = 0.5, light = 0.2, spread = 20 })
	end
end

DECOR.Arcane = function(model, rng, level)
	local stone, cyan, pink, violet = rgb(70, 60, 110), rgb(110, 235, 255), rgb(255, 120, 220), rgb(130, 100, 255)
	-- cercle de runes
	local function ring(r, n, color)
		local seg = 2 * math.pi * r / n * 0.7
		for k = 1, n do
			local a = k / n * math.pi * 2
			block(model, "Rune", CFrame.new(onCircle(a, r, TOP + 0.03)) * CFrame.Angles(0, -a - math.pi / 2, 0), Vector3.new(seg, 0.06, 0.28), color, M.Neon, { Transparency = 0.2 })
		end
	end
	ring(7, 22, cyan)
	-- socle et cristal flottant au fond, entouré de petits cubes
	local z = 8.2
	block(model, "Pedestal", CFrame.new(0, TOP + 0.6, z), Vector3.new(3.8, 1.2, 3.8), stone, M.Cobblestone)
	block(model, "Pedestal", CFrame.new(0, TOP + 1.7, z), Vector3.new(2.8, 1, 2.8), stone, M.Cobblestone)
	block(model, "Pedestal", CFrame.new(0, TOP + 2.5, z), Vector3.new(1.8, 0.6, 1.8), stone, M.Cobblestone)
	block(model, "Glyph", CFrame.new(0, TOP + 1.7, z - 1.42), Vector3.new(1.6, 0.4, 0.05), cyan, M.Neon)
	local h = level >= 3 and 5.6 or 4.4
	local centre = Vector3.new(0, TOP + 4.6 + h / 2, z)
	crystal(model, CFrame.new(centre - Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, math.pi / 4, 0), 1.9, h, pink, M.Neon)
	crystal(model, CFrame.new(centre - Vector3.new(0, h / 2 - 0.05, 0)) * CFrame.Angles(math.pi, math.pi / 4, 0), 1.9, h * 0.45, pink, M.Neon)
	local cubes = level >= 3 and 10 or 7
	local orbit = spinner(model, "Orbit", CFrame.new(centre), Vector3.yAxis, 0.8)
	for k = 1, cubes do
		local a = k / cubes * math.pi * 2
		block(orbit, "Orbit", CFrame.new(centre + onCircle(a, 2.9, 0)) * CFrame.Angles(a, a, 0), Vector3.new(0.6, 0.6, 0.6), cyan, M.Neon)
	end
	local light = emitterArea(model, CFrame.new(centre), Vector3.new(0.5, 0.5, 0.5))
	glow(light, violet, 18, 1.5)
	for _, p in ipairs({ { -7.2, -4.8 }, { 7.2, -4.8 }, { -7.8, 1 }, { 7.8, 1 } }) do
		block(model, "Pedestal", CFrame.new(p[1], TOP + 0.6, p[2]), Vector3.new(1.6, 1.2, 1.6), stone, M.Cobblestone)
		crystal(model, CFrame.new(p[1], TOP + 2.2, p[2]) * CFrame.Angles(0.3, 0.8, 0.2), 1, 2.4, cyan, M.Neon)
	end
	if level >= 2 then
		ring(4.3, 14, violet)
		for _, x in ipairs({ -6.4, 6.4 }) do
			block(model, "Obelisk", CFrame.new(x, TOP + 2.5, 6.2), Vector3.new(1.3, 5, 1.3), stone, M.Cobblestone)
			roof(model, "Obelisk", CFrame.new(x, TOP + 5.5, 6.2), 1.3, 1, 1.3, stone, M.Cobblestone)
			block(model, "Glyph", CFrame.new(x, TOP + 3, 6.2 - 0.67), Vector3.new(0.3, 3, 0.05), cyan, M.Neon)
		end
	end
	if level >= 3 then
		particles(light, { color = pink, color2 = cyan, speed = 1.2, rate = 10, life = 2, size = 0.25, light = 1, spread = 180 })
	end
end

-- Matières de chaque élément : côté de l'île, sol, bordure colorée, bord
local HABITATS = {
	Fire = { side = rgb(88, 58, 50), sideMat = M.Basalt, top = rgb(140, 78, 54), topMat = M.Basalt, trim = rgb(255, 120, 40),
		rimColor = rgb(74, 50, 44), rimMat = M.Basalt },
	Water = { side = rgb(110, 120, 135), sideMat = M.Slate, top = rgb(228, 212, 165), topMat = M.Sand, trim = rgb(70, 170, 240),
		rimColor = rgb(130, 140, 155), rimMat = M.Slate },
	Nature = { side = rgb(115, 82, 52), sideMat = M.Ground, top = rgb(92, 172, 72), topMat = M.Grass, trim = rgb(150, 215, 90),
		rimColor = rgb(125, 135, 115), rimMat = M.Rock },
	Earth = { side = rgb(130, 88, 55), sideMat = M.Rock, top = rgb(205, 165, 115), topMat = M.Sandstone, trim = rgb(230, 170, 95),
		rimColor = rgb(170, 112, 70), rimMat = M.Sandstone },
	Electric = { side = rgb(60, 62, 75), sideMat = M.Metal, top = rgb(72, 74, 90), topMat = M.DiamondPlate, trim = rgb(255, 215, 60),
		rim = "hazard" },
	Ice = { side = rgb(140, 190, 220), sideMat = M.Glacier, top = rgb(238, 246, 255), topMat = M.Snow, trim = rgb(150, 220, 255),
		rim = "shard", rimColor = rgb(165, 220, 250), rimMat = M.Glass, rimExtra = { Transparency = 0.15 } },
	Wind = { side = rgb(125, 105, 80), sideMat = M.Ground, top = rgb(160, 220, 155), topMat = M.Grass, trim = rgb(150, 235, 215),
		rim = "cloud" },
	Light = { side = rgb(225, 215, 190), sideMat = M.Marble, top = rgb(246, 242, 232), topMat = M.Marble, trim = rgb(255, 205, 80),
		rimColor = rgb(235, 228, 205), rimMat = M.Marble },
	Shadow = { side = rgb(32, 26, 42), sideMat = M.Slate, top = rgb(52, 42, 66), topMat = M.Slate, trim = rgb(150, 70, 255),
		rim = "spike", rimColor = rgb(28, 22, 36), rimMat = M.Slate },
	Arcane = { side = rgb(55, 48, 92), sideMat = M.Cobblestone, top = rgb(82, 72, 130), topMat = M.Pavement, trim = rgb(130, 100, 255),
		rimColor = rgb(90, 80, 140), rimMat = M.Cobblestone },
}

local function buildHabitat(model, element, level)
	local style = HABITATS[element] or HABITATS.Fire
	-- même tirage pour un élément donné : le serveur et l'aperçu du client voient le même habitat
	local seed = 0
	for i = 1, #element do
		seed = seed * 31 + string.byte(element, i)
	end
	local rng = Random.new(seed)
	-- socle invisible : pivot du modèle et appui des prompts
	local base = block(model, "Base", CFrame.new(0, 0.5, 0), Vector3.new(HALF * 2, 1, HALF * 2), WHITE, M.SmoothPlastic, {
		Transparency = 1, CanCollide = false, CastShadow = false,
	})
	platform(model, rng, style, level)
	local decorate = DECOR[element]
	if decorate then
		decorate(model, rng, level)
	end
	return base, signPost(model, style)
end

-- Briques de construction prêtées à FarmBuilder
local KIT = {
	block = block, disc = disc, ball = ball, roof = roof, crystal = crystal, glow = glow,
	particles = particles, emitterArea = emitterArea, spinner = spinner,
}

-- Ombres retirées des petites pièces (plus grand côté sous 2 studs) et des pièces plates (moins de 0,3 stud de
-- haut) : elles se voient à peine et coûtent des dessins. Même règle que tools/studio/optimize_world.luau.
local function trimShadows(model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.CastShadow then
			local s, cf = p.Size, p.CFrame
			local height = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
			if math.max(s.X, s.Y, s.Z) < 2 or height < 0.3 then
				p.CastShadow = false
			end
		end
	end
end

-- Construit un bâtiment. Renvoie le modèle et une table de références :
-- { base, sign } et, pour les fermes, beds (positions des plants par emplacement) et crops (leur dossier)
function BuildingBuilder.Build(kind, element, level)
	level = level or 1
	local model = Instance.new("Model")
	model.Name = kind
	local refs = {}
	if kind == "habitat" then
		refs.base, refs.sign = buildHabitat(model, element, level)
	else
		refs = FarmBuilder.Build(KIT, model, level)
		local crops = Instance.new("Folder")
		crops.Name = "Crops"
		crops.Parent = model
		refs.crops = crops
	end
	model.PrimaryPart = refs.base
	model.WorldPivot = CFrame.identity
	trimShadows(model)
	return model, refs
end

----------------------------------------------------------------------
-- Terrain sauvage : décor des zones pas encore achetées (disparaît avec la zone)
----------------------------------------------------------------------
-- Pièces sans collision ni requête (le placement et les invites passent au travers).
-- style : "meadow" (île principale), "volcanic" ou "frozen" (îles bonus).

local WILD = { CanCollide = false, CanQuery = false, CanTouch = false }

local WILD_ITEMS = {
	meadow = function(model, rng, p)
		local r = rng:NextNumber()
		if r < 0.3 then -- touffe d'herbes hautes
			for k = -1, 1 do
				block(model, "Grass", CFrame.new(p + Vector3.new(k * 0.35, 0.8, rng:NextNumber(-0.2, 0.2))) * CFrame.Angles(0, rng:NextNumber(0, 3), k * 0.25),
					Vector3.new(0.25, rng:NextNumber(1.2, 2), 0.25), rgb(98, 170, 82), M.Grass, WILD)
			end
		elseif r < 0.6 then -- petit bouquet de fleurs
			Flowers.Patch(model, CFrame.new(p), 3, 0.9, rng)
		elseif r < 0.75 then -- rocher
			local s = rng:NextNumber(1, 2.2)
			block(model, "Rock", CFrame.new(p + Vector3.new(0, s * 0.3, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				Vector3.new(s * 1.3, s * 0.8, s), rgb(150, 150, 145), M.Slate, WILD)
		elseif r < 0.9 then -- buisson
			ball(model, "Bush", p + Vector3.new(0, 0.7, 0), Vector3.new(2.4, 1.6, 2.1), rgb(86, 160, 70), M.Grass, WILD)
		else -- champignons
			for k = 1, 2 do
				local q = p + Vector3.new(k * 0.7 - 1, 0, rng:NextNumber(-0.5, 0.5))
				block(model, "MushroomStem", CFrame.new(q + Vector3.new(0, 0.35, 0)), Vector3.new(0.3, 0.7, 0.3), rgb(245, 235, 215), M.SmoothPlastic, WILD)
				ball(model, "MushroomCap", q + Vector3.new(0, 0.75, 0), Vector3.new(0.9, 0.45, 0.9), rgb(220, 70, 60), M.SmoothPlastic, WILD)
			end
		end
	end,
	volcanic = function(model, rng, p)
		local r = rng:NextNumber()
		if r < 0.4 then -- roche sombre
			local s = rng:NextNumber(1, 2.6)
			block(model, "Rock", CFrame.new(p + Vector3.new(0, s * 0.3, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				Vector3.new(s * 1.3, s * 0.8, s), rgb(58, 46, 44), M.Basalt, WILD)
		elseif r < 0.7 then -- fissure de lave
			block(model, "Lava", CFrame.new(p + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
				Vector3.new(rng:NextNumber(2, 4), 0.1, 0.35), rgb(255, 110, 30), M.Neon, WILD)
		else -- éclat d'obsidienne
			local h = rng:NextNumber(1.5, 3)
			block(model, "Obsidian", CFrame.new(p + Vector3.new(0, h / 2 - 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6), rng:NextNumber(-0.25, 0.25)),
				Vector3.new(0.8, h, 0.8), rgb(40, 30, 45), M.Glass, WILD)
		end
	end,
	frozen = function(model, rng, p)
		local r = rng:NextNumber()
		if r < 0.4 then -- congère
			ball(model, "Snow", p + Vector3.new(0, 0.3, 0), Vector3.new(rng:NextNumber(2, 3.5), 1.2, rng:NextNumber(2, 3)), rgb(245, 250, 255), M.Snow, WILD)
		elseif r < 0.7 then -- éclat de glace
			local h = rng:NextNumber(1.5, 3.2)
			block(model, "Ice", CFrame.new(p + Vector3.new(0, h / 2 - 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				Vector3.new(0.8, h, 0.8), rgb(170, 225, 255), M.Glass, merge({ Transparency = 0.2 }, WILD))
		else -- petit sapin enneigé
			for k, d in ipairs({ 2.4, 1.7, 1 }) do
				disc(model, "Pine", CFrame.new(p + Vector3.new(0, 0.6 + k * 0.8, 0)), 0.9, d, k % 2 == 1 and rgb(60, 120, 90) or rgb(240, 248, 255), M.SmoothPlastic, WILD)
			end
		end
	end,
}

-- Remplit le rectangle w × d centré sur cf (au niveau du sol) ; même tirage pour la même graine.
function BuildingBuilder.BuildWildLand(model, cf, w, d, style, seedText)
	local seed = 7
	for i = 1, #seedText do
		seed = (seed * 31 + string.byte(seedText, i)) % 2147483647
	end
	local rng = Random.new(seed)
	local item = WILD_ITEMS[style] or WILD_ITEMS.meadow
	local count = math.floor(w * d / 85)
	local folder = Instance.new("Model")
	folder.Name = "Wild"
	for _ = 1, count do
		local lp = Vector3.new(rng:NextNumber(-w / 2 + 2, w / 2 - 2), 0, rng:NextNumber(-d / 2 + 2, d / 2 - 2))
		item(folder, rng, lp)
	end
	-- construit au repère local puis posé sur cf
	folder.WorldPivot = CFrame.identity
	folder:PivotTo(cf)
	folder.Parent = model
	trimShadows(folder)
	return folder
end

----------------------------------------------------------------------
-- Couveuse : tour de pierre à toit rouge, un nid par niveau (1 à 5)
----------------------------------------------------------------------
-- Repère : centre du socle de la couveuse (sa face du dessus à y = 0,5), l'entrée du côté -Z.
-- Nids dans l'ordre où ils apparaissent : deux socles devant la tour, un balcon sur le premier
-- étage, deux balcons sur le second. Le niveau 5 ajoute une couronne dorée et des étincelles.

local HG = 0.5 -- dessus du socle
local TOWER = Vector3.new(0, 0, 3) -- axe de la tour (reculée pour laisser une cour devant)
local STONE, STONE_DARK = rgb(228, 208, 162), rgb(190, 166, 122)
local TERRACOTTA, STRAW, STRAW_DARK = rgb(200, 86, 62), rgb(222, 182, 98), rgb(150, 108, 58)
local WARM = rgb(255, 190, 90)

-- Nid de paille : un fond et une couronne de brindilles ; top = dessus du support
local function nest(model, top)
	disc(model, "NestBed", CFrame.new(top + Vector3.new(0, 0.18, 0)), 0.36, 3.3, STRAW_DARK, M.Fabric)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local p = top + onCircle(a, 1.5, 0.5)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		block(model, "Twig", CFrame.lookAt(p, p + tangent) * CFrame.Angles(0, 0, k % 2 == 0 and 0.3 or -0.3),
			Vector3.new(0.42, 0.42, 1.35), k % 3 == 0 and STRAW_DARK or STRAW, M.Fabric)
	end
	return top + Vector3.new(0, 1.75, 0) -- centre de l'œuf posé dans le nid
end

-- Balcon en bois accroché à la tour (angle a autour de l'axe, rayon r, hauteur y) : plancher et deux consoles
local function balcony(model, a, r, y)
	local centre = TOWER + onCircle(a, r, y)
	disc(model, "Balcony", CFrame.new(centre), 0.4, 3.8, WOOD, M.WoodPlanks)
	local inward = (Vector3.new(TOWER.X, y, TOWER.Z) - centre).Unit
	local side = inward:Cross(Vector3.yAxis)
	for _, s in ipairs({ -0.9, 0.9 }) do
		local foot = centre + inward * 1.6 + side * s - Vector3.new(0, 1.6, 0)
		local head = centre + side * s - Vector3.new(0, 0.2, 0)
		block(model, "Bracket", CFrame.lookAt((foot + head) / 2, head), Vector3.new(0.3, 0.3, (head - foot).Magnitude), WOOD, M.Wood)
	end
	return centre + Vector3.new(0, 0.2, 0)
end

-- Fenêtre : encadrement sombre et lueur chaude, sur le mur d'un étage (rayon r, hauteur y)
local function window(model, a, r, y)
	local p = TOWER + onCircle(a, r, y)
	local look = CFrame.lookAt(p, Vector3.new(TOWER.X, y, TOWER.Z))
	block(model, "Window", look, Vector3.new(1, 1.7, 0.3), STONE_DARK, M.Sandstone)
	block(model, "WindowGlow", look * CFrame.new(0, -0.05, 0.12), Vector3.new(0.6, 1.3, 0.12), WARM, M.Neon, { Transparency = 0.25 })
end

function BuildingBuilder.BuildHatchery(level)
	level = math.clamp(level or 1, 1, 5)
	local model = Instance.new("Model")
	model.Name = "Tower"
	local rng = Random.new(4242)

	-- cour pavée et muret circulaire, ouvert devant
	disc(model, "Floor", CFrame.new(0, HG + 0.2, 0), 0.4, 23, rgb(214, 204, 178), M.Cobblestone)
	local gap = 0.42
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		local d = math.abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2)))
		if d > gap then
			local p = onCircle(a, 11, HG + 0.4 + 0.75)
			local look = CFrame.lookAt(p, Vector3.new(0, p.Y, 0))
			block(model, "Wall", look, Vector3.new(3, 1.5, 1.1), STONE, M.Sandstone)
			block(model, "WallCap", look * CFrame.new(0, 0.85, 0), Vector3.new(3.1, 0.25, 1.3), STONE_DARK, M.Sandstone)
		end
	end
	-- piliers de l'entrée et lanternes
	for _, s in ipairs({ -1, 1 }) do
		local p = onCircle(-math.pi / 2 + s * (gap + 0.06), 11, HG + 1.9)
		block(model, "GatePost", CFrame.new(p), Vector3.new(1.5, 3, 1.5), STONE_DARK, M.Sandstone)
		block(model, "GateCap", CFrame.new(p + Vector3.new(0, 1.65, 0)), Vector3.new(1.8, 0.3, 1.8), STONE, M.Sandstone)
		local lantern = ball(model, "Lantern", p + Vector3.new(0, 2.3, 0), 0.9, WARM, M.Neon)
		glow(lantern, WARM, 12, 1)
	end
	-- pas japonais de l'entrée jusqu'à la porte
	for k = 0, 4 do
		local z = -9.6 + k * 1.75
		block(model, "Path", CFrame.new(rng:NextNumber(-0.3, 0.3), HG + 0.45, z) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0),
			Vector3.new(1.6, 0.12, 1.2), rgb(165, 160, 150), M.Slate)
	end

	-- tour : deux étages ronds et un toit conique
	local function at(y)
		return CFrame.new(TOWER.X, y, TOWER.Z)
	end
	disc(model, "Plinth", at(HG + 0.9), 1, 9.6, STONE_DARK, M.Sandstone)
	disc(model, "Tier1", at(HG + 0.4 + 3.9), 7.8, 8.6, STONE, M.Sandstone)
	disc(model, "Ledge", at(HG + 8.5), 0.6, 9.8, STONE_DARK, M.Sandstone)
	disc(model, "Tier2", at(HG + 11.3), 5, 6.6, STONE, M.Sandstone)
	disc(model, "Ledge", at(HG + 13.95), 0.5, 7.6, STONE_DARK, M.Sandstone)
	local y = HG + 14.2
	for _, d in ipairs({ 7.4, 6.2, 5, 3.8, 2.6, 1.4 }) do
		disc(model, "Roof", at(y + 0.4), 0.8, d, TERRACOTTA, M.SmoothPlastic)
		y += 0.8
	end
	block(model, "FlagPole", at(y + 1.2), Vector3.new(0.2, 2.4, 0.2), WOOD, M.Wood)
	block(model, "Flag", at(y + 1.9) * CFrame.new(0.75, 0, 0), Vector3.new(1.3, 0.8, 0.08),
		level >= 5 and rgb(255, 205, 70) or rgb(255, 120, 170), M.Fabric)
	-- porte d'entrée en arc
	local door = TOWER + onCircle(-math.pi / 2, 4.3, HG + 2.2)
	block(model, "DoorFrame", CFrame.new(door + Vector3.new(0, 0.2, 0.05)), Vector3.new(2.9, 4.1, 0.4), STONE_DARK, M.Sandstone)
	block(model, "Door", CFrame.new(door - Vector3.new(0, 0.2, 0.1)), Vector3.new(2.1, 3.2, 0.3), WOOD, M.WoodPlanks)
	disc(model, "DoorArch", CFrame.new(door + Vector3.new(0, 1.4, -0.1)) * CFrame.Angles(math.pi / 2, 0, 0), 0.3, 2.1, WOOD, M.WoodPlanks)
	ball(model, "DoorKnob", door + Vector3.new(0.65, -0.3, -0.3), 0.3, GOLD, M.Metal)
	-- fenêtres éclairées
	for _, a in ipairs({ -math.pi / 2 - 1.1, -math.pi / 2 + 1.1, 0.4, math.pi - 0.4 }) do
		window(model, a, 4.3, HG + 5.6)
	end
	for _, a in ipairs({ -math.pi / 2, -math.pi / 2 + 2.1, -math.pi / 2 - 2.1 }) do
		window(model, a, 3.3, HG + 11.6)
	end
	-- escalier qui s'enroule par la gauche jusqu'au premier étage
	for k = 0, 10 do
		local a = -math.pi / 2 - 0.95 - k * 0.22
		local h = (k + 1) * 0.72
		local p = TOWER + onCircle(a, 5.4, HG + h / 2)
		block(model, "Stair", CFrame.lookAt(p, Vector3.new(TOWER.X, p.Y, TOWER.Z)), Vector3.new(1.35, h, 2), STONE_DARK, M.Sandstone)
	end
	-- lierre sous la corniche et buissons dans la cour
	for _, a in ipairs({ -0.4, 0.9, 2.3, -2.9 }) do
		local p = TOWER + onCircle(a, 4.32, HG + 7)
		block(model, "Ivy", CFrame.lookAt(p, Vector3.new(TOWER.X, p.Y, TOWER.Z)), Vector3.new(1.3, rng:NextNumber(2, 3.4), 0.2), rgb(96, 160, 76), M.Grass)
	end
	for _, p in ipairs({ { 8.4, -5.6 }, { -8.6, -4.8 }, { 8.6, 4.6 }, { -6.6, 7.4 }, { 5.8, 8.2 }, { -9.2, 1.6 } }) do
		ball(model, "Bush", Vector3.new(p[1], HG + 0.9, p[2]), Vector3.new(2.4, 1.8, 2.2), rgb(102, 172, 80), M.Grass)
	end

	-- nids : un par niveau
	local spots = {}
	for _, x in ipairs({ 4.8, -4.8 }) do
		if #spots < level then
			disc(model, "NestStand", CFrame.new(x, HG + 0.7, -4.2), 1.4, 3.9, STONE_DARK, M.Sandstone)
			table.insert(spots, nest(model, Vector3.new(x, HG + 1.4, -4.2)))
		end
	end
	if level >= 3 then
		table.insert(spots, nest(model, balcony(model, 0.15, 5.7, HG + 5.2)))
	end
	for _, s in ipairs({ -1, 1 }) do
		if #spots < level then
			table.insert(spots, nest(model, balcony(model, -math.pi / 2 + s * 0.8, 4.7, HG + 10.1)))
		end
	end

	-- niveau 5 : couronne dorée au sommet et étincelles
	if level >= 5 then
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			block(model, "Crown", CFrame.new(TOWER + onCircle(a, 3.9, HG + 14.45)) * CFrame.Angles(0, -a, 0), Vector3.new(0.5, 0.9, 1.2), GOLD, M.Neon)
		end
		local area = emitterArea(model, CFrame.new(TOWER + Vector3.new(0, HG + 10, 0)), Vector3.new(9, 8, 9))
		particles(area, { color = rgb(255, 225, 120), speed = 0.6, rate = 6, life = 2.5, size = 0.25, light = 1, spread = 180 })
	end

	model.WorldPivot = CFrame.identity
	trimShadows(model)
	return model, spots
end

----------------------------------------------------------------------
-- Bâtiments fixes de l'île : sanctuaire de croisement et boutique (pivot au sol, avant côté -Z)
----------------------------------------------------------------------

function BuildingBuilder.BuildSanctuary()
	local model = Instance.new("Model")
	model.Name = "SanctuaryBuilding"
	SanctuaryBuilder.Build(KIT, model)
	trimShadows(model)
	return model
end

function BuildingBuilder.BuildShop()
	local model = Instance.new("Model")
	model.Name = "ShopBuilding"
	ShopBuilder.Build(KIT, model)
	trimShadows(model)
	return model
end

-- Monument des classements, sur l'île centrale
function BuildingBuilder.BuildLeaderboard()
	local model = Instance.new("Model")
	model.Name = "LeaderboardMonument"
	LeaderboardBuilder.Build(KIT, model)
	trimShadows(model)
	return model
end

return BuildingBuilder
