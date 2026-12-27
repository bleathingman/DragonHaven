-- Dragon Haven : profils d'animation par espèce (données et petites fonctions, lus par DragonRig).
-- Une espèce sans profil garde l'animation commune de DragonRig.
--
-- Un profil remplit une pose « p » (table réutilisée, remise à zéro avant chaque appel) avec des
-- angles en radians. Les distances (lift, root) sont en fractions de la hauteur des hanches, pour
-- suivre la taille du dragon à tous les âges. Signes : angle positif = tête, poitrail ou patte vers
-- l'avant et le haut ; queue positive = vers le bas ; wing positif = aile levée (0,75 au plus, sinon
-- les ailes se croisent).
--   lift, pitch, roll          corps (la tête, les ailes et la queue le suivent)
--   headP, headY, headR        tête
--   wing, fold                 les deux ailes ; fold positif = ramenées vers l'arrière, le long du corps
--                              (angle si l'aile est d'un seul tenant ; de 0, ouverte, à 1, repliée, si le
--                              profil a « wings », les rotations de l'aile repliée : docs/DRAGON_WINGS.md)
--   wing2                      les deux mains (ailes en deux segments), en plus du bras
--   low                        ailes en deux segments : bras abaissés d'autant, sans les bornes du battement (K.O.)
--   tilt                       ailes en deux segments, en vol : 1 = aile mise à plat (environ 30°), 0 = inclinaison
--                              de la pose ouverte ; au-dessus de 1, bord d'attaque vers le bas, en dessous, vers
--                              le haut (roulis du battement). Sans effet sur une aile repliée.
--   legFL, legFR, legBL, legBR pattes ; follow (0..1) : les pattes suivent le corps (0 = plantées au sol)
--   spread                     pattes écartées
--   tail1P, tail1Y, tail2P, tail2Y
--   root, rootPitch, rootRoll  tout le dragon (île et combat seulement)
--
-- needs : articulation que le modèle doit avoir pour que le profil s'applique (« WingR2 » : aile en deux
-- segments). Tant que le modèle de la place ne l'a pas, l'espèce garde l'animation commune.
-- upgrade : second profil d'une espèce qui en a déjà un, pris dès que le modèle a son articulation « needs ».
-- wings : valeurs d'ailes de l'espèce (DragonWings, généré depuis les _rig.json).
--
-- ground(p, t) : posé. air(p, t) : en vol ou en l'air. Toutes deux sont des fonctions continues de t.
-- attack, hit, faint, enter (p, u, rig) : combat, u de 0 à 1 ; attack, hit et enter ne laissent rien
-- à u = 0 et u = 1. win(p, s, w) : victoire, s secondes depuis le début, w poids de 0 à 1.
-- Aucune durée ici ne change le rythme du combat : les durées restent celles d'Arena.
local DragonWings = require(script.Parent.DragonWings)

local DragonProfiles = {}

local sin, cos, abs, clamp, floor, pi = math.sin, math.cos, math.abs, math.clamp, math.floor, math.pi

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Bosse douce : 0 avant a, 1 à b, 0 après c
local function bump(u: number, a: number, b: number, c: number): number
	if u <= a or u >= c then
		return 0
	end
	return smooth(if u < b then (u - a) / (b - a) else (c - u) / (c - b))
end

-- Gestes de temps en temps : toutes les « period » secondes, pendant les « length » dernières.
-- Renvoie le numéro du cycle et l'avancement du geste (nil hors geste).
local function gesture(t: number, period: number, length: number): (number, number?)
	local n = floor(t / period)
	local s = t - n * period - (period - length)
	return n, if s > 0 then s / length else nil
end

-- Entrée et sortie d'un geste (0 aux deux bouts)
local function ease(u: number): number
	return smooth(math.min(u, 1 - u) / 0.25)
end

DragonProfiles.smooth = smooth

