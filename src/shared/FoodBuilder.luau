-- Dragon Haven : modèles 3D des aliments (Config.Foods) et de leurs plants.
--   FoodBuilder.Build(foodId)                       l'aliment, centré, ~2 studs (icônes des menus, récolte)
--   FoodBuilder.BuildPlant(parent, cf, foodId, stage) un plant au pied de cf ; stage 1 pousse, 2 jeune, 3 prêt
-- Tout est en pièces simples : rien à importer dans la place. Chaque aliment a sa propre silhouette.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))

local FoodBuilder = {}

local M = Enum.Material
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local LEAF, LEAF_LIGHT, LEAF_DARK = rgb(88, 180, 72), rgb(140, 214, 90), rgb(52, 128, 62)
local STEM = rgb(120, 84, 52)
local TAU = math.pi * 2

local function part(parent, name, cf, size, color, material, shape)
	local p = Instance.new(shape == "wedge" and "WedgePart" or "Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape == "cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.CFrame = cf
	if shape == "blob" then
		-- une Part « Ball » reste une sphère parfaite : le SpecialMesh permet des ellipsoïdes
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = parent
	return p
end

-- Ellipsoïde (size = diamètres)
local function blob(parent, name, cf, size, color, material)
	if typeof(cf) == "Vector3" then
		cf = CFrame.new(cf)
	end
	if type(size) == "number" then
		size = Vector3.new(size, size, size)
	end
	return part(parent, name, cf, size, color, material, "blob")
end
FoodBuilder.Blob = blob

-- Tige ou feuille allongée partant du pied cf, dans la direction +Y de cf
local function shoot(parent, name, cf, w, h, d, color, material)
	return blob(parent, name, cf * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d), color, material)
end

-- Repère au point p, tourné de a autour de Y puis penché vers l'extérieur
local function lean(cf, a, tilt, r, y)
	return cf * CFrame.Angles(0, a, 0) * CFrame.new(0, y or 0, r or 0) * CFrame.Angles(tilt, 0, 0)
end

----------------------------------------------------------------------
-- Aliments
----------------------------------------------------------------------

local function carrot(m, cf, s)
	shoot(m, "Root", cf * CFrame.new(0, -0.95 * s, 0), 0.62 * s, 1.9 * s, 0.62 * s, rgb(255, 130, 40))
	for i, y in ipairs({ -0.35, 0.05, 0.4 }) do
		local w = 0.44 + i * 0.05
		blob(m, "Ring", cf * CFrame.new(0, y * s, 0), Vector3.new(w * 1.28, 0.07, w * 1.28) * s, rgb(226, 98, 24))
	end
	for k = 0, 2 do
		shoot(m, "Leaves", lean(cf, k * TAU / 3, 0.45, 0.05, 0.75 * s), 0.2 * s, 1 * s, 0.2 * s, k == 0 and LEAF_LIGHT or LEAF)
	end
end

local function bulb(m, cf, s, color)
	blob(m, "Bulb", cf, Vector3.new(0.95, 1.05, 0.95) * s, color)
	shoot(m, "Tip", cf * CFrame.new(0, 0.25 * s, 0), 0.42 * s, 0.95 * s, 0.42 * s, color:Lerp(Color3.new(1, 1, 1), 0.35))
	for k = 0, 2 do
		blob(m, "Vein", cf * CFrame.Angles(0, k * math.pi / 3, 0), Vector3.new(0.09, 1.08, 0.98) * s, rgb(70, 150, 215))
	end
	for k = 0, 2 do
		shoot(m, "Rootlet", lean(cf, k * TAU / 3, math.pi - 0.5, 0.1, -0.35 * s), 0.12 * s, 0.6 * s, 0.12 * s, rgb(205, 236, 250))
	end
end

local function mushroom(m, cf, s)
	blob(m, "Stalk", cf * CFrame.new(0, 0.4 * s, 0), Vector3.new(0.55, 1, 0.55) * s, rgb(250, 232, 190))
	blob(m, "Gills", cf * CFrame.new(0, 0.82 * s, 0), Vector3.new(1.25, 0.3, 1.25) * s, rgb(176, 112, 40))
	blob(m, "Cap", cf * CFrame.new(0, 1.02 * s, 0), Vector3.new(1.45, 0.85, 1.45) * s, rgb(236, 172, 44))
	for k = 0, 3 do
		local a = k * TAU / 4 + 0.5
		blob(m, "Spot", cf * CFrame.new(math.cos(a) * 0.45 * s, 1.27 * s, math.sin(a) * 0.45 * s), 0.24 * s, rgb(255, 240, 160), M.Neon)
	end
