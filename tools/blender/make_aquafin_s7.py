# Dragon Haven : Aquafin S7 « le rêveur des lagons » (design original, finition S7).
# Caractère : curieux, doux, la tête dans les vagues. Dressé sur deux palettes, l'arrière du corps posé et effilé,
# regard levé, petit sourire entrouvert.
# Signature : deux nageoires de raie fines et cintrées, marquées d'un ocelle visible sur leurs deux faces.
# Pièces : Body, Head, WingL/R (nageoires), LegFL/FR (palettes), Tail1, Tail2 ; pas de pattes arrière, comme avant.
#   Matières : Skin (lagon), Shade (abysse), Belly (écume), Fin (turquoise), Glow
#   (ocelles et perles du flanc, Neon), Horn (nacre), White, Eye, Rim (cerne de l'iris), Pupil, Shine, Mouth, Tongue.
# Usage : blender --background --factory-startup --python make_aquafin_s7.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s7 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.030, 0.340, 0.900, 0), "Shade": (0.020, 0.090, 0.420, 0), "Belly": (0.78, 0.95, 0.98, 0),
    "Fin": (0.020, 0.760, 0.700, 0), "Glow": (0.30, 1.0, 0.92, .6), "Horn": (0.99, 0.95, 0.87, 0),
    "White": (1.0, 1.0, 1.0, 0), "Eye": (1.0, 0.58, 0.03, 0), "Rim": (0.012, 0.030, 0.160, 0),
    "Pupil": (0.006, 0.008, 0.035, 0), "Shine": (1, 1, 1, 1.0), "Mouth": (0.20, 0.012, 0.07, 0), "Tongue": (0.96, 0.28, 0.34, 0),
})
rig = {"Head": V(0, .36, 1.12), "Tail1": V(0, -.68, .27), "Tail2": V(0, -1.28, .25),
       "LegFL": V(-.34, .28, .58), "LegFR": V(.34, .28, .58), "WingL": V(-.33, -.04, .62), "WingR": V(.33, -.04, .62)}

# ---------------------------------------------------------------- volumes : une seule ligne souple, du cou à la queue
core = uni(.18, Chain([(0, .24, .72), (0, .02, .52), (0, -.30, .37), (0, -.66, .28)], [.405, .385, .315, .240]),
           Chain([(0, .20, .86), (0, .34, 1.10), (0, .40, 1.30)], [.32, .245, .215]))
armF = uni(.08, ell((.335, .27, .58), (.150, .190, .200)), Chain([(.37, .27, .54), (.500, .24, .34), (.560, .32, .16)], [.150, .112, .090]))
rame = uni(.035, ell((.600, .47, .070), (.150, .225, .066), (0, 0, -16)),
           *[ell((.632 + dx, .690 - abs(dx) * .75 + dx * -.25, .056), (.066, .130, .050), (0, 0, -16 - dx * 150)) for dx in (-.125, -.005, .115)])
armF = uni(.07, armF, rame)
tail1 = Chain([(0, -.56, .30), (0, -.94, .205), (0, -1.30, .245)], [.235, .160, .112])
tail2 = Chain([(0, -1.26, .24), (0, -1.54, .32), (0, -1.74, .50), (0, -1.80, .70)], [.114, .088, .066, .048])

bouche = Sourire(1.318, 1.14, .270, 1.05, .105, .14, .82)
skull = uni(.15, ell((0, .52, 1.52), (.455, .395, .370)), ell((0, .88, 1.415), (.310, .285, .170), (6, 0, 0)), fold(ell((.265, .73, 1.360), (.170, .200, .155))),
            ell((0, .82, 1.260), (.270, .265, .120), (-4, 0, 0)))
EYE = (.232, .785, 1.580), (.42, .90, .12), .178
skull = cut(skull, fold(ell(EYE[0], .182)), .03)
plein = skull
skull = cut(skull, bouche.vol, .026)

body, L, whole = joints(core, {"LegF": fold(armF), "Tail1": tail1, "Head": plein}, {"LegF": .10, "Tail1": .06, "Head": .11})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)          # peau continue d'un bout à l'autre de la queue
DEEP = (.42, .26, .46)


def skin(P, N):
    return mix(W1, DEEP, .95 * step(N[:, 2], -.05, .9) * step(P[:, 1], .55, .10))


def head_skin(P, N):
    return mix(W1, DEEP, np.clip(.95 * step(-P[:, 1] + .5 * P[:, 2], .15, .62), 0, 1))


def tail_skin(P, N):
    return mix(skin(P, N), mix(W1, DEEP, np.clip(.95 * step(N[:, 2], -.05, .9) + .4 * step(-P[:, 1], 1.4, 1.8), 0, 1)), step(core(P), .0, .16))


