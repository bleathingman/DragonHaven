-- Dragon Haven : modèles des trois fermes à aliments (Config.FarmTiers), appelés par BuildingBuilder.Build.
--   1 Basic Food Farm    : maison en bois à toit rouge, moulin, remise et charrette, un potager clôturé
--   2 Advanced Food Farm : base en pierre, toit bleu, tour et cheminée, serre en dôme, cristaux, deux potagers
--   3 Dragon Food Farm   : donjon à toits violets et flèche d'or, grand cristal, serre dorée, trois potagers
-- Même emprise (20 × 20 studs) pour les trois : une ferme améliorée reste à sa place.
-- Repère : centre au niveau du sol, l'avant (potagers, panneau) du côté -Z.
-- Build renvoie { base, sign, beds } ; beds[emplacement] = positions des plants.
local FoodBuilder = require(script.Parent:WaitForChild("FoodBuilder"))

local FarmBuilder = {}

local M = Enum.Material
local blob = FoodBuilder.Blob
local TOP = 1 -- dessus du socle

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local RED, RED_DARK = rgb(206, 72, 52), rgb(160, 48, 40)
local BLUE, BLUE_DARK = rgb(56, 118, 204), rgb(36, 82, 158)
local PURPLE, PURPLE_DARK = rgb(124, 70, 196), rgb(88, 44, 150)
local PLASTER, CREAM = rgb(240, 222, 184), rgb(244, 240, 232)
local STONE, STONE_DARK = rgb(170, 172, 182), rgb(122, 126, 140)
local TIMBER, TIMBER_DARK = rgb(156, 104, 62), rgb(108, 70, 44)
local GRASS, SOIL = rgb(112, 184, 82), rgb(92, 60, 40)
local GOLD = rgb(255, 200, 70)
local WARM = rgb(255, 200, 100)
local AQUA, VIOLET = rgb(90, 200, 255), rgb(190, 110, 255)

