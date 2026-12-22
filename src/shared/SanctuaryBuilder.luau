-- Dragon Haven : modèle du sanctuaire de croisement (Breeding Sanctuary), appelé par BuildingBuilder.
-- Terrasse ronde, colonnade en demi-cercle au fond, arche à grande gemme, et la plateforme au centre :
-- deux socles pour les parents (bleu à gauche de l'écran, rose à droite), reliés au nid de l'œuf.
-- Repère : sol à y = 0, l'entrée du côté -Z. Rayon : 12 studs.
-- Les pièces nommées Rune*, Pool et Channel sont animées par le client (SanctuaryFx) selon l'état.
local FantasyKit = require(script.Parent:WaitForChild("FantasyKit"))

local SanctuaryBuilder = {}

local M = Enum.Material
local P, GHOST = FantasyKit.Palette, FantasyKit.GHOST
local FLOOR = 1 -- dessus de la terrasse (même hauteur que l'ancien socle « Base »)
local PAVING = Color3.fromRGB(132, 122, 164) -- tons moyens : au soleil, avec le halo, un sol clair devient blanc
local STONE = Color3.fromRGB(166, 158, 194)
local STONE_DARK = Color3.fromRGB(108, 100, 142)
local GLOW = Color3.fromRGB(108, 62, 255) -- violet des pièces lumineuses (plus soutenu : le néon éclaircit)

-- Emplacements utilisés par PlotService et SanctuaryFx (repère du modèle)
SanctuaryBuilder.EggSpot = Vector3.new(0, 4.5, 0)
SanctuaryBuilder.PadTop = 1.5
SanctuaryBuilder.Pads = { Vector3.new(7.2, 1.5, 0.4), Vector3.new(-7.2, 1.5, 0.4) }
SanctuaryBuilder.PadColors = { P.AQUA, P.PINK }

local function onCircle(a, r, y)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

function SanctuaryBuilder.Build(K, model)
	local F = FantasyKit.new(K, model)
	local block, disc, at = K.block, K.disc, F.at

	------------------------------------------------------------------ terrasse
	disc(model, "Foundation", at(0, 0.25, 0), 0.5, 24, STONE_DARK, M.Cobblestone)
	model.PrimaryPart = disc(model, "Terrace", at(0, 0.5, 0), 1, 22, PAVING, M.Cobblestone)
	disc(model, "FloorRing", at(0, FLOOR + 0.02, 0), 0.06, 19.4, P.PURPLE_DARK, M.Slate, GHOST)
	disc(model, "FloorInlay", at(0, FLOOR + 0.05, 0), 0.06, 18.6, PAVING, M.SmoothPlastic, GHOST)
	block(model, "Step", at(0, 0.25, -11.9), Vector3.new(6, 0.5, 2.4), STONE, M.Slate)
	block(model, "Step", at(0, 0.5, -10.9), Vector3.new(6, 1, 1.6), STONE, M.Slate)
	block(model, "Carpet", at(0, FLOOR + 0.1, -7.4), Vector3.new(3.2, 0.08, 6), P.PURPLE, M.Fabric, GHOST)
	for _, s in ipairs({ -1, 1 }) do
		block(model, "CarpetTrim", at(s * 1.6, FLOOR + 0.12, -7.4), Vector3.new(0.25, 0.08, 6), P.GOLD, M.Fabric, GHOST)
	end

	------------------------------------------------------------------ plateforme : dais, nid et deux socles
	disc(model, "DaisStep", at(0, FLOOR + 0.2, 0), 0.4, 8.4, STONE_DARK, M.Slate)
	disc(model, "Dais", at(0, FLOOR + 0.4, 0), 0.8, 7.4, STONE, M.SmoothPlastic)
	disc(model, "DaisGold", at(0, FLOOR + 0.62, 0), 0.24, 7.6, P.GOLD, M.Metal, GHOST)
	disc(model, "Pool", at(0, FLOOR + 0.82, 0), 0.06, 6, GLOW, M.Neon, GHOST)
	-- sceau : deux carrés croisés qui tournent autour du nid
	local sigil = K.spinner(model, "Sigil", at(0, FLOOR + 0.92, 0), Vector3.yAxis, 0.35)
	for q = 0, 7 do
		local a = q * math.pi / 4
		block(sigil, "RuneSigil", at(0, FLOOR + 0.92, 0) * CFrame.Angles(0, a, 0) * at(0, 0, -1.85), Vector3.new(3.7, 0.08, 0.16), P.CREAM, M.Neon, GHOST)
	end
	disc(model, "NestFoot", at(0, FLOOR + 1.1, 0), 0.7, 1.5, STONE_DARK, M.Slate)
	disc(model, "Nest", at(0, FLOOR + 1.6, 0), 0.5, 2.9, P.GOLD, M.Metal)
	disc(model, "NestCushion", at(0, FLOOR + 1.85, 0), 0.2, 2.4, P.PURPLE, M.Fabric, GHOST)

	for i, spot in ipairs(SanctuaryBuilder.Pads) do
		local color = SanctuaryBuilder.PadColors[i]
		local s = spot.X > 0 and 1 or -1
		disc(model, "PadBase", at(spot.X, FLOOR + 0.15, spot.Z), 0.3, 6.6, STONE_DARK, M.Slate)
		disc(model, "RunePad" .. i, at(spot.X, FLOOR + 0.22, spot.Z), 0.34, 6.1, color, M.Neon)
		disc(model, "Pad", at(spot.X, FLOOR + 0.25, spot.Z), 0.5, 5.4, STONE, M.SmoothPlastic)
		-- losanges de rune posés sur le socle, visibles quand il est vide
		for k = 0, 3 do
			local p = Vector3.new(spot.X, FLOOR + 0.52, spot.Z) + onCircle(k * math.pi / 2, 1.6, 0)
			block(model, "RunePad" .. i, CFrame.new(p) * CFrame.Angles(0, k * math.pi / 2 + math.pi / 4, 0), Vector3.new(0.75, 0.08, 0.75), color, M.Neon, GHOST)
		end
		-- canal d'énergie entre le socle et le dais
		block(model, "Channel" .. i, at(s * 4.2, FLOOR + 0.45, spot.Z * 0.7), Vector3.new(1.4, 0.12, 0.7), color, M.Neon, GHOST)
		-- quatre petites bornes à cristal
		for _, e in ipairs({ -1, 1 }) do
			local x, z = spot.X + s * 1.2, spot.Z + e * 3.3
			block(model, "Marker", at(x, FLOOR + 0.5, z), Vector3.new(0.7, 1, 0.7), STONE_DARK, M.Slate, GHOST)
			K.crystal(model, at(x, FLOOR + 1, z) * CFrame.Angles(0, 0.6, 0), 0.4, 1, color, M.Neon, GHOST)
		end
	end

	------------------------------------------------------------------ colonnade du fond (demi-cercle)
	local R, N = 10, 6 -- rayon, nombre de travées
	local first, last = math.rad(14), math.rad(166)
	local step = (last - first) / N
	local chord = 2 * R * math.sin(step / 2)
	for k = 0, N do
		local a = first + k * step
		local p = onCircle(a, R, 0)
		if k == 0 or k == N then
			-- tourelles aux deux extrémités
			disc(model, "TurretBase", at(p.X, FLOOR + 0.6, p.Z), 1.2, 3.4, STONE_DARK, M.Cobblestone)
			disc(model, "Turret", at(p.X, FLOOR + 4.9, p.Z), 7.8, 2.6, STONE, M.SmoothPlastic)
			disc(model, "TurretRing", at(p.X, FLOOR + 8.8, p.Z), 0.5, 3.4, P.GOLD, M.Metal)
			local top = F.cone(p.X, FLOOR + 9, p.Z, 3.9, 4.6, P.PURPLE, 7)
			K.crystal(model, at(p.X, top - 0.3, p.Z), 0.5, 1.5, GLOW, M.Neon, GHOST)
			F.window(CFrame.lookAt(p + Vector3.new(0, FLOOR + 5.4, 0), Vector3.new(0, FLOOR + 5.4, -2)) * at(0, 0, -1.3), 0.7, 1.7, P.GOLD, M.Metal)
		elseif k ~= N / 2 then
			disc(model, "ColumnBase", at(p.X, FLOOR + 0.4, p.Z), 0.8, 1.8, STONE_DARK, M.Slate)
			disc(model, "Column", at(p.X, FLOOR + 3.8, p.Z), 6.2, 1.15, STONE, M.SmoothPlastic)
			disc(model, "ColumnCap", at(p.X, FLOOR + 6.9, p.Z), 0.45, 1.8, P.GOLD, M.Metal)
		end
	end
	for k = 0, N - 1 do
		local a = first + (k + 0.5) * step
		local p = onCircle(a, R * math.cos(step / 2), 0)
		local cf = CFrame.lookAt(p, Vector3.zero) -- -Z vers le centre
		block(model, "Wall", cf * at(0, FLOOR + 1, 0.2), Vector3.new(chord, 2, 0.8), STONE, M.Brick)
		block(model, "WallCap", cf * at(0, FLOOR + 2.1, 0.2), Vector3.new(chord, 0.3, 1.2), STONE_DARK, M.Slate)
		-- linteau de bois et auvent violet
		block(model, "Beam", cf * at(0, FLOOR + 7.35, 0), Vector3.new(chord + 0.3, 0.55, 0.8), P.TIMBER_DARK, M.Wood)
		block(model, "Canopy", cf * at(0, FLOOR + 8, 0.1) * CFrame.Angles(-0.42, 0, 0), Vector3.new(chord + 0.95, 0.4, 3.4), P.PURPLE, M.SmoothPlastic)
		block(model, "CanopyEdge", cf * at(0, FLOOR + 7.32, -1.42) * CFrame.Angles(-0.42, 0, 0), Vector3.new(chord + 0.3, 0.3, 0.3), P.GOLD, M.Metal, GHOST)
		block(model, "RuneWall", cf * at(0, FLOOR + 1.1, -0.24) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.6, 0.6, 0.1), GLOW, M.Neon, GHOST)
	end
	-- œufs exposés sur le muret
	for i, species in ipairs({ "Emberwing", "Aquafin", "Thornback", "Stonehorn" }) do
		local k = ({ 0, 1, 4, 5 })[i]
		local p = onCircle(first + (k + 0.5) * step, R - 0.2, 0)
		disc(model, "EggStand", at(p.X, FLOOR + 2.4, p.Z), 0.3, 1.5, P.GOLD, M.Metal, GHOST)
		F.displayEgg(CFrame.lookAt(p + Vector3.new(0, FLOOR + 2.55, 0), Vector3.new(0, FLOOR + 2.55, 0)), species, 0.8)
	end

	------------------------------------------------------------------ arche centrale et grande gemme
	local z = 9.7
	for _, s in ipairs({ -1, 1 }) do
		block(model, "ArchFoot", at(s * 2.9, FLOOR + 0.7, z), Vector3.new(2, 1.4, 2.2), STONE_DARK, M.Cobblestone)
		block(model, "ArchPillar", at(s * 2.9, FLOOR + 5.6, z), Vector3.new(1.4, 9.4, 1.6), STONE, M.SmoothPlastic)
		block(model, "ArchGold", at(s * 2.9, FLOOR + 10.1, z), Vector3.new(1.9, 0.5, 2.1), P.GOLD, M.Metal)
		F.banner(s * 4.6, FLOOR, 7.6, 7, P.PURPLE, P.GOLD)
	end
	block(model, "ArchBeam", at(0, FLOOR + 10.7, z), Vector3.new(8, 0.9, 1.8), P.TIMBER_DARK, M.Wood)
	-- pignon tourné vers l'entrée, avec le médaillon de l'œuf doré
	F.gable(at(0, FLOOR + 12.9, z) * CFrame.Angles(0, math.pi / 2, 0), 6.4, 4, 9.6, P.PURPLE, P.GOLD, M.Metal)
	K.roof(model, "ArchGable", at(0, FLOOR + 12.5, z) * CFrame.Angles(0, math.pi / 2, 0), 5.2, 3.3, 8, STONE, M.SmoothPlastic)
	local face = CFrame.Angles(math.pi / 2, 0, 0)
	local fz, fy = z - 2.9, FLOOR + 11.2
	disc(model, "MedallionGold", at(0, fy, fz) * face, 0.5, 4, P.GOLD, M.Metal, GHOST)
	disc(model, "RuneMedallion", at(0, fy, fz - 0.1) * face, 0.5, 3.4, GLOW, M.Neon, GHOST)
	disc(model, "MedallionFace", at(0, fy, fz - 0.2) * face, 0.5, 2.9, P.PURPLE_DARK, M.SmoothPlastic, GHOST)
	F.blob(model, "MedallionEgg", at(0, fy - 0.15, fz - 0.5), Vector3.new(1.4, 1.4, 0.3), P.GOLD)
	F.blob(model, "MedallionEgg", at(0, fy + 0.25, fz - 0.5), Vector3.new(1.1, 1.6, 0.28), P.GOLD)
	local gemAt = at(0, FLOOR + 17.6, z)
	local gem = K.spinner(model, "GrandGem", gemAt, Vector3.yAxis, 0.5)
	F.gem(gem, gemAt, 2.2, 2.9, 1.9, GLOW)
	K.glow(gem.PrimaryPart, GLOW, 20, 1)
	for k = 0, 2 do
		local a = k * math.pi * 2 / 3
		K.ball(gem, "Orbit", gemAt.Position + onCircle(a, 2.1, 0.4), 0.45, P.AQUA, M.Neon, GHOST)
	end

	------------------------------------------------------------------ entrée : statues, lanternes, plantes
	for _, s in ipairs({ -1, 1 }) do
		local x, sz = s * 7.6, -8.4
		block(model, "StatueFoot", at(x, 0.6, sz) * CFrame.Angles(0, -s * 0.35, 0), Vector3.new(3.2, 1.2, 3.2), STONE_DARK, M.Cobblestone)
		block(model, "StatuePlinth", at(x, 1.6, sz) * CFrame.Angles(0, -s * 0.35, 0), Vector3.new(2.6, 0.8, 2.6), STONE, M.SmoothPlastic)
		block(model, "RunePlinth", at(x, 1.6, sz) * CFrame.Angles(0, -s * 0.35, 0) * at(0, 0, -1.3) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.5, 0.5, 0.12), GLOW, M.Neon, GHOST)
		F.dragonStatue("DragonStatue", at(x, 2, sz) * CFrame.Angles(0, -s * 0.35, 0), "Emberwing", 5, 3.5, Color3.fromRGB(142, 136, 168), M.SmoothPlastic, GLOW)
		F.lantern(s * 3.3, FLOOR - 0.5, -10.4, 2.8, GLOW, STONE_DARK, M.Slate)
		F.crystals(s * 10.2, FLOOR, -4.6, 0.75, GLOW, P.AQUA)
		F.crystals(s * 1.6, FLOOR, 7.6, 0.6, P.AQUA, GLOW)
		F.bush(s * 7.9, 0.4, 8.9, 1.1)
		F.flower(s * 4.6, FLOOR, -8.4, P.PINK, 1.1)
		F.flower(s * 10, FLOOR, -3.4, P.AQUA, 0.8)
		F.flower(s * 6.2, FLOOR, 5.8, GLOW, 1.2)
		F.flower(s * 5.3, FLOOR, 6.4, P.PINK, 0.8)
	end

	local motes = K.emitterArea(model, at(0, FLOOR + 3.5, 1), Vector3.new(17, 5, 15))
	K.particles(motes, { color = GLOW, color2 = P.AQUA, speed = 0.4, rate = 4, life = 3, size = 0.22, light = 1, spread = 180 })

	model.WorldPivot = CFrame.identity
	model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:Inverse() -- pivot au sol, au centre
end

return SanctuaryBuilder
