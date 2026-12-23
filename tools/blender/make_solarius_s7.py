# Dragon Haven : Solarius S7 « le grand sourire du matin » (design original, finition S7).
# Caractère : fier, radieux, généreux. Quadrupède au poitrail rond, tête haute, bouche grande ouverte.
# Signature : deux cornes couchées vers l'arrière qui se referment en anneau de soleil, neuf rayons en dégradé.
# Yeux : pas de cerne. Une paupière d'or épaisse, soulignée d'un trait effilé en haut seulement ; la peau se dore
# doucement autour du globe pour détacher le blanc.
# Pièces : groupes habituels (Body, Head, LegFL/FR/BL/BR, WingL/R, Tail1, Tail2). Matières : Skin (nacre), Scale
#   (champagne : mains, pieds), Plume (crème doré), Feather (or clair), Gold (or), Amber (ourlet des ailes), White,
#   Eye, Rim (trait de paupière, cerne de l'iris), Pupil, Shine, Mouth, Tongue.
# Articulations : exactement celles de la S5 et de la S6.
# Usage : blender --background --factory-startup --python make_solarius_s7.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s7 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.95, 0.87, 0.74, 0), "Scale": (0.86, 0.50, 0.17, 0), "Plume": (1.0, 0.74, 0.34, 0),
    "Feather": (1.0, 0.70, 0.17, 0), "Gold": (0.98, 0.45, 0.035, 0), "Amber": (0.95, 0.25, 0.02, 0),
    "White": (1.0, 1.0, 1.0, 0), "Eye": (0.03, 0.30, 1.0, 0), "Rim": (0.22, 0.060, 0.012, 0), "Pupil": (0.006, 0.008, 0.04, 0),
    "Shine": (1, 1, 1, 1.0), "Mouth": (0.26, 0.012, 0.025, 0), "Tongue": (0.96, 0.24, 0.22, 0),
})
rig = {"Head": V(0, .42, 1.48), "Tail1": V(0, -.70, .76), "Tail2": V(0, -1.30, .52),
       "LegBL": V(-.32, -.48, .78), "LegBR": V(.32, -.48, .78), "LegFL": V(-.36, .20, .98), "LegFR": V(.36, .20, .98),
       "WingL": V(-.22, -.12, 1.24), "WingR": V(.22, -.12, 1.24)}

# ---------------------------------------------------------------- volumes
core = uni(.18, Chain([(0, .24, 1.04), (0, .0, .92), (0, -.28, .85), (0, -.54, .82)], [.415, .385, .335, .325]),
           Chain([(0, .20, 1.16), (0, .38, 1.40), (0, .46, 1.62)], [.33, .25, .225]))
TOE = (-.108, 0, .108)
armF = patte(ell((.355, .20, .96), (.170, .215, .240)), [(.38, .20, .88), (.435, .13, .60), (.440, .20, .34), (.440, .25, .15)], [.165, .125, .112, .118],
             ((.440, .335, .100), (.150, .185, .100)), TOE, (.062, .100, .072), .485)
legB = patte(ell((.325, -.47, .72), (.185, .270, .275)), [(.355, -.44, .58), (.405, -.60, .36), (.405, -.55, .15)], [.170, .115, .108],
             ((.405, -.45, .094), (.142, .185, .094)), TOE, (.060, .098, .070), -.300)
tail1 = Chain([(0, -.56, .84), (0, -.92, .64), (0, -1.30, .52)], [.270, .195, .135])
tail2 = Chain([(0, -1.27, .525), (0, -1.54, .54), (0, -1.74, .70), (0, -1.78, .92)], [.132, .105, .080, .060])
wingarm = Chain([(.16, -.10, 1.19), (.48, -.20, 1.43), (.74, -.18, 1.70)], [.130, .092, .070])

