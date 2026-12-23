# Dragon Haven : Emberwing S7 « le garnement » (design original, finition S7).
# Caractère : fougueux et farceur. Campé sur quatre pattes, poitrail en avant, un sourcil levé, sourire en coin
# avec un seul croc.
# Signature : une crinière de braises effilées, du rouge sombre au jaune, du front jusqu'à la queue. Pas de feu au
# bout de la queue : un fer de lance noir.
# Pièces : groupes habituels (Body, Head, LegFL/FR/BL/BR, WingL/R, Tail1, Tail2). Matières : Skin (rouge), Belly
#   (ambre), Plates (suie), Shade (cramoisi), Membrane, Ember (ourlet des ailes), Flame (crinière), Horn (griffes),
#   White, Eye, Rim (cerne de l'iris), Pupil, Shine, Mouth.
# Usage : blender --background --factory-startup --python make_emberwing_s7.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s7 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.90, 0.060, 0.028, 0), "Shade": (0.42, 0.012, 0.022, 0), "Belly": (1.0, 0.52, 0.10, 0),
    "Plates": (0.075, 0.040, 0.046, 0), "Membrane": (1.0, 0.40, 0.045, 0), "Ember": (0.62, 0.022, 0.025, 0),
    "Flame": (1.0, 0.62, 0.05, 0), "Horn": (0.98, 0.86, 0.64, 0), "White": (1.0, 1.0, 1.0, 0),
    "Eye": (1.0, 0.62, 0.02, 0), "Rim": (0.10, 0.018, 0.012, 0), "Pupil": (0.012, 0.006, 0.008, 0),
    "Shine": (1, 1, 1, 1.0), "Mouth": (0.10, 0.006, 0.012, 0),
})
rig = {"Head": V(0, .40, 1.08), "Tail1": V(0, -.62, .78), "Tail2": V(0, -1.14, .70),
       "LegFL": V(-.30, .20, .72), "LegFR": V(.30, .20, .72), "LegBL": V(-.27, -.44, .66), "LegBR": V(.27, -.44, .66),
       "WingL": V(-.17, -.08, 1.00), "WingR": V(.17, -.08, 1.00)}

# ---------------------------------------------------------------- volumes
core = uni(.16, Chain([(0, .24, .84), (0, .02, .75), (0, -.26, .73), (0, -.52, .77)], [.345, .325, .285, .285]),
           Chain([(0, .20, .96), (0, .40, 1.12), (0, .47, 1.32)], [.29, .225, .205]))
armF = uni(.08, ell((.30, .20, .74), (.145, .190, .215)), Chain([(.32, .20, .68), (.375, .14, .46), (.385, .19, .24), (.385, .23, .12)], [.145, .108, .098, .105]))
TOE = (-.094, 0, .094)
footF = uni(.026, ell((.385, .30, .088), (.130, .165, .088)), *[ell((.385 + dx, .435 - abs(dx) * .45, .072), (.054, .090, .064)) for dx in TOE])
armF = uni(.06, armF, footF)
legB = uni(.09, ell((.265, -.44, .66), (.165, .245, .250)), Chain([(.30, -.42, .54), (.355, -.60, .34), (.360, -.56, .15)], [.150, .098, .096]))
footB = uni(.026, ell((.360, -.47, .083), (.122, .165, .083)), *[ell((.360 + dx, -.335 - abs(dx) * .45, .070), (.052, .088, .062)) for dx in TOE])
legB = uni(.06, legB, footB)
tail1 = Chain([(0, -.50, .79), (0, -.80, .68), (0, -1.14, .70)], [.235, .160, .108])
tail2 = Chain([(0, -1.12, .70), (0, -1.34, .82), (0, -1.45, 1.06), (0, -1.36, 1.32)], [.106, .082, .062, .046])
wingarm = Chain([(.13, -.06, .97), (.40, -.17, 1.18), (.62, -.17, 1.41)], [.112, .078, .060])

