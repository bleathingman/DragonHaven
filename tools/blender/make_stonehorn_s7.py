# Dragon Haven : Stonehorn S7 « le gardien des collines » (design original, finition S7).
# Caractère : bourru au grand cœur, menton haut. Mufle court et massif, encolure de dragon dressée, pattes en
# piliers (plus de bras arqués), cornes couchées vers l'arrière.
# Signature : un dos en dalles de roche arrondies qui se chevauchent, de la nuque à la queue, chacune portant un
# éclat d'ambre ; massue de roche au bout de la queue.
# Pièces : groupes habituels (Body, Head, LegFL/FR/BL/BR, Tail1, Tail2 ; pas d'ailes). Matières : Skin (brun
#   terre), Shade (paupières), Belly (sable), Plates (roche brune), Light (grès), Horn, Crystal (ambre), White, Eye,
#   Rim (cerne de l'iris), Pupil, Shine, Mouth.
# Articulations : exactement celles de la S5 et de la S6.
# Usage : blender --background --factory-startup --python make_stonehorn_s7.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s7 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.365, 0.150, 0.060, 0), "Shade": (0.20, 0.066, 0.028, 0), "Belly": (1.0, 0.72, 0.38, 0),
    "Plates": (0.150, 0.075, 0.048, 0), "Light": (0.72, 0.43, 0.205, 0), "Horn": (0.98, 0.82, 0.56, 0),
    "Crystal": (1.0, 0.50, 0.015, 0), "White": (1.0, 1.0, 0.98, 0), "Eye": (1.0, 0.56, 0.02, 0), "Rim": (0.10, 0.030, 0.008, 0),
    "Pupil": (0.012, 0.006, 0.004, 0), "Shine": (1, 1, 1, 1.0), "Mouth": (0.070, 0.012, 0.010, 0),
})
rig = {"Head": V(0, .54, 1.16), "Tail1": V(0, -.72, .62), "Tail2": V(0, -1.20, .46),
       "LegFL": V(-.46, .24, .94), "LegFR": V(.46, .24, .94), "LegBL": V(-.33, -.50, .58), "LegBR": V(.33, -.50, .58)}

# ---------------------------------------------------------------- volumes
core = uni(.18, Chain([(0, .26, .93), (0, .0, .83), (0, -.30, .74), (0, -.58, .69)], [.455, .425, .365, .315]),
           Chain([(0, .26, 1.06), (0, .50, 1.27), (0, .62, 1.50)], [.37, .285, .25]))
TF, TB = (-.128, 0, .128), (-.108, 0, .108)
armF = patte(ell((.475, .23, .90), (.195, .245, .275)), [(.50, .23, .82), (.545, .20, .56), (.550, .24, .32), (.550, .28, .16)], [.190, .158, .150, .155],
             ((.550, .370, .115), (.185, .205, .115)), TF, (.076, .110, .086), .530)
legB = patte(ell((.345, -.50, .55), (.190, .255, .245)), [(.375, -.48, .46), (.420, -.60, .29), (.420, -.55, .14)], [.170, .128, .122],
             ((.420, -.45, .092), (.148, .180, .092)), TB, (.063, .096, .072), -.310)
tail1 = Chain([(0, -.58, .69), (0, -.90, .53), (0, -1.24, .455)], [.265, .205, .155])
tail2 = Chain([(0, -1.18, .46), (0, -1.45, .46), (0, -1.70, .58), (0, -1.82, .74)], [.152, .126, .112, .10])

skull = uni(.15, ell((0, .76, 1.62), (.425, .375, .345)), Chain([(0, .98, 1.520), (0, 1.14, 1.505), (0, 1.22, 1.500)], [.275, .268, .245]),
            ell((0, 1.10, 1.350), (.285, .285, .150)), fold(ell((.255, .92, 1.430), (.165, .225, .170))))
skull = uni(.05, skull, fold(ell((.112, 1.400, 1.590), (.088, .076, .064))))
EYE = (.222, 1.055, 1.735), (.38, .91, .08), .164
skull = cut(skull, fold(ell(EYE[0], .168)), .03)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Head": skull}, {"LegF": .12, "LegB": .11, "Tail1": .06, "Head": .12})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)          # peau continue d'un bout à l'autre de la queue

