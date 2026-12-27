# Dragon Haven : Voltwing S8 « l'arc vif » (Électrique, design original).
# Caractère : nerveux, rapide, sûr de lui. Athlète élancé : poitrail profond, taille fine, hautes pattes, long cou
# en S, tête en coin.
# Signature : deux paires de cornes brisées en éclair, une selle indigo posée en ruban à dents de foudre, des
# éclairs sur les muscles, une queue en fourche à trois pointes gardant une perle de courant.
# Visage : museau de dragon long et fin à bout arrondi, narines en relief, lèvre qui remonte vers la joue,
# mâchoire or, petites dents discrètes (pas de bec).
# Ailes : longues et étroites, quatre doigts fins, membrane indigo à ourlet d'or, une pointe par doigt.
# Pièces : <Groupe>_<Matière>, groupes Body Head Tail1 Tail2 LegFL LegFR LegBL LegBR WingL WingR WingL2 WingR2.
# Matières : Skin (jaune or), Plates (indigo), Shade (paupières), Belly (crème), Horn (or clair), Claw,
#   Membrane, Hem, Glow (Neon, petites perles), White, Eye, Rim, Pupil, Shine (Neon), Mouth.
# Usage : blender -b --factory-startup -P make_voltwing_s8.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s8 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.97, 0.56, 0.006, 0), "Plates": (0.022, 0.028, 0.135, 0), "Shade": (0.030, 0.030, 0.150, 0),
    "Belly": (1.0, 0.84, 0.36, 0), "Horn": (1.0, 0.76, 0.10, 0), "Claw": (0.95, 0.90, 0.74, 0),
    "Membrane": (0.030, 0.095, 0.400, 0), "Hem": (1.0, 0.52, 0.004, 0), "Glow": (0.16, 0.86, 1.0, 1.4),
    "White": (1.0, 1.0, 1.0, 0), "Eye": (0.004, 0.55, 0.85, 0), "Rim": (0.004, 0.020, 0.075, 0),
    "Pupil": (0.002, 0.003, 0.012, 0), "Shine": (1, 1, 1, 1.0), "Mouth": (0.030, 0.008, 0.030, 0),
})
rig = {"Head": V(0, .60, 1.64), "Tail1": V(0, -.58, .97), "Tail2": V(0, -1.30, .77),
       "LegFL": V(-.29, .23, .94), "LegFR": V(.29, .23, .94), "LegBL": V(-.25, -.45, .91), "LegBR": V(.25, -.45, .91)}

# ---------------------------------------------------------------- volumes
core = uni(.13, Chain([(0, .24, 1.01), (0, .06, .99), (0, -.15, .965), (0, -.34, .96), (0, -.52, .95)], [.325, .272, .212, .235, .235]),
           Chain([(0, .24, 1.08), (0, .46, 1.26), (0, .57, 1.48), (0, .63, 1.68)], [.262, .180, .142, .140]))
core = uni(.09, core, fold(ell((.175, .06, 1.205), (.135, .200, .130))))          # muscles de l'aile
TF, TB = (-.086, 0, .086), (-.082, 0, .082)
armF = patte(ell((.280, .235, .93), (.135, .185, .235), (-12, 0, 0)), [(.295, .235, .87), (.345, .165, .57), (.335, .245, .29), (.330, .295, .12)], [.128, .085, .068, .076],
             ((.330, .345, .074), (.100, .138, .074)), TF, (.046, .088, .050), .475, .035)
thigh = uni(.05, ell((.245, -.45, .855), (.140, .220, .250), (22, 0, 0)), Chain([(.26, -.40, .77), (.325, -.27, .53)], [.132, .068]))
legB = patte(thigh, [(.325, -.27, .53), (.350, -.55, .31), (.345, -.52, .19), (.345, -.45, .09)], [.068, .058, .056, .062],
             ((.345, -.405, .066), (.098, .138, .066)), TB, (.044, .085, .048), -.275, .03)
