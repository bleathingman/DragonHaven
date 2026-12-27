# Dragon Haven : Thornback S8 « le vieux gardien de la forêt » (Nature, design original).
# Caractère : ancien, calme et défensif. Corps bas et large, pattes en troncs, tête portée en avant.
# Signature : une ramure de bois, une collerette de grandes feuilles, des plaques d'écorce irrégulières qui se
# recouvrent comme des tuiles, de grosses racines du cou jusqu'aux griffes, des touffes de feuilles, des épines.
# Visage : museau large et lourd, mâchoire de bois, barbe de racines, épines aux coins de la mâchoire (pas de crocs).
# Ailes : courtes, larges et arrondies, trois doigts à branches, membrane en feuille nervurée à bord lobé.
# Pièces : <Groupe>_<Matière>, groupes Body Head Tail1 Tail2 LegFL LegFR LegBL LegBR WingL WingR WingL2 WingR2.
# Matières : Skin (vert mousse), Shade (paupières), Belly (bois tendre), Plates (écorce), Light (bois clair),
#   Leaf, Sprout (jeune pousse), Horn (ramure), Thorn, Membrane, White, Eye, Rim, Pupil, Shine, Mouth.
# Usage : blender -b --factory-startup -P make_thornback_s8.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s8 import *

out = out_dir()
reset()
set_palette({
    "Skin": (0.070, 0.175, 0.040, 0), "Shade": (0.030, 0.085, 0.022, 0), "Belly": (0.66, 0.43, 0.18, 0),
    "Plates": (0.125, 0.060, 0.024, 0), "Light": (0.33, 0.175, 0.060, 0), "Leaf": (0.120, 0.360, 0.028, 0),
    "Sprout": (0.50, 0.66, 0.045, 0), "Horn": (0.60, 0.40, 0.19, 0), "Thorn": (0.82, 0.62, 0.34, 0),
    "Membrane": (0.230, 0.470, 0.040, 0), "White": (1.0, 0.96, 0.84, 0), "Eye": (1.0, 0.42, 0.006, 0),
    "Rim": (0.085, 0.030, 0.004, 0), "Pupil": (0.008, 0.006, 0.002, 0), "Shine": (1, 1, 1, 1.0), "Mouth": (0.045, 0.014, 0.006, 0),
})
rig = {"Head": V(0, .66, 1.18), "Tail1": V(0, -.66, .62), "Tail2": V(0, -1.22, .41),
       "LegFL": V(-.46, .24, .80), "LegFR": V(.46, .24, .80), "LegBL": V(-.36, -.50, .62), "LegBR": V(.36, -.50, .62)}

# ---------------------------------------------------------------- volumes
core = uni(.18, Chain([(0, .24, .80), (0, -.02, .73), (0, -.30, .70), (0, -.56, .66)], [.470, .420, .350, .310]),
           Chain([(0, .28, .90), (0, .52, 1.02), (0, .68, 1.19)], [.365, .272, .232]))
core = uni(.09, core, fold(ell((.200, .03, 1.035), (.150, .200, .130))))          # masse des muscles de l'aile
TF, TB = (-.122, 0, .122), (-.100, 0, .100)
armF = patte(ell((.45, .24, .74), (.195, .235, .265)), [(.47, .24, .66), (.525, .20, .45), (.520, .25, .25), (.522, .29, .14)], [.182, .150, .140, .148],
             ((.522, .355, .112), (.172, .198, .112)), TF, (.072, .106, .080), .515)
legB = patte(ell((.365, -.50, .57), (.205, .265, .265)), [(.39, -.46, .48), (.445, -.62, .31), (.440, -.55, .14)], [.178, .124, .120],
             ((.440, -.465, .095), (.150, .188, .095)), TB, (.062, .095, .072), -.320)
tail1 = Chain([(0, -.55, .66), (0, -.90, .49), (0, -1.25, .41)], [.272, .200, .150])
tail2 = Chain([(0, -1.20, .41), (0, -1.50, .40), (0, -1.74, .50), (0, -1.86, .68)], [.150, .118, .092, .070])