----------------------------------------------------------------------
-- Stonehorn : colosse bourru, menton haut. Reste au sol (pas d'ailes).
----------------------------------------------------------------------

-- coup de patte : lève lentement, frappe d'un coup, le corps encaisse
local function stomp(p, u: number, leg: string)
	local raise = if u < 0.55 then smooth(u / 0.55) else 1 - smooth((u - 0.55) / 0.12)
	local impact = bump(u, 0.63, 0.71, 0.95)
	p[leg] += 0.75 * raise
	p.roll += (if leg == "legFL" then -0.03 else 0.03) * raise
	p.headP += 0.1 * raise - 0.22 * impact
	p.lift -= 0.05 * impact
	p.tail2P -= 0.12 * impact
end

-- ébrouement : la tête secoue vite de droite à gauche
local function snort(p, u: number)
	local e = ease(u)
	local shake = sin(u * pi * 9) * e
	p.headY += 0.26 * shake
	p.headR += 0.2 * sin(u * pi * 9 + 1.2) * e
	p.headP -= 0.14 * e
	p.tail1Y += 0.1 * sin(u * pi * 6) * e
	p.tail2Y -= 0.2 * sin(u * pi * 6) * e
end

-- grognement : tête levée, poitrail gonflé, qui tremble un peu
local function growl(p, u: number)
	local e = ease(u)
	p.headY *= 1 - e
	p.headP += 0.36 * e + 0.035 * sin(u * 70) * bump(u, 0.3, 0.55, 0.85)
	p.pitch += 0.05 * e
	p.lift += 0.02 * e
	p.tail2P -= 0.16 * e
end

DragonProfiles.Stonehorn = {
	flies = false, -- posé sur l'île et en combat
	shake = 0.5, -- un colosse bronche à peine sous les coups

	ground = function(p, t: number)
		local breath = sin(t * 1.35) -- respiration lourde, environ 4,6 s
		p.lift = 0.02 * breath
		p.pitch = 0.012 * breath
		p.headP = 0.13 + 0.05 * sin(t * 1.35 - 0.7) + 0.05 * sin(t * 0.53)
		p.headY = 0.24 * sin(t * 0.37) + 0.11 * sin(t * 0.91)
		p.headR = 0.04 * sin(t * 0.29)
		p.tail1Y = 0.17 * sin(t * 0.8)
		p.tail2Y = 0.26 * sin(t * 0.8 - 0.9)
		local n, u = gesture(t, 7.5, 2)
		if u then
			local kind = n % 3
			if kind == 0 then
				stomp(p, u, if n % 6 == 0 then "legFR" else "legFL")
			elseif kind == 1 then
				snort(p, u)
			else
				growl(p, u)
			end
		end
	end,

	-- bond (arrivée au sanctuaire) : pattes repliées, queue qui balance
	air = function(p, t: number)
		p.follow = 1
		p.headP = 0.15
		p.legFL, p.legFR = 0.55, 0.5
		p.legBL, p.legBR = -0.5, -0.45
		p.tail1P = 0.1 * sin(t * 3)
		p.tail2P = 0.16 * sin(t * 3 - 1)
	end,

	-- charge : se cabre, puis abat les pattes et baisse les cornes au moment du coup (u = 0,5)
	attack = function(p, u: number)
		local rear = bump(u, 0, 0.26, 0.5)
		local ram = bump(u, 0.26, 0.52, 1)
		p.pitch += 0.13 * rear - 0.08 * ram
		p.headP += 0.2 * rear - 0.55 * ram
		p.headY *= 1 - ram
		p.legFL += 0.8 * rear
		p.legFR += 0.65 * rear
		p.lift += 0.05 * rear - 0.08 * ram
		p.tail1P -= 0.1 * ram
		p.tail2P -= 0.25 * ram
		p.rootPitch -= 0.05 * ram
	end,

	-- encaisse : grogne, détourne la tête, s'affaisse un instant
	hit = function(p, u: number)
		local k = bump(u, 0, 0.18, 1)
		p.headP -= 0.3 * k
		p.headR += 0.22 * k
		p.lift -= 0.08 * k
		p.pitch += 0.06 * k
		p.tail2P -= 0.2 * k
	end,

	-- K.O. : s'écroule sur le ventre, pattes de travers, menton au sol
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = s
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch = p.pitch * (1 - s) - 0.03 * s
		p.headP = p.headP * (1 - s) - 0.3 * s
		p.headR = p.headR * (1 - s) + 0.22 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.35 * s, p.legFR * (1 - s) + 1.2 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.4 * s, p.legBR * (1 - s) + 1.55 * s
		p.spread = 0.25 * s
		p.tail1P = 0.08 * s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : tombe lourdement, pattes repliées, puis le corps s'écrase à l'impact
	enter = function(p, u: number)
		local fall = bump(u, 0, 0.3, 0.85)
		local land = bump(u, 0.7, 0.85, 1)
		p.legFL += 0.4 * fall
		p.legFR += 0.4 * fall
		p.legBL += 0.3 * fall
		p.legBR += 0.3 * fall
		p.lift -= 0.1 * land
		p.headP += 0.2 * fall - 0.2 * land
		p.tail2P -= 0.2 * land
	end,

	-- victoire : deux coups de patte, puis un grognement tête haute, en boucle
	win = function(p, s: number, w: number)
		local c = s % 3.6
		p.headP += 0.14 * w
		if c < 1.6 then
			local u = (c % 0.8) / 0.8
			local leg = if c < 0.8 then "legFL" else "legFR"
			local raise = if u < 0.55 then smooth(u / 0.55) else 1 - smooth((u - 0.55) / 0.15)
			local impact = bump(u, 0.62, 0.72, 1)
			p[leg] += 0.8 * raise * w
			p.lift -= 0.07 * impact * w
			p.headP -= 0.16 * impact * w
		else
			local u = (c - 1.6) / 2
			local e = ease(u) * w
			p.headY *= 1 - e
			p.headP += 0.34 * e + 0.04 * sin(u * 80) * e
			p.pitch += 0.07 * e
			p.tail2P -= 0.25 * e
		end
	end,
}

----------------------------------------------------------------------
-- Solarius : fier et généreux, poitrail rond. Vol majestueux, puis se pose et parade.
----------------------------------------------------------------------

local FLAP = 3 -- battement : un aller-retour toutes les 2,1 s

-- fierté : ailes grandes déployées (deux amples battements lents), tête haute, poitrail en avant
local function pride(p, u: number)
	local e = ease(u)
	p.wing += (0.3 + 0.16 * sin(u * pi * 4) - p.wing) * e
	p.headP += 0.26 * e
	p.headY *= 1 - e
	p.pitch += 0.07 * e
	p.lift += 0.02 * e
	p.tail1P -= 0.1 * e
	p.tail2P -= 0.22 * e
end

DragonProfiles.Solarius = {
	flies = true,
	shake = 1,
	-- cycle sur l'île : « fly » secondes de vol (envol et atterrissage compris), puis posé
	island = { fly = 16, rest = 10, ramp = 2.6, radius = 1.5 },
	bob = function(t: number): number
		return -0.2 * cos(t * FLAP) -- monte quand les ailes descendent
	end,

	ground = function(p, t: number)
		local breath = sin(t * 1.7)
		p.lift = 0.016 * breath
		p.pitch = 0.015 * breath
		p.headP = 0.17 + 0.04 * sin(t * 0.9)
		p.headY = 0.3 * sin(t * 0.47) + 0.1 * sin(t * 1.13)
		p.headR = 0.07 * sin(t * 0.61)
		p.wing = 0.1 + 0.07 * breath
		p.tail1Y = 0.2 * sin(t * 1.1)
		p.tail2Y = 0.32 * sin(t * 1.1 - 0.9)
		-- période = la moitié du cycle de l'île : un geste tombe toujours juste avant l'envol
		local _, u = gesture(t, 13, 4)
		if u then
			pride(p, u)
		end
	end,

	air = function(p, t: number)
		local f = t * FLAP
		p.follow = 1
		p.wing = 0.1 + 0.52 * sin(f) -- au-delà de 0,65 les deux ailes semblent se coller
		p.pitch = 0.04 + 0.05 * cos(f)
		p.headP = 0.1 - 0.07 * cos(f)
		p.headY = 0.18 * sin(t * 0.4)
		local tuck = 0.45 + 0.07 * sin(f - 0.8)
		p.legFL, p.legFR = tuck, tuck * 0.88
		p.legBL, p.legBR = -tuck, -tuck * 0.88
		-- la queue suit le battement avec du retard, chaque segment un peu plus
		p.tail1P = 0.14 * sin(f - 1.1)
		p.tail2P = 0.22 * sin(f - 2.2)
		p.tail1Y = 0.12 * sin(t * 0.9)
		p.tail2Y = 0.22 * sin(t * 0.9 - 1)
	end,

	-- souffle de lumière : ailes hautes et tête en arrière, puis grand coup d'ailes et tête en avant
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.25, 0.55)
		local blast = bump(u, 0.25, 0.52, 1)
		p.wing = p.wing * (1 - gather - blast * 0.8) + 0.66 * gather - 0.35 * blast
		p.headP += 0.36 * gather - 0.24 * blast
		p.headY *= 1 - gather - blast * 0.8
		p.pitch += 0.16 * gather - 0.14 * blast
		p.legFL += 0.25 * blast
		p.legFR += 0.25 * blast
		p.tail2P -= 0.3 * blast
	end,

	-- touché : rejeté en arrière, ailes qui s'ouvrent pour se rattraper
	hit = function(p, u: number)
		local k = bump(u, 0, 0.2, 1)
		p.wing += (0.55 - p.wing) * k
		p.pitch += 0.24 * k
		p.headP += 0.2 * k
		p.headR -= 0.18 * k
		p.legFL += 0.3 * k
		p.legFR += 0.2 * k
		p.tail2P += 0.3 * k
	end,

	-- K.O. : les ailes lâchent, il descend au sol (hauteur gérée par DragonRig) et s'affale
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		p.wing = p.wing * (1 - s) - 0.22 * s
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch = p.pitch * (1 - s) - 0.05 * s
		p.headP = p.headP * (1 - s) - 0.42 * s
		p.headR = p.headR * (1 - s) + 0.3 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.3 * s, p.legFR * (1 - s) + 1.15 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.35 * s, p.legBR * (1 - s) + 1.5 * s
		p.spread = 0.2 * s
		p.tail1P = p.tail1P * (1 - s) + 0.08 * s
		p.tail2P = p.tail2P * (1 - s) - 0.05 * s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : descend ailes grandes ouvertes, puis reprend son battement
	enter = function(p, u: number)
		local glide = bump(u, 0, 0.25, 1)
		p.wing += (0.35 - p.wing) * glide
		p.headP += 0.2 * glide
		p.pitch += 0.1 * glide
	end,

	-- victoire : s'élève, poitrail bombé, tête haute, grands battements
	win = function(p, s: number, w: number)
		p.wing += (0.18 + 0.44 * sin(s * 4.2) - p.wing) * w
		p.headP += 0.28 * w
		p.headY *= 1 - w
		p.pitch += 0.1 * w
		p.tail2P -= 0.2 * w
		p.root += (0.45 + 0.1 * sin(s * 4.2 - 1.6)) * w
	end,
}