tail1 = Chain([(0, -.50, .97), (0, -.92, .83), (0, -1.33, .765)], [.205, .122, .082])
tail2 = Chain([(0, -1.28, .767), (0, -1.66, .845), (0, -1.88, 1.07), (0, -1.94, 1.30)], [.083, .062, .046, .036])

skull = uni(.11, ell((0, .735, 1.775), (.228, .235, .205)), Chain([(0, .86, 1.765), (0, 1.08, 1.728), (0, 1.285, 1.710)], [.160, .100, .074]),
            ell((0, 1.00, 1.662), (.112, .290, .066), (-7, 0, 0)), fold(ell((.152, .790, 1.672), (.092, .165, .100), (0, 0, -20))))
skull = uni(.028, skull, fold(ell((.042, 1.300, 1.768), (.030, .044, .025))))          # narines en relief
ER, EN = .112, Vector((.66, .74, .08)).normalized()
EC = surf_pt(skull, (.165, .955, 1.812)) - EN * ER * .48
EYE = tuple(EC), tuple(EN), ER
skull = cut(skull, fold(ell(EYE[0], ER + .004)), .025)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Head": skull}, {"LegF": .09, "LegB": .09, "Tail1": .06, "Head": .08})
SOLIDS += [whole, tail2]
queue = uni(.025, whole, tail2)
DEEP = (.92, .52, .22)


def skin(P, N):
    return mix(W1, DEEP, .8 * step(-N[:, 2], -.3, .9))


def navy(P, N):
    return mix(W1, (1.9, 2.1, 1.7), step(N[:, 2], .35, 1.0))


tri = lambda t: np.abs((t % 1.0) - .5) * 2


def eclairs(larg, ampl, n):
    """Demi-largeur à dents franches le long d'un ruban."""
    return lambda t: larg * (1 + ampl * (tri(t * n) - .5)) * min(1, .35 + t * 5) * min(1, .45 + (1 - t) * 5)


# ---------------------------------------------------------------- corps et plastron
line = Chain([(0, .76, 1.66), (0, .71, 1.40), (0, .66, 1.12), (0, .48, .82), (0, .16, .66), (0, -.20, .71), (0, -.40, .74)], [.115, .175, .235, .265, .205, .110, .04])
_, dos = split(body, sous_plastron(line, (-.02, 1.10), 112), .012)
membres = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), skull(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.045) | (membres(P) < -.06)
put("Body_Skin", geo(dos, 1800, .0125, gone, True, whole), skin)
OBST.setdefault("Body", []).append(core)
put("Body_Belly", plastron(body, line, (-.02, 1.10), -38, 112, 8, amp=.018, xmax=.34, far=1.2), lambda P, N: mix((.93, .68, .42), W1, step(P[:, 2], .72, 1.25)))
selle_pts = [(0, .50, 1.80), (0, .40, 1.62), (0, .26, 1.42), (0, .06, 1.32), (0, -.18, 1.24), (0, -.40, 1.28), (0, -.58, 1.22)]
put("Body_Plates", ruban(whole, selle_pts, eclairs(.125, .85, 6), lift=.010, nv=5, pas=.022), navy)

# ---------------------------------------------------------------- pattes : chaussettes indigo en dents de foudre
for g, s_, z, tri_n in (("LegF", L["LegF"], .43, 620), ("LegB", L["LegB"], .245, 600)):
    s_ = right(s_)
    sock = S(lambda P, z=z: P[:, 2] - z, -BIG, BIG)
    low, up = split(s_, sock, .006, .004)
    GP(g, "Skin", up, int(tri_n * .62), .0105, skin, lambda P, s_=s_: (core(P) < -.07) | (s_(P) < -.03), whole)
    GP(g, "Plates", low, int(tri_n * .60), .0095, navy, lambda P, s_=s_: s_(P) < -.035)
    poser(g + "_Plates", manchette(s_, z, .030, lift=.012, dent=(.085 if g == "LegF" else .06), ndent=6, lo=(.05, -1.0), hi=(.75, .8), n=48), navy)
