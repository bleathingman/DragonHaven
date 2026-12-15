-- Dragon Haven : modèles des bâtiments (habitats, fermes), construits en pièces simples.
-- Le modèle est centré sur (0, 0, 0) au niveau du sol ; l'avant (panneau) est du côté -Z.
-- Partagé : le serveur l'utilise pour l'île, le client pour l'aperçu de placement.
local Config = require(script.Parent:WaitForChild("Config"))

local BuildingBuilder = {}

local WOOD = Color3.fromRGB(150, 105, 65)
local GOLD = Color3.fromRGB(255, 200, 60)
local HALF = 10 -- demi-taille du socle (5 cases de 4 studs = 20)
local FENCE = HALF - 0.25

BuildingBuilder.CropX = { -7.5, -2.5, 2.5, 7.5 }
BuildingBuilder.CropZ = { -6, -2, 2, 6 }
-- Places des dragons dans un habitat (une par place de capacité)
BuildingBuilder.DragonSpots = {
	Vector3.new(-5, 6, 3),
	Vector3.new(5, 6, 3),
	Vector3.new(0, 7, -4),
	Vector3.new(-5.5, 8.5, -3),
	Vector3.new(5.5, 8.5, -3),
}

local HABITAT_STYLE = {
	Fire = { color = Color3.fromRGB(70, 52, 48), material = Enum.Material.Basalt },
	Water = { color = Color3.fromRGB(225, 210, 160), material = Enum.Material.Sand },
	Earth = { color = Color3.fromRGB(135, 100, 65), material = Enum.Material.Ground },
	Nature = { color = Color3.fromRGB(80, 160, 70), material = Enum.Material.Grass },
	Electric = { color = Color3.fromRGB(55, 55, 75), material = Enum.Material.DiamondPlate },
	Ice = { color = Color3.fromRGB(200, 230, 245), material = Enum.Material.Glacier },
	Wind = { color = Color3.fromRGB(150, 205, 140), material = Enum.Material.Grass },
	Light = { color = Color3.fromRGB(240, 230, 205), material = Enum.Material.Marble },
	Shadow = { color = Color3.fromRGB(45, 35, 60), material = Enum.Material.Slate },
	Arcane = { color = Color3.fromRGB(70, 60, 120), material = Enum.Material.Cobblestone },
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

local EXTRA_DECOR -- défini plus bas

-- Socle + clôture ; renvoie le socle et le poteau du panneau
local function buildEnclosure(model, color, material, level)
	local base = newPart(model, CFrame.new(0, 0.5, 0), { Name = "Base", Size = Vector3.new(HALF * 2, 1, HALF * 2), Color = color, Material = material })
	for _, s in ipairs({ -1, 1 }) do
		newPart(model, CFrame.new(0, 1.7, s * FENCE), { Name = "Fence", Size = Vector3.new(HALF * 2, 0.5, 0.5), Color = WOOD, Material = Enum.Material.Wood })
		newPart(model, CFrame.new(s * FENCE, 1.7, 0), { Name = "Fence", Size = Vector3.new(0.5, 0.5, HALF * 2), Color = WOOD, Material = Enum.Material.Wood })
		for _, t in ipairs({ -1, 1 }) do
			newPart(model, CFrame.new(s * FENCE, 1.6, t * FENCE), { Name = "Post", Size = Vector3.new(0.9, 2.2, 0.9), Color = WOOD, Material = Enum.Material.Wood })
			if level >= 2 then
				-- Niveau 2+ : boules dorées sur les poteaux
				newPart(model, CFrame.new(s * FENCE, 3, t * FENCE), {
					Name = "PostCap", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2),
					Color = GOLD, Material = Enum.Material.SmoothPlastic, Reflectance = 0.25,
				})
			end
		end
	end
	local sign = newPart(model, CFrame.new(-HALF + 2, 2.9, -FENCE), { Name = "Sign", Size = Vector3.new(0.5, 3.6, 0.5), Color = WOOD, Material = Enum.Material.Wood })
	return base, sign
