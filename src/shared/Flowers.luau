-- Dragon Haven : fleurs low-poly (modèles du Creator Store recolorés, rangés dans
-- ReplicatedStorage.DragonHavenAssets.Decor.Flowers : Daisy, Cup, Bloom, FlatDaisy).
-- Chaque pièce a un attribut Role : Petal, Petal2 (seconde fleur, plus claire), Heart ou Stem.
-- Utilisé par BuildingBuilder (habitats, terrain sauvage) et par les scripts de décor de tools/studio.
-- Si les modèles manquent (place pas à jour), une petite fleur en pièces simples les remplace.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flowers = {}

Flowers.Colors = {
	Color3.fromRGB(255, 130, 170), -- rose
	Color3.fromRGB(255, 214, 90), -- jaune
	Color3.fromRGB(180, 140, 255), -- lilas
	Color3.fromRGB(250, 250, 245), -- blanc
	Color3.fromRGB(255, 160, 80), -- orange
	Color3.fromRGB(120, 200, 255), -- bleu ciel
	Color3.fromRGB(240, 90, 100), -- rouge
}
local HEART = Color3.fromRGB(255, 200, 70)
local HEART_ON_YELLOW = Color3.fromRGB(240, 130, 50)
local KINDS = { "Daisy", "Daisy", "Cup", "Bloom" } -- tirage pondéré : les marguerites d'abord

local templates: Folder? = nil
local function getTemplates(): Folder?
	if templates and templates.Parent then
		return templates
	end
	local assets = ReplicatedStorage:FindFirstChild("DragonHavenAssets")
	local decor = assets and assets:FindFirstChild("Decor")
	local folder = decor and decor:FindFirstChild("Flowers")
	templates = if folder and folder:IsA("Folder") then folder else nil
	return templates
end

local function fallback(parent: Instance, cf: CFrame, color: Color3, scale: number)
	local m = Instance.new("Model")
	m.Name = "Flower"
	local stem = Instance.new("Part")
	stem.Name = "Stem"
	stem.Size = Vector3.new(0.15, 0.9, 0.15) * scale
	stem.CFrame = cf * CFrame.new(0, 0.45 * scale, 0)
	stem.Color = Color3.fromRGB(96, 160, 72)
	local head = Instance.new("Part")
	head.Name = "Petals"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(0.6, 0.6, 0.6) * scale
	head.CFrame = cf * CFrame.new(0, 1 * scale, 0)
	head.Color = color
	for _, p in { stem, head } do
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = m
	end
	m.Parent = parent
	return m
end

-- Pose une fleur au sol en cf (repère du pied). kind : "Daisy", "Cup", "Bloom", "FlatDaisy" ou nil (au hasard).
-- color : nil = au hasard. scale : 1 ≈ 1,5 stud de haut. rng : Random (pour un décor reproductible).
function Flowers.Place(parent: Instance, cf: CFrame, kind: string?, color: Color3?, scale: number?, rng: Random?): Model
	local r = rng or Random.new()
	local s = scale or 1
	local c = color or Flowers.Colors[r:NextInteger(1, #Flowers.Colors)]
	local folder = getTemplates()
	local name = kind or KINDS[r:NextInteger(1, #KINDS)]
	local tpl = folder and folder:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return fallback(parent, cf, c, s)
	end
	local m = tpl:Clone()
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "Petal" then
				p.Color = c
			elseif role == "Petal2" then
				p.Color = c:Lerp(Color3.new(1, 1, 1), 0.35)
			elseif role == "Heart" then
				p.Color = if c == Flowers.Colors[2] then HEART_ON_YELLOW else HEART
			end
		end
	end
	if s ~= 1 then
		m:ScaleTo(s)
	end
	m:PivotTo(cf * CFrame.Angles(0, r:NextNumber(0, math.pi * 2), r:NextNumber(-0.12, 0.12)))
	m.Parent = parent
	return m
end

-- Petit massif : n fleurs d'une ou deux couleurs dans un rayon autour de cf
function Flowers.Patch(parent: Instance, cf: CFrame, n: number, radius: number, rng: Random?, scale: number?)
	local r = rng or Random.new()
	local c1 = Flowers.Colors[r:NextInteger(1, #Flowers.Colors)]
	local c2 = Flowers.Colors[r:NextInteger(1, #Flowers.Colors)]
	local kind = KINDS[r:NextInteger(1, #KINDS)]
	for k = 1, n do
		local q = cf * CFrame.new(r:NextNumber(-radius, radius), 0, r:NextNumber(-radius, radius))
		Flowers.Place(parent, q, kind, k % 3 == 0 and c2 or c1, (scale or 1) * r:NextNumber(0.8, 1.15), r)
	end
end

return Flowers
