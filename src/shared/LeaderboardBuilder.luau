-- Dragon Haven : modèle du monument des classements (île centrale), appelé par BuildingBuilder.
-- Triptyque de pierre à cadre doré : une stèle voûtée par classement, celle du milieu plus haute, surmontée
-- d'un dragon doré ; colonnes à cristaux bleus et dorés, runes, un dragon de pierre sur chaque pylône.
-- Repère : sol à y = 0, l'avant du côté -Z. Emprise : x de -13 à 13, z de -6 à 6,5, hauteur 19,3.
-- Dossiers : Structure (seules pièces avec collision), Displays (écrans et titre), Ornaments.
local Config = require(script.Parent:WaitForChild("Config"))
local FantasyKit = require(script.Parent:WaitForChild("FantasyKit"))

local LeaderboardBuilder = {}

local M = Enum.Material
local P, GHOST = FantasyKit.Palette, FantasyKit.GHOST
local INK = Color3.fromRGB(30, 22, 48)
local NIGHT = Color3.fromRGB(38, 30, 84) -- fond des écrans
local STONE = Color3.fromRGB(150, 150, 170) -- tons moyens : au soleil, une pierre claire devient blanche
local STONE_DARK = Color3.fromRGB(98, 98, 124)
local BLUE = Color3.fromRGB(16, 84, 225) -- cristaux (plus soutenu : le néon éclaircit)
local AMBER = Color3.fromRGB(232, 128, 8)
local FLOOR = 1 -- dessus de l'estrade

-- Point d'interaction (repère du modèle) : au-dessus du cercle de runes, devant la stèle du milieu
LeaderboardBuilder.PromptSpot = Vector3.new(0, 3.5, -3)

-- De gauche à droite vu de face (+X est à gauche)
local TABLETS = {
	{ id = "collection", icon = "📖", x = 7.35, z = 1.7, yaw = math.rad(20), width = 6.2, height = 5.8 },
	{ id = "level", icon = "⭐", x = 0, z = 2.9, yaw = 0, width = 8.4, height = 8.2 },
	{ id = "victories", icon = "⚔️", x = -7.35, z = 1.7, yaw = -math.rad(20), width = 6.2, height = 5.8 },
}

local FACE = CFrame.Angles(math.pi / 2, 0, 0) -- disque couché -> disque tourné vers l'avant

local function label(parent, name, text, y, height, color, font)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale(0.04, y)
	t.Size = UDim2.fromScale(0.92, height)
	t.Font = font or Enum.Font.FredokaOne
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.Parent = t
	t.Parent = parent
	return t
end

local function surface(part, name)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 200
	gui.Parent = part
	return gui
end