end

-- Niveau 3 : mât avec bannière et gemme
local function addBanner(model, color)
	local x, z = HALF - 2, HALF - 2
	newPart(model, CFrame.new(x, 5.5, z), { Name = "BannerPole", Size = Vector3.new(0.5, 10, 0.5), Color = WOOD, Material = Enum.Material.Wood })
	newPart(model, CFrame.new(x - 1.6, 8.6, z), { Name = "Banner", Size = Vector3.new(3, 2.6, 0.15), Color = color, Material = Enum.Material.Fabric })
	local gem = newPart(model, CFrame.new(x, 11, z) * CFrame.Angles(0, math.pi / 4, math.pi / 4), {
		Name = "Gem", Size = Vector3.new(1, 1, 1), Color = color, Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = gem
end

-- Lumière ponctuelle sur une pièce
local function glow(part, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 12
	light.Brightness = brightness or 1.2
	light.Parent = part
end

-- Décors des éléments ajoutés en phase 3 (même gabarit : socle 20×20, dragons au-dessus du centre)
EXTRA_DECOR = {
	Electric = function(model)
		local metal = Color3.fromRGB(90, 95, 110)
		for _, p in ipairs({ { -6.5, 5.5 }, { 6.5, 5.5 } }) do
			newPart(model, CFrame.new(p[1], 4, p[2]), { Name = "Pylon", Size = Vector3.new(0.8, 6, 0.8), Color = metal, Material = Enum.Material.Metal })
			local orb = newPart(model, CFrame.new(p[1], 7.5, p[2]), { Name = "Coil", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(255, 230, 80), Material = Enum.Material.Neon })
			glow(orb, Color3.fromRGB(255, 225, 90), 12, 1.5)
		end
		for i, x in ipairs({ -4, 0, 4 }) do
			newPart(model, CFrame.new(x, 1.06, -6 + (i % 2) * 1.5) * CFrame.Angles(0, 0.5 * (i - 2), 0), { Name = "Bolt", Size = Vector3.new(3.5, 0.15, 0.6), Color = Color3.fromRGB(255, 240, 120), Material = Enum.Material.Neon })
		end
	end,
	Ice = function(model)
		newPart(model, CFrame.new(0, 1.1, 1.5), { Name = "Ice", Size = Vector3.new(13, 0.25, 13), Color = Color3.fromRGB(170, 220, 245), Material = Enum.Material.Ice, Transparency = 0.15 })
		for _, c in ipairs({ { 6.5, 6, 5, 0.2 }, { -7, 5.5, 4, -0.25 }, { 6.8, -5.5, 3.2, 0.15 }, { -6.8, -5.8, 2.6, -0.1 } }) do
			newPart(model, CFrame.new(c[1], 1 + c[3] / 2, c[2]) * CFrame.Angles(0, c[4] * 4, c[4]), { Name = "Crystal", Size = Vector3.new(1.4, c[3], 1.4), Color = Color3.fromRGB(190, 235, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
		end
	end,
	Wind = function(model)
		for _, p in ipairs({ { -6.5, 5.5, 4.5 }, { 6.5, -5.5, 3.5 } }) do
			newPart(model, CFrame.new(p[1], 1 + p[3] / 2, p[2]), { Name = "Pole", Size = Vector3.new(0.5, p[3], 0.5), Color = Color3.fromRGB(235, 235, 240), Material = Enum.Material.SmoothPlastic })
			for k = 0, 2 do
				newPart(model, CFrame.new(p[1], 1 + p[3], p[2] - 0.4) * CFrame.Angles(0, 0, k * 2.094) * CFrame.new(0, 1.2, 0), { Name = "Blade", Size = Vector3.new(0.5, 2.4, 0.12), Color = Color3.fromRGB(150, 230, 210), Material = Enum.Material.SmoothPlastic })
			end
		end
		for _, r in ipairs({ { 6, 5.5, 2.2 }, { -6.5, -5.5, 1.8 } }) do
			newPart(model, CFrame.new(r[1], 1 + r[3] / 2, r[2]), { Name = "Grass", Shape = Enum.PartType.Ball, Size = Vector3.new(r[3] * 1.3, r[3], r[3] * 1.3), Color = Color3.fromRGB(120, 200, 120), Material = Enum.Material.Grass })
		end
	end,
	Light = function(model)
		local gold = Color3.fromRGB(255, 210, 90)
		for _, p in ipairs({ { -6.5, 5.5 }, { 6.5, 5.5 }, { 6.5, -5.5 } }) do
			newPart(model, CFrame.new(p[1], 3, p[2]) * CFrame.Angles(0, 0, math.pi / 2), { Name = "Column", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 1.4, 1.4), Color = Color3.fromRGB(245, 240, 225), Material = Enum.Material.Marble })
			local top = newPart(model, CFrame.new(p[1], 5.4, p[2]), { Name = "Sun", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), Color = gold, Material = Enum.Material.Neon })
			glow(top, gold, 10, 1)
		end
		newPart(model, CFrame.new(0, 1.06, 1.5) * CFrame.Angles(0, 0, math.pi / 2), { Name = "Glyph", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 9, 9), Color = gold, Material = Enum.Material.Neon, Transparency = 0.5 })
	end,
	Shadow = function(model)
		local stone = Color3.fromRGB(30, 22, 40)
		for _, s in ipairs({ { -6.5, 5.5, 5, 0.25 }, { 6.5, 5.5, 4, -0.3 }, { 6.5, -5.5, 3, 0.2 } }) do
			newPart(model, CFrame.new(s[1], 1 + s[3] / 2, s[2]) * CFrame.Angles(0, s[4] * 3, s[4]), { Name = "Spire", Size = Vector3.new(1.2, s[3], 1.2), Color = stone, Material = Enum.Material.Slate })
		end
		local pool = newPart(model, CFrame.new(0, 1.06, 1.5), { Name = "Gloom", Size = Vector3.new(10, 0.15, 10), Color = Color3.fromRGB(120, 40, 200), Material = Enum.Material.Neon, Transparency = 0.55 })
		glow(pool, Color3.fromRGB(140, 60, 255), 14, 1)
	end,
	Arcane = function(model)
		for i = 0, 5 do
			local a = i * math.pi / 3
			local crystal = newPart(model, CFrame.new(math.cos(a) * 7.5, 2.4, 1.5 + math.sin(a) * 7) * CFrame.Angles(0, a, 0.3), { Name = "Crystal", Size = Vector3.new(0.9, 2.8, 0.9), Color = i % 2 == 0 and Color3.fromRGB(120, 235, 255) or Color3.fromRGB(255, 120, 220), Material = Enum.Material.Neon })
			if i % 2 == 0 then
				glow(crystal, Color3.fromRGB(140, 120, 255), 9, 0.8)
			end
		end
		newPart(model, CFrame.new(0, 1.06, 1.5) * CFrame.Angles(0, 0, math.pi / 2), { Name = "Circle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 11, 11), Color = Color3.fromRGB(110, 90, 255), Material = Enum.Material.Neon, Transparency = 0.6 })
	end,
}

local function decorateHabitat(model, element)
	if element == "Fire" then
		local lava = newPart(model, CFrame.new(-3, 1.05, 4), { Name = "Lava", Size = Vector3.new(9, 0.2, 9), Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 130, 50)
		light.Range = 16
		light.Parent = lava
		local rock = Color3.fromRGB(55, 40, 38)
		newPart(model, CFrame.new(6.5, 3.5, 6.5) * CFrame.Angles(0, 0.4, 0.15), { Name = "Rock", Size = Vector3.new(2.5, 5, 2.5), Color = rock, Material = Enum.Material.Basalt })
		newPart(model, CFrame.new(-7.5, 2.5, -5.5) * CFrame.Angles(0, 1, -0.1), { Name = "Rock", Size = Vector3.new(2, 3, 2), Color = rock, Material = Enum.Material.Basalt })
		newPart(model, CFrame.new(6.5, 2, -5.5), { Name = "Rock", Size = Vector3.new(1.8, 2, 1.8), Color = rock, Material = Enum.Material.Basalt })
	elseif element == "Water" then
		newPart(model, CFrame.new(0, 1.1, 1.5), { Name = "Pool", Size = Vector3.new(14, 0.3, 14), Color = Color3.fromRGB(40, 140, 230), Material = Enum.Material.Glass, Transparency = 0.2 })
		for _, x in ipairs({ -7.5, 7.5 }) do
			newPart(model, CFrame.new(x, 1.6, -7), { Name = "Rock", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.2, 2.2), Color = Color3.fromRGB(120, 125, 135), Material = Enum.Material.Slate })
		end
	elseif element == "Earth" then
		for _, b in ipairs({ { 6.5, 2.6, 5.5, 4 }, { -6.5, 2.2, 5, 3 }, { 6, 2.4, -5.5, 3.5 } }) do
			newPart(model, CFrame.new(b[1], b[2], b[3]), { Name = "Boulder", Shape = Enum.PartType.Ball, Size = Vector3.new(b[4], b[4], b[4]), Color = Color3.fromRGB(120, 110, 100), Material = Enum.Material.Rock })
		end
	elseif element == "Nature" then
		newPart(model, CFrame.new(-6.5, 3.5, 5.5), { Name = "Trunk", Size = Vector3.new(1.2, 5, 1.2), Color = WOOD, Material = Enum.Material.Wood })
		newPart(model, CFrame.new(-6.5, 7, 5.5), { Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), Color = Color3.fromRGB(50, 140, 60), Material = Enum.Material.Grass })
		newPart(model, CFrame.new(6.5, 2.3, 5.5), { Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Color = Color3.fromRGB(60, 160, 70), Material = Enum.Material.Grass })
		newPart(model, CFrame.new(7, 2.1, -5.5), { Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.6, 2.6), Color = Color3.fromRGB(90, 180, 80), Material = Enum.Material.Grass })
	else
		local decorate = EXTRA_DECOR[element]
		if decorate then
			decorate(model)
		end
	end
end

-- Construit un bâtiment. Renvoie le modèle et une table de références :
-- { base, sign, crops (fermes seulement) }
function BuildingBuilder.Build(kind, element, level)
	level = level or 1
	local model = Instance.new("Model")
	model.Name = kind
	local refs = {}
	if kind == "habitat" then
		local style = HABITAT_STYLE[element] or HABITAT_STYLE.Fire
		refs.base, refs.sign = buildEnclosure(model, style.color, style.material, level)
		decorateHabitat(model, element)
		if level >= 3 then
			addBanner(model, Config.Elements[element].color)
		end
	else
		refs.base, refs.sign = buildEnclosure(model, Color3.fromRGB(110, 78, 50), Enum.Material.Ground, level)
		for _, z in ipairs(BuildingBuilder.CropZ) do
			newPart(model, CFrame.new(0, 1.1, z), { Name = "Furrow", Size = Vector3.new(18, 0.25, 1.6), Color = Color3.fromRGB(85, 58, 38), Material = Enum.Material.Ground })
		end
		if level >= 3 then
			addBanner(model, Color3.fromRGB(240, 200, 70))
		end
		local crops = Instance.new("Folder")
		crops.Name = "Crops"
		crops.Parent = model
		refs.crops = crops
	end
	model.PrimaryPart = refs.base
	model.WorldPivot = CFrame.identity
	return model, refs
end

return BuildingBuilder