for g, x, toes, y, r, l, z in (("LegF", .330, TF, .525, .034, .110, .066), ("LegB", .345, TB, -.228, .033, .100, .062)):
    for dx in toes:
        b = y - abs(dx) * .45
        c = Chain([(x + dx, b - .02, z), (x + dx * 1.08, b + l * .50, z * .95), (x + dx * 1.16, b + l, .012)], [r, r * .70, .0035], n=10)
        GP(g, "Claw", c, 46, .0075, along(c, (.75, .62, .40), (1, 1, 1), .1, .8))

# éclairs de l'épaule et de la cuisse : marques à pointes franches, à fleur de peau
for g, base_, pts in (("LegF", right(L["LegF"]), [(.44, .36, 1.10), (.45, .20, .96), (.45, .30, .92), (.42, .17, .66)]),
                      ("LegB", right(L["LegB"]), [(.42, -.30, 1.02), (.43, -.50, .89), (.43, -.39, .85), (.42, -.50, .58)])):
    band = ruban(base_, pts, lambda t: float(np.interp(t, [0, .3, .62, .8, 1], [.010, .050, .044, .030, .002])), lift=.008, nv=3, pas=.03)
    poser(g + "_Plates", band, navy)

# ---------------------------------------------------------------- queue et fourche
tl = L["Tail1"]
put("Tail1_Skin", geo(tl, 520, .0105, lambda P: core(P) < -.06, True, queue), skin)
put("Tail1_Plates", ruban(queue, [(0, -.55, 1.18), (0, -.92, .96), (0, -1.33, .86)], eclairs(.085, .9, 4), lift=.009, nv=3, pas=.025), navy)
OBST.setdefault("Tail1", []).append(tail1)
G("Tail2_Skin", tail2, 360, .0095, lambda P, N: mix(W1, (.60, .40, .20), step(P[:, 2], .95, 1.30)), None, True, queue)
fk = V(0, -1.94, 1.29)
for pts, radii in (([fk + V(0, .0, -.03), fk + V(0, -.03, .17), fk + V(0, .06, .22), fk + V(0, -.03, .46)], [.048, .040, .036, .003]),):
    c = kink(pts, radii, .012)
    G("Tail2_Horn", c, 200, .0075, lambda P, N: mix((.85, .60, .25), (1.0, 1.1, 1.6), step(P[:, 2], 1.45, 1.72)), None, True)
c = kink([fk + V(.010, .0, -.02), fk + V(.145, -.03, .09), fk + V(.130, -.02, .17), fk + V(.200, -.07, .33)], [.042, .033, .029, .003], .010)
GT("Tail2_Horn", c, 180, .0075, lambda P, N: mix((.85, .60, .25), (1.0, 1.1, 1.6), step(P[:, 2], 1.40, 1.62)))
G("Tail2_Glow", ell((0, -1.905, 1.455), (.042, .042, .056)), 90, .0085, flat_paint((1, 1, 1)))
G("Tail2_Plates", ell((0, -1.945, 1.285), (.060, .068, .052)), 90, .0085, navy)

# ---------------------------------------------------------------- crête : lames couchées et perles de courant
for y, k, part, base_s in ((.20, .80, "Body", core), (-.02, .95, "Body", core), (-.25, .90, "Body", core), (-.48, .85, "Body", core),
                           (-.76, .72, "Tail1", tail1), (-1.04, .58, "Tail1", tail1)):
    p = V(0, y, top_z(base_s, 0, y) - .015)
    c = Chain([p + V(0, .045, -.01) * k, p + V(0, -.045, .085) * k, p + V(0, -.175, .125) * k], [.050 * k, .040 * k, .003], (RIGHT, .34), n=10)
    G(part + "_Horn", c, 80, .0075, along(c, (.85, .55, .15), (1.05, 1.0, .9), 0, .8))
for y, part, base_s in ((.09, "Body", core), (-.135, "Body", core), (-.365, "Body", core), (-.63, "Tail1", tail1), (-.91, "Tail1", tail1)):
    p = V(0, y, top_z(base_s, 0, y) + .006)
    G(part + "_Glow", ell(tuple(p), (.019, .034, .017)), 40, .0065, flat_paint((1, 1, 1)))