----------------------------------------------------------------------
-- Emberwing : garnement malin. Vol vif, puis il se pose, replie ses ailes et fait le pitre.
----------------------------------------------------------------------

-- petit saut : tout le corps décolle, pattes comprises (h : hauteur, en fraction de la hauteur des hanches)
local function hop(p, k: number, h: number)
	p.follow = math.max(p.follow, smooth(k * 3))
	p.lift += h * k
	p.wing += 0.35 * k
	p.fold *= 1 - 0.6 * k
	p.legFL += 0.35 * k
	p.legFR += 0.3 * k
	p.legBL -= 0.3 * k
	p.legBR -= 0.25 * k
end

-- affût : poitrail au sol, arrière-train qui se dandine, puis il bondit
local function pounce(p, u: number)
	local crouch = bump(u, 0, 0.3, 0.72)
	local wiggle = sin(u * pi * 14) * crouch
	p.pitch -= 0.13 * crouch
	p.lift -= 0.05 * crouch
	p.headP += 0.22 * crouch
	p.headY *= 1 - crouch
	p.roll += 0.035 * wiggle
	p.tail1Y += 0.25 * wiggle
	p.tail2Y += 0.3 * wiggle
	hop(p, bump(u, 0.62, 0.8, 1), 0.38)
end

-- ébroue sa crinière de braises
local function shakeMane(p, u: number)
	local e = ease(u)
	p.headR += 0.3 * sin(u * pi * 10) * e
	p.headY = p.headY * (1 - e) + 0.12 * sin(u * pi * 10 + 0.9) * e
	p.headP -= 0.1 * e
	p.wing += 0.12 * e + 0.06 * sin(u * pi * 10) * e
	p.tail2Y += 0.25 * sin(u * pi * 5) * e
end

-- deux bonds sur place, tout content
local function bounce(p, u: number)
	hop(p, bump(u, 0.05, 0.25, 0.48), 0.26)
	hop(p, bump(u, 0.5, 0.7, 0.95), 0.32)
	p.headR += 0.16 * sin(u * pi * 4) * ease(u)
	p.tail1Y += 0.25 * sin(u * pi * 8) * ease(u)
end

local EMBER_FLAP = 5.2 -- battement vif : 1,2 s

DragonProfiles.Emberwing = {
	flies = true,
	shake = 1.2, -- petit et léger : les coups le secouent
	-- cycle de 27 s, soit 6 gestes de 4,5 s : deux tombent toujours pendant qu'il est posé
	island = { fly = 18, rest = 9, ramp = 2, radius = 2, spread = true },
	bob = function(t: number): number
		return -0.13 * cos(t * EMBER_FLAP) + 0.12 * sin(t * 1.3)
	end,

	ground = function(p, t: number)
		local breath = sin(t * 2.4)
		p.lift = 0.014 * breath
		p.pitch = 0.012 * breath
		p.headP = 0.05 + 0.07 * sin(t * 1.5)
		p.headY = 0.34 * sin(t * 0.83) + 0.14 * sin(t * 2.1)
		p.headR = 0.16 * sin(t * 0.67) -- penche la tête, curieux
		p.wing = -0.12 + 0.04 * breath
		p.fold = 1.05
		p.tail1Y = 0.22 * sin(t * 2.6)
		p.tail2Y = 0.34 * sin(t * 2.6 - 0.9)
		local n, u = gesture(t, 4.5, 1.9)
		if u then
			local kind = (n + floor(n / 6)) % 3 -- l'ordre change à chaque cycle
			if kind == 0 then
				pounce(p, u)
			elseif kind == 1 then
				shakeMane(p, u)
			else
				bounce(p, u)
			end
		end
	end,

	air = function(p, t: number)
		local f = t * EMBER_FLAP
		p.follow = 1
		p.wing = 0.14 + 0.48 * sin(f)
		p.pitch = 0.05 + 0.05 * cos(f)
		p.roll = 0.14 * sin(t * 1.3) -- se balance d'une aile sur l'autre
		p.headP = 0.04 - 0.06 * cos(f)
		p.headY = 0.26 * sin(t * 0.8)
		p.headR = -0.1 * sin(t * 1.3)
		local tuck = 0.5 + 0.09 * sin(f - 0.7)
		p.legFL, p.legFR = tuck, tuck * 0.85
		p.legBL, p.legBR = -tuck, -tuck * 0.85
		p.tail1P = 0.12 * sin(f - 1)
		p.tail2P = 0.16 * sin(f - 2)
		p.tail1Y = 0.2 * sin(t * 1.7)
		p.tail2Y = 0.3 * sin(t * 1.7 - 1)
	end,

	-- flammèche : se ramasse en arrière, puis se détend d'un coup, gueule en avant
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.26, 0.5)
		local snap = bump(u, 0.26, 0.52, 1)
		p.wing = p.wing * (1 - gather - snap * 0.8) + 0.48 * gather - 0.1 * snap
		p.pitch += 0.15 * gather - 0.15 * snap
		p.headP += 0.28 * gather - 0.16 * snap
		p.headY *= 1 - gather - snap * 0.8
		p.headR *= 1 - gather - snap * 0.8
		p.legFL += 0.4 * snap
		p.legFR += 0.4 * snap
		p.tail1P += 0.05 * gather - 0.08 * snap
		p.tail2P += 0.06 * gather - 0.1 * snap
	end,

	-- touché : culbuté en arrière, pattes en l'air, il secoue la tête
	hit = function(p, u: number)
		local k = bump(u, 0, 0.18, 1)
		p.wing += (0.5 - p.wing) * k
		p.pitch += 0.3 * k
		p.roll += 0.16 * k
		p.headP -= 0.15 * k
		p.headR += 0.25 * sin(u * pi * 5) * k
		p.legFL += 0.4 * k
		p.legFR += 0.25 * k
		p.tail2P += 0.3 * k
	end,

	-- K.O. : tombe et s'aplatit, ailes repliées, menton au sol
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		p.wing = p.wing * (1 - s) - 0.12 * s
		p.fold = 0.7 * s
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch = p.pitch * (1 - s) - 0.05 * s
		p.roll = p.roll * (1 - s) + 0.06 * s
		p.headP = p.headP * (1 - s) - 0.35 * s
		p.headR = p.headR * (1 - s) - 0.28 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.3 * s, p.legFR * (1 - s) + 1.45 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.5 * s, p.legBR * (1 - s) + 1.3 * s
		p.spread = 0.25 * s
		p.tail1P = p.tail1P * (1 - s) + 0.1 * s
		p.tail2P = p.tail2P * (1 - s) + 0.2 * s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : pique ailes repliées, les ouvre d'un coup pour freiner
	enter = function(p, u: number)
		local dive = 1 - smooth(u / 0.55)
		local brake = bump(u, 0.35, 0.65, 1)
		p.fold += 0.8 * dive
		p.pitch += -0.2 * dive + 0.16 * brake
		p.headP += 0.1 * dive
		p.wing += (0.5 - p.wing) * brake
	end,

	-- victoire : rebondit en l'air en se dandinant
	win = function(p, s: number, w: number)
		local b = sin(s * 4.5)
		p.root += 0.5 * b * b * w
		p.wing += (0.16 + 0.44 * sin(s * 9) - p.wing) * w
		p.headP += 0.16 * w
		p.headY *= 1 - w
		p.headR += 0.2 * sin(s * 4.5) * w
		p.rootRoll += 0.14 * sin(s * 4.5) * w
		p.tail1Y += 0.3 * sin(s * 9) * w
	end,
}