bouche = Sourire(1.605, 1.16, .245, 1.25, .175, .16, .80)
skull = uni(.15, ell((0, .56, 1.815), (.445, .395, .375)), ell((0, .92, 1.705), (.262, .285, .170), (6, 0, 0)), fold(ell((.235, .77, 1.650), (.175, .205, .160))),
            ell((0, .84, 1.530), (.232, .270, .135), (-4, 0, 0)))
skull = uni(.05, skull, fold(ell((.080, 1.140, 1.775), (.062, .064, .046))))
EYE = (.216, .825, 1.865), (.40, .90, .10), .178
skull = cut(skull, fold(ell(EYE[0], .182)), .03)
plein = skull
skull = cut(skull, bouche.vol, .028)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Wing": fold(wingarm), "Head": plein},
                        {"LegF": .11, "LegB": .11, "Tail1": .06, "Wing": .09, "Head": .11})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)          # peau continue d'un bout à l'autre de la queue

# ---------------------------------------------------------------- peinture : nacre, dos doré
OR = (.98, .70, .34)


def skin(P, N):
    return mix(W1, OR, .92 * step(N[:, 2], .0, .95) * step(P[:, 2], .72, 1.16))


def head_skin(P, N):
    back = step(-P[:, 1], -.55, -.15)
    d = fold(ell(EYE[0], .182))(P)
    c = mix(W1, OR, np.clip(.75 * back, 0, 1))
    return c * mix((.96, .70, .38), W1, step(d, .0, .045))


def tail_skin(P, N):
    return mix(skin(P, N), mix(W1, OR, np.clip(.85 * step(N[:, 2], .0, .95) + .5 * step(-P[:, 1], 1.3, 1.75), 0, 1)), step(core(P), .0, .16))


