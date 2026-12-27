# Dragon Haven : Frostbite S8 « le seigneur des névés » (Glace, design original).
# Caractère : puissant, calme, un peu hautain. Avant-train massif, haut garrot, croupe plus basse, forte mâchoire.
# Signature : une couronne de cristaux couchés, des couches de givre à pans coupés qui se chevauchent, des
# manchettes de givre aux pattes, une queue en gerbe de cristaux.
# Visage : mâchoire anguleuse, menton de cristal et stalactites (pas de crocs).
# Ailes : trois doigts épais à facettes, membrane givrée en dégradé, bord à grandes pointes cristallines.
# Pièces : <Groupe>_<Matière>, groupes Body Head Tail1 Tail2 LegFL LegFR LegBL LegBR WingL WingR WingL2 WingR2.
# Matières : Skin (bleu glacier pâle), Plates (bleu nuit), Shade (paupières), Frost (givre blanc), Belly, Ice
#   (cristaux), Claw, Membrane, Hem, Glow (Neon, petites zones), White, Eye, Rim, Pupil, Shine (Neon), Mouth.
# Usage : blender -b --factory-startup -P make_frostbite_s8.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s8 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.130, 0.340, 0.620, 0), "Plates": (0.022, 0.060, 0.180, 0), "Shade": (0.075, 0.170, 0.360, 0),
    "Frost": (0.76, 0.87, 0.98, 0), "Belly": (0.56, 0.74, 0.90, 0), "Ice": (0.055, 0.52, 0.92, 0),
    "Claw": (0.62, 0.80, 1.0, 0), "Membrane": (0.160, 0.470, 0.840, 0), "Hem": (0.92, 0.97, 1.0, 0),
    "Glow": (0.45, 0.92, 1.0, 1.3), "White": (0.90, 0.96, 1.0, 0), "Eye": (0.010, 0.230, 0.900, 0),
    "Rim": (0.004, 0.018, 0.085, 0), "Pupil": (0.002, 0.003, 0.016, 0), "Shine": (1, 1, 1, 1.0), "Mouth": (0.020, 0.028, 0.080, 0),
})
rig = {"Head": V(0, .66, 1.40), "Tail1": V(0, -.66, .70), "Tail2": V(0, -1.22, .47),
       "LegFL": V(-.46, .24, .96), "LegFR": V(.46, .24, .96), "LegBL": V(-.31, -.53, .63), "LegBR": V(.31, -.53, .63)}

# ---------------------------------------------------------------- volumes
core = uni(.18, Chain([(0, .26, 1.02), (0, .02, 1.00), (0, -.28, .79), (0, -.56, .69)], [.520, .465, .305, .270]),
           Chain([(0, .28, 1.14), (0, .50, 1.32), (0, .68, 1.47)], [.420, .295, .252]), ell((0, .04, 1.34), (.310, .340, .240), (-14, 0, 0)))
core = uni(.09, core, fold(ell((.235, .02, 1.340), (.155, .220, .135))))          # muscles de l'aile
TF, TB = (-.130, 0, .130), (-.105, 0, .105)
armF = patte(ell((.455, .245, .90), (.195, .245, .300)), [(.475, .245, .80), (.535, .185, .53), (.520, .260, .29), (.518, .300, .15)], [.188, .142, .138, .150],
             ((.518, .368, .112), (.175, .200, .112)), TF, (.072, .108, .080), .530)
legB = patte(ell((.315, -.54, .59), (.172, .245, .245)), [(.34, -.50, .49), (.400, -.66, .32), (.400, -.60, .14)], [.158, .110, .114],
             ((.400, -.510, .095), (.148, .188, .095)), TB, (.062, .095, .072), -.365)
tail1 = Chain([(0, -.56, .70), (0, -.92, .55), (0, -1.25, .47)], [.245, .190, .145])
tail2 = Chain([(0, -1.20, .48), (0, -1.50, .44), (0, -1.74, .52), (0, -1.90, .66)], [.146, .114, .092, .078])

skull = uni(.11, ell((0, .84, 1.57), (.325, .300, .270)), Chain([(0, 1.00, 1.555), (0, 1.20, 1.510), (0, 1.350, 1.470)], [.215, .175, .128]),
            ell((0, 1.06, 1.405), (.205, .320, .125)), fold(Chain([(.255, .82, 1.385), (.165, 1.08, 1.375), (.045, 1.34, 1.395)], [.120, .078, .045])))
