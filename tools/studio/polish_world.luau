-- Dragon Haven : décor de la place (Workspace.DragonHaven), étape T08 du polissage.
--
-- À lancer en mode Edit (barre de commande ou execute_luau). Relançable : il refait ce qu'il a posé (dossier Plaza et
-- modèle Statue), les chênes et les lampes ne sont touchés que la première fois.
-- Copies dans ServerStorage.DH_Backup : Hub_avant_T08 (avant le premier lancement), Hub_avant_relance (avant le
-- dernier) et Lampes_avant_T08.<île> (les lampes retirées).
--
-- Pose une place pavée au centre, un chemin vers chacun des six ponts, vers l'arrivée et vers le monument des
-- classements, des lanternes, des bacs de fleurs, et remplace l'ancienne statue (boules et triangles) par une vraie
-- statue de dragon violet et or. Les quatre chênes sont déplacés entre les ponts : deux étaient sur un chemin.
-- Sur les six îles, remplace les lampes noires de l'allée par les lanternes de pierre déjà présentes à côté ; les deux
-- lampes collées au point d'arrivée sont retirées, elles gênaient la vue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

assert(RunService:IsEdit(), "À lancer en mode Edit, pas pendant Play")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local FantasyKit = require(Shared:WaitForChild("FantasyKit"))
local Flowers = require(Shared:WaitForChild("Flowers"))

local M = Enum.Material
local world = workspace:WaitForChild("DragonHaven")
local hub = world:WaitForChild("Hub")
local GROUND = 4
local PAVING, EDGE = Color3.fromHex("d6cebe"), Color3.fromHex("bab2a4") -- mêmes pierres que l'entrée des îles
local LILAC, VIOLET, GOLD = Color3.fromRGB(176, 158, 214), Color3.fromRGB(134, 100, 216), Color3.fromRGB(255, 200, 70)
local BRIDGES = { 0, 60, 120, 180, 240, 300 } -- degrés
local GARDENS = { 30, 90, 150, 210 } -- entre deux ponts ; 270 : arrivée, 330 : monument des classements

local backups = ServerStorage:FindFirstChild("DH_Backup") or Instance.new("Folder")
backups.Name = "DH_Backup"
backups.Parent = ServerStorage
local firstTime = not backups:FindFirstChild("Hub_avant_T08")
local copyName = if firstTime then "Hub_avant_T08" else "Hub_avant_relance"
local previous = backups:FindFirstChild(copyName)
if previous then
	previous:Destroy()
end
local hubCopy = hub:Clone()
hubCopy.Name = copyName
hubCopy.Parent = backups
local before = backups.Hub_avant_T08

local old = hub:FindFirstChild("Plaza")
if old then
	old:Destroy()
end
local plaza = Instance.new("Folder")
plaza.Name = "Plaza"
plaza.Parent = hub