----------------------------------------------------------------------
-- Aquafin : rêveur des lagons. Nage dans l'air comme une raie, puis se pose comme une otarie.
-- Deux palettes devant, pas de pattes arrière : c'est la queue qui repose au sol.
----------------------------------------------------------------------

-- se redresse sur l'arrière ; la queue compense pour rester posée
local function sitUp(p, k: number)
	p.pitch += 0.12 * k
	p.lift += 0.1 * k
	p.tail1P -= 0.12 * k
	p.tail2P -= 0.05 * k
end

-- applaudit des deux palettes
local function clap(p, u: number)
	local e = ease(u)
	sitUp(p, e)
	p.headY *= 1 - e
	p.headP += 0.12 * e
	p.legFL += 0.55 * e
	p.legFR += 0.55 * e
	p.spread += (0.06 - 0.2 * sin(u * pi * 9)) * e
	p.tail2Y += 0.2 * sin(u * pi * 4) * e
end

-- salue d'une palette, tête penchée
local function wave(p, u: number)
	local e = ease(u)
	p.roll += 0.05 * e
	p.headY = p.headY * (1 - e) - 0.2 * e
	p.headR += 0.18 * e
	p.legFR += (0.85 + 0.2 * sin(u * pi * 8)) * e
end

-- rêverie : lève les yeux au ciel et déploie lentement ses nageoires
local function dream(p, u: number)
	local e = ease(u)
	p.headY *= 1 - e
	p.headP += 0.3 * e
	p.headR += 0.08 * sin(u * pi * 2) * e
	p.wing += (0.42 + 0.1 * sin(u * pi * 3) - p.wing) * e
	p.fold *= 1 - e
	p.tail2P -= 0.15 * e
end

local SWIM = 2.3 -- ondulation lente : 2,7 s

DragonProfiles.Aquafin = {
	flies = true,
	shake = 0.9,
	-- cycle de 30 s, soit 5 gestes de 6 s : deux tombent toujours pendant qu'il est posé
	island = { fly = 18, rest = 12, ramp = 2.8, radius = 1.8, spread = true },
	bob = function(t: number): number
		return -0.16 * cos(t * SWIM)
	end,

	ground = function(p, t: number)
		local breath = sin(t * 1.3)
		p.lift = 0.014 * breath
		p.headP = 0.1 + 0.05 * sin(t * 0.7)
		p.headY = 0.22 * sin(t * 0.41) + 0.1 * sin(t * 0.97)
		p.headR = 0.1 * sin(t * 0.55)
		p.wing = 0.1 + 0.08 * sin(t * 1.3 - 0.6)
		p.fold = 0.55
		p.tail1Y = 0.12 * sin(t * 0.9)
		p.tail2Y = 0.24 * sin(t * 0.9 - 1)
		p.tail2P = -0.1 + 0.08 * sin(t * 1.3 - 1.2)
		local n, u = gesture(t, 6, 2.8)
		if u then
			local kind = n % 3 -- 5 gestes par cycle : l'ordre change à chaque fois
			if kind == 0 then
				clap(p, u)
			elseif kind == 1 then
				dream(p, u)
			else
				wave(p, u)
			end
		end
	end,

	air = function(p, t: number)
		local f = t * SWIM
		p.follow = 1
		-- l'onde part de la tête et descend jusqu'au bout de la queue
		p.wing = 0.12 + 0.42 * sin(f)
		p.pitch = 0.08 * cos(f)
		p.roll = 0.08 * sin(t * 0.7)
		p.headP = 0.08 - 0.09 * cos(f)
		p.headY = 0.16 * sin(t * 0.5)
		-- palettes ramenées en arrière, elles pagaient à peine
		p.legFL = -0.45 + 0.14 * sin(f - 0.6)
		p.legFR = -0.45 + 0.14 * sin(f - 1)
		p.tail1P = 0.2 * sin(f - 1.1)
		p.tail2P = 0.32 * sin(f - 2.1)
		p.tail1Y = 0.1 * sin(t * 0.7)
		p.tail2Y = 0.16 * sin(t * 0.7 - 1)
	end,

	-- gerbe d'eau : se cambre nageoires hautes, puis bascule en avant, palettes tendues
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.26, 0.55)
		local splash = bump(u, 0.26, 0.52, 1)
		p.wing = p.wing * (1 - gather - splash * 0.8) + 0.5 * gather - 0.12 * splash
		p.pitch += 0.13 * gather - 0.1 * splash
		p.headP += 0.24 * gather - 0.2 * splash
		p.headY *= 1 - gather - splash * 0.8
		p.legFL += 0.2 * gather + 0.7 * splash
		p.legFR += 0.2 * gather + 0.7 * splash
		p.tail1P += 0.04 * gather - 0.07 * splash
		p.tail2P += 0.06 * gather - 0.12 * splash
	end,

	-- touché : roule sur le côté comme une bouée
	hit = function(p, u: number)
		local k = bump(u, 0, 0.22, 1)
		p.roll += 0.3 * k
		p.pitch += 0.12 * k
		p.headR -= 0.2 * k
		p.headP -= 0.12 * k
		p.wing += (0.35 - p.wing) * k
		p.tail1Y += 0.2 * k
		p.tail2Y += 0.3 * k
	end,

	-- K.O. : s'échoue à plat, tête de côté, palettes ouvertes
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		p.wing = p.wing * (1 - s) - 0.05 * s
		p.fold = 0.35 * s
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch *= 1 - s
		p.roll = p.roll * (1 - s) + 0.05 * s
		p.headP = p.headP * (1 - s) - 0.4 * s
		p.headR = p.headR * (1 - s) + 0.3 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 0.5 * s, p.legFR * (1 - s) + 0.4 * s
		p.spread = 0.35 * s
		p.tail1P = p.tail1P * (1 - s)
		p.tail2P = p.tail2P * (1 - s)
		p.tail1Y *= 1 - s
		p.tail2Y = p.tail2Y * (1 - s) + 0.2 * s
	end,

	-- arrivée : plonge tête la première puis se redresse
	enter = function(p, u: number)
		local dive = 1 - smooth(u / 0.7)
		p.pitch -= 0.3 * dive
		p.headP += 0.2 * dive
		p.wing += (0.45 - p.wing) * bump(u, 0.2, 0.6, 1)
		p.tail2P -= 0.25 * dive
	end,

	-- victoire : une vrille complète, puis il applaudit en flottant, en boucle
	win = function(p, s: number, w: number)
		local c = s % 4.6
		p.root += 0.4 * w
		p.headP += 0.14 * w
		p.headY *= 1 - w
		if c > 0.6 and c < 3 then
			p.rootRoll += pi * 2 * smooth((c - 0.6) / 2.4)
		else
			local e = if c <= 0.6 then 0 else ease((c - 3) / 1.6)
			p.legFL += 0.9 * e * w
			p.legFR += 0.9 * e * w
			p.spread -= 0.2 * sin(c * 14) * e * w
		end
	end,
}

----------------------------------------------------------------------
-- Ailes articulées (deux segments, modèles S8 et suivants)
----------------------------------------------------------------------

-- Battement en vol : centre et amplitude viennent de la plage « fly » de l'espèce (rangée à mesure du repli),
-- le mouvement la remplit sans buter. rest et reach ne servent que tant que DragonWings n'a pas ces plages.
local function stroke(p, wings, s: number, rest: number, reach: number)
	local flap = wings.flap
	if flap then
		local fly, shut = flap.fly, flap.folded
		local lo, hi = fly[1] + (shut[1] - fly[1]) * p.fold, fly[2] + (shut[2] - fly[2]) * p.fold
		p.wing = (lo + hi) / 2 + (hi - lo) / 2 * s
	else
		p.wing = rest + reach * s
	end