end

-- Étoile à 5 branches dans le plan XY de cf
local function star(m, name, cf, r, w, depth, color, material)
	for k = 0, 4 do
		local arm = cf * CFrame.Angles(0, 0, k * TAU / 5)
		blob(m, name, arm * CFrame.new(0, r * 0.45, 0), Vector3.new(w, r * 1.15, depth), color, material)
	end
end

local BUILD = {}

-- Grappe de baies rouges, feuilles vertes au sommet
function BUILD.EmberBerries(m)
	local red, dark = rgb(238, 56, 44), rgb(196, 30, 40)
	local spots = { { 0, -0.75, 0 }, { -0.42, -0.2, -0.12 }, { 0.42, -0.2, -0.12 }, { 0, -0.15, 0.42 }, { 0, -0.12, -0.5 },
		{ -0.62, 0.38, 0.1 }, { 0.62, 0.38, 0.1 }, { 0, 0.42, -0.4 }, { 0, 0.42, 0.45 } }
	for i, p in ipairs(spots) do
		local v = Vector3.new(p[1], p[2], p[3])
		blob(m, "Berry", v, 0.78, i % 3 == 0 and dark or red)
		blob(m, "Shine", v + Vector3.new(0.12, 0.18, -0.29), 0.16, rgb(255, 196, 120), M.Neon)
	end
	for k = 0, 3 do
		shoot(m, "Leaf", lean(CFrame.identity, k * TAU / 4 + 0.6, 1.15, 0.05, 0.75), 0.5, 1, 0.12, k % 2 == 0 and LEAF or LEAF_LIGHT)
	end
	part(m, "Stem", CFrame.new(0, 1.05, 0), Vector3.new(0.14, 0.6, 0.14), STEM, M.Wood)
end

-- Pomme dorée à deux lobes
function BUILD.SunApples(m)
	local gold, light = rgb(255, 192, 44), rgb(255, 226, 120)
	blob(m, "Apple", Vector3.new(-0.22, -0.05, 0), Vector3.new(1.55, 1.75, 1.7), gold)
	blob(m, "Apple", Vector3.new(0.22, -0.05, 0), Vector3.new(1.55, 1.75, 1.7), gold)
	blob(m, "Blush", Vector3.new(0.35, -0.3, -0.28), Vector3.new(1.2, 1.1, 1.2), rgb(255, 146, 40))
	blob(m, "Shine", Vector3.new(-0.42, 0.3, -0.62), Vector3.new(0.35, 0.5, 0.2), light, M.Neon)
	part(m, "Stem", CFrame.new(0.04, 1, 0) * CFrame.Angles(0, 0, -0.2), Vector3.new(0.16, 0.65, 0.16), STEM, M.Wood)
	shoot(m, "Leaf", CFrame.new(0.05, 0.95, 0) * CFrame.Angles(0, 0, -1.15), 0.45, 1, 0.14, LEAF)
end

-- Botte de trois carottes
function BUILD.SweetRoots(m)
	carrot(m, CFrame.new(-0.55, 0, 0.1) * CFrame.Angles(0, 0, -0.35), 0.95)
	carrot(m, CFrame.new(0.55, 0, 0.1) * CFrame.Angles(0, 0, 0.35), 0.95)
	carrot(m, CFrame.new(0, -0.05, -0.3), 1.1)
	blob(m, "Tie", CFrame.new(0, 0.62, -0.1), Vector3.new(1.35, 0.22, 0.95), rgb(214, 176, 110), M.Fabric)
end

-- Melon rond orange à bandes vertes
function BUILD.SolarMelons(m)
	blob(m, "Melon", Vector3.zero, Vector3.new(2.1, 1.95, 2.1), rgb(255, 160, 44))
	for k = 0, 4 do
		blob(m, "Stripe", CFrame.Angles(0, k * math.pi / 5, 0), Vector3.new(0.42, 2.0, 2.2), k % 2 == 0 and rgb(76, 160, 62) or rgb(120, 190, 70))
	end
	part(m, "Stem", CFrame.new(0, 1.1, 0) * CFrame.Angles(0.2, 0, 0.25), Vector3.new(0.2, 0.5, 0.2), LEAF_DARK)
	shoot(m, "Leaf", CFrame.new(0, 0.98, 0) * CFrame.Angles(0.2, 0, -1.2), 0.65, 1.05, 0.14, LEAF)
	shoot(m, "Leaf", CFrame.new(0, 0.98, 0) * CFrame.Angles(-0.2, 0, 1.25), 0.5, 0.8, 0.14, LEAF_LIGHT)
