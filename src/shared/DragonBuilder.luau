-- Dragon Haven : construit des dragons et des œufs en blocs simples.
-- Les modèles regardent vers -Z, pivot au centre du corps.
local Config = require(script.Parent.Config)

local DragonBuilder = {}

local function newPart(class, parent, name, size, cf, color, sphere, material)
	local p = Instance.new(class)
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if sphere then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = parent
	return p
end

-- Proportions par stade de croissance (prototype en pièces ; les modèles Blender reprendront les mêmes
-- noms de pièces). head/wing/horn = facteurs d'échelle autour de leur point d'attache.
local STAGE_SHAPE = {
	Baby = { head = 1.35, wing = 0.5, horn = 0.45, spike = 0.5, tail = 0.75 },
	Juvenile = { head = 1.15, wing = 0.8, horn = 0.75, spike = 0.8, tail = 0.9 },
	Adult = { head = 1, wing = 1, horn = 1, spike = 1, tail = 1 },
}

local function scaleAround(part, center, k)
	local cf = part.CFrame
	part.Size *= k
	part.CFrame = CFrame.new(center + (cf.Position - center) * k) * cf.Rotation
end

-- Modèles importés de Blender (hors Rojo) : ReplicatedStorage.DragonHavenAssets.Dragons.<espèce>.
-- Modèle du stade bébé, pièces <Groupe>_<Matière> déjà colorées, PrimaryPart = Body_Skin qui porte
-- les Attachments Hinge_<Groupe> (articulations), pivot au centre du corps, regard vers -Z.
local function dragonTemplate(species)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("DragonHavenAssets")
	local dragons = assets and assets:FindFirstChild("Dragons")
	return dragons and dragons:FindFirstChild(species)
end

-- Proportions par stade pour les modèles importés (le modèle Blender est le bébé) : facteurs
-- d’échelle de chaque famille de pièces autour de son articulation.
local RIG_STAGE = {
	Baby = {},
	Juvenile = { Head = 0.88, Wing = 1.4, Tail = 1.15, Leg = 1.08 },
	Adult = { Head = 0.78, Wing = 1.85, Tail = 1.3, Leg = 1.15 },
}

-- Envergure par espèce (facteur sur les ailes à tous les stades) pour les modèles aux ailes très
-- larges, qui débordaient des habitats une fois adultes.
local WING_SPAN = {
	Skydancer = 0.75,
	Prismora = 0.75,
}

local function buildFromTemplate(template, species, level)
	local def = Config.Dragons[species]
	local model = template:Clone()
	model.Name = species
	local body = model.PrimaryPart
	local stage = Config.Stage(level)
	local shape = RIG_STAGE[stage.id] or RIG_STAGE.Adult
	local span = WING_SPAN[species]
	if span then
		shape = table.clone(shape)
		shape.Wing = (shape.Wing or 1) * span
	end
	local hinges = {}
	for _, a in body:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 6) == "Hinge_" then
			hinges[string.sub(a.Name, 7)] = a
		end
	end
	local tailCenter = hinges.Tail1 and hinges.Tail1.WorldPosition
	-- la main de l'aile (WingL2, WingR2) grandit avec le bras, autour de l'épaule
	local function centerOf(group)
		local first = hinges[string.match(group, "^(Wing%u)2$") or group]
		return first and first.WorldPosition
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= body then
			local group = string.match(p.Name, "^(%w-)_")
			local family = group and string.match(group, "^(%u%l+)")
			local k = family and shape[family]
			local center = if family == "Tail" then tailCenter else group and centerOf(group)
			if k and center then
				scaleAround(p, center, k)
			end
		end
	end
	-- la seconde articulation de la queue suit l’agrandissement de la queue
	if shape.Tail and tailCenter and hinges.Tail2 then
		local w = tailCenter + (hinges.Tail2.WorldPosition - tailCenter) * shape.Tail
		hinges.Tail2.Position = body.CFrame:PointToObjectSpace(w)
	end
	-- de même, le poignet suit l’agrandissement de l’aile
	for _, group in { "WingL2", "WingR2" } do
		local shoulder = centerOf(group)
		if shape.Wing and shoulder and hinges[group] then
			local w = shoulder + (hinges[group].WorldPosition - shoulder) * shape.Wing
			hinges[group].Position = body.CFrame:PointToObjectSpace(w)
		end
	end
	model:SetAttribute("Stage", stage.id)
	model:SetAttribute("Rig", true)
	model:SetAttribute("Species", species) -- profil d'animation (DragonProfiles) ; le nom du Model change
	local scale = stage.scale * (1 + 0.03 * ((level or 1) - 1))
	local rarityOrder = Config.Rarities[def.rarity].order
	if rarityOrder >= 5 then
		scale *= 1.25
	elseif rarityOrder == 4 then
		scale *= 1.1
	end
	model:ScaleTo(scale)
	-- Ombres retirées des petits détails (yeux, cornes, plaques, lueurs) : moins de 60 % du corps. La peau, les
	-- membranes et les ailes en gardent une, la silhouette au sol reste la même à distance normale.
	local limit = 0.6 * math.max(body.Size.X, body.Size.Y, body.Size.Z)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= body and math.max(p.Size.X, p.Size.Y, p.Size.Z) < limit then
			if not (string.find(p.Name, "_Skin$") or string.find(p.Name, "_Membrane$") or string.find(p.Name, "^Wing")) then
				p.CastShadow = false
			end
		end
	end
	return model