end

-- en vol : l'aile se ramasse un peu en montant, et la main traîne derrière le bras
local function beat(p, wings, f: number, rest: number, reach: number, tip: number)
	p.wing2 = -tip * cos(f)
	p.fold = 0.07 * (1 + cos(f))
	stroke(p, wings, sin(f), rest, reach)
	p.tilt = 1 - 0.3 * cos(f) -- bord d'attaque vers le haut quand l'aile remonte, vers le bas quand elle descend
end

-- Amène les ailes vers une pose fixe (k : 0 rien, 1 entièrement). Ces ailes sont trop grandes pour suivre le
-- corps à la même vitesse : en attaque et quand il prend un coup, elles prennent la pose après lui et jamais
-- entièrement, sinon leur bout saute d'une image à l'autre (AnimationTests 06 et 17).
local function setWings(p, k: number, wing: number, wing2: number, fold: number)
	k = clamp(k, 0, 1)
	p.wing += (wing - p.wing) * k
	p.wing2 += (wing2 - p.wing2) * k
	p.fold += (fold - p.fold) * k
end

----------------------------------------------------------------------
-- Thornback : gardien de la forêt, lourd et patient, un peu boudeur. Vole peu, se pose longtemps.
----------------------------------------------------------------------

-- frisson : toutes ses feuilles tremblent, de la tête à l'éventail de la queue
local function rustle(p, u: number)
	local e = ease(u)
	p.roll += 0.025 * sin(u * pi * 13) * e
	p.headR += 0.15 * sin(u * pi * 13 - 0.6) * e
	p.headP += 0.07 * e
	p.tail1Y += 0.07 * sin(u * pi * 13 - 1.2) * e
	p.tail2Y += 0.16 * sin(u * pi * 13 - 2) * e
end

-- flaire le sol, de gauche à droite
local function sniff(p, u: number)
	local e = ease(u)
	p.headP -= (0.26 + 0.03 * sin(u * pi * 12)) * e
	p.headY = p.headY * (1 - e) + 0.3 * sin(u * pi * 2) * e
	p.pitch -= 0.02 * e
	p.tail2P -= 0.1 * e
end

-- s'étire comme un vieil ours : poitrail bas, tête levée, ailes qui se desserrent
local function stretch(p, u: number)
	local e = ease(u)
	p.pitch -= 0.08 * e
	p.headP += 0.26 * e
	p.headY *= 1 - e
	p.legFL += 0.28 * e
	p.legFR += 0.28 * e
	p.fold -= 0.3 * e
	p.tail1P -= 0.06 * e
	p.tail2P -= 0.14 * e
end

local THORN_FLAP = 4.2 -- un battement : 1,5 s

DragonProfiles.Thornback = {
	needs = "WingR2",
	wings = DragonWings.Thornback,
	flies = true,
	shake = 0.7,
	-- cycle de 25 s, soit 5 gestes de 5 s : deux tombent toujours pendant qu'il est posé
	island = { fly = 15, rest = 10, ramp = 2.6, radius = 1.5, spread = true },
	bob = function(t: number): number
		return -0.18 * cos(t * THORN_FLAP)
	end,

	ground = function(p, t: number)
		local breath = sin(t * 1.25)
		p.lift = 0.018 * breath
		p.pitch = 0.012 * breath
		p.headP = 0.04 + 0.05 * sin(t * 1.25 - 0.7) + 0.04 * sin(t * 0.5)
		p.headY = 0.25 * sin(t * 0.36) + 0.1 * sin(t * 0.88)
		p.headR = 0.06 * sin(t * 0.43)
		p.wing = 0.03 * breath -- aile rangée contre le corps (la borne « folded » l'empêche d'y entrer)
		p.fold = 1
		p.tail1Y = 0.12 * sin(t * 0.85)
		p.tail2Y = 0.22 * sin(t * 0.85 - 0.9)
		local n, u = gesture(t, 5, 2.4)
		if u then
			local kind = n % 3 -- 5 gestes par cycle : l'ordre change à chaque fois
			if kind == 0 then
				rustle(p, u)
			elseif kind == 1 then
				sniff(p, u)
			else
				stretch(p, u)
			end
		end
	end,

	-- petites ailes, gros corps : il force, le corps monte et descend, les pattes pendent
	air = function(p, t: number)
		local f = t * THORN_FLAP
		p.follow = 1
		beat(p, DragonProfiles.Thornback.wings, f, 0.12, 0.5, 0.18)
		p.pitch = 0.08 + 0.05 * cos(f)
		p.roll = 0.05 * sin(t * 0.8)
		p.headP = -0.02 - 0.06 * cos(f)
		p.headY = 0.16 * sin(t * 0.45)
		local tuck = 0.34 + 0.07 * sin(f - 0.8)
		p.legFL, p.legFR = tuck, tuck * 0.85
		p.legBL, p.legBR = -tuck, -tuck * 0.85
		p.tail1P = 0.1 * sin(f - 1.1)
		p.tail2P = 0.14 * sin(f - 2.1)
		p.tail1Y = 0.1 * sin(t * 0.8)
		p.tail2Y = 0.18 * sin(t * 0.8 - 1)
	end,

	-- coup de bois : rentre la tête, puis abat ses bois en avant (coup à u = 0,5)
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.27, 0.52)
		local ram = bump(u, 0.27, 0.53, 1)
		setWings(p, 0.85 * bump(u, 0, 0.3, 0.6), 0.34, 0.08, 0.05)
		setWings(p, 0.85 * bump(u, 0.3, 0.62, 1), -0.1, -0.1, 0.1)
		p.pitch += 0.1 * gather - 0.1 * ram
		p.headP += 0.2 * gather - 0.34 * ram
		p.headY *= 1 - clamp(gather + ram, 0, 1)
		p.legFL += 0.3 * ram
		p.legFR += 0.3 * ram
		p.tail1P += 0.03 * gather - 0.05 * ram
		p.tail2P += 0.04 * gather - 0.08 * ram
	end,

	-- touché : il encaisse, rentre la tête dans ses feuilles et boude un instant
	hit = function(p, u: number)
		local k = bump(u, 0, 0.2, 1)
		setWings(p, 0.8 * bump(u, 0, 0.42, 1), 0.12, 0, 0.2)
		p.pitch += 0.12 * k
		p.headP -= 0.24 * k
		p.headR += 0.16 * k
		p.legFL += 0.15 * k
		p.legFR += 0.15 * k
		p.tail2P += 0.12 * k
	end,

	-- K.O. : retombe comme un arbre, ailes repliées, menton au sol
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		setWings(p, s, -0.15, 0, 1) -- un peu écartées : elles traverseraient les pattes arrière couchées
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch = p.pitch * (1 - s) - 0.03 * s
		p.roll = p.roll * (1 - s) + 0.05 * s
		p.headP = p.headP * (1 - s) - 0.26 * s
		p.headR = p.headR * (1 - s) + 0.2 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.25 * s, p.legFR * (1 - s) + 1.1 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.3 * s, p.legBR * (1 - s) + 1.45 * s
		p.spread = 0.22 * s
		p.tail1P = p.tail1P * (1 - s) + 0.06 * s
		p.tail2P *= 1 - s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : tombe lourdement, les ailes s'ouvrent pour amortir
	enter = function(p, u: number)
		local brake = bump(u, 0.25, 0.6, 1)
		setWings(p, brake, 0.45, 0.12, p.fold)
		p.fold += 0.6 * (1 - smooth(u / 0.75)) -- s'ouvrent pendant toute la chute : plus vite, elles sauteraient
		p.headP += 0.16 * brake
		p.pitch += 0.1 * brake
	end,

	-- victoire : ailes ouvertes, bois hauts, il fait trembler toutes ses feuilles
	win = function(p, s: number, w: number)
		local c = s % 3.2
		local shiver = ease(clamp((c - 1.2) / 1.6, 0, 1)) * w
		setWings(p, w, 0.24 + 0.24 * sin(s * 4.2), -0.1 * cos(s * 4.2), 0)
		p.headP += 0.22 * w
		p.headY *= 1 - w
		p.pitch += 0.06 * w
		p.root += (0.3 + 0.1 * sin(s * 4.2 - 1.6)) * w
		p.headR += 0.14 * sin(s * 16) * shiver
		p.roll += 0.025 * sin(s * 16 + 0.8) * shiver
		p.tail2Y += 0.16 * sin(s * 16 - 1) * shiver
	end,
}