skull = uni(.14, ell((0, .86, 1.345), (.335, .300, .270)), Chain([(0, 1.00, 1.290), (0, 1.20, 1.250), (0, 1.350, 1.215)], [.245, .222, .186]),
            ell((0, 1.08, 1.140), (.265, .340, .132)), fold(ell((.215, .93, 1.215), (.145, .220, .140))))
skull = uni(.05, skull, fold(ell((.085, 1.435, 1.275), (.072, .066, .050))))
ER, EN = .128, Vector((.55, .83, .08)).normalized()
EC = surf_pt(skull, (.215, 1.13, 1.40)) - EN * ER * .50
EYE = tuple(EC), tuple(EN), ER
skull = cut(skull, fold(ell(EYE[0], ER + .004)), .03)

body, L, whole = joints(core, {"LegF": fold(armF), "LegB": fold(legB), "Tail1": tail1, "Head": skull}, {"LegF": .11, "LegB": .10, "Tail1": .07, "Head": .10})
SOLIDS += [whole, tail2]
queue = uni(.03, whole, tail2)
DEEP = (.34, .42, .40)
moss = lambda P: .5 + .5 * np.sin(P[:, 0] * 23 + np.sin(P[:, 1] * 17) * 2) * np.sin(P[:, 1] * 19 + P[:, 2] * 13)


def skin(P, N):
    c = mix(W1, DEEP, .9 * step(N[:, 2], -.1, .95) * step(P[:, 2], .55, 1.05))
    return c * mix(W1, (1.12, 1.08, .75), step(moss(P), .72, .95) * step(N[:, 2], .1, .6))     # taches de mousse


# ---------------------------------------------------------------- corps, ventre en lames de bois
line = Chain([(0, .84, 1.12), (0, .84, .90), (0, .76, .64), (0, .52, .38), (0, .08, .27), (0, -.32, .30)], [.20, .29, .360, .355, .29, .06])
_, dos = split(body, sous_plastron(line, (-.02, .90), 116), .014)
membres = S(lambda P: np.minimum(np.minimum(fold(armF)(P), fold(legB)(P)), np.minimum(tail1(P), skull(P))), core.lo, core.hi)
gone = lambda P: (body(P) < -.05) | (membres(P) < -.07)
put("Body_Skin", geo(dos, 900, .0140, gone, True, whole), skin)
OBST.setdefault("Body", []).append(core)
put("Body_Belly", plastron(body, line, (-.02, .90), -30, 116, 7, amp=.026, xmax=.50, far=1.3, nu=9), lambda P, N: mix((.72, .55, .42), W1, step(P[:, 2], .30, .85)))

# ---------------------------------------------------------------- pattes et griffes en racines
bark_leg = lambda P, N: skin(P, N) * mix((.55, .42, .40), W1, step(P[:, 2], .06, .42))
for g, s, tri in (("LegF", L["LegF"], 540), ("LegB", L["LegB"], 440)):
    s = right(s)
    GP(g, "Skin", s, tri, .0135, bark_leg, lambda P: core(P) < -.08, whole)
for g, x, toes, y, r, l, z in (("LegF", .522, TF, .575, .056, .130, .102), ("LegB", .440, TB, -.262, .046, .115, .090)):
    for dx in toes:
        b = y - abs(dx) * .45
        c = Chain([(x + dx, b - .02, z), (x + dx * 1.10, b + l * .55, z * .92), (x + dx * 1.22, b + l, .018)], [r, r * .72, .004])
        GP(g, "Plates", c, 48, .009, along(c, (.6, .55, .55), (1.7, 1.55, 1.3), .2, 1.0))
# ---------------------------------------------------------------- queue de racines et éventail de feuilles
put("Tail1_Skin", geo(L["Tail1"], 460, .0140, lambda P: core(P) < -.08, True, queue), skin)
OBST.setdefault("Tail1", []).append(tail1)
G("Tail2_Skin", tail2, 320, .0125, skin, None, True, queue)
for ph in (0.0, math.pi):          # deux racines enroulées
    pts = []
    for i in range(10):
        t = i / 9
        p = Vector(cat(np.array([(0, -1.14, .42), (0, -1.50, .40), (0, -1.74, .50), (0, -1.86, .68)], float), [t])[0].tolist())
        a = ph + t * 6.2
        rr = .150 + (.072 - .150) * t + .006
        pts.append(p + V(math.sin(a) * rr, 0, math.cos(a) * rr))
    c = Chain(pts, np.linspace(.036, .016, 10), n=36)
    G("Tail2_Plates", c, 170, .009, along(c, (.7, .65, .6), (1.3, 1.2, 1.0)))