end

function DragonBuilder.Build(species, level)
	local template = dragonTemplate(species)
	if template and template.PrimaryPart then
		return buildFromTemplate(template, species, level)
	end
	local def = Config.Dragons[species]
	local c1, c2 = Config.DragonColors(species)
	local dark = c1:Lerp(Color3.new(0, 0, 0), 0.35)
	local model = Instance.new("Model")
	model.Name = species

	local function ell(name, size, pos, color, rot)
		return newPart("Part", model, name, size, CFrame.new(pos) * (rot or CFrame.identity), color, true)
	end
	local function wedge(name, size, cf, color, material)
		return newPart("WedgePart", model, name, size, cf, color, false, material)
	end

	local body = ell("Body", Vector3.new(3, 2.6, 4.2), Vector3.new(0, 0, 0), c1)
	ell("Belly", Vector3.new(2.3, 2, 3.4), Vector3.new(0, -0.45, -0.25), c2)
	ell("Neck", Vector3.new(1.5, 2.4, 1.5), Vector3.new(0, 1.2, -1.8), c1, CFrame.Angles(math.rad(-30), 0, 0))
	ell("Head", Vector3.new(2, 1.8, 2.2), Vector3.new(0, 2.4, -2.6), c1)
	ell("Snout", Vector3.new(1.4, 1.1, 1.7), Vector3.new(0, 2.05, -3.55), c1)

	for _, side in ipairs({ -1, 1 }) do
		ell("Eye", Vector3.new(0.6, 0.7, 0.45), Vector3.new(0.55 * side, 2.75, -3.3), Color3.new(1, 1, 1))
		ell("Pupil", Vector3.new(0.32, 0.45, 0.3), Vector3.new(0.58 * side, 2.75, -3.5), Color3.fromRGB(20, 20, 30))
		wedge("Horn", Vector3.new(0.35, 1.3, 0.9), CFrame.new(0.55 * side, 3.45, -2.2) * CFrame.Angles(math.rad(-25), 0, 0), c2)
		local hinge = CFrame.new(1.1 * side, 1.0, 0.2) * CFrame.Angles(0, 0, math.rad(-50 * side))
		wedge("Wing", Vector3.new(0.25, 3, 3.4), hinge * CFrame.new(0, 1.5, 0), c2)
		ell("Leg", Vector3.new(0.9, 1.5, 0.9), Vector3.new(1.0 * side, -1.35, -1.1), dark)
		ell("Leg", Vector3.new(0.9, 1.5, 0.9), Vector3.new(1.0 * side, -1.35, 1.1), dark)
	end

	local tail = {
		{ Vector3.new(1.6, 1.4, 1.8), Vector3.new(0, -0.2, 2.2) },
		{ Vector3.new(1.2, 1.0, 1.5), Vector3.new(0, 0, 3.3) },
		{ Vector3.new(0.9, 0.75, 1.2), Vector3.new(0, 0.3, 4.2) },
		{ Vector3.new(0.6, 0.5, 1.0), Vector3.new(0, 0.7, 4.9) },
	}
	for _, t in ipairs(tail) do
		ell("Tail", t[1], t[2], c1)
	end
	wedge("TailTip", Vector3.new(0.3, 1.1, 1.1), CFrame.new(0, 1.15, 5.45), c2)
	for _, z in ipairs({ -0.9, 0, 0.9 }) do
		wedge("Spike", Vector3.new(0.25, 0.7, 0.8), CFrame.new(0, 1.45, z), c2)
	end

	local rarityOrder = Config.Rarities[def.rarity].order
	if rarityOrder >= 5 then -- Légendaire et Mythique
		for _, x in ipairs({ -0.45, 0, 0.45 }) do
			wedge("Crown", Vector3.new(0.25, 0.9, 0.6), CFrame.new(x, 3.6, -2.75), Color3.fromRGB(255, 230, 120), Enum.Material.Neon)
		end
		local light = Instance.new("PointLight")
		light.Color = c2
		light.Range = 12
		light.Brightness = 1.5
		light.Parent = body
	end

	-- Stade de croissance : tête plus grosse, ailes et cornes plus petites chez les jeunes
	local stage = Config.Stage(level)
	local shape = STAGE_SHAPE[stage.id] or STAGE_SHAPE.Adult
	local headCenter = Vector3.new(0, 2.4, -2.6)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			if p.Name == "Head" or p.Name == "Snout" or p.Name == "Eye" or p.Name == "Pupil" or p.Name == "Crown" then
				scaleAround(p, headCenter, shape.head)
			elseif p.Name == "Horn" then
				scaleAround(p, headCenter, shape.head)
				scaleAround(p, p.Position - Vector3.new(0, p.Size.Y / 2, 0), shape.horn)
			elseif p.Name == "Wing" then
				local side = p.Position.X > 0 and 1 or -1
				scaleAround(p, Vector3.new(1.1 * side, 1.0, 0.2), shape.wing)
			elseif p.Name == "Spike" then
				scaleAround(p, Vector3.new(0, 1.2, p.Position.Z), shape.spike)
			elseif p.Name == "Tail" or p.Name == "TailTip" then
				scaleAround(p, Vector3.new(0, 0, 1.6), shape.tail)
			end
		end
	end

	model.PrimaryPart = body
	model:SetAttribute("Stage", stage.id)
	local scale = stage.scale * (1 + 0.03 * ((level or 1) - 1))
	if rarityOrder >= 5 then
		scale *= 1.25
	elseif rarityOrder == 4 then
		scale *= 1.1
	end
	model:ScaleTo(scale)
	return model