----------------------------------------------------------------------
-- Voltwing : sprinteur surexcité. Vol rapide et serré, posé il ne tient pas en place.
----------------------------------------------------------------------

-- décharge : un frisson électrique part de la tête et file jusqu'au bout de la queue
local function spark(p, u: number)
	local e = ease(u)
	local head, tail = bump(u, 0.05, 0.3, 0.65), bump(u, 0.35, 0.65, 0.95)
	p.headP += 0.2 * e
	p.headY *= 1 - e
	p.headR += 0.05 * sin(u * 75) * head
	p.roll += 0.008 * sin(u * 75 + 1) * head
	p.fold -= 0.22 * head
	p.tail1P -= 0.08 * tail
	p.tail2P -= 0.12 * tail
	p.tail2Y += 0.05 * sin(u * 75 - 1.5) * tail
end

-- aux aguets : le cou se dresse, la tête pivote d'un coup à gauche, puis à droite
local function alert(p, u: number)
	local e = ease(u)
	local look = -0.42 * smooth((u - 0.1) / 0.16) + 0.84 * smooth((u - 0.44) / 0.18) - 0.42 * smooth((u - 0.8) / 0.18)
	p.headP += 0.16 * e
	p.headY = p.headY * (1 - e) + look
	p.pitch += 0.03 * e
	p.tail2Y -= 0.4 * look
end

-- faux départ : se tasse comme un sprinteur, gratte le sol, puis bondit sur place
local function dash(p, u: number)
	local crouch = bump(u, 0, 0.28, 0.72)
	p.pitch -= 0.08 * crouch
	p.lift -= 0.04 * crouch
	p.headP += 0.12 * crouch
	p.headY *= 1 - crouch
	p.legFR += (0.22 + 0.16 * sin(u * pi * 11)) * crouch
	p.tail1Y += 0.1 * sin(u * pi * 9) * crouch
	p.tail2Y += 0.16 * sin(u * pi * 9 - 1) * crouch
	hop(p, bump(u, 0.62, 0.8, 1), 0.24)
end

local VOLT_FLAP = 6.4 -- battement nerveux : 1 s

DragonProfiles.Voltwing = {
	needs = "WingR2",
	wings = DragonWings.Voltwing,
	flies = true,
	shake = 1.1,
	-- cycle de 24 s, soit 6 gestes de 4 s : deux tombent toujours pendant qu'il est posé
	island = { fly = 16, rest = 8, ramp = 2, radius = 2.2, spread = true },
	bob = function(t: number): number
		return -0.08 * cos(t * VOLT_FLAP) + 0.08 * sin(t * 1.7)
	end,

	ground = function(p, t: number)
		local breath = sin(t * 2.8) -- essoufflé d'avance
		p.lift = 0.012 * breath
		p.pitch = 0.01 * breath
		p.headP = 0.04 + 0.05 * sin(t * 1.9)
		p.headY = 0.24 * sin(t * 1.1) + 0.1 * sin(t * 2.7)
		p.headR = 0.08 * sin(t * 0.9)
		p.wing = 0.03 * breath -- aile rangée contre le corps (la borne « folded » l'empêche d'y entrer)
		p.fold = 1
		p.tail1Y = 0.12 * sin(t * 2.2)
		p.tail2Y = 0.2 * sin(t * 2.2 - 0.9)
		local n, u = gesture(t, 4, 1.7)
		if u then
			local kind = (n + floor(n / 6)) % 3 -- l'ordre change à chaque cycle
			if kind == 0 then
				spark(p, u)
			elseif kind == 1 then
				alert(p, u)
			else
				dash(p, u)
			end
		end
	end,

	-- corps tendu vers l'avant, pattes ramenées, ailes courtes et rapides
	air = function(p, t: number)
		local f = t * VOLT_FLAP
		p.follow = 1
		beat(p, DragonProfiles.Voltwing.wings, f, 0.14, 0.42, 0.16)
		p.pitch = -0.03 + 0.03 * cos(f)
		p.roll = 0.1 * sin(t * 1.7)
		p.headP = 0.06 - 0.03 * cos(f)
		p.headY = 0.2 * sin(t * 0.9)
		p.headR = -0.07 * sin(t * 1.7)
		local tuck = 0.55 + 0.05 * sin(f - 0.7)
		p.legFL, p.legFR = tuck, tuck * 0.88
		p.legBL, p.legBR = -tuck, -tuck * 0.88
		p.tail1P = 0.06 * sin(f - 1)
		p.tail2P = 0.08 * sin(f - 2)
		p.tail1Y = 0.12 * sin(t * 1.7 - 0.6)
		p.tail2Y = 0.2 * sin(t * 1.7 - 1.6)
	end,

	-- éclair : cou en arrière, ailes serrées, puis tout se détend d'un coup
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.27, 0.52)
		local bolt = bump(u, 0.27, 0.53, 1)
		setWings(p, 0.85 * bump(u, 0, 0.3, 0.6), 0.08, 0, 0.28)
		setWings(p, 0.85 * bump(u, 0.3, 0.62, 1), 0.34, 0.1, 0)
		p.pitch += 0.07 * gather - 0.07 * bolt
		p.headP += 0.24 * gather - 0.2 * bolt
		p.headY *= 1 - clamp(gather + bolt, 0, 1)
		p.headR *= 1 - clamp(gather + bolt, 0, 1)
		p.legFL += 0.3 * bolt
		p.legFR += 0.3 * bolt
		p.tail1P += 0.02 * gather - 0.04 * bolt
		p.tail2P += 0.03 * gather - 0.06 * bolt
	end,

	-- touché : léger, il part de travers et se rattrape des ailes
	hit = function(p, u: number)
		local k = bump(u, 0, 0.22, 1)
		setWings(p, 0.8 * bump(u, 0, 0.42, 1), 0.3, 0.06, 0.05)
		p.pitch += 0.12 * k
		p.roll -= 0.1 * k
		p.headP -= 0.12 * k
		p.headR += 0.22 * k
		p.legFL += 0.2 * k
		p.legFR += 0.12 * k
		p.tail2P += 0.1 * k
	end,

	-- K.O. : plus de courant, il s'affaisse d'un coup, ailes repliées
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		setWings(p, s, -0.5, 0, 1) -- écartées : pointes près du sol, pattes arrière libres
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch *= 1 - s
		p.roll = p.roll * (1 - s) - 0.05 * s
		p.headP = p.headP * (1 - s) - 0.42 * s
		p.headR = p.headR * (1 - s) - 0.26 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.4 * s, p.legFR * (1 - s) + 1.25 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.3 * s, p.legBR * (1 - s) + 1.45 * s
		p.spread = 0.1 * s -- peu : écartées davantage, elles toucheraient les ailes
		p.tail1P = p.tail1P * (1 - s) + 0.05 * s
		p.tail2P = p.tail2P * (1 - s) + 0.06 * s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : fond en piqué ailes serrées, les ouvre au dernier moment
	enter = function(p, u: number)
		local dive = 1 - smooth(u / 0.55)
		local brake = bump(u, 0.35, 0.65, 1)
		setWings(p, 0.8 * bump(u, 0.2, 0.62, 1), 0.4, 0.12, p.fold)
		p.fold += 0.7 * (1 - smooth(u / 0.75))
		p.pitch += -0.14 * dive + 0.1 * brake
		p.headP += 0.1 * dive
	end,

	-- victoire : file de haut en bas en penchant d'un côté puis de l'autre, ailes vibrantes
	win = function(p, s: number, w: number)
		setWings(p, w, 0.2 + 0.36 * sin(s * 8), -0.14 * cos(s * 8), 0)
		p.headP += 0.16 * w
		p.headY *= 1 - w
		p.root += (0.34 - 0.24 * cos(s * 3.2)) * w
		p.rootRoll += 0.16 * sin(s * 3.2) * w
		p.headR -= 0.1 * sin(s * 3.2) * w
		p.tail2Y += 0.14 * sin(s * 6.4) * w
	end,
}