def feuille(part, a, b, w, normal, tri=110, curl=.0, paint=None, rib="Sprout", solid_part=None, pair_=False, nerf=True):
    """Grande feuille charnue et sa nervure centrale."""
    lf = leaf(a, b, w, normal, curl=curl)
    a_, b_, nn = A(*a), A(*b), Vector(normal).normalized()
    ax = b_ - a_
    ln = float(np.linalg.norm(ax))
    ax = ax / ln

    def pa(P, N):
        Q = np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1) if pair_ else P
        t = ((Q - a_) @ ax) / ln
        return mix((.34, .46, .40), (1.10, 1.08, .92), step(t, .0, .85))
    mid = [Vector(a).lerp(Vector(b), t) for t in (.06, .42, .74, .95)]
    nerve = Chain([p + nn * (curl * k + w * .24 + .004) for p, k in zip(mid, (0, .48, .44, .02))], [w * .09, w * .085, w * .06, .003], n=10)
    f = GT if pair_ else G
    f(part, lf, int(tri * .65), .0085, paint or pa)
    if nerf:
        f(part.split("_")[0] + "_" + rib, nerve, 44, .0060)


fan_c = V(0, -1.855, .665)
feuille("Tail2_Leaf", fan_c, fan_c + V(0, -.30, .55), .180, (0, -.86, -.50), 200, .02)
for sx_, sz_, ln, w in ((.40, .38, .52, .165), (.46, .06, .42, .125)):
    feuille("Tail2_Leaf", fan_c + V(.02, 0, 0), fan_c + V(sx_, -.24, sz_), w, (sx_ * .3, -.82, -.45 + sz_ * .2), 150, .02, pair_=True)
G("Tail2_Light", ell(tuple(fan_c + V(0, -.02, .0)), (.105, .11, .10)), 160, .010, flat_paint((.9, .85, .8)))

# ---------------------------------------------------------------- collerette de feuilles (cou et garrot)
for base_, tip_, w, up in (((0, .66, 1.55), (0, .28, 1.50), .165, .085),
                           ((0, .40, 1.45), (0, .02, 1.36), .145, .075)):
    feuille("Body_Leaf", surf_pt(core, base_, .02), surf_pt(core, tip_, up), w, (0, .12, 1), 140, .025)
for base_, tip_, w, up in (((.20, .66, 1.40), (.40, .30, 1.42), .150, .075),
                           ((.32, .64, 1.18), (.60, .36, 1.05), .140, .065),
                           ((.30, .66, .96), (.52, .50, .66), .120, .050)):
    a_, b_ = surf_pt(core, base_, .015), surf_pt(core, tip_, up)
    nn = unit(core.grad(np.array([tuple(a_.lerp(b_, .5))], np.float32)))[0]
    feuille("Body_Leaf", a_, b_, w, tuple(nn.tolist()), 110, .02, pair_=True)

# ---------------------------------------------------------------- écorce : plaques irrégulières qui se recouvrent comme des tuiles
def grain(P, N):
    """Fil du bois : bandes claires et sombres en long, dessus plus clair."""
    fil = np.sin(np.abs(P[:, 0]) * 62 + P[:, 2] * 41 + np.sin(P[:, 1] * 19) * 2.2)
    return mix((.62, .56, .52), (1.45, 1.30, 1.12), step(fil, -.4, .9)) * mix((.8, .8, .8), W1, step(N[:, 2], -.2, .8))


def ecorce(part, base, c, axe, lon, larg, lift, graine):
    g = plaque(base, c, axe, lon, larg, lift=lift, bruit=.24, graine=graine, cotes=.007, nu=5, nv=5, pointe=.30)
    if part.startswith("Leg"):
        poser(part + "_Plates", g, grain, sur(base, g))
    else:
        put(part + "_Plates", g, grain)
        put(part + "_Plates", g.flip(), grain)
        OBST.setdefault(part, []).extend([sur(base, g), mir(sur(base, g))])