end

-- Modèles 3D importés de Blender (hors Rojo, rangés dans la place) : un Model par type d'œuf,
-- déjà stylé par EggEffects, pivot au centre, ~2,9 studs de haut, PrimaryPart = Shell.
local function eggTemplate(kind)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("DragonHavenAssets")
	local eggs = assets and assets:FindFirstChild("Eggs")
	return eggs and eggs:FindFirstChild(kind)
end

-- species = nil donne un œuf mystère (croisement en cours)
function DragonBuilder.BuildEgg(species)
	-- œuf propre de l'espèce (hybrides), sinon celui de son élément si le modèle manque dans la place
	local template = eggTemplate(Config.EggKind(species)) or eggTemplate(Config.ElementEggKind(species))
	if template then
		local model = template:Clone()
		model.Name = "Egg"
		return model
	end
	-- Repli si les modèles ne sont pas dans la place : ancien œuf en pièces simples
	local c1, c2 = Config.DragonColors(species)
	local model = Instance.new("Model")
	model.Name = "Egg"
	local shell = newPart("Part", model, "Shell", Vector3.new(2.2, 2.9, 2.2), CFrame.new(), c1, true)
	local spots = {
		Vector3.new(0.9, 0.4, -0.4),
		Vector3.new(-0.75, -0.3, -0.65),
		Vector3.new(0.1, 0.9, 0.85),
		Vector3.new(-0.6, 0.6, 0.6),
		Vector3.new(0.5, -0.6, 0.8),
	}
	for _, pos in ipairs(spots) do
		newPart("Part", model, "Spot", Vector3.new(0.7, 0.7, 0.7), CFrame.new(pos), c2, true)
	end
	model.PrimaryPart = shell
	return model
end

return DragonBuilder
