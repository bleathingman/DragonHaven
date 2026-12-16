--!strict
-- Dragon Haven : animation procédurale des dragons modélisés dans Blender (sans squelette).
-- Le modèle est fait de MeshParts nommées <Groupe>_<Matière> (Head_Skin, WingL_Membrane, LegFL_Horn…).
-- Les points d'articulation sont des Attachments « Hinge_<Groupe> » dans la pièce Body_Skin.
-- Chaque image, chaque groupe tourne autour de son articulation, puis tout est posé en un seul
-- BulkMoveTo. Purement visuel : à utiliser côté client sur des pièces ancrées.
local DragonRig = {}

export type Rig = {
	parts: { BasePart },
	rel: { CFrame },
	groups: { string },
	hinges: { [string]: Vector3 },
	phase: number,
	-- tampons réutilisés à chaque image (pas d'allocation par dragon et par image)
	poses: { [string]: CFrame },
	cframes: { CFrame },
}

-- Pièces qui flottent autour du corps (Arcanis) et tournent autour de l'articulation Orbit.
local ORBITING = { Body_Orbit = true, Body_Rune = true }
-- Axe de l'orbite dans le repère du modèle : ORBIT_N de tools/blender/make_arcanis.py, (0, 0.26, 1) en
-- Blender, soit (0, 1, -0.26) ici (penché vers l'avant). Les éléments vont de l'avant vers la droite (+X).
local ORBIT_AXIS = Vector3.new(0, 1, -0.26).Unit
local ORBIT_SPEED = 0.9 -- radians par seconde (un tour en 7 s environ)

function DragonRig.Prepare(model: Model): Rig?
	local body = model.PrimaryPart
	if not body or not model:GetAttribute("Rig") then
		return nil
	end
	local pivot = model:GetPivot()
	local rig: Rig = {
		parts = {},
		rel = {},
		groups = {},
		hinges = {},
		phase = math.random() * math.pi * 2,
		poses = {},
		cframes = {},
	}
	for _, a in body:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 6) == "Hinge_" then
			rig.hinges[string.sub(a.Name, 7)] = pivot:PointToObjectSpace(a.WorldPosition)
		end
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local group = string.match(p.Name, "^(%w-)_") or "Body"
			-- éléments flottants (Body_Orbit, Body_Rune) : tournent autour de l'articulation Orbit
			if rig.hinges.Orbit and ORBITING[p.Name] then
				group = "Orbit"
			end
			table.insert(rig.parts, p)
			table.insert(rig.rel, pivot:ToObjectSpace(p.CFrame))
			table.insert(rig.groups, group)
		end
	end
	return rig
end

local function around(h: Vector3?, rot: CFrame): CFrame
	if not h then
		return CFrame.identity
	end
	return CFrame.new(h) * rot * CFrame.new(-h)
end

-- mode : "fly" (vol sur place : battements d'ailes, pattes repliées) ou "idle" (au sol, au calme)
function DragonRig.Pose(rig: Rig, pivot: CFrame, t: number, mode: string?)
	local h = rig.hinges
	t += rig.phase
	local fly = mode == "fly"
	local flap = fly and (0.25 + 0.5 * math.sin(t * 7)) or (0.12 + 0.08 * math.sin(t * 1.8))
	local tuck = fly and (0.45 + 0.08 * math.sin(t * 7 + 1)) or 0
	local g = rig.poses
	g.Head = around(h.Head, CFrame.Angles(0.07 * math.sin(t * 1.3), 0.28 * math.sin(t * 0.55), 0.05 * math.sin(t * 0.8)))
	g.WingL = around(h.WingL, CFrame.Angles(0, 0, -flap))
	g.WingR = around(h.WingR, CFrame.Angles(0, 0, flap))
	-- en vol : pattes avant repliées vers l’avant, pattes arrière qui traînent derrière
	g.LegFL = around(h.LegFL, CFrame.Angles(tuck, 0, 0))
	g.LegFR = around(h.LegFR, CFrame.Angles(tuck * 0.9, 0, 0))
	g.LegBL = around(h.LegBL, CFrame.Angles(-tuck, 0, 0))
	g.LegBR = around(h.LegBR, CFrame.Angles(-tuck * 0.9, 0, 0))
	local tail1 = around(h.Tail1, CFrame.Angles(0.06 * math.sin(t * 1.6 + 0.5), 0.2 * math.sin(t * 1.6), 0))
	g.Tail1 = tail1
	g.Tail2 = tail1 * around(h.Tail2, CFrame.Angles(0, 0.32 * math.sin(t * 1.6 - 0.9), 0))
	if h.Orbit then
		-- angle négatif : autour d'un axe vers le haut, l'avant (-Z) part vers la droite (+X)
		g.Orbit = around(h.Orbit, CFrame.fromAxisAngle(ORBIT_AXIS, -ORBIT_SPEED * t))
	end
	local cframes = rig.cframes
	for i = 1, #rig.parts do
		cframes[i] = pivot * (g[rig.groups[i]] or CFrame.identity) * rig.rel[i]
	end
	workspace:BulkMoveTo(rig.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

return DragonRig