function LeaderboardBuilder.Build(K, model)
	local function folder(name)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = model
		return f
	end
	local structure, displays, ornaments = folder("Structure"), folder("Displays"), folder("Ornaments")
	local F = FantasyKit.new(K, ornaments)
	local block, disc, ball, at = K.block, K.disc, K.ball, F.at

	------------------------------------------------------------------ estrade
	model.PrimaryPart = block(structure, "Foundation", at(0, 0.25, 0.4), Vector3.new(18, 0.5, 10), STONE_DARK, M.Cobblestone)
	block(structure, "Dais", at(0, FLOOR / 2, 1.4), Vector3.new(18, FLOOR, 6.4), STONE, M.Slate)
	for _, s in ipairs({ -1, 1 }) do
		disc(structure, "FoundationEnd", at(s * 8.6, 0.24, 1), 0.48, 8.6, STONE_DARK, M.Cobblestone)
		disc(structure, "DaisEnd", at(s * 8.9, FLOOR / 2 - 0.01, 1.4), FLOOR - 0.02, 6.4, STONE, M.Slate)
	end
	-- cercle de runes : là où l'on vient lire
	disc(structure, "RuneFloor", at(0, 0.3, -3), 0.6, 5.6, STONE_DARK, M.Slate)
	disc(ornaments, "RuneRing", at(0, 0.6, -3), 0.06, 5, BLUE, M.Neon, GHOST)
	disc(ornaments, "RuneInner", at(0, 0.62, -3), 0.08, 4.5, STONE, M.SmoothPlastic, GHOST)
	for k = 0, 5 do
		local a = k * math.pi / 3
		block(ornaments, "FloorRune", at(math.cos(a) * 1.6, 0.68, -3 + math.sin(a) * 1.6) * CFrame.Angles(0, -a + math.pi / 4, 0),
			Vector3.new(0.5, 0.06, 0.5), k % 2 == 0 and P.GOLD or BLUE, M.Neon, GHOST)
	end

	------------------------------------------------------------------ trois stèles voûtées
	for _, t in ipairs(TABLETS) do
		local r = t.width / 2
		local cf = at(t.x, FLOOR, t.z) * CFrame.Angles(0, t.yaw, 0)
		-- plaque dorée un peu plus grande, pierre devant et derrière : le cadre fait tout le tour
		block(structure, "Frame", cf * at(0, t.height / 2, 0), Vector3.new(t.width + 0.9, t.height, 1), P.GOLD, M.Metal)
		disc(structure, "FrameArch", cf * at(0, t.height, 0) * FACE, 1, t.width + 0.9, P.GOLD, M.Metal, { CanCollide = false })
		block(structure, "Tablet", cf * at(0, t.height / 2, 0), Vector3.new(t.width, t.height, 1.7), STONE, M.SmoothPlastic)
		disc(structure, "TabletArch", cf * at(0, t.height, 0) * FACE, 1.7, t.width, STONE, M.SmoothPlastic, { CanCollide = false })
		block(structure, "Footing", cf * at(0, 0.35, 0), Vector3.new(t.width + 1.2, 0.7, 2.3), STONE_DARK, M.Cobblestone)

		-- dos, visible depuis les ponts : bannière à losange
		local back = cf * at(0, t.height * 0.62, 0.9)
		block(ornaments, "BackBanner", back, Vector3.new(t.width * 0.42, t.height * 0.7, 0.12), P.PURPLE, M.Fabric, GHOST)
		block(ornaments, "BackTrim", back * at(0, -t.height * 0.35, 0.02), Vector3.new(t.width * 0.42, 0.35, 0.16), P.GOLD, M.Fabric, GHOST)
		block(ornaments, "BackEmblem", back * at(0, 0, 0.05) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(1.4, 1.4, 0.12), P.GOLD, M.SmoothPlastic, GHOST)

		-- écran : nom du classement et, tant que rien n'est affiché, l'annonce
		-- (sur les ailes, décalé vers l'extérieur : les colonnes ne le cachent pas)
		local side = math.sign(t.x)
		local w, h = t.width - (side == 0 and 0.9 or 1.6), t.height - (side == 0 and 2.9 or 1.1)
		local center = cf * at(side * 0.4, 0.9 + h / 2, -0.85)
		block(displays, "ScreenTrim", center, Vector3.new(w + 0.35, h + 0.35, 0.2), P.GOLD, M.Metal, GHOST)
		local screen = block(displays, "Screen", center * at(0, 0, -0.08), Vector3.new(w, h, 0.2), NIGHT, M.SmoothPlastic, GHOST)
		screen:SetAttribute("Category", t.id)
		local gui = surface(screen, "ScreenGui")
		label(gui, "Icon", t.icon, 0.05, 0.36, Color3.new(1, 1, 1))
		label(gui, "Title", Config.LeaderboardById[t.id].name, 0.43, 0.27, Color3.new(1, 1, 1))
		label(gui, "Status", "View the Top 100", 0.75, 0.16, Color3.fromRGB(170, 210, 255))
	end

	------------------------------------------------------------------ colonnes, pylônes et cristaux
	for _, s in ipairs({ -1, 1 }) do
		local x, z = s * 4.7, 2.3
		block(structure, "ColumnBase", at(x, FLOOR + 0.6, z), Vector3.new(1.4, 1.2, 1.4), STONE_DARK, M.Cobblestone)
		disc(structure, "Column", at(x, FLOOR + 5.3, z), 8.4, 0.95, STONE, M.SmoothPlastic)
		disc(ornaments, "ColumnRing", at(x, FLOOR + 1.35, z), 0.3, 1.25, P.GOLD, M.Metal, GHOST)
		disc(ornaments, "ColumnCap", at(x, FLOOR + 9.3, z), 0.5, 1.5, P.GOLD, M.Metal, GHOST)
		-- pylône d'extrémité : un dragon de pierre y monte la garde, sans cacher les écrans
		x, z = s * 11.2, 0.2
		disc(structure, "PylonBase", at(x, 0.9, z), 1.8, 2.8, STONE_DARK, M.Cobblestone)
		disc(structure, "Pylon", at(x, 4.2, z), 5.2, 1.9, STONE, M.SmoothPlastic)
		disc(ornaments, "PylonCap", at(x, 6.9, z), 0.45, 2.6, P.GOLD, M.Metal, GHOST)
		F.dragonStatue("DragonStatue", at(x, 7.1, z) * CFrame.Angles(0, s * 0.15, 0), "Stonehorn", 5, 2.7, STONE, M.SmoothPlastic, BLUE)
		for _, y in ipairs({ 3.1, 4.4, 5.7 }) do
			block(ornaments, "PylonRune", at(x, y, z - 0.95) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.5, 0.5, 0.12), y == 4.4 and AMBER or BLUE, M.Neon, GHOST)
		end
		-- gemme qui tourne au-dessus de chaque aile
		local gemAt = at(s * 7.35, FLOOR + 10.9, 1.7)
		local gem = K.spinner(ornaments, "WingGem", gemAt, Vector3.yAxis, 0.5 * s)
		F.gem(gem, gemAt, 1.3, 1.3, 1, s > 0 and BLUE or AMBER)
		K.glow(gem.PrimaryPart, s > 0 and BLUE or AMBER, 14, 0.8)
		F.gem(ornaments, at(s * 10.7, 0.9, -2.5) * CFrame.Angles(0, 0.5, -s * 0.12), 1.7, 2.7, 1, BLUE)
		K.crystal(ornaments, at(s * 9.4, 0.4, -2.9) * CFrame.Angles(0, 0.6, s * 0.3), 0.6, 1.5, AMBER, M.Neon, GHOST)
	end

	------------------------------------------------------------------ titre, médaillon et dragon doré
	local titleY = FLOOR + 8.4
	block(displays, "TitleFrame", at(0, titleY, 0.75), Vector3.new(16.6, 2.5, 0.5), P.GOLD, M.Metal, GHOST)
	local title = block(displays, "TitleBoard", at(0, titleY, 0.6), Vector3.new(16, 1.95, 0.5), P.PURPLE_DARK, M.SmoothPlastic, GHOST)
	label(surface(title, "TitleText"), "Title", "DRAGON HAVEN RANKINGS", 0.06, 0.88, Color3.fromRGB(255, 226, 120), Enum.Font.LuckiestGuy)
	for _, s in ipairs({ -1, 1 }) do
		block(displays, "TitleEnd", at(s * 8.3, titleY, 0.65) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(1.77, 1.77, 0.45), P.GOLD, M.Metal, GHOST)
		block(displays, "TitleGem", at(s * 8.3, titleY, 0.4) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.95, 0.95, 0.3), BLUE, M.Neon, GHOST)
	end
	local medal = at(0, FLOOR + 11.2, 2)
	disc(ornaments, "MedallionGold", medal * FACE, 0.4, 2.7, P.GOLD, M.Metal, GHOST)
	disc(ornaments, "MedallionFace", medal * at(0, 0, -0.1) * FACE, 0.4, 2.2, P.PURPLE_DARK, M.SmoothPlastic, GHOST)
	block(ornaments, "MedallionGem", medal * at(0, 0, -0.35) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.95, 0.95, 0.2), BLUE, M.Neon, GHOST)
	block(structure, "Perch", at(0, FLOOR + 12.75, 2.9), Vector3.new(3.4, 0.7, 2.6), STONE_DARK, M.Cobblestone, { CanCollide = false })
	F.dragonStatue("GoldenDragon", at(0, FLOOR + 13.1, 2.9), "Emberwing", 5, 5.2, P.GOLD, M.Metal, BLUE)

	local motes = K.emitterArea(ornaments, at(0, 7, -1), Vector3.new(20, 10, 5))
	K.particles(motes, { color = BLUE, color2 = AMBER, speed = 0.4, rate = 3, life = 3, size = 0.22, light = 1, spread = 180 })

	model.WorldPivot = CFrame.identity
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse() -- pivot au sol, au centre
end

return LeaderboardBuilder