# ---------------------------------------------------------------- tête
hp = L["Head"]
zm = lambda P: 1.668 + .135 * np.maximum(1.20 - P[:, 1], 0) + .45 * P[:, 0] ** 2 - 2.6 * np.maximum(np.abs(P[:, 0]) - .13, 0) ** 2
machoire = S(lambda P: smax((P[:, 2] - zm(P)) * .97, .82 - P[:, 1] + .9 * np.maximum(1.72 - P[:, 2], 0), .04), (-.30, .55, 1.50), (.30, 1.46, 1.78))
mbas, mhaut = split(hp, machoire, .016, .004)
cache = lambda P: (core(P) < -.06) | (skull(P) < -.04)
put("Head_Skin", geo(mhaut, 2300, .0090, cache, True, S(lambda P: np.where(P[:, 2] > 1.76, 9, whole(P)), whole.lo, whole.hi)), skin)
crane = [(0, 1.21, 1.82), (0, 1.09, 1.84), (0, .95, 1.88), (0, .76, 2.00), (0, .58, 1.96), (0, .48, 1.82)]
put("Head_Plates", ruban(whole, crane, lambda t: float(np.interp(t, [0, .2, .45, .75, 1], [.010, .036, .085, .135, .120])) * (1 + .5 * (tri(t * 5) - .5) * (t > .45)),
                         lift=.010, nv=5, pas=.02), navy)
put("Head_Horn", geo(mbas, 480, .0085, cache, True), lambda P, N: mix((.82, .58, .22), (1.0, .88, .55), step(P[:, 2], 1.58, 1.68)))
OBST.setdefault("Head", []).append(skull)
trait = S(lambda P: smax(np.abs(P[:, 2] - zm(P)) - .008, np.maximum(skull(P) + .010, .90 - P[:, 1]), .003), (-.26, .86, 1.60), (.26, 1.46, 1.86))
put("Head_Mouth", geo(trait, 200, .0065, lambda P: skull(P) < -.03, True))
narine("Head_Mouth", skull, (.044, 1.340, 1.768), (.019, .024, .017), (0, 0, -30))
# quelques petites dents discrètes au bord de la lèvre
for x, y, h in ((.052, 1.265, .030), (.088, 1.165, .024)):
    q_ = hug(skull, [(x, y, float(zm(np.array([[x, y, 0]], np.float32))[0]) + .006)], .002)[0]
    c = Chain([q_ + V(0, 0, .006), q_ + V(.003, -.002, -h * .55), q_ + V(.002, -.006, -h)], [.011, .008, .002], n=8)
    GT("Head_Claw", c, 36, .0045)
eyes8(*EYE, look=(.10, .02), iris=(.68, .68), pupil=(.17, .48), upper=.34, tilt=20, bow=-.02, lower=-.70, lidmat="Shade")
# masque : une longue lame indigo part du coin avant de l'oeil et file jusqu'aux cornes
_, s_, f_, n_ = frame(EC, EN)
q = lambda x, y, z: EC + (s_ * x + f_ * y + n_ * z) * ER
for a_, b_, w, up in ((q(1.55, .50, .50), q(-2.30, 1.75, -.55), .050, .012),):
    lf = leaf(a_, b_, w, tuple((n_ + f_ * .7).normalized()), lift=.030, curl=.012, flat=.34)
    GT("Head_Plates", lf, 130, .0065, mirrored_along(lf, (1.6, 1.7, 1.5), (1.0, 1.0, 1.0), 0, 1), lambda P: skull(P) < -.025)