# ---------------------------------------------------------------- corps, plastron
line = Chain([(0, .74, 1.50), (0, .74, 1.24), (0, .70, .96), (0, .50, .66), (0, .10, .48), (0, -.28, .46)], [.20, .28, .345, .345, .28, .05])
_, dos = split(body, line, .014)
membres = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), plein(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (membres(P) < -.07)
put("Body_Skin", geo(dos, 1800, .0135, gone, True, whole), skin)
put("Body_Plume", plastron(body, line, (.02, 1.20), -26, 115, 8, xmax=.48, far=1.2), lambda P, N: mix((.98, .80, .60), W1, step(P[:, 2], .50, 1.0)))


def epine(part, surf, y, h, w, group_root, z=3.0):
    """Épine d'or couchée, posée sur la ligne du dos."""
    p = V(*project(surf, np.array([[0, y, z]], np.float32), 12, .3)[0].tolist())
    n = V(*unit(group_root.grad(np.array([list(p)], np.float32)))[0].tolist())
    b = V(0, -1, 0)
    pts = [p - n * .02, p + n * h * .55 + b * h * .22, p + n * h * .85 + b * h * .72, p + n * h * .86 + b * h * 1.25]
    put(part, geo(Chain(pts, [w * .9, w, w * .55, .004], (RIGHT, .50)), 130, .011, lambda P: group_root(P) < -.03, True),
        lambda P, N: mix((.80, .42, .20), W1, step(group_root(P), .0, .12)))


for y, h, w in ((.13, .205, .084), (-.12, .195, .080), (-.35, .175, .073), (-.56, .150, .064)):
    epine("Body_Gold", core, y, h, w, core, 1.4 if y > 0 else 1.2)
for y, h, w in ((-.86, .125, .056), (-1.08, .100, .047)):
    epine("Tail1_Gold", tail1, y, h, w, tail1, .85)

# ---------------------------------------------------------------- pattes
sock = lambda z, y0: S(lambda P: P[:, 2] - z - .35 * (P[:, 1] - y0), -BIG, BIG)
for g, s, z, y0, ty, tx in (("LegF", L["LegF"], .335, .21, .485, .440), ("LegB", L["LegB"], .300, -.55, -.300, .405)):
    s = right(s)
    low, up = split(s, sock(z, y0), .012, .004)
    pair(g, "Skin", geo(up, 560, .013, lambda P, s=s: (core(P) < -.08) | (s(P) < -.03), skin=whole), skin)
    pair(g, "Scale", geo(low, 640, .0115, lambda P, s=s: s(P) < -.04), lambda P, N: mix((.86, .66, .50), W1, step(P[:, 2], .0, .28)))
    claws(g, "Gold", tx, TOE, ty + .055, .046, .140, .098, tint=(.80, .42, .22))

# ---------------------------------------------------------------- queue, trois feuilles d'or
put("Tail1_Skin", geo(L["Tail1"], 680, .0135, lambda P: core(P) < -.08, True, queue), tail_skin)
put("Tail2_Skin", geo(tail2, 520, .0120, None, True, queue), tail_skin)
B0 = V(0, -1.78, .90)
for a, l, w, m in ((0, .44, .092, "Feather"), (50, .34, .074, "Gold"), (-50, .34, .074, "Gold")):
    r = math.radians(a)
    d, q = V(0, -math.sin(r), math.cos(r)), V(0, -math.sin(r * .45), math.cos(r * .45))
    put("Tail2_" + m, geo(Chain([B0, B0 + d * l * .40, B0 + d * l * .62 + q * l * .20, B0 + d * l * .72 + q * l * .52], [.055, w, w * .62, .004], (RIGHT, .55)), 170, .011, None, True),
        lambda P, N: mix((.86, .50, .25), W1, step(np.linalg.norm(P - A(*B0), axis=1), .05, .30)))

# ---------------------------------------------------------------- tête, grand sourire
hp = L["Head"]
tete = cut(hp, bouche.vol, .028)
menton, haut = split(tete, ell((0, .93, 1.440), (.300, .330, .175)), .012, .004)
cache = lambda P: (core(P) < -.08) | (plein(P) < -.095)
put("Head_Skin", geo(haut, 3300, .0110, cache, True, S(lambda P: np.where(P[:, 2] > 1.62, 9, whole(P)), whole.lo, whole.hi)), head_skin)
put("Head_Plume", geo(menton, 760, .0105, cache, True), lambda P, N: mix((.92, .62, .42), W1, step(P[:, 2], 1.38, 1.48)))
fond = both_in(grow(bouche.vol, .012), grow(plein, -.055), .01)
put("Head_Mouth", geo(fond, 420, .0115, lambda P: P[:, 1] < .74, True))
langue = both_in(uni(.02, *[ell((sx * .045, .965, 1.480), (.090, .15, .060), (-10, 0, 0)) for sx in (-1, 1)]), both_in(grow(bouche.vol, .004), grow(plein, -.012), .01), .02)
put("Head_Tongue", geo(langue, 260, .0100, lambda P: plein(P) < -.075, True))
narine("Head_Mouth", skull, (.084, 1.198, 1.782), (.024, .034, .017))
for x in (.135,):
    y = 1.10
    zt = float(bouche.up(x, y))
    q = hug(plein, [(x, y, zt - .01)], -.016)[0]
    twin("Head_White", geo(Chain([q + V(0, -.012, .035), q + V(.002, .004, -.020), q + V(-.002, .0, -.065)], [.030, .028, .003]), 110, .007))
eyes7(*EYE, look=(.09, .02), iris=.70, pupil=.39, upper=.84, tilt=-8, bow=-.14, lidmat="Gold",
      lidpaint=lambda P, N: mix((.86, .60, .42), W1, step(P[:, 2], 1.96, 2.04)))
# trait de paupière : suit le bord de la paupière, plus épais au milieu, effilé vers la tempe
c, s_, f_, n_ = frame(EYE[0], EYE[1])
trait = []
for x in np.linspace(.62, -.92, 9):
    yy = .84 + x * math.tan(math.radians(8)) - .14 * x * x
    zz = math.sqrt(max(.02, 1.10 ** 2 - x * x - yy * yy))
    trait.append(c + (s_ * x + f_ * yy + n_ * zz) * EYE[2])
trait[-1] += V(.030, -.010, .020)
twin("Head_Amber", geo(Chain(trait, [.004, .009, .012, .013, .013, .013, .012, .010, .003], n=30), 190, .0065))
# sourcils d'or, d'un seul geste
twin("Head_Gold", geo(Chain(hug(plein, [(.080, .925, 2.125), (.210, .865, 2.180), (.350, .700, 2.105)], .008), [.012, .026, .004], (V(.3, .75, .55), .6)), 170, .009))
# épine de joue
twin("Head_Gold", geo(Chain([(.36, .56, 1.70), (.50, .42, 1.70), (.62, .22, 1.78)], [.070, .055, .003]), 150, .0105, lambda P: plein(P) < -.03),
     lambda P, N: mix((.80, .45, .25), W1, step(P[:, 0], .40, .52)))
# cornes en anneau de soleil
CR, RR, TI = V(0, -.135, 2.39), .43, .62


def sun(a, r=RR):
    """Point de l'anneau, incliné vers l'arrière ; a en degrés, 0 = côté, 90 = sommet."""
    a = math.radians(a)
    return CR + V(math.cos(a) * r, -TI * math.sin(a) * r, math.sin(a) * r * .92)


anneau = fold(Chain([V(.215, .50, 2.06), V(.36, .22, 2.17), sun(-28), sun(5), sun(37), sun(66), sun(90)], [.100, .102, .094, .086, .079, .073, .070], n=44))
put("Head_Gold", geo(anneau, 1250, .0125, lambda P: plein(P) < -.04, True), lambda P, N: mix(W1, (.80, .40, .20), step(P[:, 1], .10, .48)))
for a, l in ((-16, .13), (11, .18), (38, .225), (64, .26), (90, .285)):
    p, q = sun(a), sun(a, RR + l + .07)
    ray = geo(Chain([p, p.lerp(q, .5), q + V(0, -.03, 0)], [.066, .046, .003]), 110, .0100, lambda P: anneau(P) < -.02)
    pt = lambda P, N: mix((.98, .52, .22), W1, step(anneau(P), .02, .16))
    put("Head_Feather", ray, pt) if a == 90 else twin("Head_Feather", ray, pt)

# ---------------------------------------------------------------- ailes
W, TIPS = V(.74, -.18, 1.70), [V(1.19, -.10, 2.14), V(1.23, -.26, 1.74), V(1.18, -.42, 1.34), V(.86, -.52, .96)]
web_, hem, place = wing(W, TIPS[1] - W, (-.28, .90, .33), [V(.16, -.12, 1.18), V(.48, -.20, 1.43), W], TIPS, V(.20, -.44, .98), dip=.17, trim=.060)
pair("Wing", "Feather", geo(web_, 480, .0125), lambda P, N: mix((1.0, .62, .34), W1, step(np.linalg.norm(P - A(*W), axis=1), .0, .60)))
pair("Wing", "Amber", geo(hem, 460, .0120))
bones = uni(.03, *[Chain([W, place(W.lerp(t, .5)) + V(0, .012, .012), place(t) + (place(t) - W).normalized() * .030], [.054, .036, .004]) for t in TIPS])
wa = right(L["Wing"])
peau, orr = wa, bones
pair("Wing", "Skin", geo(wa, 420, .0125, lambda P: core(P) < -.07, skin=whole),
     lambda P, N: mix(skin(P, N), mix(OR, W1, step(P[:, 0], .10, .45)), step(core(P), .02, .16)))
pair("Wing", "Gold", geo(bones, 620, .0115), lambda P, N: mix((.86, .55, .35), W1, step(np.linalg.norm(P - A(*W), axis=1), .02, .30)))
pair("Wing", "Gold", geo(Chain([W + V(-.01, .01, .01), W + V(.0, .05, .10), W + V(.05, .07, .21)], [.046, .036, .002]), 100, .0095))

finish_s7("Solarius_S7", "Solarius", out, rig, {"Shine": "Neon"}, dark=(.84, .58, .42))
print("[dragon] Solarius_S7 ok")