----------------------------------------------------------------------
-- Frostbite : colosse de glace hautain. Gestes lents et amples, rien ne le presse.
----------------------------------------------------------------------

-- souffle givré : inspire tête haute, puis balaie le sol de gauche à droite
local function frostBreath(p, u: number)
	local inhale, blow = bump(u, 0, 0.26, 0.5), bump(u, 0.3, 0.55, 1)
	local sweep = smooth((u - 0.35) / 0.5)
	p.headP += 0.22 * inhale - 0.24 * blow
	p.headY = p.headY * (1 - clamp(inhale + blow, 0, 1)) + (0.6 * sweep - 0.3) * blow
	p.pitch += 0.04 * inhale - 0.02 * blow
	p.tail2P -= 0.08 * blow
end

-- secoue le givre de ses épaules ; les ailes repliées se desserrent et se remettent en place
local function shakeFrost(p, u: number)
	local e = ease(u)
	p.roll += 0.028 * sin(u * pi * 11) * e
	p.headR += 0.13 * sin(u * pi * 11 - 0.7) * e
	p.fold -= 0.16 * e
	p.tail1Y += 0.06 * sin(u * pi * 11 - 1.4) * e
	p.tail2Y += 0.12 * sin(u * pi * 11 - 2.1) * e
end

-- se montre : poitrail en avant, regard de haut, ailes déployées lentement
local function display(p, u: number)
	local e = ease(u)
	p.fold *= 1 - e
	p.wing += (0.2 + 0.1 * sin(u * pi * 3) - p.wing) * e
	p.wing2 -= 0.06 * cos(u * pi * 3) * e
	p.headP += 0.24 * e
	p.headY = p.headY * (1 - e) + 0.18 * sin(u * pi * 2) * e
	p.pitch += 0.05 * e
	p.tail2P -= 0.1 * e
end

local FROST_FLAP = 3.3 -- battement puissant : 1,9 s

DragonProfiles.Frostbite = {
	needs = "WingR2",
	wings = DragonWings.Frostbite,
	flies = true,
	shake = 0.75,
	-- cycle de 30 s, soit 5 gestes de 6 s : deux tombent toujours pendant qu'il est posé
	island = { fly = 18, rest = 12, ramp = 2.8, radius = 1.7, spread = true },
	bob = function(t: number): number
		return -0.2 * cos(t * FROST_FLAP)
	end,

	ground = function(p, t: number)
		local breath = sin(t * 1.4)
		p.lift = 0.018 * breath
		p.pitch = 0.014 * breath
		p.headP = 0.1 + 0.04 * sin(t * 1.4 - 0.8) + 0.04 * sin(t * 0.6)
		p.headY = 0.26 * sin(t * 0.4) + 0.08 * sin(t * 1.02)
		p.headR = 0.05 * sin(t * 0.52)
		p.wing = 0.03 * breath -- aile rangée contre le corps (la borne « folded » l'empêche d'y entrer)
		p.fold = 1
		p.tail1Y = 0.13 * sin(t * 0.95)
		p.tail2Y = 0.24 * sin(t * 0.95 - 0.9)
		local n, u = gesture(t, 6, 2.9)
		if u then
			local kind = n % 3 -- 5 gestes par cycle : l'ordre change à chaque fois
			if kind == 0 then
				frostBreath(p, u)
			elseif kind == 1 then
				shakeFrost(p, u)
			else
				display(p, u)
			end
		end
	end,

	air = function(p, t: number)
		local f = t * FROST_FLAP
		p.follow = 1
		beat(p, DragonProfiles.Frostbite.wings, f, 0.12, 0.5, 0.18)
		p.pitch = 0.04 + 0.05 * cos(f)
		p.roll = 0.04 * sin(t * 0.7)
		p.headP = 0.06 - 0.06 * cos(f)
		p.headY = 0.16 * sin(t * 0.42)
		local tuck = 0.42 + 0.07 * sin(f - 0.8)
		p.legFL, p.legFR = tuck, tuck * 0.88
		p.legBL, p.legBR = -tuck, -tuck * 0.88
		p.tail1P = 0.12 * sin(f - 1.1)
		p.tail2P = 0.18 * sin(f - 2.2)
		p.tail1Y = 0.1 * sin(t * 0.8)
		p.tail2Y = 0.18 * sin(t * 0.8 - 1)
	end,

	-- souffle de glace : se gonfle ailes hautes, puis projette tête et poitrail en avant
	attack = function(p, u: number)
		local gather = bump(u, 0, 0.27, 0.53)
		local blast = bump(u, 0.27, 0.54, 1)
		setWings(p, 0.75 * bump(u, 0, 0.33, 0.64), 0.38, 0.08, 0)
		setWings(p, 0.75 * bump(u, 0.33, 0.66, 1), -0.08, -0.1, 0.05)
		p.pitch += 0.12 * gather - 0.1 * blast
		p.headP += 0.24 * gather - 0.2 * blast
		p.headY *= 1 - clamp(gather + blast, 0, 1)
		p.legFL += 0.22 * blast
		p.legFR += 0.22 * blast
		p.tail1P += 0.03 * gather - 0.05 * blast
		p.tail2P += 0.04 * gather - 0.08 * blast
	end,

	-- touché : recule à peine et relève la tête, vexé
	hit = function(p, u: number)
		local k = bump(u, 0, 0.2, 1)
		setWings(p, 0.75 * bump(u, 0, 0.45, 1), 0.28, 0.06, 0.1)
		p.pitch += 0.12 * k
		p.headP += 0.14 * k
		p.headR -= 0.14 * k
		p.legFL += 0.15 * k
		p.legFR += 0.1 * k
		p.tail2P += 0.12 * k
	end,

	-- K.O. : s'effondre comme un bloc de glace, ailes repliées, tête de côté
	faint = function(p, u: number, rig)
		local s = smooth(u / 0.7)
		p.follow = 1
		setWings(p, s, -0.08, 0, 1) -- à peine écartées, pointes vers le sol
		p.lift = p.lift * (1 - s) - rig.drop * s
		p.pitch = p.pitch * (1 - s) - 0.03 * s
		p.roll = p.roll * (1 - s) - 0.04 * s
		p.headP = p.headP * (1 - s) - 0.28 * s
		p.headR = p.headR * (1 - s) - 0.2 * s
		p.headY *= 1 - s
		p.legFL, p.legFR = p.legFL * (1 - s) + 1.2 * s, p.legFR * (1 - s) + 1.3 * s
		p.legBL, p.legBR = p.legBL * (1 - s) + 1.4 * s, p.legBR * (1 - s) + 1.25 * s
		p.spread = 0.22 * s
		p.tail1P = p.tail1P * (1 - s) + 0.05 * s
		p.tail2P *= 1 - s
		p.tail1Y *= 1 - s
		p.tail2Y *= 1 - s
	end,

	-- arrivée : descend ailes grandes ouvertes, sans se presser
	enter = function(p, u: number)
		local glide = bump(u, 0, 0.3, 1)
		setWings(p, 0.85 * bump(u, 0, 0.42, 1), 0.38, 0.1, 0)
		p.headP += 0.18 * glide
		p.pitch += 0.08 * glide
	end,

	-- victoire : s'élève lentement, ailes hautes, et toise tout le monde
	win = function(p, s: number, w: number)
		setWings(p, w, 0.22 + 0.36 * sin(s * 3.6), -0.14 * cos(s * 3.6), 0)
		p.headP += 0.26 * w
		p.headY = p.headY * (1 - w) + 0.22 * sin(s * 1.3) * w
		p.pitch += 0.08 * w
		p.root += (0.4 + 0.1 * sin(s * 3.6 - 1.6)) * w
		p.tail2P -= 0.08 * w
	end,
}