function FarmBuilder.Build(K, model, tier)
	local block, disc, roof, crystal, glow = K.block, K.disc, K.roof, K.crystal, K.glow
	local rng = Random.new(900 + tier)
	local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false }
	local beds = {}

	local function at(x, y, z)
		return CFrame.new(x, y, z)
	end

	-- Toit à deux pentes avec faîtière et planches de rive ; cf = centre du toit, arête le long de X
	local function gable(cf, w, h, d, color, trim, trimMaterial)
		roof(model, "Roof", cf, w, h, d, color, M.SmoothPlastic)
		block(model, "Ridge", cf * at(0, h / 2, 0), Vector3.new(w + 0.3, 0.4, 0.55), trim, trimMaterial or M.Wood)
		local slope = math.atan2(h, d / 2)
		local len = math.sqrt(h * h + d * d / 4)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				block(model, "Verge", cf * at(sx * w / 2, 0.08, sz * d / 4) * CFrame.Angles(sz * slope, 0, 0), Vector3.new(0.35, 0.4, len + 0.3), trim, trimMaterial or M.Wood)
			end
		end
		-- rangs de tuiles : lignes plus sombres sur chaque pente
		for _, sz in ipairs({ -1, 1 }) do
			for _, k in ipairs({ -0.25, 0.05, 0.33 }) do
				block(model, "Tiles", cf * at(0, -k * h, sz * (d / 4 + k * d / 2)) * CFrame.Angles(sz * slope, 0, 0),
					Vector3.new(w - 0.1, 0.16, 0.28), color:Lerp(Color3.new(0, 0, 0), 0.18), M.SmoothPlastic, GHOST)
			end
		end
	end

	-- Toit conique en anneaux ; renvoie la hauteur du sommet
	local function cone(x, y, z, d, h, color, steps)
		for k = 0, steps - 1 do
			disc(model, "Cone", at(x, y + (k + 0.5) * h / steps, z), h / steps + 0.02, d * (1 - k / steps),
				k % 2 == 0 and color or color:Lerp(Color3.new(0, 0, 0), 0.14), M.SmoothPlastic)
		end
		return y + h
	end

	-- Fenêtre éclairée dans le plan XY de cf (vers -Z)
	local function window(cf, w, h, frame, material)
		block(model, "WindowFrame", cf, Vector3.new(w + 0.4, h + 0.4, 0.25), frame, material or M.Wood)
		block(model, "WindowGlow", cf * at(0, 0, -0.1), Vector3.new(w, h, 0.15), WARM, M.Neon, { Transparency = 0.15 })
		block(model, "WindowBar", cf * at(0, 0, -0.16), Vector3.new(0.14, h, 0.12), frame, material or M.Wood)
		block(model, "WindowBar", cf * at(0, 0, -0.16), Vector3.new(w, 0.14, 0.12), frame, material or M.Wood)
	end

	local function door(cf, w, h, frame, color, material)
		block(model, "DoorFrame", cf, Vector3.new(w + 0.6, h + 0.4, 0.35), frame, material or M.Wood)
		block(model, "Door", cf * at(0, -0.1, -0.15), Vector3.new(w, h, 0.25), color, M.WoodPlanks)
		blob(model, "Knob", cf * at(w * 0.32, -0.2, -0.33), 0.24, GOLD, M.Metal)
	end

	-- Moulin : moyeu et quatre ailes de toile qui tournent (DecorSpin)
	local function windmill(cf, r, sail, frame)
		block(model, "Axle", cf * at(0, 0, 0.5), Vector3.new(0.45, 0.45, 1.2), TIMBER_DARK, M.Wood)
		local g = K.spinner(model, "Windmill", cf, Vector3.zAxis, 0.7)
		blob(g, "Hub", cf, Vector3.new(0.9, 0.9, 0.6), GOLD, M.Metal)
		for k = 0, 3 do
			local arm = cf * CFrame.Angles(0, 0, k * math.pi / 2)
			block(g, "Arm", arm * at(0, r / 2, 0), Vector3.new(0.24, r, 0.2), frame, M.Wood, GHOST)
			block(g, "Sail", arm * at(0.5, r * 0.6, 0.04) * CFrame.Angles(0, 0.18, 0), Vector3.new(0.9, r * 0.7, 0.1), sail, M.Fabric, GHOST)
			block(g, "SailBar", arm * at(0.5, r * 0.6, -0.02) * CFrame.Angles(0, 0.18, 0), Vector3.new(0.95, 0.12, 0.14), frame, M.Wood, GHOST)
		end
	end

	-- Bannière sur mât : tissu, bordure basse et emblème (feuille dans un losange)
	local function banner(x, z, h, cloth, trim)
		disc(model, "Pole", at(x, TOP + h / 2, z), h, 0.3, tier == 3 and GOLD or TIMBER_DARK, tier == 3 and M.Metal or M.Wood)
		block(model, "PoleArm", at(x, TOP + h - 0.35, z - 0.15), Vector3.new(2.1, 0.2, 0.2), tier == 3 and GOLD or TIMBER_DARK, M.Wood)
		blob(model, "PoleTip", at(x, TOP + h + 0.15, z), 0.5, GOLD, M.Metal)
		block(model, "Banner", at(x, TOP + h - 1.85, z - 0.2), Vector3.new(1.8, 2.8, 0.12), cloth, M.Fabric, GHOST)
		block(model, "BannerTrim", at(x, TOP + h - 3.3, z - 0.2), Vector3.new(1.8, 0.22, 0.16), trim, M.Fabric, GHOST)
		block(model, "Emblem", at(x, TOP + h - 1.75, z - 0.28) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.85, 0.85, 0.08), trim, M.SmoothPlastic, GHOST)
		blob(model, "EmblemLeaf", at(x, TOP + h - 1.75, z - 0.34) * CFrame.Angles(0, 0, -0.5), Vector3.new(0.34, 0.75, 0.08), cloth, M.SmoothPlastic)
	end

	local function lantern(x, z, h, color)
		disc(model, "LanternPost", at(x, TOP + h / 2, z), h, 0.3, tier == 1 and TIMBER_DARK or STONE_DARK, tier == 1 and M.Wood or M.Slate)
		local lamp = block(model, "Lantern", at(x, TOP + h + 0.35, z), Vector3.new(0.6, 0.75, 0.6), color, M.Neon)
		block(model, "LanternCap", at(x, TOP + h + 0.82, z), Vector3.new(0.9, 0.2, 0.9), tier == 3 and GOLD or TIMBER_DARK, M.Metal)
		glow(lamp, color, 9, 0.9)
	end

	local function barrel(x, z, s)
		disc(model, "Barrel", at(x, TOP + 0.85 * s, z), 1.7 * s, 1.25 * s, TIMBER, M.WoodPlanks)
		for _, y in ipairs({ 0.4, 1.3 }) do
			disc(model, "Hoop", at(x, TOP + y * s, z), 0.16 * s, 1.36 * s, STONE_DARK, M.Metal)
		end
	end

	local function crate(cf, s, foodColor)
		block(model, "Crate", cf * at(0, s * 0.35, 0), Vector3.new(s, s * 0.7, s), TIMBER, M.WoodPlanks)
		for _, e in ipairs({ -1, 1 }) do
			block(model, "CrateRim", cf * at(0, s * 0.68, e * s * 0.47), Vector3.new(s * 1.08, s * 0.14, s * 0.14), TIMBER_DARK, M.Wood)
			block(model, "CrateRim", cf * at(e * s * 0.47, s * 0.68, 0), Vector3.new(s * 0.14, s * 0.14, s * 1.08), TIMBER_DARK, M.Wood)
		end
		for _, p in ipairs({ { -0.2, -0.2 }, { 0.2, -0.15 }, { 0, 0.2 } }) do
			blob(model, "Harvest", cf * at(p[1] * s, s * 0.76, p[2] * s), s * 0.42, foodColor)
		end
	end

	-- Gemme à facettes : deux pyramides base contre base (up / down), tons alternés pour lire les arêtes
	local function gem(parent, cf, w, up, down)
		local q = w / 2
		for k = 0, 3 do
			local color = k % 2 == 0 and AQUA or AQUA:Lerp(Color3.new(1, 1, 1), 0.45)
			for _, half in ipairs({ { up, 0 }, { down, math.pi } }) do
				local p = Instance.new("CornerWedgePart")
				p.Name = "Facet"
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
				p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				p.Size = Vector3.new(q, half[1], q)
				p.Color = color
				p.Material = M.Neon
				p.CFrame = cf * CFrame.Angles(half[2], 0, 0) * CFrame.Angles(0, k * math.pi / 2, 0) * at(-q / 2, half[1] / 2, q / 2)
				p.Parent = parent
			end
		end
	end

	-- Fleurs lumineuses
	local function glowFlower(x, z, color, h)
		block(model, "FlowerStem", at(x, TOP + h / 2, z), Vector3.new(0.14, h, 0.14), rgb(70, 140, 90), M.SmoothPlastic, GHOST)
		blob(model, "GlowFlower", at(x, TOP + h, z), Vector3.new(0.6, 0.42, 0.6), color, M.Neon)
	end

	-- Potager : terre, sillons, bordure, clôture basse. Renvoie les positions des plants (nx × nz)
	local function bed(cx, cz, w, d, nx, nz, rim, rimMaterial, fence)
		block(model, "Soil", at(cx, TOP + 0.2, cz), Vector3.new(w, 0.4, d), SOIL, M.Ground)
		for k = 1, nz do
			block(model, "Furrow", at(cx, TOP + 0.42, cz - d / 2 + (k - 0.5) * d / nz), Vector3.new(w - 0.8, 0.2, d / nz * 0.55), SOIL:Lerp(Color3.new(1, 0.8, 0.6), 0.12), M.Ground)
		end
		for _, s in ipairs({ -1, 1 }) do
			block(model, "BedRim", at(cx, TOP + 0.35, cz + s * d / 2), Vector3.new(w + 0.5, 0.7, 0.5), rim, rimMaterial)
			block(model, "BedRim", at(cx + s * w / 2, TOP + 0.35, cz), Vector3.new(0.5, 0.7, d + 0.5), rim, rimMaterial)
		end
		if fence then
			for _, sx in ipairs({ -1, 1 }) do
				block(model, "Rail", at(cx + sx * w / 2, TOP + 1.25, cz), Vector3.new(0.2, 0.25, d), fence, M.Wood)
				for _, sz in ipairs({ -1, 0, 1 }) do
					block(model, "Picket", at(cx + sx * w / 2, TOP + 0.95, cz + sz * d / 2), Vector3.new(0.4, 1.5, 0.4), fence, M.Wood)
				end
			end
			block(model, "Rail", at(cx, TOP + 1.25, cz + d / 2), Vector3.new(w, 0.25, 0.2), fence, M.Wood)
		end
		local spots = {}
		for iz = 1, nz do
			for ix = 1, nx do
				table.insert(spots, Vector3.new(cx - w / 2 + (ix - 0.5) * w / nx, TOP + 0.45, cz - d / 2 + (iz - 0.5) * d / nz))
			end
		end
		table.insert(beds, spots)
	end

	-- Socle : le pivot du modèle, herbe ou dallage selon le palier
	local base = block(model, "Base", at(0, 0.5, 0), Vector3.new(20, 1, 20), tier == 3 and rgb(206, 200, 222) or GRASS, tier == 3 and M.Cobblestone or M.Grass)
	block(model, "Earth", at(0, 0.3, 0), Vector3.new(20.4, 0.6, 20.4), tier == 1 and rgb(120, 82, 52) or (tier == 2 and STONE_DARK or PURPLE_DARK), tier == 1 and M.Ground or M.Slate)

	-- Panneau d'entrée (coin avant gauche) : le nom s'affiche au-dessus
	local sign = block(model, "Sign", at(-8.6, TOP + 1.6, -9.3), Vector3.new(0.45, 3.2, 0.45), TIMBER_DARK, M.Wood)
	block(model, "SignBoard", at(-8.6, TOP + 2.4, -9.6), Vector3.new(2.2, 1.2, 0.22), tier == 1 and RED or (tier == 2 and BLUE or PURPLE), M.SmoothPlastic)
	blob(model, "SignLeaf", at(-8.6, TOP + 2.4, -9.74) * CFrame.Angles(0, 0, -0.6), Vector3.new(0.4, 0.95, 0.12), tier == 1 and rgb(255, 236, 190) or GOLD)

	if tier == 1 then
		------------------------------------------------------------------ Basic
		-- clôture du domaine (arrière et côtés)
		for _, s in ipairs({ -1, 1 }) do
			for _, y in ipairs({ 0.8, 1.5 }) do
				block(model, "Fence", at(s * 9.6, TOP + y, 1.5), Vector3.new(0.22, 0.28, 16.2), TIMBER, M.Wood)
			end
			for k = 0, 4 do
				block(model, "FencePost", at(s * 9.6, TOP + 0.95, -6.6 + k * 4.05), Vector3.new(0.5, 1.9, 0.5), TIMBER_DARK, M.Wood)
			end
		end
		for _, y in ipairs({ 0.8, 1.5 }) do
			block(model, "Fence", at(0, TOP + y, 9.6), Vector3.new(19.2, 0.28, 0.22), TIMBER, M.Wood)
		end

		-- maison
		local hx, hz = 0.6, 4.9
		block(model, "Foundation", at(hx, TOP + 0.3, hz), Vector3.new(7.6, 0.6, 6.8), STONE, M.Cobblestone)
		block(model, "Walls", at(hx, TOP + 2.7, hz), Vector3.new(7, 4.4, 6.2), PLASTER, M.WoodPlanks)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				block(model, "Beam", at(hx + sx * 3.5, TOP + 2.7, hz + sz * 3.1), Vector3.new(0.5, 4.6, 0.5), TIMBER_DARK, M.Wood)
			end
			roof(model, "GableWall", at(hx + sx * 3.2, TOP + 6.2, hz), 0.5, 2.7, 6.2, PLASTER, M.WoodPlanks)
		end
		block(model, "Beam", at(hx, TOP + 4.75, hz - 3.12), Vector3.new(7.2, 0.4, 0.35), TIMBER_DARK, M.Wood)
		gable(at(hx, TOP + 6.55, hz), 8.4, 3.5, 8, RED, TIMBER_DARK)
		door(at(hx, TOP + 2.1, hz - 3.15), 1.6, 2.9, TIMBER_DARK, TIMBER)
		for _, s in ipairs({ -1, 1 }) do
			window(at(hx + s * 2.25, TOP + 2.9, hz - 3.12), 1.05, 1.25, TIMBER_DARK)
			block(model, "FlowerBox", at(hx + s * 2.25, TOP + 1.95, hz - 3.4), Vector3.new(1.5, 0.35, 0.5), TIMBER, M.Wood)
			for k = -1, 1 do
				blob(model, "Blossom", at(hx + s * 2.25 + k * 0.42, TOP + 2.25, hz - 3.45), 0.36, k == 0 and rgb(255, 220, 90) or rgb(255, 120, 130))
			end
		end
		block(model, "Chimney", at(hx + 2.3, TOP + 8, hz + 1.6), Vector3.new(1.1, 3.4, 1.1), STONE, M.Cobblestone)
		block(model, "ChimneyCap", at(hx + 2.3, TOP + 9.75, hz + 1.6), Vector3.new(1.4, 0.3, 1.4), STONE_DARK, M.Slate)

		-- tour du moulin, contre la maison
		local tx, tz = -5.5, 4.4
		block(model, "MillBase", at(tx, TOP + 0.6, tz), Vector3.new(3.8, 1.2, 3.8), STONE, M.Cobblestone)
		block(model, "Mill", at(tx, TOP + 3.6, tz), Vector3.new(3.3, 5, 3.3), TIMBER, M.WoodPlanks)
		block(model, "Mill", at(tx, TOP + 7.8, tz), Vector3.new(2.8, 3.6, 2.8), PLASTER, M.WoodPlanks)
		block(model, "MillLedge", at(tx, TOP + 6.05, tz), Vector3.new(3.7, 0.35, 3.7), TIMBER_DARK, M.Wood)
		gable(at(tx, TOP + 10.6, tz), 3.6, 2.1, 3.9, RED_DARK, TIMBER_DARK)
		windmill(at(tx, TOP + 8, tz - 2.2), 3.3, rgb(255, 246, 224), TIMBER_DARK)
		window(at(tx, TOP + 3.2, tz - 1.68), 0.9, 1.2, TIMBER_DARK)

		-- remise ouverte et charrette
		for _, p in ipairs({ { 5.5, 2.6 }, { 9, 2.6 }, { 5.5, 7.6 }, { 9, 7.6 } }) do
			block(model, "ShedPost", at(p[1], TOP + 1.8, p[2]), Vector3.new(0.4, 3.6, 0.4), TIMBER_DARK, M.Wood)
		end
		block(model, "ShedRoof", at(7.2, TOP + 3.95, 5.1) * CFrame.Angles(0, 0, -0.18), Vector3.new(4.8, 0.35, 6.4), RED, M.SmoothPlastic)
		block(model, "Cart", at(7.3, TOP + 1.3, 4.6), Vector3.new(2, 0.9, 3), TIMBER, M.WoodPlanks)
		for _, s in ipairs({ -1, 1 }) do
			block(model, "Wheel", at(7.3 + s * 1.15, TOP + 0.75, 4.8), Vector3.new(0.25, 1.5, 1.5), TIMBER_DARK, M.Wood, { Shape = Enum.PartType.Cylinder })
			block(model, "Shaft", at(7.3 + s * 0.7, TOP + 1.15, 2.4), Vector3.new(0.2, 0.2, 1.8), TIMBER_DARK, M.Wood)
		end
		blob(model, "Hay", at(7.3, TOP + 1.95, 4.6), Vector3.new(1.9, 1.1, 2.8), rgb(236, 196, 92), M.Grass)

		barrel(-2.9, 0.6, 0.95)
		barrel(-1.7, 1, 0.8)
		crate(at(4.2, TOP, 0.7), 1.3, rgb(240, 70, 50))
		lantern(-3.9, -1.2, 2.6, WARM)
		lantern(9, -8.8, 2.6, WARM)
		banner(-8, -0.4, 6, RED, rgb(255, 214, 110))
		for k = 0, 4 do
			block(model, "Path", at(-6.4 + rng:NextNumber(-0.3, 0.3), TOP + 0.05, -8.6 + k * 1.7) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0),
				Vector3.new(1.7, 0.14, 1.2), STONE, M.Slate)
		end
		bed(2.2, -5, 11.6, 5.6, 4, 2, TIMBER, M.Wood, TIMBER)
	elseif tier == 2 then
		------------------------------------------------------------------ Advanced
		-- bordure pavée et angles
		for _, s in ipairs({ -1, 1 }) do
			block(model, "Curb", at(0, TOP + 0.1, s * 9.6), Vector3.new(20, 0.5, 0.9), STONE, M.Cobblestone)
			block(model, "Curb", at(s * 9.6, TOP + 0.1, 0), Vector3.new(0.9, 0.5, 20), STONE, M.Cobblestone)
		end
		-- maison à étage sur soubassement de pierre
		local hx, hz = -1.6, 4.9
		block(model, "Foundation", at(hx, TOP + 0.75, hz), Vector3.new(8.4, 1.5, 7.4), STONE_DARK, M.Cobblestone)
		block(model, "Ground", at(hx, TOP + 3.2, hz), Vector3.new(7.6, 3.6, 6.6), STONE, M.Brick)
		block(model, "Floor", at(hx, TOP + 5.1, hz), Vector3.new(8.2, 0.4, 7.2), TIMBER_DARK, M.Wood)
		block(model, "Upper", at(hx, TOP + 6.7, hz), Vector3.new(7.4, 3, 6.4), PLASTER, M.WoodPlanks)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				block(model, "Beam", at(hx + sx * 3.7, TOP + 6.7, hz + sz * 3.2), Vector3.new(0.5, 3.1, 0.5), TIMBER_DARK, M.Wood)
			end
			roof(model, "GableWall", at(hx + sx * 3.3, TOP + 9.5, hz), 0.6, 2.7, 6.4, PLASTER, M.WoodPlanks)
			block(model, "Brace", at(hx + sx * 2.6, TOP + 6.7, hz - 3.25) * CFrame.Angles(0, 0, sx * 0.6), Vector3.new(0.3, 3, 0.25), TIMBER_DARK, M.Wood)
		end
		gable(at(hx, TOP + 10, hz), 8.8, 4, 8.4, BLUE, STONE, M.Slate)
		-- perron
		for k = 0, 2 do
			block(model, "Step", at(hx, TOP + 0.25 + k * 0.5, hz - 5.5 + k * 0.7), Vector3.new(3.2, 0.5 + k * 0.02, 1.4), STONE, M.Slate)
		end
		door(at(hx, TOP + 3.1, hz - 3.35), 1.8, 3.1, STONE_DARK, BLUE_DARK, M.Slate)
		for _, s in ipairs({ -1, 1 }) do
			window(at(hx + s * 2.6, TOP + 3.4, hz - 3.32), 1.1, 1.5, STONE_DARK, M.Slate)
		end
		window(at(hx, TOP + 6.9, hz - 3.25), 1.5, 1.4, TIMBER_DARK)
		-- tour ronde du moulin
		local tx, tz = -7.1, 5.4
		disc(model, "TowerBase", at(tx, TOP + 0.8, tz), 1.6, 5, STONE_DARK, M.Cobblestone)
		disc(model, "Tower", at(tx, TOP + 6.1, tz), 9.2, 4.2, STONE, M.Brick)
		disc(model, "TowerLedge", at(tx, TOP + 10.8, tz), 0.5, 5, STONE_DARK, M.Slate)
		local top = cone(tx, TOP + 11, tz, 5.2, 4.2, BLUE, 7)
		blob(model, "Finial", at(tx, top + 0.1, tz), 0.6, GOLD, M.Metal)
		windmill(at(tx, TOP + 8.6, tz - 2.6), 3.2, rgb(214, 232, 255), TIMBER_DARK)
		window(at(tx, TOP + 4, tz - 2.08), 0.9, 1.5, STONE_DARK, M.Slate)
		-- cheminée
		block(model, "Chimney", at(hx + 2.7, TOP + 11.2, hz + 1.8), Vector3.new(1.3, 4.6, 1.3), STONE_DARK, M.Cobblestone)
		block(model, "ChimneyCap", at(hx + 2.7, TOP + 13.6, hz + 1.8), Vector3.new(1.7, 0.35, 1.7), STONE, M.Slate)
		-- serre en dôme
		local gx, gz = 6.4, 4.7
		disc(model, "DomeBase", at(gx, TOP + 0.5, gz), 1, 6.5, STONE_DARK, M.Cobblestone)
		disc(model, "DomeSoil", at(gx, TOP + 1.05, gz), 0.15, 5.7, SOIL, M.Ground)
		local dome = blob(model, "Dome", at(gx, TOP + 1.1, gz), Vector3.new(6, 9, 6), rgb(170, 225, 255), M.Glass)
		dome.Transparency = 0.55
		for k = 0, 2 do
			blob(model, "Rib", at(gx, TOP + 1.1, gz) * CFrame.Angles(0, k * math.pi / 3, 0), Vector3.new(0.16, 9.12, 6.12), rgb(220, 232, 244), M.Metal)
		end
		blob(model, "DomeTip", at(gx, TOP + 5.75, gz), 0.7, AQUA, M.Neon)
		for k = 0, 4 do
			local a = k * math.pi * 2 / 5
			glowFlower(gx + math.cos(a) * 1.6, gz + math.sin(a) * 1.6, k % 2 == 0 and VIOLET or AQUA, 1.9)
		end
		-- arroseur magique : cristal qui flotte et tourne
		disc(model, "Sprinkler", at(0, TOP + 0.9, -5), 1.8, 0.5, STONE_DARK, M.Metal)
		local sc = at(0, TOP + 2.7, -5)
		local spin = K.spinner(model, "MagicSprinkler", sc, Vector3.yAxis, 1.1)
		crystal(spin, sc * at(0, -0.6, 0), 0.6, 1.4, AQUA, M.Neon)
		for _, s in ipairs({ -1, 1 }) do
			block(spin, "Arm", sc * at(s * 0.6, -0.3, 0), Vector3.new(0.9, 0.12, 0.12), GOLD, M.Metal, GHOST)
			blob(spin, "Drop", sc * at(s * 1.1, -0.3, 0), 0.26, rgb(190, 240, 255), M.Neon)
		end
		-- cristaux sur piliers
		for _, p in ipairs({ { -9, -4.2 }, { 9, -8.9 }, { 9, -0.4 }, { 9, 9 }, { -3.2, -9 }, { 3.2, -9 } }) do
			block(model, "Pillar", at(p[1], TOP + 0.9, p[2]), Vector3.new(0.9, 1.8, 0.9), STONE, M.Brick)
			block(model, "PillarCap", at(p[1], TOP + 1.9, p[2]), Vector3.new(1.2, 0.25, 1.2), STONE_DARK, M.Slate)
			crystal(model, at(p[1], TOP + 2, p[2]) * CFrame.Angles(0, 0.7, 0), 0.55, 1.4, AQUA, M.Neon)
		end
		for _, p in ipairs({ { 3.4, 0.4 }, { 4.6, -0.5 }, { -8.6, 0.6 }, { -7.4, -0.6 }, { 8.4, 0.9 } }) do
			glowFlower(p[1], p[2], VIOLET, rng:NextNumber(0.8, 1.3))
		end
		barrel(2.9, 1.3, 1)
		crate(at(-4.9, TOP, 0.3), 1.4, rgb(255, 160, 44))
		crate(at(-6.4, TOP, 0.9), 1.2, rgb(186, 84, 250))
		banner(-8.7, -1.6, 7, BLUE, GOLD)
		lantern(1.2, -1, 2.8, WARM)
		bed(-4.9, -5.2, 7.2, 5.4, 3, 2, STONE, M.Brick, TIMBER)
		bed(4.9, -5.2, 7.2, 5.4, 3, 2, STONE, M.Brick, TIMBER)
	else
		------------------------------------------------------------------ Dragon Food Farm
		-- bordure dorée
		for _, s in ipairs({ -1, 1 }) do
			block(model, "Curb", at(0, TOP + 0.15, s * 9.6), Vector3.new(20, 0.6, 0.9), CREAM, M.Marble)
			block(model, "Curb", at(s * 9.6, TOP + 0.15, 0), Vector3.new(0.9, 0.6, 20), CREAM, M.Marble)
			block(model, "CurbGold", at(0, TOP + 0.5, s * 9.6), Vector3.new(20, 0.14, 0.4), GOLD, M.Metal)
			block(model, "CurbGold", at(s * 9.6, TOP + 0.5, 0), Vector3.new(0.4, 0.14, 20), GOLD, M.Metal)
		end
		-- donjon central
		local tx, tz = -1.6, 5.2
		disc(model, "KeepBase", at(tx, TOP + 0.75, tz), 1.5, 8.4, rgb(150, 140, 176), M.Cobblestone)
		disc(model, "Keep", at(tx, TOP + 5.2, tz), 7.6, 6.8, CREAM, M.Marble)
		disc(model, "KeepRing", at(tx, TOP + 9.2, tz), 0.6, 7.6, GOLD, M.Metal)
		disc(model, "Keep", at(tx, TOP + 11.6, tz), 4.4, 5, CREAM, M.Marble)
		local top = cone(tx, TOP + 13.9, tz, 6.4, 5.4, PURPLE, 9)
		disc(model, "RoofRing", at(tx, TOP + 13.9, tz), 0.4, 6.7, GOLD, M.Metal)
		disc(model, "Spire", at(tx, top + 0.6, tz), 2, 0.5, GOLD, M.Metal)
		-- grand cristal qui tourne au sommet
		local cc = at(tx, top + 3, tz)
		local spin = K.spinner(model, "GrandCrystal", cc, Vector3.yAxis, 0.6)
		gem(spin, cc, 1.9, 2.6, 1.7)
		glow(spin.PrimaryPart, AQUA, 22, 2)
		for k = 0, 2 do
			local a = k * math.pi * 2 / 3
			blob(spin, "Orbit", cc * at(math.cos(a) * 1.9, 0.6, math.sin(a) * 1.9), 0.45, VIOLET, M.Neon)
		end
		door(at(tx, TOP + 3.2, tz - 3.45), 2, 3.6, GOLD, PURPLE_DARK, M.Metal)
		for k = 0, 2 do
			block(model, "Step", at(tx, TOP + 0.25 + k * 0.5, tz - 5.6 + k * 0.75), Vector3.new(3.4, 0.5 + k * 0.02, 1.5), CREAM, M.Marble)
		end
		for _, a in ipairs({ -0.85, 0.85 }) do
			window(at(tx, TOP + 6.2, tz) * CFrame.Angles(0, a, 0) * at(0, 0, -3.4), 1.1, 2, GOLD, M.Metal)
		end
		for _, a in ipairs({ -0.9, 0, 0.9 }) do
			window(at(tx, TOP + 11.6, tz) * CFrame.Angles(0, a, 0) * at(0, 0, -2.5), 0.8, 1.7, GOLD, M.Metal)
		end
		-- aile de gauche à toit violet
		local wx, wz = -6.9, 5.4
		block(model, "WingBase", at(wx, TOP + 0.5, wz), Vector3.new(5, 1, 6.6), rgb(150, 140, 176), M.Cobblestone)
		block(model, "Wing", at(wx, TOP + 3.4, wz), Vector3.new(4.5, 4.8, 6), CREAM, M.Marble)
		for _, sx in ipairs({ -1, 1 }) do
			roof(model, "GableWall", at(wx + sx * 1.95, TOP + 7.1, wz), 0.5, 2.7, 6, CREAM, M.Marble)
			block(model, "GoldBeam", at(wx + sx * 2.25, TOP + 3.4, wz - 3), Vector3.new(0.4, 4.9, 0.4), GOLD, M.Metal)
		end
		gable(at(wx, TOP + 7.5, wz), 5.4, 3.6, 7.6, PURPLE, GOLD, M.Metal)
		window(at(wx, TOP + 3.6, wz - 3.05), 1.5, 2.2, GOLD, M.Metal)
		-- tourelle arrière
		disc(model, "Turret", at(3, TOP + 5.5, 8), 11, 2.4, CREAM, M.Marble)
		local tt = cone(3, TOP + 11, 8, 3.4, 3.4, PURPLE_DARK, 6)
		blob(model, "Finial", at(3, tt + 0.1, 8), 0.6, GOLD, M.Metal)
		-- grande serre à ossature dorée
		local gx, gz, gw, gd = 6.3, 4, 5.8, 7.4
		block(model, "GreenhouseBase", at(gx, TOP + 0.5, gz), Vector3.new(gw + 0.5, 1, gd + 0.5), CREAM, M.Marble)
		block(model, "GreenhouseSoil", at(gx, TOP + 1.05, gz), Vector3.new(gw - 0.6, 0.15, gd - 0.6), SOIL, M.Ground)
		block(model, "GreenhouseGlass", at(gx, TOP + 3.2, gz), Vector3.new(gw, 4.4, gd), rgb(150, 205, 255), M.Glass, { Transparency = 0.45 })
		roof(model, "GreenhouseRoof", at(gx, TOP + 6.8, gz), gw, 2.8, gd, rgb(176, 150, 255), M.Glass, { Transparency = 0.35 })
		for _, sx in ipairs({ -1, 1 }) do
			for k = -1, 1 do
				block(model, "Frame", at(gx + sx * gw / 2, TOP + 3.2, gz + k * gd / 2), Vector3.new(0.32, 4.5, 0.32), GOLD, M.Metal)
			end
			block(model, "Frame", at(gx + sx * gw / 2, TOP + 5.4, gz), Vector3.new(0.35, 0.3, gd + 0.3), GOLD, M.Metal)
			block(model, "Frame", at(gx, TOP + 5.4, gz + sx * gd / 2), Vector3.new(gw + 0.3, 0.3, 0.35), GOLD, M.Metal)
			local slope = math.atan2(2.8, gd / 2)
			local len = math.sqrt(2.8 ^ 2 + (gd / 2) ^ 2)
			for k = -1, 1 do
				block(model, "Rafter", at(gx + k * gw / 2, TOP + 6.85, gz + sx * gd / 4) * CFrame.Angles(sx * slope, 0, 0), Vector3.new(0.28, 0.28, len), GOLD, M.Metal)
			end
		end
		block(model, "Ridge", at(gx, TOP + 8.25, gz), Vector3.new(gw + 0.5, 0.35, 0.4), GOLD, M.Metal)
		crystal(model, at(gx, TOP + 8.3, gz), 0.8, 1.8, VIOLET, M.Neon)
		for ix = -1, 1 do
			for iz = -1, 1 do
				glowFlower(gx + ix * 1.7, gz + iz * 2.2, (ix + iz) % 2 == 0 and VIOLET or AQUA, 2.2)
			end
		end
		-- amas de cristaux
		for _, p in ipairs({ { -9, 1, 0.9 }, { 9, -1.3, 0.8 }, { 9, 9, 1 }, { -9, 9, 0.9 }, { 2.6, 0.2, 0.7 }, { 9, -9, 0.8 } }) do
			for k = -1, 1 do
				crystal(model, at(p[1] + k * 0.55 * p[3], TOP - 0.1, p[2] + math.abs(k) * 0.3) * CFrame.Angles(0, k, -k * 0.35),
					0.7 * p[3], (k == 0 and 2.9 or 1.8) * p[3], k == 0 and AQUA or VIOLET, M.Neon)
			end
		end
		banner(-5.2, 0.6, 8, PURPLE, GOLD)
		banner(1.9, 0.9, 8, PURPLE, GOLD)
		for _, x in ipairs({ -3.2, 3.2 }) do
			lantern(x, -9, 3, VIOLET)
		end
		crate(at(-7.4, TOP, 0.6), 1.4, rgb(238, 56, 128))
		crate(at(4.6, TOP, -0.7), 1.3, rgb(236, 172, 44))
		for _, p in ipairs({ { -8.8, -1.4 }, { -3.6, 0.4 }, { 0.6, -0.9 }, { 7.4, -0.9 }, { 6.2, -0.6 } }) do
			glowFlower(p[1], p[2], rng:NextNumber() < 0.5 and AQUA or VIOLET, rng:NextNumber(0.8, 1.4))
		end
		for _, x in ipairs({ -6.3, 0, 6.3 }) do
			bed(x, -5.1, 5, 6, 2, 3, CREAM, M.Marble, nil)
			block(model, "BedGold", at(x, TOP + 0.76, -8.1), Vector3.new(5.5, 0.14, 0.3), GOLD, M.Metal)
			block(model, "BedGold", at(x, TOP + 0.76, -2.1), Vector3.new(5.5, 0.14, 0.3), GOLD, M.Metal)
		end
		local area = K.emitterArea(model, at(0, TOP + 3, -4), Vector3.new(17, 4, 9))
		K.particles(area, { color = AQUA, color2 = VIOLET, speed = 0.4, rate = 5, life = 3, size = 0.22, light = 1, spread = 180 })
	end

	return { base = base, sign = sign, beds = beds }
end

return FarmBuilder