local function part(name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.CastShadow = size.Y >= 0.8
	p.CanTouch = false
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = plaza
	return p
end

-- Disque posé à plat, dessus à la hauteur top ; au centre de l'île, ou en (0, z)
local function disc(name, radius, top, height, color, material, z)
	return part(name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(0, top - height / 2, z or 0) * CFrame.Angles(0, 0, math.pi / 2),
		color, material, { Shape = Enum.PartType.Cylinder, CastShadow = false })
end

-- Repère au sol dans la direction donnée, à la distance r du centre, tourné vers l'extérieur (-Z)
local function toward(degrees, r)
	local a = math.rad(degrees)
	local out = Vector3.new(math.cos(a), 0, math.sin(a))
	return CFrame.lookAlong(Vector3.new(0, GROUND, 0) + out * r, out)
end

-- Copie d'une lanterne de pierre de l'allée d'une île, pivot au pied
local function stoneLantern(plot)
	local pieces, foot = plot.Decor.PathLanterns, nil
	for _, d in pieces:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "LanternFoot" then
			foot = d
			break
		end
	end
	local center = foot.Position
	local lamp = Instance.new("Model")
	lamp.Name = "Lantern"
	for _, d in pieces:GetDescendants() do
		if d:IsA("BasePart") and (Vector2.new(d.Position.X, d.Position.Z) - Vector2.new(center.X, center.Z)).Magnitude < 3 then
			local c = d:Clone()
			c:ClearAllChildren()
			c.Parent = lamp
		end
	end
	lamp.WorldPivot = foot.CFrame * CFrame.new(0, -foot.Size.Y / 2, 0)
	return lamp
end

-- Place : chaque pierre dépasse la précédente de 0,1 stud, pour qu'aucune ne scintille de loin
disc("PlazaBorder", 21.5, GROUND + 0.1, 0.4, EDGE, M.Slate)
disc("PlazaPaving", 20.3, GROUND + 0.3, 0.6, PAVING, M.Cobblestone)
disc("PlazaRing", 14, GROUND + 0.4, 0.7, LILAC, M.Marble)
disc("PlazaCenter", 12.8, GROUND + 0.5, 0.8, PAVING, M.Cobblestone)
disc("StatueStep", 10.8, GROUND + 1.5, 1.6, EDGE, M.Slate)
disc("StatueBand", 9.25, GROUND + 2.7, 0.5, GOLD, M.Metal)

local function path(degrees, from, to, width)
	local length = to - from
	local mid = toward(degrees, (from + to) / 2)
	part("Path", Vector3.new(width, 0.5, length), mid * CFrame.new(0, -0.05, 0), PAVING, M.Cobblestone)
	for _, side in { -1, 1 } do
		part("PathEdge", Vector3.new(0.7, 0.6, length), mid * CFrame.new(side * (width / 2 + 0.2), -0.03, 0), EDGE, M.Slate)
	end
end
for _, degrees in BRIDGES do
	path(degrees, 19.5, 53.8, 8.6)
end
path(270, 19.5, 25.2, 8.6)
path(330, 19.5, 35, 7)

-- Point d'arrivée : un médaillon et une bordure sur la dalle, qui ressemblait à un socle vide
local pad = hub.SpawnLocation
local padTop, padZ = pad.Position.Y + pad.Size.Y / 2, pad.Position.Z
disc("ArrivalBand", 5.8, padTop + 0.06, 0.3, GOLD, M.Metal, padZ)
disc("ArrivalDisc", 5.4, padTop + 0.12, 0.3, VIOLET, M.Marble, padZ)
disc("ArrivalInner", 3.6, padTop + 0.18, 0.3, LILAC, M.Marble, padZ)
part("ArrivalGem", Vector3.new(3, 0.3, 3), CFrame.new(0, padTop + 0.09, padZ) * CFrame.Angles(0, math.pi / 4, 0), GOLD, M.Metal, { CastShadow = false })
for _, side in { -1, 1 } do
	local reach = pad.Size.X / 2
	part("ArrivalEdge", Vector3.new(0.7, 1.1, pad.Size.Z + 1.4), CFrame.new(side * (reach + 0.35), padTop - 0.45, padZ), EDGE, M.Slate)
	part("ArrivalEdge", Vector3.new(pad.Size.X, 1.1, 0.7), CFrame.new(0, padTop - 0.45, padZ + side * (reach + 0.35)), EDGE, M.Slate)
end

-- Lanternes de part et d'autre des ponts, comme sur l'allée des îles, sans lumière (les ponts en ont déjà)
local lamp = stoneLantern(world.Plots.Plot1)
for _, degrees in BRIDGES do
	for _, side in { -1, 1 } do
		local copy = lamp:Clone()
		copy:PivotTo(toward(degrees, 24) * CFrame.new(side * 6, 0, 0))
		copy.Parent = plaza
	end
end
lamp:Destroy()

-- Bacs de fleurs au bord de la place
local rng = Random.new(8)
local palettes = { { 1, 4, 3 }, { 6, 4, 3 }, { 2, 5, 4 }, { 3, 1, 6 } }
for i, degrees in GARDENS do
	local cf = toward(degrees, 24.2)
	part("Planter", Vector3.new(9, 1.2, 2.6), cf * CFrame.new(0, 0.5, 0), Color3.fromHex("aa6e46"), M.Brick)
	part("Soil", Vector3.new(8.4, 0.2, 2), cf * CFrame.new(0, 1.05, 0), Color3.fromHex("5a3e28"), M.Ground, { CanCollide = false })
	for k = -2, 2 do
		Flowers.Place(plaza, cf * CFrame.new(k * 1.7, 1.1, rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
			nil, Flowers.Colors[palettes[i][k % 3 + 1]], rng:NextNumber(0.9, 1.2), rng)
	end
end

-- Chênes : un au fond de chaque jardin
if firstTime then
	for i, oak in hub.Oaks:GetChildren() do
		if GARDENS[i] then
			oak:PivotTo(CFrame.new(toward(GARDENS[i], 41).Position) * oak:GetPivot().Rotation)
		end
	end
end

-- Statue : le dragon emblème, violet et or, tourné vers l'arrivée
local label = before.Statue:FindFirstChildWhichIsA("BillboardGui", true)
local oldStatue = hub:FindFirstChild("Statue")
local statue = FantasyKit.new({}, hub).dragonStatue("Statue", CFrame.new(0, GROUND + 3, 0), "Emberwing", 10, 22, VIOLET, M.SmoothPlastic, Color3.fromRGB(150, 235, 255))
if oldStatue then
	oldStatue:Destroy() -- seulement une fois la nouvelle en place
end
for _, p in statue:GetDescendants() do
	if p:IsA("BasePart") then
		if string.find(p.Name, "Membrane") or string.find(p.Name, "Horn") or string.find(p.Name, "Spike") or string.find(p.Name, "Claw") then
			p.Color, p.Material = GOLD, M.Metal
		elseif string.find(p.Name, "Belly") then
			p.Color = VIOLET:Lerp(Color3.new(1, 1, 1), 0.45)
		end
	end
end
local sign = part("SignAnchor", Vector3.new(1, 1, 1), CFrame.new(0, GROUND + 29, 0), GOLD, M.SmoothPlastic,
	{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
local title = label:Clone()
title.StudsOffset, title.StudsOffsetWorldSpace = Vector3.zero, Vector3.zero
title.Parent = sign

-- Allées des îles : une seule sorte de lanterne
local replaced = 0
local LAMP = { LampPost = true, LampTop = true, Lamp = true }
for _, plot in world.Plots:GetChildren() do
	local lantern = stoneLantern(plot)
	local spawnAt = plot.Spawn.Position
	for _, d in plot.Life:GetChildren() do
		if d.Name == "LampPost" and d:IsA("BasePart") and (d.Position - spawnAt).Magnitude > 6 then
			local copy = lantern:Clone()
			copy:PivotTo(CFrame.new(d.Position - Vector3.new(0, d.Size.Y / 2, 0)) * lantern.WorldPivot.Rotation)
			copy.Parent = plot.Life
			replaced += 1
		end
	end
	lantern:Destroy()
	for _, d in plot.Life:GetChildren() do
		if LAMP[d.Name] and d:IsA("BasePart") then
			local lamps = backups:FindFirstChild("Lampes_avant_T08") or Instance.new("Folder")
			lamps.Name = "Lampes_avant_T08"
			lamps.Parent = backups
			local folder = lamps:FindFirstChild(plot.Name) or Instance.new("Folder")
			folder.Name = plot.Name
			folder.Parent = lamps
			d.Parent = folder
		end
	end
end

return `place : {#plaza:GetDescendants()} instances, statue : {#statue:GetDescendants()}, lampes remplacées : {replaced}`
