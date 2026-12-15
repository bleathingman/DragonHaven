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
}

function DragonRig.Prepare(model: Model): Rig?
	local body = model.PrimaryPart
	if not body or not model:GetAttribute("Rig") then
		return nil
	end
	local pivot = model:GetPivot()
	local rig: Rig = { parts = {}, rel = {}, groups = {}, hinges = {}, phase = math.random() * math.pi * 2 }
	for _, a in body:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 6) == "Hinge_" then
			rig.hinges[string.sub(a.Name, 7)] = pivot:PointToObjectSpace(a.WorldPosition)
		end
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(rig.parts, p)
			table.insert(rig.rel, pivot:ToObjectSpace(p.CFrame))
			table.insert(rig.groups, string.match(p.Name, "^(%w-)_") or "Body")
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
	local g: { [string]: CFrame } = {
		Head = around(h.Head, CFrame.Angles(0.07 * math.sin(t * 1.3), 0.28 * math.sin(t * 0.55), 0.05 * math.sin(t * 0.8))),
		WingL = around(h.WingL, CFrame.Angles(0, 0, -flap)),
		WingR = around(h.WingR, CFrame.Angles(0, 0, flap)),
		-- en vol : pattes avant repliées vers l’avant, pattes arrière qui traînent derrière
		LegFL = around(h.LegFL, CFrame.Angles(tuck, 0, 0)),
		LegFR = around(h.LegFR, CFrame.Angles(tuck * 0.9, 0, 0)),
		LegBL = around(h.LegBL, CFrame.Angles(-tuck, 0, 0)),
		LegBR = around(h.LegBR, CFrame.Angles(-tuck * 0.9, 0, 0)),
	}
	local tail1 = around(h.Tail1, CFrame.Angles(0.06 * math.sin(t * 1.6 + 0.5), 0.2 * math.sin(t * 1.6), 0))
	g.Tail1 = tail1
	g.Tail2 = tail1 * around(h.Tail2, CFrame.Angles(0, 0.32 * math.sin(t * 1.6 - 0.9), 0))
	local cframes = table.create(#rig.parts)
	for i = 1, #rig.parts do
		cframes[i] = pivot * (g[rig.groups[i]] or CFrame.identity) * rig.rel[i]
	end
	workspace:BulkMoveTo(rig.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

return DragonRig
