-- Dragon Haven : éléments d'architecture communs au sanctuaire et à la boutique (toits, tourelles,
-- fenêtres, lanternes, caisses, gemmes, statues de dragon…), dans le style des fermes (FarmBuilder).
-- FantasyKit.new(K, model) renvoie les fonctions, qui ajoutent leurs pièces à model.
-- K : briques de BuildingBuilder. Repère : sol à y = 0, l'avant du côté -Z.
local DragonBuilder = require(script.Parent:WaitForChild("DragonBuilder"))
local FoodBuilder = require(script.Parent:WaitForChild("FoodBuilder"))

local M = Enum.Material
local blob = FoodBuilder.Blob

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local FantasyKit = {}

FantasyKit.Palette = {
	STONE = rgb(170, 172, 182), STONE_DARK = rgb(122, 126, 140),
	TIMBER = rgb(156, 104, 62), TIMBER_DARK = rgb(108, 70, 44),
	PLASTER = rgb(240, 222, 184), CREAM = rgb(244, 240, 232),
	PURPLE = rgb(124, 70, 196), PURPLE_DARK = rgb(88, 44, 150),
	TEAL = rgb(38, 158, 150), RED = rgb(206, 72, 52),
	GOLD = rgb(255, 200, 70), WARM = rgb(255, 200, 100),
	AQUA = rgb(90, 200, 255), VIOLET = rgb(190, 110, 255), PINK = rgb(255, 120, 190),
	LEAF = rgb(96, 170, 84),
}
local P = FantasyKit.Palette
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

-- Petits détails : visibles, mais sans collision ni raycast
FantasyKit.GHOST = { CastShadow = false, CanCollide = false, CanQuery = false, CanTouch = false }
local GHOST = FantasyKit.GHOST

local function at(x, y, z)
	return CFrame.new(x, y, z)
end

