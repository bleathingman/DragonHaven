--!strict
-- Dragon Haven : animation procédurale des dragons modélisés dans Blender (sans squelette).
-- Le modèle est fait de MeshParts nommées <Groupe>_<Matière> (Head_Skin, WingL_Membrane, LegFL_Horn…).
-- Les points d'articulation sont des Attachments « Hinge_<Groupe> » dans la pièce Body_Skin.
-- Chaque image, chaque groupe tourne autour de son articulation, puis tout est posé en un seul
-- BulkMoveTo. Purement visuel : à utiliser côté client sur des pièces ancrées.
-- Les espèces qui ont un profil (DragonProfiles, attribut « Species » du modèle) ont leur propre
-- animation ; les autres gardent l'animation commune de DragonRig.Pose.
local DragonProfiles = require(script.Parent.DragonProfiles)

local DragonRig = {}

-- Canaux d'une pose de profil (voir DragonProfiles)
local CHANNELS = {
	"lift", "pitch", "roll", "headP", "headY", "headR", "wing", "fold", "legFL", "legFR", "legBL", "legBR",
	"follow", "spread", "tail1P", "tail1Y", "tail2P", "tail2Y", "root", "rootPitch", "rootRoll",
}
local BLEND_SPEED = 4 -- passage posé ↔ en l'air : environ 1/4 s
local WIN_BLEND = 0.4 -- s pour entrer dans la pose de victoire
-- Dans un habitat, les dragons qui volent se posent chacun leur tour : part du cycle ajoutée selon la place
-- (GroundSpots). Les places 1 et 2 sont côte à côte, 3 devant, 4 et 5 côte à côte.
local STAGGER = { 0, 0.05, 1 / 3, 2 / 3, 2 / 3 + 0.05 }
local FLY_FORWARD = 2 -- studs entre la place au sol et le centre de la boucle de vol, vers l'avant

export type Pose = { [string]: number }