end

-- Fruit violet lumineux, collerette de feuilles, goutte de nectar
function BUILD.MysticNectar(m)
	blob(m, "Fruit", Vector3.new(0, -0.1, 0), Vector3.new(1.85, 1.8, 1.85), rgb(140, 58, 214))
	local halo = blob(m, "Halo", Vector3.new(0, -0.1, 0), Vector3.new(2.15, 2.1, 2.15), rgb(200, 120, 255), M.Neon)
	halo.Transparency = 0.8
	for k = 0, 5 do
		local a = k * TAU / 6 + 0.3
		local y = k % 2 == 0 and 0.12 or -0.42
		blob(m, "Glow", Vector3.new(math.cos(a) * 0.84, y - 0.05, math.sin(a) * 0.84), 0.28, rgb(226, 120, 255), M.Neon)
	end
	for k = 0, 4 do
		shoot(m, "Leaf", lean(CFrame.identity, k * TAU / 5, 1.2, 0.05, 0.8), 0.48, 0.95, 0.13, k % 2 == 0 and LEAF or LEAF_LIGHT)
	end
	shoot(m, "Stem", CFrame.new(0, 0.75, 0), 0.18, 0.65, 0.18, LEAF_DARK)
	blob(m, "Drop", Vector3.new(0, -1.1, 0), Vector3.new(0.3, 0.45, 0.3), rgb(255, 160, 240), M.Neon)
end

-- Trois bulbes bleu glacé
function BUILD.DragonRoots(m)
	bulb(m, CFrame.new(-0.6, -0.15, 0.1) * CFrame.Angles(0, 0, 0.3), 0.95, rgb(126, 206, 246))
	bulb(m, CFrame.new(0.6, -0.15, 0.1) * CFrame.Angles(0, 0, -0.3), 0.95, rgb(126, 206, 246))
	bulb(m, CFrame.new(0, 0, -0.35), 1.2, rgb(158, 224, 252))
	for _, s in ipairs({ -1, 1 }) do
		shoot(m, "Leaf", CFrame.new(s * 0.15, 0.85, 0.1) * CFrame.Angles(0, 0, -s * 0.5), 0.3, 0.95, 0.12, rgb(92, 200, 176))
	end
end

-- Pitaya : corps rose, écailles à pointe verte
function BUILD.DragonFruits(m)
	local pink = rgb(238, 56, 128)
	blob(m, "Fruit", Vector3.new(0, -0.1, 0), Vector3.new(1.6, 1.95, 1.6), pink)
	for row = 0, 2 do
		for k = 0, 4 do
			local a = k * TAU / 5 + row * 0.6
			local y = -0.65 + row * 0.5
			local r = row == 1 and 0.62 or 0.52
			local cf = lean(CFrame.identity, a, 0.55, r, y)
			shoot(m, "Scale", cf, 0.42, 0.75, 0.16, rgb(255, 104, 160))
			blob(m, "ScaleTip", cf * CFrame.new(0, 0.7, 0), Vector3.new(0.18, 0.32, 0.12), LEAF_LIGHT)
		end
	end
	for k = 0, 3 do
		shoot(m, "Crown", lean(CFrame.identity, k * TAU / 4, 0.35, 0.1, 0.7), 0.24, 0.85, 0.12, k % 2 == 0 and LEAF or LEAF_LIGHT)
	end
end

-- Étoile violette, petite étoile d'or lumineuse au centre
function BUILD.AstralFruits(m)
	star(m, "Star", CFrame.identity, 1.15, 0.85, 0.7, rgb(120, 76, 228))
	blob(m, "Heart", Vector3.zero, Vector3.new(1.25, 1.25, 0.95), rgb(146, 104, 245))
	star(m, "GoldStar", CFrame.new(0, 0, -0.44), 0.52, 0.26, 0.2, rgb(255, 212, 80), M.Neon)
	star(m, "GoldStar", CFrame.new(0, 0, 0.44), 0.52, 0.26, 0.2, rgb(255, 212, 80), M.Neon)
	for k = 0, 4 do
		blob(m, "Tip", CFrame.Angles(0, 0, k * TAU / 5) * CFrame.new(0, 1.12, 0), 0.22, rgb(200, 170, 255), M.Neon)
	end
end