bras, cuisse = right(L["LegF"]), right(L["LegB"])
# garrot et haut du dos (deux rangs décalés de part et d'autre de l'échine)
for k, (x, y, lon, larg) in enumerate(((.17, .34, .34, .24), (.19, .08, .34, .26), (.20, -.18, .33, .25), (.19, -.43, .32, .23))):
    ecorce("Body", whole, (x, y, top_z(core, x, y)), (.05, -1, 0), lon, larg, .052, k)
for k, (x, y, z) in enumerate(((.36, .08, .88), (.34, -.17, .84))):
    ecorce("Body", whole, (x, y, z), (.02, -1, -.12), .28, .17, .036, 10 + k)
# épaules : trois tuiles en cascade, puis l'avant-bras
for k, (c, a, lon, larg) in enumerate((((.60, .36, .98), (.05, -.8, -.45), .30, .22), ((.66, .17, .93), (.02, -.7, -.65), .34, .26),
                                       ((.62, .02, .80), (0, -.45, -.85), .28, .20), ((.66, .31, .52), (0, -.1, -1), .26, .17))):
    ecorce("LegF", bras, c, a, lon, larg, .048, 20 + k)
for k, (c, a, lon, larg) in enumerate((((.55, -.36, .76), (.05, -.85, -.35), .32, .26), ((.60, -.56, .64), (0, -.6, -.75), .30, .22),
                                       ((.56, -.38, .56), (0, -.5, -.85), .24, .18))):
    ecorce("LegB", cuisse, c, a, lon, larg, .046, 30 + k)


def racine(part, base, pts, r0, r1, deja=None):
    """Grosse racine à demi enfoncée, qui sort du corps et court sur la peau jusqu'aux griffes."""
    ctl = np.array(pts, float)
    P = cat(ctl, np.linspace(0, 1, 26))
    P = np.asarray(P, np.float32)
    Q = project(base, P, 40, .03)
    radii = np.linspace(r0, r1, len(Q))
    Q = Q + unit(base.grad(Q)) * (radii * .42)[:, None]
    Q[0] -= unit(base.grad(Q[:1]))[0] * r0 * .9
    c = Chain([Vector(q.tolist()) for q in Q], radii, n=40)
    pa = mirrored_along(c, (.95, .85, .75), (1.3, 1.15, .95), 0, 1)
    g = geo(c, 150, .010, lambda P: base(P) < -.035)
    poser(part + "_Plates", g, pa, c) if part.startswith("Leg") else None
    if not part.startswith("Leg"):
        twin(part + "_Plates", g, pa)
        OBST.setdefault(part, []).extend([c, mir(c)])


# du cou à l'épaule, puis en vrille le long de la patte avant ; du dos à la hanche, puis jusqu'aux griffes arrière
racine("Body", whole, [(.16, .70, 1.38), (.30, .55, 1.22), (.36, .36, 1.06), (.46, .28, .96)], .040, .060)
racine("LegF", bras, [(.56, .30, .98), (.70, .24, .80), (.68, .40, .60), (.52, .44, .46), (.46, .30, .36), (.60, .20, .27), (.64, .34, .17), (.56, .50, .14)], .060, .022)
racine("Body", whole, [(.10, .02, 1.12), (.30, -.14, 1.00), (.40, -.30, .84), (.46, -.42, .76)], .030, .052)
racine("LegB", cuisse, [(.54, -.40, .74), (.64, -.48, .56), (.58, -.66, .38), (.44, -.68, .26), (.38, -.54, .17), (.50, -.40, .13), (.50, -.30, .11)], .052, .020)


def touffe(part, base, x, y, z, k, pair_=True):
    """Bouquet de trois feuilles couchées vers l'arrière."""
    p = surf_pt(base, (x, y, z), .004)
    n = Vector(unit(base.grad(np.array([tuple(p)], np.float32)))[0].tolist())
    for dx, dy, dz, ln, w in ((.0, -.22, .09, 1.0, .095), (.12, -.17, .03, .85, .080), (-.11, -.17, .05, .80, .075)):
        d = Vector((dx, dy, dz)) * k
        feuille(part + "_Leaf", p, p + d * ln, w * k, tuple((n + Vector((0, .1, .6))).normalized()), 56, .015, pair_=pair_, nerf=False)