----------------------------------------------------------------------
-- Emberwing et Solarius à ailes en deux segments (modèles S8). Même caractère que ci-dessus : chaque
-- fonction reprend celle du profil S7 (corps, tête, pattes, queue, battement) et règle en plus le repli
-- (de 0 à 1, et non plus un angle), la main et l'inclinaison. Le profil S7 reste tant que le modèle de
-- la place n'a pas l'articulation WingR2.
----------------------------------------------------------------------

local function twoSegments(species: string, changes)
	local base = DragonProfiles[species]
	local new = table.clone(base)
	new.needs, new.wings = "WingR2", DragonWings[species]
	for name, fn in changes(base, new) do
		new[name] = fn
	end
	base.upgrade = new
end

-- Un mouvement du profil S7 sans ses ailes : celles du S8 sont réglées à part, juste après
local function withoutWings(fn, p, u: number, rig)
	local wing, wing2, fold = p.wing, p.wing2, p.fold
	fn(p, u, rig)
	p.wing, p.wing2, p.fold = wing, wing2, fold
end

-- K.O. : les ailes se ramassent à demi, puis s'étalent de chaque côté du corps. Dans cet ordre : encore
-- ouvertes, elles traverseraient les pattes arrière en descendant. down : descente du bras, assez pour que la
-- pointe de l'adulte arrive près du sol sans s'y enfoncer ; tip : main un peu relevée, pour la même raison.
local function sprawl(faint, down: number, tip: number)
	return function(p, u: number, rig)
		local wing, wing2, fold = p.wing, p.wing2, p.fold
		faint(p, u, rig)
		local gather, fall = smooth(u / 0.45), smooth((u - 0.1) / 0.9)
		p.fold = fold + (0.6 - fold) * gather
		p.wing = wing * (1 - fall)
		p.wing2 = wing2 + (tip - wing2) * fall
		p.tilt *= 1 - fall
		p.low = down * fall
	end
end

twoSegments("Emberwing", function(base, new)
	return {
		ground = function(p, t: number)
			base.ground(p, t)
			p.wing += 0.12 - 0.01 * sin(t * 2.4) -- aile rangée : même respiration contre le corps que les autres S8
			p.fold = math.min(p.fold, 0.97) -- à 1, la main de l'adulte touche le sol ; les bonds (hop) la rouvrent toujours
			-- ailes rangées, la queue frétille moins loin : chez l'adulte elle entrerait dans la main repliée
			local sway = 1 - 0.3 * p.fold
			p.tail1Y *= sway
			p.tail2Y *= sway
		end,

		air = function(p, t: number)
			base.air(p, t)
			local f = t * EMBER_FLAP
			p.fold = 0.07 * (1 + cos(f))
			stroke(p, new.wings, sin(f), 0.14, 0.48)
			p.wing2 = -0.14 * cos(f)
			p.tilt = 1 - 0.3 * cos(f)
		end,

		attack = function(p, u: number, rig)
			withoutWings(base.attack, p, u, rig)
			setWings(p, 0.8 * bump(u, 0, 0.31, 0.62), 0.22, 0.08, 0)
			setWings(p, 0.8 * bump(u, 0.31, 0.64, 1), -0.1, -0.1, 0.05)
		end,

		hit = function(p, u: number, rig)
			withoutWings(base.hit, p, u, rig)
			p.roll -= 0.08 * bump(u, 0, 0.18, 1) -- moitié moins que le S7 : l'envergure amplifie le roulis
			setWings(p, 0.75 * bump(u, 0, 0.45, 1), 0.2, 0.08, 0)
		end,

		faint = sprawl(base.faint, 1.5, 0),

		-- pique ailes rangées, puis les ouvre pour freiner
		enter = function(p, u: number, rig)
			withoutWings(base.enter, p, u, rig)
			setWings(p, 0.8 * bump(u, 0.2, 0.62, 1), 0.2, 0.1, p.fold)
			p.fold += 0.65 * (1 - smooth(u / 0.8))
		end,

		win = function(p, s: number, w: number)
			base.win(p, s, w)
			p.fold *= 1 - w
			p.wing2 -= 0.1 * cos(s * 9) * w
		end,
	}
end)

twoSegments("Solarius", function(base, new)
	return {
		ground = function(p, t: number)
			base.ground(p, t)
			-- ailes rangées au repos ; il les ouvre en grand pour sa parade (même geste que le S7)
			local _, u = gesture(t, 13, 4)
			local e = if u then ease(u) else 0
			p.fold = 1 - e
			p.wing = 0.03 * sin(t * 1.7) * (1 - e) + p.wing * e
			p.wing2 = if u then -0.06 * cos(u * pi * 4) * e else 0
			-- ailes rangées, la queue se balance moins loin : chez l'adulte elle entrerait dans la main repliée
			local sway = 0.55 + 0.45 * e
			p.tail1Y *= sway
			p.tail2Y *= sway
		end,

		air = function(p, t: number)
			base.air(p, t)
			local f = t * FLAP
			p.fold = 0.07 * (1 + cos(f))
			stroke(p, new.wings, sin(f), 0.1, 0.52)
			p.wing2 = -0.16 * cos(f)
			p.tilt = 1 - 0.3 * cos(f)
		end,

		attack = function(p, u: number, rig)
			withoutWings(base.attack, p, u, rig)
			setWings(p, 0.8 * bump(u, 0, 0.31, 0.62), 0.24, 0.08, 0)
			setWings(p, 0.8 * bump(u, 0.31, 0.64, 1), -0.25, -0.1, 0.05)
		end,

		hit = function(p, u: number, rig)
			withoutWings(base.hit, p, u, rig)
			setWings(p, 0.75 * bump(u, 0, 0.45, 1), 0.22, 0.06, 0)
		end,

		faint = sprawl(base.faint, 1, 0.2),

		enter = function(p, u: number, rig)
			withoutWings(base.enter, p, u, rig)
			setWings(p, 0.85 * bump(u, 0, 0.42, 1), 0.24, 0.1, 0)
		end,

		win = function(p, s: number, w: number)
			base.win(p, s, w)
			p.fold *= 1 - w
			p.wing2 -= 0.14 * cos(s * 4.2) * w
		end,
	}
end)

return DragonProfiles