function FantasyKit.new(K, model)
	local block, disc, roof, glow = K.block, K.disc, K.roof, K.glow
	local F = { at = at, blob = blob }

	-- Toit à deux pentes : tuiles, faîtière et planches de rive ; cf = centre, arête le long de X
	function F.gable(cf, w, h, d, color, trim, trimMaterial)
		trimMaterial = trimMaterial or M.Wood
		roof(model, "Roof", cf, w, h, d, color, M.SmoothPlastic)
		block(model, "Ridge", cf * at(0, h / 2, 0), Vector3.new(w + 0.3, 0.4, 0.55), trim, trimMaterial)
		local slope, len = math.atan2(h, d / 2), math.sqrt(h * h + d * d / 4)
		for _, sz in ipairs({ -1, 1 }) do
			for _, sx in ipairs({ -1, 1 }) do
				block(model, "Verge", cf * at(sx * w / 2, 0.08, sz * d / 4) * CFrame.Angles(sz * slope, 0, 0), Vector3.new(0.35, 0.4, len + 0.3), trim, trimMaterial)
			end
			for _, k in ipairs({ -0.2, 0.2 }) do
				block(model, "Tiles", cf * at(0, -k * h, sz * (d / 4 + k * d / 2)) * CFrame.Angles(sz * slope, 0, 0),
					Vector3.new(w - 0.1, 0.16, 0.28), color:Lerp(BLACK, 0.18), M.SmoothPlastic, GHOST)
			end
		end
	end

	-- Toit conique en anneaux ; renvoie la hauteur du sommet
	function F.cone(x, y, z, d, h, color, steps)
		for k = 0, steps - 1 do
			disc(model, "Cone", at(x, y + (k + 0.5) * h / steps, z), h / steps + 0.02, d * (1 - k / steps),
				k % 2 == 0 and color or color:Lerp(BLACK, 0.14), M.SmoothPlastic, GHOST)
		end
		return y + h
	end

	function F.window(cf, w, h, frame, material)
		material = material or M.Wood
		block(model, "WindowFrame", cf, Vector3.new(w + 0.4, h + 0.4, 0.25), frame, material)
		block(model, "WindowGlow", cf * at(0, 0, -0.1), Vector3.new(w, h, 0.15), P.WARM, M.Neon, { Transparency = 0.15 })
		block(model, "WindowBar", cf * at(0, 0, -0.16), Vector3.new(0.14, h, 0.12), frame, material)
		block(model, "WindowBar", cf * at(0, 0, -0.16), Vector3.new(w, 0.14, 0.12), frame, material)
	end

	-- Bannière sur mât, avec un losange clair ; y = pied du mât
	function F.banner(x, y, z, h, cloth, trim)
		disc(model, "Pole", at(x, y + h / 2, z), h, 0.3, P.GOLD, M.Metal)
		block(model, "PoleArm", at(x, y + h - 0.35, z - 0.15), Vector3.new(2.1, 0.2, 0.2), P.GOLD, M.Metal, GHOST)
		blob(model, "PoleTip", at(x, y + h + 0.15, z), 0.5, P.GOLD, M.Metal)
		block(model, "Banner", at(x, y + h - 1.85, z - 0.2), Vector3.new(1.8, 2.8, 0.12), cloth, M.Fabric, GHOST)
		block(model, "BannerTrim", at(x, y + h - 3.3, z - 0.2), Vector3.new(1.8, 0.22, 0.16), trim, M.Fabric, GHOST)
		block(model, "Emblem", at(x, y + h - 1.75, z - 0.28) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.85, 0.85, 0.08), trim, M.SmoothPlastic, GHOST)
	end

	function F.lantern(x, y, z, h, color, post, material)
		disc(model, "LanternPost", at(x, y + h / 2, z), h, 0.3, post, material)
		local lamp = block(model, "Lantern", at(x, y + h + 0.35, z), Vector3.new(0.6, 0.75, 0.6), color, M.Neon)
		block(model, "LanternCap", at(x, y + h + 0.82, z), Vector3.new(0.9, 0.2, 0.9), P.GOLD, M.Metal)
		glow(lamp, color, 10, 0.9)
	end

	function F.barrel(x, y, z, s)
		disc(model, "Barrel", at(x, y + 0.85 * s, z), 1.7 * s, 1.25 * s, P.TIMBER, M.WoodPlanks)
		for _, h in ipairs({ 0.4, 1.3 }) do
			disc(model, "Hoop", at(x, y + h * s, z), 0.16 * s, 1.36 * s, P.STONE_DARK, M.Metal, GHOST)
		end
	end

	-- Caisse ouverte remplie de boules (aliments) ou de cristaux ; cf = pied de la caisse
	function F.crate(cf, s, color, crystals)
		block(model, "Crate", cf * at(0, s * 0.35, 0), Vector3.new(s, s * 0.7, s), P.TIMBER, M.WoodPlanks)
		for _, e in ipairs({ -1, 1 }) do
			block(model, "CrateRim", cf * at(0, s * 0.68, e * s * 0.47), Vector3.new(s * 1.08, s * 0.14, s * 0.14), P.TIMBER_DARK, M.Wood, GHOST)
			block(model, "CrateRim", cf * at(e * s * 0.47, s * 0.68, 0), Vector3.new(s * 0.14, s * 0.14, s * 1.08), P.TIMBER_DARK, M.Wood, GHOST)
		end
		for i, p in ipairs({ { -0.2, -0.2 }, { 0.2, -0.15 }, { 0, 0.2 } }) do
			local spot = cf * at(p[1] * s, s * 0.76, p[2] * s)
			if crystals then
				K.crystal(model, spot * at(0, -0.2 * s, 0) * CFrame.Angles(0.25 * (i - 2), i, 0.2 * (2 - i)), s * 0.26, s * 0.75, color, M.Neon, GHOST)
			else
				blob(model, "Goods", spot, s * 0.42, color)
			end
		end
	end

	-- Gemme à facettes : deux pyramides base contre base, tons alternés pour lire les arêtes
	function F.gem(parent, cf, w, up, down, color)
		local q = w / 2
		for k = 0, 3 do
			local tone = k % 2 == 0 and color or color:Lerp(WHITE, 0.45)
			for _, half in ipairs({ { up, 0 }, { down, math.pi } }) do
				local p = Instance.new("CornerWedgePart")
				p.Name = "Facet"
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
				p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				p.Size = Vector3.new(q, half[1], q)
				p.Color = tone
				p.Material = M.Neon
				p.CFrame = cf * CFrame.Angles(half[2], 0, 0) * CFrame.Angles(0, k * math.pi / 2, 0) * at(-q / 2, half[1] / 2, q / 2)
				p.Parent = parent
			end
		end
	end

	-- Amas de trois cristaux ; y = sol
	function F.crystals(x, y, z, s, main, side)
		for k = -1, 1 do
			K.crystal(model, at(x + k * 0.55 * s, y - 0.1, z + math.abs(k) * 0.3) * CFrame.Angles(0, k, -k * 0.35),
				0.7 * s, (k == 0 and 2.9 or 1.8) * s, k == 0 and main or side, M.Neon, GHOST)
		end
	end

	function F.flower(x, y, z, color, h)
		block(model, "FlowerStem", at(x, y + h / 2, z), Vector3.new(0.14, h, 0.14), rgb(70, 140, 90), M.SmoothPlastic, GHOST)
		blob(model, "GlowFlower", at(x, y + h, z), Vector3.new(0.6, 0.42, 0.6), color, M.Neon)
	end

	function F.bush(x, y, z, s)
		blob(model, "Bush", at(x, y + 0.5 * s, z), Vector3.new(1.7, 1.3, 1.6) * s, P.LEAF, M.Grass)
		blob(model, "Bush", at(x + 0.7 * s, y + 0.35 * s, z - 0.3 * s), Vector3.new(1.2, 0.9, 1.1) * s, P.LEAF:Lerp(WHITE, 0.12), M.Grass)
	end

	-- Statue : le vrai modèle du dragon, dans une seule matière. cf = pied (regarde vers -Z), height = hauteur
	function F.dragonStatue(name, cf, species, level, height, color, material, eyes)
		local statue = DragonBuilder.Build(species, level)
		statue.Name = name
		for _, d in ipairs(statue:GetDescendants()) do
			-- crinière de feu : son dégradé rouge est peint dans le maillage et resterait visible sous la couleur unie
			if d:IsA("MeshPart") and string.find(d.Name, "_Flame$") then
				d:Destroy()
			end
		end
		local _, size = statue:GetBoundingBox()
		statue:ScaleTo(statue:GetScale() * height / size.Y)
		local box, scaled = statue:GetBoundingBox()
		local lift = statue:GetPivot().Y - (box.Y - scaled.Y / 2)
		statue:PivotTo(cf * at(0, lift, 0))
		for _, d in ipairs(statue:GetDescendants()) do
			if d:IsA("BasePart") then
				local eye = string.find(d.Name, "Eye") or string.find(d.Name, "Pupil")
				d.Color = eye and eyes or color
				d.Material = eye and M.Neon or material
				d.Transparency = 0
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			elseif not d:IsA("SpecialMesh") then
				d:Destroy() -- lumières, particules, textures et articulations : inutiles sur une statue
			end
		end
		statue:SetAttribute("Rig", nil)
		statue.Parent = model
		return statue
	end

	-- Œuf d'exposition : le vrai modèle, sans particules ni lumière ; cf = pied de l'œuf
	function F.displayEgg(cf, species, scale)
		local egg = DragonBuilder.BuildEgg(species)
		egg.Name = "DisplayEgg"
		for _, d in ipairs(egg:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			end
		end
		egg:ScaleTo(egg:GetScale() * scale)
		egg:PivotTo(cf * at(0, 1.45 * scale, 0))
		egg.Parent = model
	end

	return F
end

return FantasyKit
