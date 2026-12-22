-- Dragon Haven : modèle de la boutique (Dragon Haven Shop), appelé par BuildingBuilder.
-- Maison de marchand en pierre et bois, grand toit turquoise, enseigne, dragon doré sur le toit,
-- comptoir ouvert sous un auvent rayé, deux vitrines (œufs, gemmes) et marchandises dehors.
-- Repère : sol à y = 0, centre du comptoir en (0, 0, 0), clients du côté -Z, maison derrière (+Z).
-- Emprise : x de -10,5 à 10,5 et z de -4 à 11.
local FantasyKit = require(script.Parent:WaitForChild("FantasyKit"))

local ShopBuilder = {}

local M = Enum.Material
local P, GHOST = FantasyKit.Palette, FantasyKit.GHOST
local FLOOR = 0.5
local INK = Color3.fromRGB(30, 22, 48)

function ShopBuilder.Build(K, model)
	local F = FantasyKit.new(K, model)
	local block, disc, ball, at = K.block, K.disc, K.ball, F.at
	local WALL_BACK, WALL_FRONT = 9.6, 1.9
	local depth = WALL_BACK - WALL_FRONT
	local mid = (WALL_BACK + WALL_FRONT) / 2

	------------------------------------------------------------------ terrasse
	model.PrimaryPart = block(model, "Terrace", at(0, 0.25, 3.5), Vector3.new(20, 0.5, 15), P.STONE, M.Cobblestone)
	block(model, "Deck", at(0, FLOOR + 0.04, -1.1), Vector3.new(15, 0.1, 5.2), P.TIMBER, M.WoodPlanks, GHOST)
	block(model, "Step", at(0, 0.15, -4.4), Vector3.new(7, 0.3, 1.2), P.STONE_DARK, M.Slate)

	------------------------------------------------------------------ rez-de-chaussée : pierre, ouvert devant
	block(model, "BackWall", at(0, FLOOR + 3, WALL_BACK), Vector3.new(15, 6, 0.7), P.STONE, M.Brick)
	for _, s in ipairs({ -1, 1 }) do
		block(model, "SideWall", at(s * 7.2, FLOOR + 3, mid), Vector3.new(0.7, 6, depth), P.STONE, M.Brick)
		block(model, "CornerPost", at(s * 7.3, FLOOR + 3, WALL_FRONT), Vector3.new(0.9, 6, 0.9), P.TIMBER_DARK, M.Wood)
		block(model, "CornerPost", at(s * 3.9, FLOOR + 3, WALL_FRONT), Vector3.new(0.7, 6, 0.8), P.TIMBER_DARK, M.Wood)
		-- vitrine : soubassement de pierre, tablette et ossature ; ouverte, donc sans verre transparent
		block(model, "WindowBase", at(s * 5.6, FLOOR + 0.9, WALL_FRONT), Vector3.new(3.1, 1.8, 0.8), P.STONE_DARK, M.Cobblestone)
		block(model, "WindowSill", at(s * 5.6, FLOOR + 1.95, WALL_FRONT + 0.5), Vector3.new(3.2, 0.3, 2), P.TIMBER, M.WoodPlanks)
		block(model, "WindowBack", at(s * 5.6, FLOOR + 3.6, WALL_FRONT + 1.6), Vector3.new(3.1, 3.2, 0.2), P.WARM, M.Neon, { Transparency = 0.25 })
		block(model, "WindowTop", at(s * 5.6, FLOOR + 5.55, WALL_FRONT), Vector3.new(3.1, 0.9, 0.7), P.TIMBER_DARK, M.Wood)
		block(model, "WindowBar", at(s * 5.6, FLOOR + 5, WALL_FRONT - 0.1), Vector3.new(3.1, 0.25, 0.3), P.GOLD, M.Metal, GHOST)
		F.window(at(s * 7.55, FLOOR + 3.6, mid) * CFrame.Angles(0, -s * math.pi / 2, 0), 1.7, 1.9, P.TIMBER_DARK)
	end
	-- vitrine de gauche (côté +X) : œufs ; vitrine de droite : gemmes
	for i, species in ipairs({ "Emberwing", "Aquafin" }) do
		local x = 5.6 + (i == 1 and 0.75 or -0.75)
		disc(model, "Cushion", at(x, FLOOR + 2.2, WALL_FRONT + 0.6), 0.25, 1.1, P.PURPLE, M.Fabric, GHOST)
		F.displayEgg(at(x, FLOOR + 2.3, WALL_FRONT + 0.6), species, 0.65)
	end
	for i, color in ipairs({ P.AQUA, P.VIOLET, P.PINK }) do
		local x = -5.6 + (i - 2) * 0.95
		disc(model, "Cushion", at(x, FLOOR + 2.2, WALL_FRONT + 0.6), 0.25, 0.8, P.GOLD, M.Metal, GHOST)
		F.gem(model, at(x, FLOOR + (i == 2 and 3.3 or 2.95), WALL_FRONT + 0.6), 0.75, 0.75, 0.6, color)
	end
	-- fond de la boutique : étagères de fioles, éclairage chaud
	block(model, "ShopBack", at(0, FLOOR + 3, 6.4), Vector3.new(7.4, 6, 0.3), P.PLASTER, M.WoodPlanks)
	for row = 0, 1 do
		block(model, "Shelf", at(0, FLOOR + 2.7 + row * 1.5, 5.9), Vector3.new(6.8, 0.2, 0.9), P.TIMBER_DARK, M.Wood, GHOST)
		for k = 0, 4 do
			local color = ({ P.RED, P.AQUA, P.GOLD, P.VIOLET, P.LEAF })[(k + row * 2) % 5 + 1]
			ball(model, "Flask", Vector3.new(-2.6 + k * 1.3, FLOOR + 3.2 + row * 1.5, 5.8), 0.75, color, M.SmoothPlastic, GHOST)
			block(model, "FlaskNeck", at(-2.6 + k * 1.3, FLOOR + 3.68 + row * 1.5, 5.8), Vector3.new(0.24, 0.35, 0.24), P.CREAM, M.SmoothPlastic, GHOST)
		end
	end
	local lamp = ball(model, "CeilingLamp", Vector3.new(0, FLOOR + 5.2, 3.8), 0.8, P.WARM, M.Neon, GHOST)
	K.glow(lamp, P.WARM, 16, 1.4)

	------------------------------------------------------------------ comptoir et auvent
	block(model, "CounterFront", at(0, FLOOR + 1.1, 0), Vector3.new(7.6, 2.2, 1.6), P.TIMBER, M.WoodPlanks)
	block(model, "CounterTop", at(0, FLOOR + 2.35, 0), Vector3.new(8.3, 0.35, 2.2), P.TIMBER_DARK, M.Wood)
	block(model, "CounterTrim", at(0, FLOOR + 2.05, -0.86), Vector3.new(7.7, 0.25, 0.2), P.GOLD, M.Metal, GHOST)
	for _, x in ipairs({ -2.4, 0, 2.4 }) do
		block(model, "CounterDiamond", at(x, FLOOR + 1.1, -0.85) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.8, 0.8, 0.12), x == 0 and P.GOLD or P.TEAL, M.SmoothPlastic, GHOST)
	end
	-- sur le comptoir : piles de pièces, coussin à œuf, corbeille
	for i, p in ipairs({ { 3.3, 0.7 }, { 2.75, 0.45 }, { 3.05, 0.25 } }) do
		disc(model, "Coins", at(p[1], FLOOR + 2.55 + p[2] / 2, -0.45 + (i == 3 and 0.6 or 0)), p[2], 0.55, P.GOLD, M.Metal, GHOST)
	end
	F.crate(at(-3, FLOOR + 2.52, 0), 1.15, Color3.fromRGB(240, 70, 50))
	disc(model, "Cushion", at(0, FLOOR + 2.66, 0), 0.28, 1.4, P.PURPLE, M.Fabric, GHOST)
	F.displayEgg(at(0, FLOOR + 2.78, 0), "Thornback", 0.6)
	-- auvent rayé
	local stripes = 9
	for k = 0, stripes - 1 do
		local w = 9.4 / stripes
		local x = -4.7 + (k + 0.5) * w
		local color = k % 2 == 0 and P.RED or P.CREAM
		block(model, "Awning", at(x, FLOOR + 5.35, 0.1) * CFrame.Angles(-0.36, 0, 0), Vector3.new(w, 0.22, 4.3), color, M.Fabric, GHOST)
		disc(model, "AwningScallop", at(x, FLOOR + 4.55, -1.95) * CFrame.Angles(math.pi / 2, 0, 0), 0.16, w, color, M.Fabric, GHOST)
	end
	for _, s in ipairs({ -1, 1 }) do
		block(model, "AwningPost", at(s * 4.5, FLOOR + 2.25, -1.7), Vector3.new(0.35, 4.5, 0.35), P.TIMBER_DARK, M.Wood)
	end

	------------------------------------------------------------------ étage à colombages
	local uy = FLOOR + 7.7
	block(model, "FloorBeam", at(0, FLOOR + 6.15, mid - 0.2), Vector3.new(15.8, 0.5, depth + 1.6), P.TIMBER_DARK, M.Wood)
	block(model, "Upper", at(0, uy, mid - 0.1), Vector3.new(14.8, 2.7, depth + 0.8), P.PLASTER, M.SmoothPlastic)
	for _, x in ipairs({ -7.3, -5.2, 5.2, 7.3 }) do
		block(model, "Stud", at(x, uy, WALL_FRONT - 0.55), Vector3.new(0.45, 2.7, 0.3), P.TIMBER_DARK, M.Wood)
	end
	for _, s in ipairs({ -1, 1 }) do
		block(model, "Brace", at(s * 6.25, uy, WALL_FRONT - 0.55) * CFrame.Angles(0, 0, s * 0.62), Vector3.new(0.3, 2.9, 0.25), P.TIMBER_DARK, M.Wood, GHOST)
		K.roof(model, "GableWall", at(s * 7.1, FLOOR + 11.3, mid), 0.6, 4.5, depth + 0.8, P.PLASTER, M.SmoothPlastic)
	end

	------------------------------------------------------------------ toit, lucarne à emblème, tourelle, cheminée
	F.gable(at(0, FLOOR + 11.7, mid), 16.6, 5.4, depth + 3.4, P.TEAL, P.GOLD, M.Metal)
	-- lucarne : pignon tourné vers l'avant, avec le grand médaillon du dragon
	local dz = WALL_FRONT + 0.6
	block(model, "Dormer", at(0, FLOOR + 10.5, dz + 0.6), Vector3.new(5.6, 3.2, 3.6), P.PLASTER, M.SmoothPlastic)
	F.gable(at(0, FLOOR + 13.6, dz + 1.1) * CFrame.Angles(0, math.pi / 2, 0), 5, 3, 7.2, P.TEAL, P.GOLD, M.Metal)
	K.roof(model, "DormerGable", at(0, FLOOR + 13.2, dz + 0.4) * CFrame.Angles(0, math.pi / 2, 0), 3.8, 2.5, 5.8, P.PLASTER, M.SmoothPlastic)
	local face = CFrame.Angles(math.pi / 2, 0, 0)
	local ez = dz - 1.45
	local ey = FLOOR + 11.55
	disc(model, "EmblemGold", at(0, ey, ez) * face, 0.4, 3.5, P.GOLD, M.Metal, GHOST)
	disc(model, "EmblemFace", at(0, ey, ez - 0.12) * face, 0.4, 2.9, P.PURPLE_DARK, M.SmoothPlastic, GHOST)
	-- tête de dragon stylisée : crâne, museau, cornes, yeux
	local function emblem(name, x, y, w, h, rot, color, lift)
		block(model, name, at(x, ey + y, ez - 0.36 - (lift or 0)) * CFrame.Angles(0, 0, rot or 0), Vector3.new(w, h, 0.14), color or P.GOLD, M.SmoothPlastic, GHOST)
	end
	emblem("EmblemHead", 0, 0.2, 0.95, 0.95, math.pi / 4)
	emblem("EmblemSnout", 0, -0.35, 0.56, 0.9, 0)
	emblem("EmblemSnout", 0, -0.8, 0.4, 0.4, math.pi / 4)
	emblem("EmblemCrest", 0, 0.95, 0.4, 0.4, math.pi / 4)
	for _, s in ipairs({ -1, 1 }) do
		-- cornes dressées, joues pointues, yeux en amande
		emblem("EmblemHorn", s * 0.62, 0.88, 0.26, 0.9, -s * 0.75)
		emblem("EmblemHorn", s * 0.86, 1.22, 0.2, 0.6, s * 0.15)
		emblem("EmblemCheek", s * 0.66, -0.02, 0.26, 0.75, s * 1.05)
		emblem("EmblemEye", s * 0.3, 0.2, 0.34, 0.16, s * 0.5, P.AQUA, 0.08)
	end
	-- dragon doré perché sur la lucarne
	F.dragonStatue("GoldenDragon", at(0, FLOOR + 14.9, dz + 0.9), "Emberwing", 5, 4.2, P.GOLD, M.Metal, P.AQUA)
	-- tourelle d'angle
	local tx, tz = -8, 7.6
	disc(model, "TowerBase", at(tx, FLOOR + 0.7, tz), 1.4, 4.4, P.STONE_DARK, M.Cobblestone)
	disc(model, "Tower", at(tx, FLOOR + 6.2, tz), 11, 3.6, P.STONE, M.Brick)
	disc(model, "TowerRing", at(tx, FLOOR + 11.8, tz), 0.5, 4.5, P.TIMBER_DARK, M.Wood)
	local top = F.cone(tx, FLOOR + 12, tz, 5, 5.4, P.TEAL, 7)
	ball(model, "Finial", Vector3.new(tx, top, tz), 0.7, P.GOLD, M.Metal, GHOST)
	F.window(at(tx, FLOOR + 8.8, tz - 1.8), 0.9, 1.7, P.TIMBER_DARK)
	block(model, "Chimney", at(5, FLOOR + 13.6, mid + 2), Vector3.new(1.5, 4.6, 1.5), P.STONE, M.Cobblestone)
	block(model, "ChimneyCap", at(5, FLOOR + 16, mid + 2), Vector3.new(1.9, 0.35, 1.9), P.STONE_DARK, M.Slate)

	------------------------------------------------------------------ grande enseigne
	block(model, "SignFrame", at(0, FLOOR + 7.75, WALL_FRONT - 0.85), Vector3.new(10, 2.5, 0.35), P.GOLD, M.Metal)
	local board = block(model, "SignBoard", at(0, FLOOR + 7.75, WALL_FRONT - 1), Vector3.new(9.5, 2, 0.35), P.PURPLE_DARK, M.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignText"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 160
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(0.03, 0.08)
	text.Size = UDim2.fromScale(0.94, 0.84)
	text.Font = Enum.Font.LuckiestGuy
	text.Text = "DRAGON HAVEN\nSHOP"
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 226, 120)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.Parent = text
	text.Parent = gui
	gui.Parent = board

	------------------------------------------------------------------ marchandises et décor dehors
	F.barrel(9, FLOOR, 1.6, 1.15)
	F.barrel(8.3, FLOOR, 0.1, 0.95)
	F.barrel(9.2, FLOOR, 4, 1)
	F.crate(at(6.5, FLOOR, -1.6), 1.7, Color3.fromRGB(255, 160, 44))
	F.crate(at(8.4, FLOOR, -2.1) * CFrame.Angles(0, 0.4, 0), 1.5, Color3.fromRGB(186, 84, 250))
	F.crate(at(-6.4, FLOOR, -1.5) * CFrame.Angles(0, -0.2, 0), 1.7, P.AQUA, true)
	F.crate(at(-8.3, FLOOR, -0.4) * CFrame.Angles(0, 0.3, 0), 1.4, Color3.fromRGB(238, 56, 128))
	-- sacs de grain
	for _, p in ipairs({ { -8.9, 2.2, 1 }, { -8, 3.2, 0.85 } }) do
		F.blob(model, "Sack", CFrame.new(Vector3.new(p[1], FLOOR + 0.75 * p[3], p[2])), Vector3.new(1.5, 1.7, 1.4) * p[3], Color3.fromRGB(216, 184, 130), M.Fabric)
		block(model, "SackTie", at(p[1], FLOOR + 1.6 * p[3], p[2]), Vector3.new(0.6, 0.35, 0.5), P.RED, M.Fabric, GHOST)
	end
	for _, s in ipairs({ -1, 1 }) do
		F.lantern(s * 9.3, FLOOR, -3.3, 3.2, P.WARM, P.TIMBER_DARK, M.Wood)
		F.bush(s * 9.2, FLOOR, 9.8, 0.9)
		-- jardinières sous l'enseigne
		block(model, "FlowerBox", at(s * 6.2, FLOOR + 6.55, WALL_FRONT - 0.95), Vector3.new(2.3, 0.45, 0.7), P.TIMBER, M.Wood, GHOST)
		for k = -1, 1 do
			ball(model, "Blossom", Vector3.new(s * 6.2 + k * 0.7, FLOOR + 6.95, WALL_FRONT - 1), 0.55, k == 0 and Color3.fromRGB(255, 220, 90) or P.PINK, M.SmoothPlastic, GHOST)
		end
	end
	F.banner(9.4, FLOOR, 6.4, 7.5, P.TEAL, P.GOLD)
	F.crystals(-9.3, FLOOR, 4.8, 0.5, P.AQUA, P.VIOLET)

	model.WorldPivot = CFrame.identity
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse()
end

return ShopBuilder