# ---------------------------------------------------------------- corps, ventre écume
line = Chain([(0, .66, 1.18), (0, .68, .96), (0, .66, .70), (0, .52, .36), (0, .16, .12), (0, -.30, .06)], [.18, .265, .325, .335, .28, .04])
_, dos = split(body, line, .014)
membres = S(lambda P: np.minimum(fold(armF)(P), np.minimum(tail1(P), plein(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (membres(P) < -.07)
put("Body_Skin", geo(dos, 2100, .0135, gone, True, whole), skin)
put("Body_Belly", plastron(body, line, (-.04, .92), -26, 110, 7, amp=.018, xmax=.46, far=1.2), lambda P, N: mix((.50, .80, .96), W1, step(P[:, 2], .20, .80)))


def voile(part, pts, w, root, cutoff=None, n=(1, 0, 0), k=.42, tris=170, mat2=None, deg=(.50, .42, .62)):
    """Petite voile effilée, plantée dans root ; deux tons si cutoff."""
    c = Chain(pts, w, (n, k))
    pt = lambda P, N: mix(deg, W1, step(root(P), .0, .16))
    if cutoff is None:
        return put(part, geo(c, tris, .011, lambda P: root(P) < -.03), pt)


# crête du dos : trois voiles qui diminuent
for y, z, h, w in ((-.02, .90, .26, .100), (-.27, .69, .21, .084), (-.50, .54, .165, .068)):
    voile("Body_Fin", [(0, y, z - .05), (0, y - h * .35, z + h * .50), (0, y - h * .95, z + h * .80), (0, y - h * 1.6, z + h * .72)], [w, w, w * .55, .006], core)
voile("Tail1_Fin", [(0, -.86, .345), (0, -.92, .43), (0, -1.03, .47), (0, -1.13, .45)], [.052, .052, .030, .006], tail1, tris=120)
# perles lumineuses du flanc, en taille dégradée
for y, z, r in ((.02, .60, .044), (-.14, .515, .036), (-.275, .445, .029), (-.385, .395, .022)):
    p = V(*project(core, np.array([[.42, y, z]], np.float32), 10, .2)[0].tolist())
    twin("Body_Glow", geo(both_in(grow(core, .010), ell(p, r), .010), 70, .0085, lambda P: core(P) < -.004))

# ---------------------------------------------------------------- palettes
s = right(L["LegF"])
low, up = split(s, S(lambda P: P[:, 2] - .205 - .30 * (P[:, 1] - .30), -BIG, BIG), .012, .004)
pair("LegF", "Skin", geo(up, 700, .0125, lambda P: (core(P) < -.07) | (s(P) < -.012), skin=whole), skin)
pair("LegF", "Fin", geo(low, 1000, .0110, lambda P: s(P) < -.04), lambda P, N: mix((.38, .62, .85), W1, step(P[:, 1], .30, .68)))

# ---------------------------------------------------------------- nageoires de raie : planche fine, cintrée, bord de fuite en vague
O = V(.24, -.05, .55)
U, C_ = V(1.15, -.24, .66), V(-.10, -.80, .45)
NRM = U.cross(C_)
NRM = NRM if NRM.z > 0 else -NRM
pl = Plan(O, U, NRM)
sv = 1 if pl.uv([O + C_])[0][1] > 0 else -1          # +v = vers l'arrière
bord = np.array([(-.10, -.27), (.12, -.30), (.36, -.31), (.62, -.27), (.90, -.17), (1.16, .03), (1.36, .30)])      # attaque
fuite = np.array([(1.36, .30), (1.12, .225), (.89, .235), (.70, .245), (.53, .305), (.34, .315), (.14, .36), (-.10, .33)])
con = np.vstack([cat(bord, np.linspace(0, 1, 26)), cat(fuite, np.linspace(0, 1, 34))[1:]])
con[:, 1] *= sv
CONT = [tuple(p) for p in con]
nappe = lambda q: .02 * np.maximum(q[:, 0], 0) ** 2 - .35 * (q[:, 1] * sv) ** 2


def fins(P):
    q = pl.uv(P)
    e = poly2(q[:, :2], CONT) + .010
    h = .012 + .040 * step(-e, .0, .20) * (1 - .55 * step(q[:, 0], .3, 1.1))
    return (smax(np.abs(q[:, 2] - nappe(q)) * .92 - h, e, .016)).astype(np.float32)


P0 = np.array([pl.o + np.array([u, v, w]) @ pl.M for u, v in CONT for w in (-.12, .25)])
aile = S(fins, P0.min(0) - .03, P0.max(0) + .03)
reg = lambda f: S(lambda P: f(pl.uv(P)), aile.lo, aile.hi)
OC = (.56, .0)
bout = reg(lambda q: .92 + .30 * (q[:, 1] * sv - .1) - q[:, 0])
rond = lambda r: reg(lambda q: np.sqrt(((q[:, 0] - OC[0]) / 1.12) ** 2 + (q[:, 1] * sv - OC[1]) ** 2) - r)
pointe, reste = split(aile, bout, .010)
anneau, reste = split(reste, rond(.150), .010, .003)
coeur, anneau = split(anneau, rond(.088), .010, .003)
ru = lambda P: (pl.uv(P)[:, 0])
gorge = lambda P: core(P) < -.05
pair("Wing", "Skin", geo(reste, 1500, .0120, gorge), lambda P, N: mix(DEEP, W1, step(ru(P), .02, .50)))
pair("Wing", "Fin", geo(pointe, 560, .0115), lambda P, N: mix((.45, .72, .90), W1, step(ru(P), .78, 1.05)))
pair("Wing", "Shade", geo(anneau, 380, .0110))
pair("Wing", "Glow", geo(coeur, 200, .0110))

# ---------------------------------------------------------------- queue, double voile
put("Tail1_Skin", geo(L["Tail1"], 700, .0130, lambda P: core(P) < -.07, True, queue), tail_skin)
put("Tail2_Skin", geo(tail2, 480, .0115, None, True, queue), tail_skin)
f1 = Chain([(.0, -1.80, .66), (.14, -1.86, .82), (.33, -1.97, .97), (.56, -2.10, 1.03)], [.050, .115, .098, .007], (V(-.15, .72, .68), .30))
b1, b2 = split(f1, S(lambda P: (.62 - f1.param(P)) * .5, -BIG, BIG), .008)
twin("Tail2_Shade", geo(b2, 240, .0110, lambda P: tail2(P) < -.02), lambda P, N: mix((.55, .60, .70), W1, step(P[:, 0], .02, .20)))
twin("Tail2_Fin", geo(b1, 170, .0105), lambda P, N: mix((.55, .80, .95), W1, step(P[:, 0], .28, .48)))

# ---------------------------------------------------------------- tête ronde, regard levé, sourire entrouvert
hp = L["Head"]
tete = cut(hp, bouche.vol, .026)
menton, haut = split(tete, ell((0, .90, 1.160), (.330, .340, .170)), .012, .004)
cache = lambda P: (core(P) < -.07) | (plein(P) < -.085)
put("Head_Skin", geo(haut, 3900, .0110, cache, True, S(lambda P: np.where(P[:, 2] > 1.34, 9, whole(P)), whole.lo, whole.hi)), head_skin)
put("Head_Belly", geo(menton, 760, .0105, cache, True), lambda P, N: mix((.52, .78, .95), W1, step(P[:, 2], 1.08, 1.20)))
fond = both_in(grow(bouche.vol, .012), grow(plein, -.045), .01)
put("Head_Mouth", geo(fond, 380, .0110, lambda P: P[:, 1] < .76, True))
langue = both_in(uni(.02, *[ell((sx * .045, .93, 1.215), (.095, .15, .050), (-8, 0, 0)) for sx in (-1, 1)]), both_in(grow(bouche.vol, .004), grow(plein, -.014), .01), .02)
put("Head_Tongue", geo(langue, 220, .0095, lambda P: plein(P) < -.065, True))
narine("Head_Pupil", skull, (.088, 1.150, 1.485), (.021, .030, .014))
eyes7(*EYE, look=(.03, .16), iris=.70, pupil=.40, upper=.62, tilt=-10, bow=-.16, lidmat="Shade",
      lidpaint=lambda P, N: mix((.55, .55, .70), W1, step(P[:, 2], 1.80, 1.68)))
# oreilles-voiles à deux tons
or1 = Chain([(.38, .48, 1.50), (.57, .36, 1.545), (.78, .16, 1.60), (.94, -.04, 1.72)], [.070, .125, .092, .007], (V(.18, .62, .76), .30))
b1, b2 = split(or1, S(lambda P: (.56 - or1.param(P)) * .6, -BIG, BIG), .008)
twin("Head_Skin", geo(b2, 260, .0110, lambda P: plein(P) < -.03), lambda P, N: mix(DEEP, W1, step(P[:, 0], .40, .60)))
twin("Head_Fin", geo(b1, 200, .0105), lambda P, N: mix((.50, .78, .95), W1, step(P[:, 0], .58, .80)))
# cornes de nacre, fines et cintrées
corne = Chain([(.175, .44, 1.80), (.255, .30, 1.96), (.285, .10, 2.06), (.255, -.08, 2.19)], [.080, .066, .043, .003])
twin("Head_Horn", geo(corne, 300, .0110, lambda P: plein(P) < -.04), lambda P, N: mix((.45, .62, .85), W1, step(corne.param(P), .10, .55)))
# perles du front
for x, y, z, r in ((0, .74, 1.90, .036), (.085, .66, 1.92, .027), (.150, .55, 1.92, .020)):
    p = V(*project(plein, np.array([[x, y, z]], np.float32), 10, .2)[0].tolist())
    g = geo(both_in(grow(plein, .010), ell(p, r), .010), 64, .0080, lambda P: plein(P) < -.004)
    put("Head_Glow", g) if x == 0 else twin("Head_Glow", g)

finish_s7("Aquafin_S7", "Aquafin", out, rig, {"Shine": "Neon", "Glow": "Neon"}, dark=(.32, .34, .56))
print("[dragon] Aquafin_S7 ok")