-- Trio de champignons dorés
function BUILD.AncientTruffles(m)
	mushroom(m, CFrame.new(0, -0.75, -0.1), 1.25)
	mushroom(m, CFrame.new(-0.95, -0.75, 0.1) * CFrame.Angles(0, 0, 0.18), 0.8)
	mushroom(m, CFrame.new(0.92, -0.75, 0.15) * CFrame.Angles(0, 0, -0.2), 0.68)
	blob(m, "Moss", CFrame.new(0, -0.78, 0), Vector3.new(2.3, 0.4, 1.4), rgb(104, 140, 66), M.Grass)
end

function FoodBuilder.Build(foodId)
	local model = Instance.new("Model")
	model.Name = foodId
	local build = BUILD[foodId]
	assert(build, "Aliment sans modèle : " .. tostring(foodId))
	build(model)
	model.WorldPivot = CFrame.identity
	return model
end

----------------------------------------------------------------------
-- Plants (environ 2 studs de haut une fois prêts)
----------------------------------------------------------------------

-- Touffe de feuilles : n feuilles penchées autour du pied
local function tuft(m, cf, n, h, w, tilt, color, color2)
	for k = 0, n - 1 do
		shoot(m, "Leaf", lean(cf, k * TAU / n, tilt, 0.05), w, h, 0.14, k % 2 == 0 and color or (color2 or color))
	end
end

local PLANT = {}

function PLANT.EmberBerries(m, cf, ready)
	blob(m, "Bush", cf * CFrame.new(0, 0.7, 0), Vector3.new(1.7, 1.4, 1.7), LEAF_DARK, M.Grass)
	blob(m, "Bush", cf * CFrame.new(0.2, 1.15, 0.1), Vector3.new(1.2, 0.95, 1.2), LEAF, M.Grass)
	if ready then
		for k = 0, 6 do
			local a = k * TAU / 7
			blob(m, "Berry", cf * CFrame.new(math.cos(a) * 0.78, 0.6 + (k % 3) * 0.32, math.sin(a) * 0.78), 0.44, k % 3 == 0 and rgb(255, 110, 50) or rgb(238, 50, 44),
				k % 3 == 0 and M.Neon or nil)
		end
	end
end

function PLANT.SunApples(m, cf, ready)
	part(m, "Trunk", cf * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.4, 0.35, 0.35), STEM, M.Wood, "cylinder")
	blob(m, "Crown", cf * CFrame.new(0, 1.9, 0), Vector3.new(1.9, 1.6, 1.9), LEAF, M.Grass)
	blob(m, "Crown", cf * CFrame.new(0.3, 2.45, 0.1), Vector3.new(1.2, 1, 1.2), LEAF_LIGHT, M.Grass)
	if ready then
		for k = 0, 4 do
			local a = k * TAU / 5
			blob(m, "Apple", cf * CFrame.new(math.cos(a) * 0.86, 1.6 + (k % 2) * 0.55, math.sin(a) * 0.86), 0.52, rgb(255, 194, 44))
		end
	end
end

function PLANT.SweetRoots(m, cf, ready)
	tuft(m, cf * CFrame.new(0, ready and 0.45 or 0, 0), 5, ready and 1.5 or 1.1, 0.26, 0.4, LEAF, LEAF_LIGHT)
	blob(m, "Soil", cf * CFrame.new(0, 0.05, 0), Vector3.new(1.3, 0.4, 1.3), rgb(96, 62, 40), M.Ground)
	if ready then
		blob(m, "Root", cf * CFrame.new(0, 0.3, 0), Vector3.new(0.75, 0.95, 0.75), rgb(255, 130, 40))
	end
end

function PLANT.SolarMelons(m, cf, ready)
	for k = 0, 3 do
		blob(m, "VineLeaf", lean(cf, k * TAU / 4 + 0.4, 0.25, 0.7, 0.28), Vector3.new(0.95, 0.14, 0.85), k % 2 == 0 and LEAF or LEAF_DARK)
	end
	local s = ready and 1.35 or 0.6
	blob(m, "Melon", cf * CFrame.new(0, s * 0.45, 0), Vector3.new(s, s * 0.94, s), ready and rgb(255, 160, 44) or rgb(150, 200, 80))
	if ready then
		for k = 0, 2 do
			blob(m, "Stripe", cf * CFrame.new(0, s * 0.45, 0) * CFrame.Angles(0, k * math.pi / 3, 0), Vector3.new(0.18, s * 0.97, s * 1.03), rgb(76, 160, 62))
		end
	end
end