# cornes en éclair : grande paire et petite paire
h1_ = kink([V(.095, .735, 1.915), V(.215, .50, 2.065), V(.190, .44, 2.215), V(.300, .10, 2.355)], [.066, .052, .046, .003], .012)
GT("Head_Horn", h1_, 430, .0080, lambda P, N: mix((.80, .50, .12), (1.0, 1.25, 2.6), step(P[:, 1] * -1, -.40, -.12)), lambda P: skull(P) < -.03)
h2_ = kink([V(.160, .690, 1.800), V(.335, .485, 1.835), V(.330, .430, 1.925), V(.430, .215, 1.975)], [.048, .036, .032, .003], .010)
GT("Head_Horn", h2_, 250, .0070, lambda P, N: mix((.80, .50, .12), (1.0, 1.2, 2.2), step(P[:, 1] * -1, -.40, -.24)), lambda P: skull(P) < -.03)
# ailettes de joue, en lames
for a_, b_, w in (((.180, .74, 1.690), (.400, .44, 1.640), .070), ((.150, .76, 1.635), (.310, .50, 1.520), .050)):
    lf = leaf(a_, b_, w, (.80, .35, .48), curl=.01, flat=.22)
    GT("Head_Plates", lf, 110, .0070, mirrored_along(lf, (1.0, 1.0, 1.0), (2.4, 2.6, 2.0), .2, 1))
g_ = V(0, .905, top_z(skull, 0, .905) + .012)
G("Head_Glow", ell(tuple(g_), (.024, .048, .018), (-18, 0, 0)), 60, .0060, flat_paint((1, 1, 1)), None, True)

# ---------------------------------------------------------------- ailes rapides
wg = Wing8((.230, .06, 1.305), 17, 17, elbow=(.245, -.120), wrist=(.480, .130),
           tips=[(1.000, -.005), (1.025, -.150), (.855, -.215), (.690, -.228)], attach=(.03, -.232))
rig["WingL"], rig["WingR"] = V(-wg.S.x, wg.S.y, wg.S.z), wg.S.copy()
rig["WingL2"], rig["WingR2"] = V(-wg.W.x, wg.W.y, wg.W.z), wg.W.copy()


def nappe(P, N):
    d = np.linalg.norm(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1) - A(*wg.W), axis=1)
    return mix((.40, .36, .52), (1.45, 1.75, 1.30), step(d, .06, .68))


outer = [wg.wrist]
for i, t in enumerate(wg.tips):
    outer.append(t)
    if i < 3:
        outer += creux(t, wg.tips[i + 1], wg.wrist, .22)
milieu = (.36, -.205)
inner = [(-.03, -.02), wg.wrist, wg.tips[-1], *creux(wg.tips[-1], milieu, (.30, 0), .18), milieu, *creux(milieu, wg.attach, (.30, 0), .18), wg.attach]
build_wing(wg, {"bone": "Skin", "arm": "Skin", "membrane": "Membrane", "hem": "Hem"},
           {"bone": lambda P, N: mix((.92, .74, .40), W1, step(N[:, 2], -.6, .6)), "arm": skin, "membrane": nappe, "hem": flat_paint((1, 1, 1))},
           outer, inner, arm_r=(.082, .058, .048), finger_r=.028, trim=.024, claw=("Claw", .11))
# un éclair d'or entre les doigts, sur chaque main
P_ = lambda a, b: tuple(np.array(wg.wrist) * (1 - a - b) + np.array(wg.tips[1]) * a + np.array(wg.tips[2]) * b)
zz = [P_(.16, .14), P_(.44, .10), P_(.36, .30), P_(.62, .24)]
bolt = kink([wg.pt(p) for p in zz], [.010, .017, .015, .003], .006)
GP("Wing2", "Hem", bolt, 90, .0065, flat_paint((1, 1, 1)))

# repli : drapé contre le corps, réglé et vérifié aux trois âges et à toutes les étapes (docs/DRAGON_WINGS.md) ;
# retirer « fold » pour relancer la recherche de pose_s8
V3 = dict(w=wg, fold={"arm": [1.6956, 0.0282, 0.7012], "hand": [-0.2441, -0.1265, 0.7004]},
          pente=32, montee=12, ligne="bord", close={"hand": {"k": 0.7, "parts": ["Skin", "Membrane", "Hem"]},
                                                     "arm": {"k": 0.28, "parts": ["Membrane", "Hem"]}})

finish_s8("Voltwing_S8", "Voltwing", out, rig, V3["fold"], {"Shine": "Neon", "Glow": "Neon"}, dark=(.52, .36, .34), v3=V3)
print("[dragon] Voltwing_S8 ok")