export type Rig = {
	parts: { BasePart },
	rel: { CFrame },
	groups: { string },
	hinges: { [string]: Vector3 },
	phase: number,
	offset: number?, -- décalage du cycle sur l'île (voir Stagger)
	-- tampons réutilisés à chaque image (pas d'allocation par dragon et par image)
	poses: { [string]: CFrame },
	cframes: { CFrame },
	-- seulement pour les espèces à profil
	profile: any?,
	foot: number, -- du pivot au bas des pattes (studs)
	drop: number, -- affaissement qui pose le ventre au sol, en fraction de foot
	-- écart entre chaque patte et la plus basse (studs) : l'agrandissement des pattes par stade n'est
	-- pas le même devant et derrière ; posée, la patte descend d'autant pour toucher vraiment le sol
	legGap: { [string]: number },
	ground: Pose,
	air: Pose,
	airWeight: number?,
	lastT: number,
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
		offset = nil,
		poses = {},
		cframes = {},
		profile = nil,
		foot = 0,
		drop = 0,
		legGap = {},
		ground = {},
		air = {},
		airWeight = nil,
		lastT = 0,
	}
	local profile = DragonProfiles[model:GetAttribute("Species") or ""]
	local legLow, bodyLow, low = 0, 0, 0 -- points les plus bas, sous le pivot
	local legs: { [string]: number } = {}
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
			if profile then
				local r, size = rig.rel[#rig.rel], p.Size
				local height = math.abs(r.RightVector.Y) * size.X + math.abs(r.UpVector.Y) * size.Y + math.abs(r.LookVector.Y) * size.Z
				local y = r.Position.Y - height / 2
				low = math.min(low, y)
				if string.sub(group, 1, 3) == "Leg" then
					legLow = math.min(legLow, y)
					legs[group] = math.min(legs[group] or 0, y)
				elseif group == "Body" then
					bodyLow = math.min(bodyLow, y)
				end
			end
		end
	end
	if profile then
		rig.profile = profile
		rig.foot = -(if legLow < 0 then legLow else low)
		for group, y in legs do
			rig.legGap[group] = y - legLow
		end
		rig.drop = if rig.foot > 0 then math.max(0, (rig.foot + bodyLow) / rig.foot) else 0
		for _, key in CHANNELS do
			rig.ground[key], rig.air[key] = 0, 0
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

local function fill(p: Pose, fn, t: number)
	for _, key in CHANNELS do
		p[key] = 0
	end
	fn(p, t)
end

-- Poses posée et en l'air d'un profil, mélangées selon air (0..1). Résultat dans une table du rig.
local function sample(rig: Rig, t: number, air: number): Pose
	local profile = rig.profile
	if air >= 1 then
		fill(rig.air, profile.air, t)
		return rig.air
	end
	local p = rig.ground
	fill(p, profile.ground, t)
	if air > 0 then
		local q = rig.air
		fill(q, profile.air, t)
		for _, key in CHANNELS do
			p[key] += (q[key] - p[key]) * air
		end
	end
	return p
end

-- Une patte : plantée (follow 0) elle descend jusqu'au sol, et se lève un peu quand elle avance
-- (sinon l'arrière du pied s'enfonce) ; en l'air (follow 1) elle tourne avec le corps.
local function leg(rig: Rig, group: string, base: CFrame, angle: number, spread: number, follow: number): CFrame
	local planted = (1 - follow) * (0.2 * rig.foot * math.abs(angle) - (rig.legGap[group] or 0))
	return CFrame.new(0, planted, 0) * base * around(rig.hinges[group], CFrame.Angles(angle, 0, spread))
end

-- Applique une pose de profil et déplace toutes les pièces (un seul BulkMoveTo)
local function apply(rig: Rig, pivot: CFrame, t: number, p: Pose)
	local h = rig.hinges
	local g = rig.poses
	local body = CFrame.new(0, p.lift * rig.foot, 0) * CFrame.Angles(p.pitch, 0, p.roll)
	local legs = if p.follow >= 1 then body elseif p.follow <= 0 then CFrame.identity else CFrame.identity:Lerp(body, p.follow)
	local wing = math.min(p.wing, 0.75)
	g.Body = body
	g.Head = body * around(h.Head, CFrame.Angles(p.headP, p.headY, p.headR))
	g.WingL = body * around(h.WingL, CFrame.Angles(0, p.fold, 0) * CFrame.Angles(0, 0, -wing))
	g.WingR = body * around(h.WingR, CFrame.Angles(0, -p.fold, 0) * CFrame.Angles(0, 0, wing))
	local follow = math.clamp(p.follow, 0, 1)
	g.LegFL = leg(rig, "LegFL", legs, p.legFL, -p.spread, follow)
	g.LegFR = leg(rig, "LegFR", legs, p.legFR, p.spread, follow)
	g.LegBL = leg(rig, "LegBL", legs, p.legBL, -p.spread, follow)
	g.LegBR = leg(rig, "LegBR", legs, p.legBR, p.spread, follow)
	local tail1 = body * around(h.Tail1, CFrame.Angles(p.tail1P, p.tail1Y, 0))
	g.Tail1 = tail1
	g.Tail2 = tail1 * around(h.Tail2, CFrame.Angles(p.tail2P, p.tail2Y, 0))
	if h.Orbit then
		g.Orbit = body * around(h.Orbit, CFrame.fromAxisAngle(ORBIT_AXIS, -ORBIT_SPEED * t))
	end
	local cframes = rig.cframes
	for i = 1, #rig.parts do
		cframes[i] = pivot * (g[rig.groups[i]] or body) * rig.rel[i]
	end
	workspace:BulkMoveTo(rig.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Décale le cycle d'un dragon qui vole selon sa place dans l'habitat. seed : le même nombre pour tous
-- les dragons de l'habitat, différent d'un habitat à l'autre.
function DragonRig.Stagger(rig: Rig, slot: number, seed: number)
	local cycle = rig.profile and rig.profile.flies and rig.profile.island
	if cycle and STAGGER[slot] then
		rig.offset = seed + STAGGER[slot] * (cycle.fly + cycle.rest)
	end
end

-- Île (espèces à profil) : calcule la place du dragon à l'instant t, le pose et renvoie son pivot.
-- base : place donnée par le serveur (orientation et hauteur de vol) ; ground : place au sol.
-- Posé : pattes sur le sol. En vol : boucle au-dessus de la place au sol, un peu en avant, à l'écart
-- des décors du fond ; elle part du sol et y revient.
function DragonRig.Island(rig: Rig, base: CFrame, ground: Vector3, t: number): CFrame
	local profile = rig.profile
	t += rig.offset or rig.phase * 4
	local air, a, speed = 0, 0, 0
	local cycle = profile.flies and profile.island
	if cycle then
		local c = t % (cycle.fly + cycle.rest)
		if c < cycle.fly then
			local u = c / cycle.fly
			air = DragonProfiles.smooth(c / cycle.ramp) * DragonProfiles.smooth((cycle.fly - c) / cycle.ramp)
			a = DragonProfiles.smooth(u) * math.pi * 2
			speed = 4 * u * (1 - u) -- 0 au départ et à l'arrivée, 1 au milieu
		end
	end
	local p = sample(rig, t, air)
	local floor = ground.Y + rig.foot
	-- en vol : à la hauteur donnée par le serveur, et toujours nettement au-dessus du sol (grands dragons)
	local high = math.max(base.Position.Y + 0.5, floor + rig.foot * 0.6)
	local height = floor + (high - floor) * air
	local x, z = ground.X, ground.Z
	if cycle and air > 0 then
		if cycle.spread then
			-- en vol, chacun rejoint la colonne d'air de sa place, plus écartée que sa place au sol
			local side = base:PointToObjectSpace(ground).X
			local shift = base:VectorToWorldSpace(Vector3.new(-side * air, 0, 0))
			x += shift.X
			z += shift.Z
		end
		local loop = base:VectorToWorldSpace(Vector3.new((1 - math.cos(a)) * cycle.radius, 0, -math.sin(a) * cycle.radius - FLY_FORWARD * air))
		x += loop.X
		z += loop.Z
		height += profile.bob(t) * rig.foot * air
	end
	-- petit angle propre à chaque dragon (ils ne regardent pas tous pareil), effacé en vol
	local turn = (rig.phase / math.pi - 1) * 0.2 * (1 - air)
	local pivot = CFrame.new(x, height, z)
		* base.Rotation
		* CFrame.Angles(0, turn - a, 0)
		* CFrame.Angles(-0.09 * speed * air, 0, -0.17 * speed * air) -- penché vers l'avant et dans le virage
	apply(rig, pivot, t, p)
	return pivot
end

-- Combat (espèces à profil). origin : place du dragon, bas du modèle à sa hauteur.
-- act : avancements en cours { attack, hit, faint, enter = 0..1 ; win = secondes }, champs absents
-- sinon. floor / hover : hauteur du dessus du socle et du vol au-dessus de origin ; fall : hauteur
-- ajoutée pendant l'arrivée. Les durées sont celles de l'appelant.
function DragonRig.Battle(rig: Rig, origin: CFrame, t: number, act: { [string]: number }, floor: number, hover: number, fall: number): CFrame
	local profile = rig.profile
	t += rig.phase
	local p = sample(rig, t, if profile.flies then 1 else 0)
	if act.win then
		profile.win(p, act.win, DragonProfiles.smooth(act.win / WIN_BLEND))
	end
	if act.enter then
		profile.enter(p, act.enter, rig)
	end
	if act.attack then
		profile.attack(p, act.attack, rig)
	end
	if act.hit then
		profile.hit(p, act.hit, rig)
	end
	local y = if profile.flies then hover + profile.bob(t) * rig.foot * 0.6 else floor
	if act.faint then
		profile.faint(p, act.faint, rig)
		y += (floor - y) * DragonProfiles.smooth(act.faint / 0.7) -- un dragon en vol retombe sur le socle
	end
	-- origin met le bas de la boîte à sa hauteur 0 : on y ajoute la hauteur voulue
	local pivot = CFrame.new(0, y + p.root * rig.foot + fall, 0) * origin * CFrame.Angles(p.rootPitch, 0, p.rootRoll)
	apply(rig, pivot, t, p)
	return pivot
end

-- mode : "fly" (vol sur place : battements d'ailes, pattes repliées) ou "idle" (au sol, au calme)
function DragonRig.Pose(rig: Rig, pivot: CFrame, t: number, mode: string?)
	if rig.profile then
		-- espèce à profil : même appel, avec un passage doux entre posé et en l'air
		local target = if mode == "fly" then 1 else 0
		local air = rig.airWeight
		if air then
			local step = math.clamp(t - rig.lastT, 0, 0.1) * BLEND_SPEED
			air += math.clamp(target - air, -step, step)
		else
			air = target
		end
		rig.airWeight, rig.lastT = air, t
		apply(rig, pivot, t + rig.phase, sample(rig, t + rig.phase, air))
		return
	end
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