touffe("Body", whole, .42, -.10, .84, .75)
touffe("Body", whole, .30, -.50, .90, 1.0)
touffe("Body", whole, .0, -.62, 1.05, 1.05, False)
touffe("Tail1", queue, .11, -.92, .66, .75)

# ---------------------------------------------------------------- épines de l'échine
for y, k, part, base_s in ((.52, .70, "Body", core), (.22, 1.05, "Body", core), (-.04, 1.18, "Body", core), (-.30, 1.08, "Body", core),
                           (-.56, .92, "Body", core), (-.84, .76, "Tail1", tail1), (-1.10, .60, "Tail1", tail1)):
    p = V(0, y, top_z(base_s, 0, y) - .02)
    c = thorn(p + V(0, .02, -.03), p + V(0, -.035 * k, .135 * k), p + V(0, -.185 * k, .215 * k), .066 * k)
    G(part + "_Thorn", c, 52, .0085, along(c, (.45, .28, .18), (1.05, 1.02, .98), .05, .75))
    G(part + "_Plates", ell(tuple(p), (.066 * k, .082 * k, .040 * k)), 32, .0095, flat_paint((.9, .85, .8)))
for x, y, z, k in ((.19, -.14, 1.6, .60), (.20, -.38, 1.6, .55)):
    p = V(x, y, top_z(core, x, y) - .015)
    c = thorn(p, p + V(.05, -.03, .08) * k, p + V(.075, -.13, .12) * k, .048)
    GT("Body_Thorn", c, 60, .0085, mirrored_along(c, (.45, .28, .18), (1.05, 1, .95), .05, .8))

# ---------------------------------------------------------------- tête
hp = L["Head"]
zm = lambda P: 1.188 + .075 * (1.36 - P[:, 1]) + .34 * P[:, 0] ** 2 - 2.4 * np.maximum(np.abs(P[:, 0]) - .19, 0) ** 2
machoire = S(lambda P: smax((P[:, 2] - zm(P)) * .97, .88 - P[:, 1] + .9 * np.maximum(1.24 - P[:, 2], 0), .05), (-.40, .60, .98), (.40, 1.56, 1.32))
bas, haut = split(hp, machoire, .022, .006)
cache = lambda P: (core(P) < -.08) | (skull(P) < -.05)
put("Head_Skin", geo(haut, 1200, .0115, cache, True, S(lambda P: np.where(P[:, 2] > 1.30, 9, whole(P)), whole.lo, whole.hi)), skin)
put("Head_Light", geo(bas, 340, .0110, cache, True), lambda P, N: mix((.55, .45, .38), (1.15, 1.05, .9), step(P[:, 2], 1.00, 1.16)) * mix((.75, .72, .7), W1, step(np.sin(np.abs(P[:, 0]) * 55 + P[:, 1] * 9), -.6, .5)))
OBST.setdefault("Head", []).append(skull)
trait = S(lambda P: smax(np.abs(P[:, 2] - zm(P)) - .010, np.maximum(skull(P) + .012, .96 - P[:, 1]), .004), (-.36, .92, 1.14), (.36, 1.55, 1.32))
put("Head_Mouth", geo(trait, 150, .0080, lambda P: skull(P) < -.04, True))
narine("Head_Mouth", skull, (.090, 1.492, 1.280), (.026, .030, .020), (0, 0, -30))
# pas de crocs : deux épines de bois aux coins de la mâchoire, couchées vers l'arrière
for k_, (a_, b_, c_) in enumerate((((.250, .98, 1.10), (.345, .90, 1.05), (.385, .76, 1.08)), ((.235, 1.12, 1.07), (.300, 1.06, 1.00), (.335, .94, .99)))):
    c = thorn(a_, b_, c_, .040 - .008 * k_)
    GT("Head_Thorn", c, 60, .0070, mirrored_along(c, (.55, .35, .22), (1, 1, 1), 0, .7))