function PLANT.MysticNectar(m, cf, ready)
	shoot(m, "Stalk", cf, 0.28, 2, 0.28, rgb(70, 130, 110))
	tuft(m, cf, 4, 1.2, 0.42, 0.95, rgb(64, 150, 116), rgb(96, 184, 120))
	if ready then
		for k = 0, 2 do
			local a = k * TAU / 3
			blob(m, "Nectar", cf * CFrame.new(math.cos(a) * 0.5, 1.45 + k * 0.28, math.sin(a) * 0.5), 0.66, rgb(186, 84, 250), M.Neon)
		end
	else
		blob(m, "Bud", cf * CFrame.new(0, 1.95, 0), 0.4, rgb(160, 110, 200))
	end
end

function PLANT.DragonRoots(m, cf, ready)
	tuft(m, cf * CFrame.new(0, ready and 0.7 or 0, 0), 4, 1.15, 0.28, 0.4, rgb(92, 200, 176), rgb(150, 226, 220))
	blob(m, "Soil", cf * CFrame.new(0, 0.05, 0), Vector3.new(1.4, 0.4, 1.4), rgb(84, 66, 62), M.Ground)
	if ready then
		blob(m, "Bulb", cf * CFrame.new(0, 0.5, 0), Vector3.new(1.05, 1.05, 1.05), rgb(140, 214, 248))
		blob(m, "Vein", cf * CFrame.new(0, 0.5, 0), Vector3.new(0.12, 1.1, 1.09), rgb(110, 235, 255), M.Neon)
		blob(m, "Vein", cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.12, 1.1, 1.09), rgb(110, 235, 255), M.Neon)
	end
end

function PLANT.DragonFruits(m, cf, ready)
	shoot(m, "Cactus", cf, 0.6, 1.9, 0.6, rgb(66, 150, 84))
	for k = 0, 2 do
		local arm = lean(cf, k * TAU / 3, 0.75, 0.05, 0.9)
		shoot(m, "Arm", arm, 0.4, 1.3, 0.4, rgb(86, 176, 96))
		if ready then
			local tip = arm * CFrame.new(0, 1.35, 0)
			blob(m, "Fruit", tip, Vector3.new(0.66, 0.85, 0.66), rgb(238, 56, 128))
			blob(m, "Crown", tip * CFrame.new(0, 0.42, 0), Vector3.new(0.26, 0.45, 0.26), LEAF_LIGHT)
		end
	end
end

function PLANT.AstralFruits(m, cf, ready)
	shoot(m, "Stalk", cf, 0.24, ready and 2.1 or 1.4, 0.24, rgb(74, 92, 160))
	tuft(m, cf, 4, 1, 0.34, 1, rgb(84, 110, 190), rgb(120, 140, 226))
	if ready then
		star(m, "Star", cf * CFrame.new(0, 2.35, 0), 0.62, 0.42, 0.4, rgb(140, 92, 246))
		blob(m, "Heart", cf * CFrame.new(0, 2.35, 0), Vector3.new(0.5, 0.5, 0.58), rgb(255, 214, 90), M.Neon)
	else
		blob(m, "Bud", cf * CFrame.new(0, 1.4, 0), 0.42, rgb(150, 120, 230))
	end
end

function PLANT.AncientTruffles(m, cf, ready)
	blob(m, "Moss", cf * CFrame.new(0, 0.1, 0), Vector3.new(1.8, 0.4, 1.6), rgb(104, 140, 66), M.Grass)
	if ready then
		mushroom(m, cf * CFrame.new(0, 0.15, 0), 1.05)
		mushroom(m, cf * CFrame.new(0.65, 0.1, 0.3) * CFrame.Angles(0, 0, -0.2), 0.55)
	else
		mushroom(m, cf * CFrame.new(0, 0.1, 0), 0.5)
	end
end

function FoodBuilder.BuildPlant(parent, cf, foodId, stage)
	local model = Instance.new("Model")
	model.Name = foodId
	if stage <= 1 then
		blob(model, "Soil", cf * CFrame.new(0, 0.05, 0), Vector3.new(0.9, 0.35, 0.9), rgb(96, 62, 40), M.Ground)
		for _, s in ipairs({ -1, 1 }) do
			shoot(model, "Sprout", cf * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, s * 0.6), 0.22, 0.8, 0.12, LEAF_LIGHT)
		end
	else
		PLANT[foodId](model, cf, stage >= 3)
	end
	model.Parent = parent
	return model
end

-- Tous les aliments de Config ont un modèle et un plant (vérifié au chargement)
for _, food in ipairs(Config.Foods) do
	assert(BUILD[food.id] and PLANT[food.id], "FoodBuilder : modèle manquant pour " .. food.id)
end

return FoodBuilder