skull = uni(.05, skull, fold(ell((.070, 1.420, 1.530), (.058, .062, .044))))
ER, EN = .122, Vector((.58, .81, .06)).normalized()
EC = surf_pt(skull, (.210, 1.105, 1.640)) - EN * ER * .50
EYE = tuple(EC), tuple(EN), ER
skull = cut(skull, fold(ell(EYE[0], ER + .004)), .028)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Head": skull}, {"LegF": .11, "LegB": .10, "Tail1": .07, "Head": .10})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)
DEEP = (.30, .46, .78)
tri_w = lambda t: np.abs((t % 1.0) - .5) * 2


def skin(P, N):
    return mix(W1, DEEP, .95 * step(N[:, 2], -.1, .95) * step(P[:, 2], .65, 1.20))


def givre(P, N):
    return mix((.66, .80, 1.0), W1, step(N[:, 2], -.6, .6))


# ---------------------------------------------------------------- corps et plastron
line = Chain([(0, .92, 1.38), (0, .92, 1.14), (0, .86, .84), (0, .60, .54), (0, .12, .43), (0, -.30, .42)], [.20, .31, .390, .390, .290, .06])
_, dos = split(body, sous_plastron(line, (-.02, 1.08), 116), .014)
membres = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), skull(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (membres(P) < -.07)
put("Body_Skin", geo(dos, 1400, .0140, gone, True, whole), skin)
OBST.setdefault("Body", []).append(core)
put("Body_Belly", plastron(body, line, (-.02, 1.08), -28, 116, 7, amp=.028, xmax=.50, far=1.3), lambda P, N: mix((.52, .68, .90), W1, step(P[:, 2], .46, 1.05)))


# ---------------------------------------------------------------- armure de givre : couches épaisses, biseautées, imbriquées
def givre_plaque(part, base, c, axe, lon, larg, lift=.062, graine=0, mat="Frost", paire=False):
    """Une couche : pointe arrière relevée, bord avant enfoncé sous la couche précédente."""
    g = plaque(base, c, axe, lon, larg, lift=lift, graine=graine, bruit=.05, nu=4, nv=3, pointe=.85, facettes=True)
    cy, ln = c[1], lon
    A0 = g.V.copy()
    y0, y1 = A0[:, 1].max(), A0[:, 1].min()

    def pa(P, N):
        t = np.clip((y0 - P[:, 1]) / max(y0 - y1, .05), 0, 1)
        return mix((.40, .66, 1.0), (1.05, 1.04, 1.02), step(t, .35, 1.0)) * mix((.80, .88, 1.0), W1, step(N[:, 2] + .4 * np.abs(N[:, 0]), .2, 1.0))
    if part.startswith("Leg"):
        poser(part + "_" + mat, g, pa, sur(base, g, lift * .8))
        return
    put(part + "_" + mat, g, pa)
    OBST.setdefault(part, []).append(sur(base, g, lift * .8))
    if paire:
        put(part + "_" + mat, g.flip(), pa)
        OBST[part].append(mir(sur(base, g, lift * .8)))


bras, cuisse = right(L["LegF"]), right(L["LegB"])
# échine : nuque, garrot, dos (cinq couches)
for k, (y, lon, larg) in enumerate(((.50, .34, .28), (.27, .38, .34), (.02, .40, .36), (-.24, .36, .30), (-.49, .32, .24))):
    givre_plaque("Body", whole, (0, y, top_z(core, 0, y)), (0, -1, -.1), lon, larg, .070 - .005 * k, k)
for k, (y, lon, larg) in enumerate(((-.82, .30, .19), (-1.05, .26, .15))):
    givre_plaque("Tail1", tail1, (0, y, top_z(tail1, 0, y)), (0, -1, -.1), lon, larg, .042, 5 + k)
# mantelet : deux couches par côté sous l'échine
for k, (c, lon, larg) in enumerate((((.30, .36, 1.44), .36, .24), ((.33, .08, 1.38), .38, .25))):
    givre_plaque("Body", whole, c, (.05, -1, -.3), lon, larg, .052, 10 + k, paire=True)
# épaules et hanches : trois couches en cascade
for k, (c, a, lon, larg, mat) in enumerate((((.62, .34, 1.16), (.02, -.85, -.4), .40, .30, "Frost"), ((.70, .18, 1.02), (0, -.75, -.6), .38, .26, "Frost"),
                                            ((.68, .14, .84), (0, -.55, -.8), .30, .20, "Ice"))):
    givre_plaque("LegF", bras, c, a, lon, larg, .060, 20 + k, mat)
for k, (c, a, lon, larg, mat) in enumerate((((.48, -.38, .80), (.02, -.85, -.4), .36, .27, "Frost"), ((.52, -.52, .66), (0, -.7, -.65), .32, .22, "Ice"))):
    givre_plaque("LegB", cuisse, c, a, lon, larg, .052, 30 + k, mat)
# cristaux du garrot et de l'échine
for y, ln, r, part, base_s in ((.38, .40, .070, "Body", core), (.13, .46, .080, "Body", core), (-.13, .36, .066, "Body", core),
                               (-.88, .24, .048, "Tail1", tail1), (-1.12, .18, .040, "Tail1", tail1)):
    p = V(0, y, top_z(base_s, 0, y) - .02)
    crystal(part + "_Ice", p, (0, -.80, .60), ln, r, squash=.62)
for x, y, ln in ():
    p = V(x, y, top_z(core, x, y) - .02)
    crystal("Body_Ice", p, (.34, -.70, .62), ln, .040, squash=.65, both_=True)

# ---------------------------------------------------------------- pattes : bas bleu nuit pris dans le givre
for g, s_, z, n_ in (("LegF", L["LegF"], .34, 680), ("LegB", L["LegB"], .28, 560)):
    s_ = right(s_)
    sock = S(lambda P, z=z: P[:, 2] - z, -BIG, BIG)
    low, up = split(s_, sock, .007, .004)
    GP(g, "Skin", up, int(n_ * .60), .0125, skin, lambda P, s_=s_: (core(P) < -.08) | (s_(P) < -.035), whole)
    GP(g, "Plates", low, int(n_ * 1.05), .0130, lambda P, N: mix(W1, (1.9, 1.9, 1.6), step(N[:, 2], .2, 1)), lambda P, s_=s_: s_(P) < -.04)
    poser(g + "_Frost", manchette(s_, z + .01, .036, lift=.020, dent=.060, ndent=6, lo=(.1, -1.1), hi=(.95, .9), n=48), flat_paint((.9, .95, 1.0)))
for g, x, toes, y, r, l, z in (("LegF", .518, TF, .590, .052, .128, .100), ("LegB", .400, TB, -.305, .044, .112, .090)):
    for dx in toes:
        b = y - abs(dx) * .45
        c = Chain([(x + dx, b - .02, z), (x + dx * 1.08, b + l * .52, z * .92), (x + dx * 1.18, b + l, .016)], [r, r * .72, .004], n=10)
        GP(g, "Claw", c, 48, .0085, along(c, (.45, .66, .95), (1, 1, 1), .2, .9))
# éperons de glace aux coudes et aux jarrets
for g, p, d, ln, r in (("LegF", (.60, .13, .56), (.26, -.86, .42), .20, .052), ("LegB", (.45, -.72, .36), (.30, -.80, .50), .15, .040)):
    g_ = crystal_geo(p, d, ln, r, squash=.7)
    put(g + "R_Ice", g_, flat_paint((.85, .92, 1.0)))
    put(g + "L_Ice", g_.flip(), flat_paint((.85, .92, 1.0)))
    s_ = Chain([p, V(*p) + Vector(d).normalized() * ln], [r * .8, .004], n=6)
    OBST.setdefault(g + "R", []).append(s_)
    OBST.setdefault(g + "L", []).append(mir(s_))

# ---------------------------------------------------------------- queue : gerbe de cristaux
tl = L["Tail1"]
put("Tail1_Skin", geo(tl, 500, .0130, lambda P: core(P) < -.08, True, queue), skin)
OBST.setdefault("Tail1", []).append(tail1)
G("Tail2_Skin", tail2, 380, .0125, skin, None, True, queue)
t0 = V(0, -1.87, .64)
crystal("Tail2_Ice", t0, (0, -.62, .78), .50, .105, sides=6)
crystal("Tail2_Ice", t0, (0, -1.0, .12), .40, .085, sides=6, roll=.5)
crystal("Tail2_Ice", t0 + V(.04, 0, 0), (.62, -.70, .42), .34, .070, both_=True)
crystal("Tail2_Ice", t0 + V(.03, .05, -.02), (.46, -.62, -.20), .24, .055, both_=True)
G("Tail2_Plates", ell(tuple(t0 + V(0, .04, -.02)), (.092, .120, .088)), 180, .010, givre)
G("Tail2_Glow", ell(tuple(t0 + V(0, -.050, .095)), (.034, .040, .034)), 60, .0075, flat_paint((1, 1, 1)))

# ---------------------------------------------------------------- tête
hp = L["Head"]
zm = lambda P: 1.425 + .085 * (1.34 - P[:, 1]) + .30 * P[:, 0] ** 2 - 2.4 * np.maximum(np.abs(P[:, 0]) - .19, 0) ** 2
machoire = S(lambda P: smax((P[:, 2] - zm(P)) * .97, .87 - P[:, 1] + .9 * np.maximum(1.48 - P[:, 2], 0), .05), (-.40, .60, 1.22), (.40, 1.52, 1.55))
mbas, mhaut = split(hp, machoire, .020, .006)
cache = lambda P: (core(P) < -.08) | (skull(P) < -.05)
put("Head_Skin", geo(mhaut, 2400, .0105, cache, True, S(lambda P: np.where(P[:, 2] > 1.54, 9, whole(P)), whole.lo, whole.hi)), skin)
put("Head_Skin", geo(mbas, 520, .0100, cache, True), lambda P, N: mix((.42, .55, .78), (.75, .82, .95), step(P[:, 2], 1.30, 1.45)))
OBST.setdefault("Head", []).append(skull)
trait = S(lambda P: smax(np.abs(P[:, 2] - zm(P)) - .010, np.maximum(skull(P) + .012, .95 - P[:, 1]), .004), (-.36, .90, 1.38), (.36, 1.54, 1.56))
put("Head_Mouth", geo(trait, 190, .0080, lambda P: skull(P) < -.04, True))
narine("Head_Mouth", skull, (.074, 1.470, 1.540), (.022, .028, .017), (0, 0, -30))
eyes8(*EYE, look=(.08, .0), iris=(.70, .70), pupil=(.20, .50), upper=.34, tilt=17, bow=.02, lower=-.72, lidmat="Shade")
# arcades : deux lames de givre à facettes par œil, puis trois lames couchées sur le front et le chanfrein
_, s_, f_, n_ = frame(EC, EN)
q = lambda x, y, z: EC + (s_ * x + f_ * y + n_ * z) * ER


def lame(part, a, b, r, up, squash=.42, neck=.45, pair_=True, col=None):
    d = Vector(b) - Vector(a)
    g = crystal_geo(a, d, d.length, r, sides=6, neck=neck, squash=squash, up=up)
    A0, D, ln = A(*a), A(*d.normalized()), d.length
    pa = col or (lambda P, N: mix((.58, .76, 1.0), W1, step(N[:, 2], -.2, .9)))
    put(part, g, pa)
    OBST.setdefault("Head", []).append(Chain([Vector(a), Vector(b)], [r * .7, .004], n=6))
    if pair_:
        put(part, g.flip(), pa)


lame("Head_Frost", q(1.20, .42, .72), q(-.45, 1.10, .80), .047, n_)
lame("Head_Frost", q(.10, .96, .84), q(-1.95, 1.60, -.10), .052, n_)
for y, x, ln, r, pair_ in ((1.14, 0, .19, .050, False), (.99, .072, .24, .052, True), (.90, 0, .30, .064, False)):
    z = top_z(skull, x, y)
    lame("Head_Frost", (x, y, z - .004), (x * 1.5, y - ln, top_z(skull, x, max(y - ln, .80)) + .040), r, (0, .25, 1), squash=.34, pair_=pair_)
# couronne : deux grandes cornes de cristal, deux moyennes, deux de joue ; une lame au front
crystal("Head_Ice", (.165, .80, 1.77), (.36, -.66, .66), .66, .098, sides=6, neck=.55, both_=True)
crystal("Head_Ice", (.255, .74, 1.66), (.64, -.74, .28), .43, .070, sides=6, neck=.58, both_=True)
crystal("Head_Ice", (.285, .78, 1.45), (.66, -.74, -.05), .29, .054, sides=6, both_=True)
crystal("Head_Glow", (0, 1.135, top_z(skull, 0, 1.135) - .022), (0, .40, .92), .075, .030, paint=flat_paint((1, 1, 1)), sides=4)
# menton de cristal, lames le long de la mâchoire et stalactites
def glacon(a_, b_, r, pair_=True, squash=.7):
    d = Vector(b_) - Vector(a_)
    g = crystal_geo(a_, d, d.length, r, sides=5, neck=.25, squash=squash)
    pa = lambda P, N: mix((.70, .85, 1.0), (1.25, 1.15, 1.05), step(N[:, 2], -.6, .7))
    put("Head_Ice", g, pa)
    OBST["Head"].append(Chain([Vector(a_), Vector(b_)], [r * .8, .004], n=6))
    if pair_:
        put("Head_Ice", g.flip(), pa)
        OBST["Head"].append(mir(Chain([Vector(a_), Vector(b_)], [r * .8, .004], n=6)))


glacon((0, 1.24, 1.355), (0, 1.40, 1.16), .070, False)                 # menton, pointé vers l'avant
glacon((.085, 1.13, 1.330), (.125, 1.16, 1.130), .042)
glacon((.165, .99, 1.325), (.215, .96, 1.165), .040)
glacon((.240, .86, 1.345), (.335, .68, 1.215), .058, squash=.5)          # angle de la mâchoire
for x, y, ln, r in ((.035, 1.16, .10, .024), (.175, 1.06, .085, .020)):
    glacon((x, y, 1.320), (x, y - .01, 1.320 - ln), r, squash=1.0)

# ---------------------------------------------------------------- ailes de givre
wg = Wing8((.300, .00, 1.500), 17, 18, elbow=(.265, -.095), wrist=(.490, .115),
           tips=[(.990, -.010), (.990, -.165), (.740, -.245)], attach=(.03, -.215))
rig["WingL"], rig["WingR"] = V(-wg.S.x, wg.S.y, wg.S.z), wg.S.copy()
rig["WingL2"], rig["WingR2"] = V(-wg.W.x, wg.W.y, wg.W.z), wg.W.copy()


def nappe(P, N):
    d = np.linalg.norm(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1) - A(*wg.W), axis=1)
    t = step(d, .10, .66)
    return mix((.16, .28, .66), (1.45, 1.30, 1.10), t)