eyes8(*EYE, look=(.07, .0), iris=(.70, .72), pupil=(.19, .50), upper=.40, tilt=14, bow=.04, lower=-.74, lidmat="Shade", sclera=(1.0, .88, .55))
# sourcils : deux écailles d'écorce épaisses par côté, relevées en crête vers la ramure
_, s_, f_, n_ = frame(EC, EN)
q = lambda x, y, z: EC + (s_ * x + f_ * y + n_ * z) * ER
for k_, (x, y, z, lon, larg) in enumerate(((.55, 1.16, .50, .20, .11), (-.62, 1.30, .22, .24, .13))):
    g_ = plaque(skull, tuple(q(x, y, z)), (.45, -1, .35), lon, larg, lift=.052, bruit=.20, graine=40 + k_, cotes=.006, nu=6, nv=5, pointe=.45)
    put("Head_Plates", g_, grain)
    put("Head_Plates", g_.flip(), grain)
# chanfrein : trois tuiles d'écorce qui remontent du nez au front, sans corne nasale
for k_, (y, lon, larg) in enumerate(((1.36, .17, .17), (1.23, .20, .15), (1.08, .22, .13))):
    g_ = plaque(skull, (0, y, top_z(skull, 0, y)), (0, -1, 0), lon, larg, lift=.038, bruit=.16, graine=50 + k_, cotes=.006, nu=5, nv=5, pointe=.35)
    put("Head_Plates", g_, grain)
# ramure : merrain vers l'arrière, deux andouillers, bouts clairs et jeunes pousses
main = Chain([(.150, .80, 1.52), (.265, .73, 1.80), (.345, .66, 1.98), (.385, .59, 2.14), (.365, .55, 2.30)], [.098, .074, .055, .038, .004])
t1 = Chain([(.265, .73, 1.80), (.300, .81, 2.00), (.270, .86, 2.18)], [.058, .038, .004])
t2 = Chain([(.345, .66, 1.98), (.475, .69, 2.10), (.545, .70, 2.27)], [.046, .032, .004])
antler = uni(.028, main, t1, t2)
GT("Head_Horn", antler, 340, .0100, lambda P, N: mix((.40, .26, .18), (1.2, 1.15, 1.05), step(P[:, 2], 1.66, 2.16)), lambda P: skull(P) < -.04)
for a_, d_, w, nn in (((.285, .83, 2.06), (.075, .045, .085), .050, (.3, 1, .2)), ((.470, .69, 2.10), (.11, .05, .03), .052, (0, .9, .5)),
                      ((.380, .56, 2.17), (.09, .02, .08), .056, (.6, .5, .6))):
    lf = leaf(V(*a_), V(*a_) + V(*d_) * 1.5, w, nn, curl=.012)
    GT("Head_Sprout", lf, 46, .0065, mirrored_along(lf, (.6, .7, .6), (1.15, 1.12, 1.0), 0, .9))
# oreilles en feuille et épines de joue
feuille("Head_Leaf", V(.285, .76, 1.37), V(.700, .48, 1.46), .125, (.35, .85, .35), 170, .03, pair_=True)
feuille("Head_Leaf", V(.280, .76, 1.27), V(.555, .50, 1.19), .085, (.45, .85, .05), 110, .02, pair_=True)
# barbe de racines sous la mâchoire
for x, y, ln, r in ((.0, 1.15, .18, .042), (.105, 1.08, .15, .038), (.185, .96, .11, .032)):
    p = V(x, y, 1.075)
    c = Chain([p + V(0, 0, .04), p + V(x * .2, -.01, -ln * .5), p + V(x * .3, -.06, -ln * .85), p + V(x * .45, -.02, -ln)], [r * 1.2, r * .85, r * .5, .003], n=16)
    if x:
        GT("Head_Light", c, 80, .0075, mirrored_along(c, (.6, .52, .45), (1.15, 1.1, 1.0), .2, 1))
    else:
        G("Head_Light", c, 90, .0075, along(c, (.6, .52, .45), (1.15, 1.1, 1.0), .2, 1))