skull = uni(.14, ell((0, .56, 1.53), (.435, .385, .365)), ell((0, .90, 1.415), (.270, .290, .170), (6, 0, 0)), fold(ell((.235, .76, 1.365), (.170, .200, .150))),
            ell((0, .85, 1.290), (.235, .245, .105), (6, 0, 0)))
skull = uni(.05, skull, fold(ell((.078, 1.120, 1.480), (.062, .064, .046))))
EYE = (.212, .815, 1.565), (.40, .90, .10), .172
skull = cut(skull, fold(ell(EYE[0], .176)), .03)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Wing": fold(wingarm), "Head": skull},
                        {"LegF": .10, "LegB": .10, "Tail1": .06, "Wing": .08, "Head": .10})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)          # peau continue d'un bout à l'autre de la queue

# ---------------------------------------------------------------- peinture : dos sombre et saturé, flancs clairs
DEEP = (.34, .10, .26)


def skin(P, N):
    return mix(W1, DEEP, step(N[:, 2], -.15, .95) * step(P[:, 2], .60, 1.0))


def head_skin(P, N):
    back = step(-P[:, 1], -.62, -.20)
    return mix(W1, DEEP, np.clip(.75 * back + .25 * step(N[:, 2], .6, 1), 0, 1))


def tail_skin(P, N):
    return mix(skin(P, N), mix(W1, DEEP, np.clip(.8 * step(N[:, 2], .1, .95) + .5 * step(-P[:, 1], 1.2, 1.6), 0, 1)), step(core(P), .0, .16))