DEEP = (.42, .30, .30)


def skin(P, N):
    return mix(W1, DEEP, .9 * step(N[:, 2], -.1, .95) * step(P[:, 2], .60, 1.10))


def head_skin(P, N):
    return mix(W1, DEEP, np.clip(.8 * step(-P[:, 1], -.80, -.35), 0, 1))


def tail_skin(P, N):
    return mix(skin(P, N), mix(W1, DEEP, np.clip(.8 * step(N[:, 2], .0, .95) + .4 * step(-P[:, 1], 1.2, 1.8), 0, 1)), step(core(P), .0, .16))


# ---------------------------------------------------------------- corps, plastron
line = Chain([(0, .90, 1.42), (0, .88, 1.16), (0, .78, .86), (0, .54, .56), (0, .10, .37), (0, -.30, .37)], [.24, .31, .365, .365, .30, .05])
_, dos = split(body, line, .014)
membres = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), skull(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (membres(P) < -.07)
put("Body_Skin", geo(dos, 1800, .0140, gone, True, whole), skin)
put("Body_Belly", plastron(body, line, (.02, 1.12), -28, 116, 7, amp=.028, xmax=.52, far=1.3), lambda P, N: mix((.84, .56, .42), W1, step(P[:, 2], .45, .95)))


# ---------------------------------------------------------------- dalles du dos : bord arrière relevé, elles se chevauchent
def eclat(part, surf, p, d, h, r, tris=70):
    """Éclat d'ambre : corne courte et ronde, base sombre."""
    p, d = Vector(p), Vector(d).normalized()
    put(part, geo(Chain([p - d * .03, p + d * h * .5, p + d * h + V(0, -h * .30, 0)], [r, r * .82, .004]), tris, .0105, lambda P: surf(P) < -.02),
        lambda P, N: mix((.86, .42, .20), W1, step(surf(P), .0, h * .7)))


def dalle(group, base, y, z, rx, ry, tilt, t0, t1, tri=(400, 290), crystal=None):
    """Dalle (roche brune) et son cœur de grès, moulés sur base ; t0, t1 : épaisseur à l'avant et à l'arrière."""
    a = math.radians(tilt)
    fw, up = A(0, math.cos(a), math.sin(a)), A(0, -math.sin(a), math.cos(a))
    c = A(0, y, z)
    lift = lambda P: t0 + (t1 - t0) * step(-((P - c) @ fw) / ry, -1, 1)
    d1 = slab(base, c, (rx, ry, ry * 1.15), (tilt, 0, 0), lift, .045)
    d2 = slab(d1, c - fw * ry * .06, (rx * .74, ry * .72, ry * 1.2), (tilt, 0, 0), .016, .022)
    cache = lambda P: base(P) < -.02
    put(group + "_Plates", geo(d1, tri[0], .0130, cache, True), lambda P, N: mix((.62, .55, .55), W1, step((P - c) @ fw / ry, .9, .1)))
    put(group + "_Light", geo(d2, tri[1], .0120, lambda P: d1(P) < -.012, True), lambda P, N: mix((.74, .62, .54), W1, step((P - c) @ fw / ry, .75, -.2)))
    if crystal:
        p = Vector(project(d2, np.array([c - fw * ry * .22 + up * .3], np.float32), 12, .3)[0].tolist())
        eclat(group + "_Crystal", d2, p, V(*(up * .80 - fw * .60).tolist()), crystal[0], crystal[1])


for y, z, rx, ry, tilt, t1, cr in ((.23, 1.42, .235, .185, 40, .070, (.120, .044)), (.05, 1.24, .330, .215, 26, .090, (.150, .055)), (-.20, 1.13, .345, .225, 17, .095, (.160, .058)),
                                   (-.46, 1.04, .300, .210, 15, .085, (.140, .052)), (-.70, .92, .235, .170, 30, .065, (.115, .044))):
    dalle("Body", core, y, z, rx, ry, tilt, .020, t1, crystal=cr)
for y, z, rx, ry, tilt, t1, cr in ((-.93, .73, .165, .125, 22, .050, (.085, .036)), (-1.12, .64, .125, .100, 12, .040, (.070, .030))):
    dalle("Tail1", tail1, y, z, rx, ry, tilt, .014, t1, (270, 180), cr)

# ---------------------------------------------------------------- pattes en piliers, épaulières
for g, s, tri in (("LegF", L["LegF"], 1150), ("LegB", L["LegB"], 860)):
    s = right(s)
    pair(g, "Skin", geo(s, tri, .0130, lambda P: core(P) < -.08, skin=whole),
         lambda P, N: skin(P, N) * mix((.72, .62, .60), W1, step(P[:, 2], .0, .30)))
claws("LegF", "Horn", .550, TF, .530 + .060, .058, .135, .112, 62, (.66, .44, .30))
claws("LegB", "Horn", .420, TB, -.310 + .052, .046, .120, .095, 62, (.66, .44, .30))
ep = slab(armF, (.62, .21, 1.03), (.235, .235, .200), (0, 38, 0), .040, .045)
co = slab(ep, (.645, .21, 1.06), (.170, .170, .170), (0, 38, 0), .016, .022)
pair("LegF", "Plates", geo(ep, 400, .0130, lambda P: armF(P) < -.02), lambda P, N: mix((.62, .55, .55), W1, step(P[:, 2], .86, 1.02)))
pair("LegF", "Light", geo(co, 270, .0120, lambda P: ep(P) < -.012), lambda P, N: mix((.76, .64, .55), W1, step(P[:, 2], .94, 1.08)))
q = Vector(project(co, np.array([[.80, .20, 1.22]], np.float32), 12, .3)[0].tolist())
pair("LegF", "Crystal", geo(Chain([q - V(.02, 0, .02), q + V(.045, -.01, .055), q + V(.075, -.05, .115)], [.050, .040, .004]), 70, .0105, lambda P: co(P) < -.02),
     lambda P, N: mix((.86, .42, .20), W1, step(co(P), .0, .08)))

# ---------------------------------------------------------------- queue et massue
put("Tail1_Skin", geo(L["Tail1"], 640, .0140, lambda P: core(P) < -.08, True, queue), tail_skin)
put("Tail2_Skin", geo(tail2, 460, .0130, None, True, queue), tail_skin)
masse = uni(.06, ell((0, -1.88, .80), (.205, .205, .185), (-30, 0, 0)), fold(ell((.120, -1.86, .76), (.130, .150, .130))))
put("Tail2_Plates", geo(masse, 520, .0135, None, True), lambda P, N: mix((.60, .52, .52), W1, step(P[:, 2], .62, .84)))
cap = slab(masse, (0, -1.90, .96), (.165, .165, .140), (-20, 0, 0), .018, .024)
put("Tail2_Light", geo(cap, 230, .0120, lambda P: masse(P) < -.012, True), lambda P, N: mix((.78, .66, .56), W1, step(P[:, 2], .90, 1.0)))
for x, y, z, d, h, r in ((0, -1.93, 1.0, (0, -.25, 1), .150, .054), (.165, -1.90, .86, (1, -.2, .55), .110, .044), (-.165, -1.90, .86, (-1, -.2, .55), .110, .044), (0, -2.07, .84, (0, -1, .35), .120, .046)):
    p = V(*project(masse, np.array([[x, y, z]], np.float32), 8, .2)[0].tolist())
    eclat("Tail2_Crystal", masse, p, d, h, r)

# ---------------------------------------------------------------- tête : mufle massif, moue bourrue, deux défenses
hp = L["Head"]
zm = lambda P: 1.388 + .16 * (1.40 - P[:, 1]) * .55 + .28 * P[:, 0] ** 2 - 2.6 * np.maximum(np.abs(P[:, 0]) - .20, 0) ** 2
machoire = S(lambda P: smax((P[:, 2] - zm(P)) * .97, .80 - P[:, 1] + .9 * np.maximum(1.42 - P[:, 2], 0), .06), (-.40, .55, 1.12), (.40, 1.5, 1.50))
bas, haut = split(hp, machoire, .022, .006)
cache = lambda P: (core(P) < -.08) | (skull(P) < -.05)
put("Head_Skin", geo(haut, 3200, .0115, cache, True, S(lambda P: np.where(P[:, 2] > 1.44, 9, whole(P)), whole.lo, whole.hi)), head_skin)
put("Head_Light", geo(bas, 900, .0110, cache, True), lambda P, N: mix((.74, .60, .52), W1, step(P[:, 2], 1.20, 1.34)))
trait = S(lambda P: smax(np.abs(P[:, 2] - zm(P)) - .012, np.maximum(skull(P) + .012, .90 - P[:, 1]), .004), (-.36, .86, 1.36), (.36, 1.5, 1.50))
put("Head_Mouth", geo(trait, 360, .0085, lambda P: skull(P) < -.045, True))
narine("Head_Mouth", skull, (.118, 1.462, 1.600), (.034, .034, .024), (0, 0, -20))
for x in (.205,):
    q = hug(skull, [(x, 1.33, 1.405)], .004)[0]
    twin("Head_White", geo(Chain([q + V(0, -.02, -.030), q + V(.010, .012, .030), q + V(.004, .004, .092)], [.036, .034, .003]), 120, .0075))
eyes7(*EYE, look=(.08, .02), iris=.68, pupil=.36, upper=.46, tilt=15, bow=.06, lidmat="Shade")
# arcades : une barre de roche par œil, bord net
arc = Chain(hug(skull, [(.055, 1.215, 1.800), (.190, 1.150, 1.900), (.350, .960, 1.890), (.420, .800, 1.840)], [.018, .026, .024, .010]), [.040, .070, .062, .012], (V(.30, .70, .65), .72))
twin("Head_Plates", geo(arc, 330, .0110, lambda P: skull(P) < -.03), lambda P, N: mix((.66, .58, .58), W1, step(N[:, 2], -.5, .4)))
# corne du nez : courte, tout à l'avant, sous la ligne du regard
nz = Vector(project(skull, np.array([[0, 1.43, 1.70]], np.float32), 10, .2)[0].tolist())
corne = Chain([nz + V(0, -.02, -.03), nz + V(0, .035, .035), nz + V(0, .045, .092)], [.054, .043, .003])
put("Head_Horn", geo(corne, 210, .0095, lambda P: skull(P) < -.03, True), lambda P, N: mix((.62, .40, .26), W1, step(skull(P), .0, .07)))
# grandes cornes : ivoire, base brûlée, pointe d'ambre
horn = Chain([(.235, .72, 1.86), (.350, .50, 2.03), (.400, .22, 2.12), (.345, -.02, 2.30)], [.118, .100, .064, .003])
tip, base = split(horn, S(lambda P: (.72 - horn.param(P)) * .5, -BIG, BIG), .008)
twin("Head_Horn", geo(base, 330, .0120, lambda P: skull(P) < -.04), lambda P, N: mix((.52, .32, .20), W1, step(horn.param(P), .08, .55)))
twin("Head_Crystal", geo(tip, 150, .0100), lambda P, N: mix((.95, .62, .40), W1, step(horn.param(P), .72, .92)))
# épines de joue, deux tailles
for p, k in (((.375, .80, 1.50), 1.0), ((.350, .72, 1.36), .72)):
    p = V(*p)
    twin("Head_Horn", geo(Chain([p, p + V(.110, -.12, .01) * k, p + V(.180, -.29, .07) * k], [.062 * k, .050 * k, .003]), 100, .0100, lambda P: skull(P) < -.03),
         lambda P, N: mix((.60, .38, .25), W1, step(skull(P), .0, .10)))

finish_s7("Stonehorn_S7", "Stonehorn", out, rig, {"Shine": "Neon"}, dark=(.45, .34, .34))
print("[dragon] Stonehorn_S7 ok")