# ---------------------------------------------------------------- ailes de feuille
wg = Wing8((.285, .02, 1.185), 19, 20, elbow=(.250, -.070), wrist=(.465, .095),
           tips=[(.885, -.018), (.890, -.108), (.680, -.152)], attach=(.040, -.118))
rig["WingL"], rig["WingR"] = V(-.285, .02, 1.185), wg.S.copy()
rig["WingL2"], rig["WingR2"] = V(-wg.W.x, wg.W.y, wg.W.z), wg.W.copy()


def leafy(P, N):
    """Vert profond à la base, vert-jaune au bord."""
    d = np.linalg.norm(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1) - A(*wg.W), axis=1)
    return mix((.36, .50, .60), (1.12, 1.10, .9), step(d, .05, .68))


t0, t1_, t2_ = wg.tips
outer = [wg.wrist, t0, *lobes(t0, t1_, wg.wrist, .036), t1_, *lobes(t1_, t2_, wg.wrist, .036), t2_]
inner = [(-.03, -.02), wg.wrist, t2_, *lobes(t2_, wg.attach, (.30, 0), .030), wg.attach]
build_wing(wg, {"bone": "Plates", "arm": "Skin", "membrane": "Membrane", "hem": "Sprout"},
           {"arm": skin, "bone": lambda P, N: mix((.85, .8, .75), (1.5, 1.35, 1.1), step(N[:, 2], -.2, 1)), "membrane": leafy, "hem": flat_paint((.95, .95, .9))},
           outer, inner, arm_r=(.100, .072, .060), finger_r=.040, trim=.032, claw=("Thorn", .12), tris=(230, 230),
           branches=((0, .42, (.77, -.04)), (1, .45, (.75, -.13)), (1, .40, (.79, -.06)), (2, .45, (.51, -.135))))
# nervures de feuille
lines = []
W_ = np.array(wg.wrist)
T_ = [np.array(t) for t in wg.tips]
for i, j in ((0, 1), (1, 0), (1, 2), (2, 1)):
    for a, b in ((.50, .36),):
        p = W_ + (T_[i] - W_) * a
        e = p + ((T_[j] - W_) * b * .55 + (T_[i] - W_) * .18)
        lines.append([tuple(p), tuple(p + (e - p) * .55 + (T_[i] - W_) * .03), tuple(e)])
veins(wg, "Wing2", "Sprout", lines, r=.0110)
# nervures du bras : chacune s'arrête avant le bord réel de la toile (calculées depuis le contour)
edge = np.array([tuple(p) for p in inner[2:]], float)
arm_veins = []
for start, x in ((tuple(wg.elbow), .19), ((.36, .03), .39), ((.13, -.06), .10)):
    a_ = np.array(start)
    b_ = edge[np.argmin(np.abs(edge[:, 0] - x))]
    arm_veins.append([tuple(a_), tuple(a_ + (b_ - a_) * .42 + (.02, 0)), tuple(a_ + (b_ - a_) * .80)])
veins(wg, "Wing", "Sprout", arm_veins, r=.0110)
# jeune pousse au poignet
lf = leaf(wg.pt((.48, .17), .03), wg.pt((.37, .31), .10), .065, wg.N, curl=.01)
GP("Wing2", "Sprout", lf, 80, .007, along(lf, (.6, .7, .6), (1.1, 1.1, 1.0)))

# repli : drapé contre le corps, réglé et vérifié aux trois âges et à toutes les étapes (docs/DRAGON_WINGS.md) ;
# retirer « fold » pour relancer la recherche de pose_s8
V3 = dict(w=wg, fold={"arm": [1.6732, 0.2063, 0.8459], "hand": [-0.2908, -0.1148, 0.7334]},
          pente=32, montee=8, ligne="milieu", close={"hand": {"k": 0.7, "parts": ["Plates", "Membrane", "Sprout"]},
                                                       "arm": {"k": 0.5, "parts": ["Membrane", "Sprout"]}})
finish_s8("Thornback_S8", "Thornback", out, rig, V3["fold"], {"Shine": "Neon"}, dark=(.34, .36, .34), v3=V3)
print("[dragon] Thornback_S8 ok")