# ---------------------------------------------------------------- corps et plastron en écailles imbriquées
line = Chain([(0, .66, 1.24), (0, .66, .98), (0, .60, .74), (0, .40, .50), (0, .04, .36), (0, -.30, .38)], [.18, .26, .315, .310, .26, .05])
_, dos = split(body, line, .014)
legs_ = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), skull(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (legs_(P) < -.07)
put("Body_Skin", geo(dos, 1900, .0125, gone, True, whole), skin)
put("Body_Belly", plastron(body, line, (-.02, .98), -34, 118, 8), lambda P, N: mix((.86, .56, .40), W1, step(P[:, 2], .40, .85)))

# ---------------------------------------------------------------- pattes : gants de suie au bord net
sock = lambda z, y0: S(lambda P: P[:, 2] - z - .35 * (P[:, 1] - y0), -BIG, BIG)
for g, s, z, y0, foot, ty, tx in (("LegF", L["LegF"], .30, .19, footF, .435, .385), ("LegB", L["LegB"], .27, -.56, footB, -.335, .360)):
    s = right(s)
    low, up = split(s, sock(z, y0), .012, .004)
    pair(g, "Skin", geo(up, 560, .012, lambda P, s=s: (core(P) < -.07) | (s(P) < -.03), skin=whole), skin)
    pair(g, "Plates", geo(low, 640, .0105, lambda P, s=s: s(P) < -.04), lambda P, N: mix(W1, (1.0, .95, .95), step(P[:, 2], 0, .3)))
    for dx in TOE:
        y = ty - abs(dx) * .45
        pair(g, "Horn", geo(Chain([(tx + dx, y + .045, .090), (tx + dx * 1.06, y + .115, .080), (tx + dx * 1.10, y + .175, .016)], [.040, .034, .003]), 62, .009),
             lambda P, N, y=y: mix((.62, .40, .30), W1, step(P[:, 1], y + .05, y + .11)))

# ---------------------------------------------------------------- queue : fer de lance de suie
put("Tail1_Skin", geo(L["Tail1"], 700, .0125, lambda P: core(P) < -.07, True, queue), tail_skin)
put("Tail2_Skin", geo(tail2, 600, .0115, None, True, queue), tail_skin)
spear = uni(.03, Chain([(0, -1.385, 1.27), (0, -1.33, 1.38), (0, -1.23, 1.53), (0, -1.08, 1.70)], [.050, .125, .085, .003], (RIGHT, .42)), Chain([(0, -1.405, 1.22), (0, -1.375, 1.30)], [.060, .060]))
put("Tail2_Plates", geo(spear, 460, .0105, None, True), lambda P, N: W1 * np.ones((len(P), 1)))

# ---------------------------------------------------------------- tête
PATH = [(-.335, .72, 1.435), (-.290, .87, 1.350), (-.160, 1.07, 1.308), (.0, 1.17, 1.272), (.165, 1.07, 1.315), (.295, .87, 1.385), (.345, .70, 1.505)]
PATH = project(skull, cat(PATH, np.linspace(0, 1, 15)), 4)
PATH = PATH - unit(skull.grad(PATH)) * .005
smile = Chain(PATH, [.002, .009, .011, .012, .013, .013, .002], n=40)
lips = cut(L["Head"], grow(smile, .009), .026)
neckhide = lambda P: (core(P) < -.07) | (L["Head"](P) < -.06)
neck_skin = S(lambda P: np.maximum(whole(P), np.minimum(lips(P), np.where(P[:, 2] > 1.27, 9, whole(P)))), whole.lo, whole.hi)
put("Head_Skin", geo(lips, 3900, .0105, neckhide, False, neck_skin), head_skin)
put("Head_Mouth", geo(smile, 420, .007, lambda P: L["Head"](P) < -.022))
narine("Head_Mouth", skull, (.082, 1.178, 1.488), (.025, .034, .017))
put("Head_White", geo(Chain([(.212, .985, 1.345), (.218, 1.030, 1.290), (.208, 1.030, 1.225)], [.026, .030, .002]), 130, .007))
eyes7(*EYE, look=(.10, .02), iris=.66, pupil=.37, upper=.56, tilt=12, bow=.08, lidmat="Shade")
# sourcils : deux traits de suie effilés, le droit levé
for sd, a in ((1, .055), (-1, .0)):
    b = Chain(hug(skull, [(.070, .945, 1.722 + a * .6), (.200, .885, 1.785 + a), (.345, .725, 1.765 + a)], .012, sd), [.028, .044, .004], (V(sd * .3, .75, .55), .55))
    put("Head_Plates", geo(b, 200, .009))
# cornes effilées, bout ambre
horn = Chain([(.175, .52, 1.80), (.285, .36, 1.985), (.330, .12, 2.10), (.285, -.10, 2.27)], [.098, .084, .054, .002])
tip, base = split(horn, S(lambda P: (.70 - horn.param(P)) * .5, -BIG, BIG), .008)
twin("Head_Plates", geo(base, 300, .0105, lambda P: skull(P) < -.04), lambda P, N: mix((.55, .45, .5), W1, step(P[:, 2], 1.80, 2.0)))
twin("Head_Belly", geo(tip, 170, .0095))
# oreilles en feuille
ear = Chain([(.36, .52, 1.52), (.55, .38, 1.60), (.76, .16, 1.76)], [.075, .118, .003], (V(.28, .80, .52), .34))
twin("Head_Shade", geo(ear, 250, .0105, lambda P: skull(P) < -.03), lambda P, N: mix((.75, .6, .7), W1, step(P[:, 0], .38, .6)))


# ---------------------------------------------------------------- crinière de braises
def ember(pts, w, side=.52):
    return Chain(pts, [w * .80, w, w * .52, .002], (RIGHT, side), n=22)


def glow(P, N, root):
    """Du rouge sombre à la racine au jaune à la pointe, selon la distance à la peau."""
    d = np.maximum(root(P), 0)
    c = mix((.42, .035, .10), (1.0, .26, .10), step(d, .0, .12))
    return mix(c, W1, step(d, .10, .30))


HEADM = [([(0, .70, 1.80), (0, .69, 1.96), (0, .60, 2.10), (0, .45, 2.18)], .070), ([(0, .52, 1.80), (0, .46, 2.03), (0, .30, 2.22), (0, .08, 2.31)], .098),
         ([(0, .30, 1.74), (0, .16, 1.94), (0, -.04, 2.06), (0, -.26, 2.08)], .100), ([(0, .22, 1.52), (0, .04, 1.68), (0, -.15, 1.76), (0, -.34, 1.75)], .092)]
SIDE = [([(.10, .58, 1.80), (.135, .52, 1.96), (.165, .38, 2.09), (.175, .20, 2.15)], .068), ([(.11, .32, 1.72), (.165, .18, 1.87), (.205, .0, 1.96), (.215, -.18, 1.95)], .078),
        ([(.12, .24, 1.50), (.180, .09, 1.60), (.220, -.07, 1.66), (.230, -.23, 1.64)], .070)]
BACKM = [([(0, .20, 1.22), (0, .02, 1.37), (0, -.18, 1.43), (0, -.37, 1.40)], .084), ([(0, .02, 1.02), (0, -.16, 1.18), (0, -.36, 1.23), (0, -.54, 1.19)], .076),
         ([(0, -.22, .98), (0, -.38, 1.10), (0, -.56, 1.13), (0, -.71, 1.08)], .066)]
TAILM = [([(0, -.66, .84), (0, -.80, .94), (0, -.95, .96), (0, -1.08, .91)], .055), ([(0, -.90, .76), (0, -1.02, .85), (0, -1.15, .87), (0, -1.26, .82)], .045)]
for group, lst, root in (("Head", HEADM, skull), ("Body", BACKM, core), ("Tail1", TAILM, tail1)):
    for pts, w in lst:
        put(group + "_Flame", geo(ember(pts, w), 175, .0115, lambda P: root(P) < -.03, True), lambda P, N, root=root: glow(P, N, root))
for pts, w in SIDE:
    twin("Head_Flame", geo(ember(pts, w), 150, .0115, lambda P: skull(P) < -.03), lambda P, N: glow(P, N, skull))

# ---------------------------------------------------------------- ailes
W, TIPS = V(.62, -.17, 1.41), [V(1.24, -.14, 1.88), V(1.30, -.30, 1.38), V(1.00, -.42, .93)]
web_, hem, place = wing(W, TIPS[1] - W, (-.28, .90, .33), [V(.12, -.08, .96), V(.40, -.17, 1.18), W], TIPS, V(.17, -.40, .86), dip=.17, trim=.055)
pair("Wing", "Membrane", geo(web_, 460, .0115), lambda P, N: mix((.85, .25, .25), W1, step(np.linalg.norm(P - A(*W), axis=1), .0, .70)))
pair("Wing", "Ember", geo(hem, 420, .0110), lambda P, N: W1 * np.ones((len(P), 1)))
bones = uni(.03, *[Chain([W, place(W.lerp(t, .5)) + V(0, .012, .012), place(t) + (place(t) - W).normalized() * .035], [.050, .034, .004]) for t in TIPS])
wa = right(L["Wing"])
pair("Wing", "Skin", geo(uni(.03, wa, bones), 900, .0115, lambda P: core(P) < -.06, skin=S(lambda P: np.minimum(whole(P), bones(P)), whole.lo, whole.hi)),
     lambda P, N: mix(skin(P, N), mix(DEEP, W1, step(P[:, 0], .10, .42)), step(core(P), .02, .14)))
pair("Wing", "Horn", geo(Chain([W + V(-.01, .01, .01), W + V(.0, .05, .09), W + V(.05, .07, .19)], [.040, .032, .002]), 110, .009), lambda P, N: mix((.6, .4, .3), W1, step(P[:, 2], 1.45, 1.52)))

finish_s7("Emberwing_S7", "Emberwing", out, rig, {"Shine": "Neon"}, dark=(.40, .16, .26))
print("[dragon] Emberwing_S7 ok")