t0_, t1_, t2_ = wg.tips
outer = [wg.wrist, t0_, *dents(t0_, t1_, wg.wrist, .030, .055), t1_, *dents(t1_, t2_, wg.wrist, .030, .055), t2_]
inner = [(-.03, -.02), wg.wrist, t2_, *dents(t2_, wg.attach, (.30, 0), .022, .045, 2), wg.attach]
build_wing(wg, {"bone": "Frost", "arm": "Skin", "membrane": "Membrane", "hem": "Hem"},
           {"bone": lambda P, N: mix((.55, .74, 1.0), W1, step(N[:, 2], -.4, .8)), "arm": skin, "membrane": nappe,
            "hem": flat_paint((1, 1, 1))},
           outer, inner, arm_r=(.095, .072, .062), finger_r=.052, trim=.038, claw=("Ice", .13), facettes=True)
# nervures de givre : quelques branches fines depuis les doigts
W_ = np.array(wg.wrist)
T_ = [np.array(t) for t in wg.tips]
lines = []
for i, j, a, b in ((1, 0, .45, .55), (1, 2, .50, .45), (2, 1, .55, .40)):
    p = W_ + (T_[i] - W_) * a
    e = p + (T_[j] - W_) * b * .45 + (T_[i] - W_) * .16
    lines.append([tuple(p), tuple(p + (e - p) * .55 + (T_[i] - W_) * .05), tuple(e)])
veins(wg, "Wing2", "Hem", lines, r=.0105)
# repli : drapé contre le corps, réglé et vérifié aux trois âges et à toutes les étapes (docs/DRAGON_WINGS.md) ;
# retirer « fold » pour relancer la recherche de pose_s8
V3 = dict(w=wg, fold={"arm": [1.9269, 0.2899, 0.8367], "hand": [-0.3699, -0.2068, 0.5499]},
          pente=32, montee=12, ligne="bord", close={"hand": {"k": 0.7, "parts": ["Frost", "Membrane", "Hem"]},
                                                     "arm": {"k": 0.33, "parts": ["Membrane", "Hem"]}})
finish_s8("Frostbite_S8", "Frostbite", out, rig, V3["fold"], {"Shine": "Neon", "Glow": "Neon"}, dark=(.34, .46, .72), v3=V3)
print("[dragon] Frostbite_S8 ok")
