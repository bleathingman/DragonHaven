# Dragon Haven : Skydancer, dragon du vent peu commun (design original, même finition que l'Emberwing).
# Bébé dragon-serpent très léger : long corps fin en vague (le cou s'élève, le dos fait une bosse,
# la queue ondule), peau menthe (coque du Zephyr Egg), ventre en bandes crème, chevrons bleu-vert
# sur le dos, crête de petites plumes blanches de la nuque au bout de la queue. Grosse tête ronde,
# grands yeux bleu ciel, deux antennes lumineuses enroulées en spirale (les tourbillons de l'œuf),
# huppe de longues plumes blanches à pointe bleu-vert, plumes-oreilles sur les joues.
# Ailes longues et légères : bras fin, voile translucide, rangée de longues rémiges blanches à pointe
# bleu-vert et couvertures menthe, liseré de vent lumineux sur le bord d'attaque.
# Petites pattes courtes avec des chaussons de plumes. Tourbillons de vent lumineux sur les épaules et
# les hanches, ruban de vent qui s'enroule autour de la queue, éventail de plumes et deux rubans
# lumineux au bout de la queue (comme une queue de cerf-volant).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Stripe, Feather, Glow        (cou + poitrail + dos jusqu'aux hanches)
#   Head  : Skin, Belly, Stripe, Feather, Glow, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Horn, Feather
#   WingL / WingR : Skin, Membrane, Feather, Stripe, Glow
#   Tail1 : Skin, Belly, Stripe, Feather, Glow        Tail2 : Skin, Belly, Stripe, Feather, Glow
# Matières : Skin menthe, Belly crème, Stripe bleu-vert profond, Feather blanc, Glow souffle (Neon),
#   Horn nacre (griffes), Membrane voile menthe pâle translucide, Eye bleu ciel, Pupil, Shine blanc.
# Articulations (Skydancer_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2,
#   plus Gust (bout de la queue, point d'ancrage d'effets, comme Flame pour l'Emberwing).
# Le corps de serpent est réparti entre Body (rigide), Tail1 et Tail2 (qui ondulent en jeu).
# Usage : blender --background --factory-startup --python make_skydancer.py -- <dossier_sortie>
import sys, os, math, random, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(5)

# couleurs d'aperçu (Roblox recolore) : reprises du Zephyr Egg (coque menthe, souffle blanc, plumes)
set_palette({
    "Skin": (0.06, 0.5, 0.36, 0),          # menthe vive
    "Belly": (0.95, 0.86, 0.62, 0),        # crème
    "Stripe": (0.02, 0.26, 0.3, 0),        # bleu-vert profond
    "Feather": (0.96, 0.98, 1.0, 0),       # blanc plume
    "Glow": (0.72, 1.0, 0.95, 1.6),        # souffle de vent
    "Horn": (0.82, 0.86, 0.92, 0),         # nacre
    "Membrane": (0.55, 0.95, 0.85, 0),     # voile menthe pâle
    "Eye": (0.1, 0.5, 1.0, 0.5),           # bleu ciel
    "Pupil": (0.004, 0.008, 0.02, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Membrane", 0.55)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Skydancer
def catmull(ctrl, n_per):
    """Courbe de Catmull-Rom qui passe par tous les points de contrôle (axe du corps de serpent)."""
    P = [Vector(c) for c in ctrl]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    pts = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(n_per):
            t = k / n_per
            pts.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    pts.append(P[-2])
    return pts


class Spine:
    """Corps de serpent : axe lisse de la tête vers la queue, rayon variable, section ronde.
    s = 0..1 en abscisse curviligne. point(s, a, lift) : a en degrés autour de l'axe
    (0 = dos, 90 = flanc droit +X, 180 = ventre, -90 = flanc gauche)."""

    def __init__(self, ctrl, radii, n_per=24):
        self.P = catmull(ctrl, n_per)
        L = [0.0]
        for a, b in zip(self.P, self.P[1:]):
            L.append(L[-1] + (b - a).length)
        self.L = L[-1]
        self.S = [l / self.L for l in L]
        # rayon donné à chaque point de contrôle, interpolé en douceur entre eux
        self.rs = [(self.S[i * n_per], r) for i, r in enumerate(radii)]

    def center(self, s):
        s = min(max(s, 0.0), 1.0)
        i = min(max(bisect.bisect_right(self.S, s) - 1, 0), len(self.P) - 2)
        t = (s - self.S[i]) / max(1e-9, self.S[i + 1] - self.S[i])
        return self.P[i].lerp(self.P[i + 1], t)

    def frame(self, s):
        """Tangente (vers la queue), dessus (dos) et côté (+X)."""
        T = (self.center(s + 0.004) - self.center(s - 0.004)).normalized()
        U = (UP - T * T.dot(UP)).normalized()
        return T, U, U.cross(T)

    def r(self, s):
        rs = self.rs
        if s <= rs[0][0]:
            return rs[0][1]
        for (s0, r0), (s1, r1) in zip(rs, rs[1:]):
            if s <= s1:
                t = (s - s0) / (s1 - s0)
                t = t * t * (3 - 2 * t)
                return r0 + (r1 - r0) * t
        return rs[-1][1]

    def point(self, s, a, lift=0.0):
        c = self.center(s)
        T, U, Sd = self.frame(s)
        ar = math.radians(a)
        n = U * math.cos(ar) + Sd * math.sin(ar)
        return c + n * (self.r(s) + lift), n

    def s_at(self, y):
        """Abscisse du point de l'axe le plus proche du plan Y = y (le corps avance toujours vers -Y)."""
        best = min(range(len(self.P)), key=lambda i: abs(self.P[i].y - y))
        return self.S[best]

    def loft(self, name, s0, s1, nring=24, nseg=20):
        """Peau du segment [s0, s1] : anneaux le long de l'axe, bouts fermés."""
        bm = bmesh.new()
        rings = []
        for i in range(nring + 1):
            s = s0 + (s1 - s0) * i / nring
            rings.append([bm.verts.new(self.point(s, 360 * j / nseg)[0]) for j in range(nseg)])
        for i in range(nring):
            for j in range(nseg):
                k = (j + 1) % nseg
                bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][k], rings[i][k]))
        for ring, s in ((rings[0], s0), (rings[-1], s1)):
            c = bm.verts.new(self.center(s))
            for j in range(nseg):
                bm.faces.new((c, ring[j], ring[(j + 1) % nseg]))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        select_only(o)
        bpy.ops.object.shade_smooth()
        return o

    def patch(self, name, s0, s1, a0, a1, ns=6, na=8, lift=0.006, thick=0.026, dome=0.01, bevel=0.006,
              shear=0.0):
        """Plaque posée sur la peau ; shear décale l'abscisse selon |a| (chevrons pointés vers l'avant)."""
        bm = bmesh.new()
        grid = []
        for i in range(ns + 1):
            row = []
            for j in range(na + 1):
                a = a0 + (a1 - a0) * j / na
                s = s0 + (s1 - s0) * i / ns + shear * abs(a) / 90
                bulge = dome * math.sin(math.pi * i / ns) * math.sin(math.pi * j / na)
                row.append(bm.verts.new(self.point(s, a, lift + bulge)[0]))
            grid.append(row)
        for i in range(ns):
            for j in range(na):
                bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
        for f in bm.faces:     # normales vers l'extérieur (l'épaisseur pousse hors de la peau)
            c = f.calc_center_median()
            i = min(range(0, len(self.P), 4), key=lambda k: (self.P[k] - c).length)
            if f.normal.dot(c - self.P[i]) < 0:
                f.normal_flip()
        return solid_mesh(name, bm, thick, bevel, offset=1.0)


def feather(name, base, axis, normal, L, W, t0=0.0, t1=1.0, curl=0.1, fold=0.18, sweep=0.0, nl=7, nw=2,
            thick=0.018):
    """Plume plate en amande : base fine (tuyau caché dans la peau), pointe arrondie qui s'enroule vers
    normal (curl), creusée en V le long du rachis (fold). t0..t1 : morceau de la plume (pour la pointe
    d'une autre couleur). sweep : la pointe file sur le côté (+ côté = axis x normal)."""
    d = Vector(axis).normalized()
    n = Vector(normal)
    n = (n - d * n.dot(d)).normalized()
    w = d.cross(n)
    bm = bmesh.new()
    rows = []
    for i in range(nl + 1):
        t = t0 + (t1 - t0) * i / nl
        half = W * max(0.03, math.sin(math.pi * min(t, 1.0) ** 0.75) ** 0.6)
        row = []
        for j in range(nw + 1):
            u = -1 + 2 * j / nw
            p = (Vector(base) + d * (L * t) + w * (u * half + sweep * L * t * t)
                 + n * (curl * L * t * t + fold * abs(u) * half))
            row.append(bm.verts.new(p))
        rows.append(row)
    for i in range(nl):
        for j in range(nw):
            bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
    return solid_mesh(name, bm, thick, offset=0.0, smooth_deg=50)


def plume(part, tip_part, base, axis, normal, L, W, split=0.72, **kw):
    """Plume blanche à pointe colorée : deux morceaux jointifs (deux matières)."""
    add(part, feather("Plume", base, axis, normal, L, W, 0.0, split, nl=6, **kw))
    add(tip_part, feather("PlumeTip", base, axis, normal, L, W, split, 1.0, nl=3, **kw))


def swirl2d(side, scale=1.0, turns=1.2, n=14):
    """Tourbillon du Zephyr Egg dans un plan (x, y) : petite tige puis spirale qui rentre.
    Renvoie (points 2D, rayons)."""
    pts, radii = [(0.0, 0.0), (side * 0.03 * scale, 0.06 * scale)], [0.02, 0.024]
    for k in range(n):
        u = k / (n - 1)
        ang = -math.pi / 2 + side * u * 2 * math.pi * turns
        r = 0.13 * (1 - 0.75 * u)
        pts.append((r * math.cos(ang) * scale, (0.2 + r * math.sin(ang)) * scale))
        radii.append((0.024 * (1 - 0.55 * u) + 0.005) * scale)
    return pts, radii


def wind_ribbon(name, pts, width, normals, thick=0.014):
    """Ruban de vent plat et fin le long de pts, largeur (liste) dans la direction normals, bouts effilés."""
    base = [p - n * (w / 2) for p, n, w in zip(pts, normals, width)]
    top = [p + n * (w / 2) for p, n, w in zip(pts, normals, width)]
    return strip_fin(name, base, top, thick)


# ---------------------------------------------------------------- corps de serpent (une seule courbe)
CTRL = [
    (0, 0.8, 1.27),      # sous la tête (caché dans le crâne)
    (0, 0.68, 1.0),
    (0, 0.52, 0.72),
    (0, 0.3, 0.56),      # poitrail, pattes avant
    (0, 0.02, 0.6),
    (0, -0.28, 0.76),    # bosse du dos
    (0, -0.56, 0.66),
    (0, -0.8, 0.49),     # hanches, pattes arrière
    (0, -1.05, 0.4),
    (0.07, -1.34, 0.35),
    (0.15, -1.6, 0.42),
    (0.14, -1.86, 0.52),
    (0.06, -2.08, 0.62),
    (-0.02, -2.28, 0.74),  # bout de la queue
]
RADII = [0.15, 0.155, 0.185, 0.21, 0.2, 0.2, 0.195, 0.185, 0.16, 0.135, 0.11, 0.085, 0.06, 0.035]
sp = Spine(CTRL, RADII)
sB = sp.s_at(-0.93)   # fin du corps / articulation Tail1
sT = sp.s_at(-1.62)   # articulation Tail2
rig["Tail1"], rig["Tail2"] = sp.center(sB), sp.center(sT)
SEG = {"Body": (0.0, sB), "Tail1": (sB, sT), "Tail2": (sT, 1.0)}


def group_of(s):
    return "Body" if s < sB else ("Tail1" if s < sT else "Tail2")


add("Body_Skin", sp.loft("Body", 0.0, sB + 0.012, nring=34, nseg=20))
add("Tail1_Skin", sp.loft("Tail1", sB - 0.004, sT + 0.012, nring=18, nseg=18))
add("Tail2_Skin", sp.loft("Tail2", sT - 0.004, 1.0, nring=22, nseg=16))
# rotules qui cachent la jointure quand la queue ondule
add("Tail1_Skin", ellipsoid("Joint", sp.center(sB), (sp.r(sB) * 0.99,) * 3, 18, 10))
add("Tail2_Skin", ellipsoid("Joint", sp.center(sT), (sp.r(sT) * 0.99,) * 3, 14, 8))

# ventre : bandes crème du menton au bout de la queue
s = 0.035
while s < 0.985:
    g = group_of(s + 0.008)
    lo, hi = SEG[g]
    ds = 0.026 if s < sB else 0.022
    s0, s1 = max(s, lo + 0.002), min(s + ds, hi - 0.002)
    if s1 - s0 > 0.008:
        add(g + "_Belly", sp.patch("Belly", s0, s1, 128, 232, ns=2, na=6, lift=0.008, thick=0.022,
                                   dome=0.008, bevel=0.0))
    s += ds + 0.008

# chevrons bleu-vert profond sur le dos (les spirales de l'œuf), pointe vers la tête
for s in (0.2, 0.27, 0.34, 0.41, 0.48, 0.58, 0.65, 0.73, 0.8, 0.87):
    g = group_of(s)
    w = 0.018 if s < 0.6 else 0.014
    add(g + "_Stripe", sp.patch("Chevron", s, s + w, -88, 88, ns=1, na=10, lift=0.004, thick=0.016,
                                dome=0.0, bevel=0.0, shear=0.03))

# crête de plumes blanches de la nuque au bout de la queue (debout, couchées vers l'arrière)
for k, s in enumerate([0.03, 0.075, 0.12, 0.165, 0.235, 0.305, 0.375, 0.445, 0.53, 0.6, 0.67, 0.74, 0.81,
                       0.875, 0.93]):
    g = group_of(s)
    p, n = sp.point(s, 0, -0.03)
    T, U, Sd = sp.frame(s)
    size = 0.24 if s < 0.2 else (0.21 - 0.12 * (s - 0.2))
    add(g + "_Feather", feather("Crest", p, (n + T * 1.1), Sd, size, size * 0.36, curl=0.18, fold=0.0,
                                nl=6, nw=2, thick=0.022))

# tourbillons de vent lumineux sur les épaules et les hanches (à plat sur la peau)
for s_c, a_c, sc in ((sp.s_at(0.34), 66, 0.75), (sp.s_at(-0.72), 70, 0.7)):
    for side in (-1, 1):
        pts2, radii = swirl2d(side, sc)
        pts = []
        for x, y in pts2:
            # x : le long du corps (vers la tête), y : vers le dos (converti en degrés autour de l'axe)
            s = s_c - x / sp.L
            a = side * (a_c - math.degrees(y / sp.r(s_c)))
            pts.append(sp.point(s, a, 0.006)[0])
        add("Body_Glow", tube("Swirl", pts, radii, bevel_res=1, res_u=2))

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.88, 1.43), (0.31, 0.3, 0.28))
snout = Ell((0, 1.14, 1.33), (0.19, 0.22, 0.13))
jaw = Ell((0, 1.05, 1.25), (0.15, 0.18, 0.08))
add("Head_Skin", skull.mesh("Skull"))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))   # menton crème
rig["Head"] = Vector((0, 0.74, 1.2))

# marque en chevron sur le front (rappel du dos)
add("Head_Stripe", ell_patch("Brow", skull, lambda a, b: sph(a, b - 0.35 * abs(a)), -26, 26, 50, 60, na=10,
                             nb=2, lift=0.006, thick=0.02, dome=0.0, bevel=0.0))
for side in (-1, 1):
    # arcades
    add("Head_Stripe", ell_patch("BrowRidge", skull, sph, side * 22, side * 52, 31, 41, na=6, nb=2,
                                 lift=0.01, thick=0.036, dome=0.014))
    # grands yeux bleu ciel, pupille ronde, deux reflets
    p, n = skull.point(sph(side * 36, 12))
    q = n.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - n * 0.02, (0.11, 0.126, 0.072), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + n * 0.036, (0.06, 0.078, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + n * 0.056 + Vector((side * 0.012, 0.0, 0.04)), (0.024,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + n * 0.058 + Vector((-side * 0.02, 0.0, -0.026)), (0.011,) * 3, 8, 5))
    # antennes de vent lumineuses : tige qui monte, puis tourbillon dans un plan de profil
    b, _ = skull.point(sph(side * 24, 56), -0.02)
    pts2, radii = swirl2d(-1, 1.2, turns=1.15)
    out_ax = X(side, (0.35, 0, 0)).normalized()
    up_ax = (UP + BACK * 0.15).normalized()
    back_ax = (BACK - up_ax * BACK.dot(up_ax)).normalized()
    pts = [b + back_ax * x + up_ax * y + out_ax * (0.42 * y) for x, y in pts2]   # écartées en V
    add("Head_Glow", tube("Antenna", pts, [r * 1.05 for r in radii], bevel_res=1, res_u=2))
    # plumes-oreilles sur les joues, rejetées vers l'arrière
    for k, (el, L) in enumerate(((16, 0.3), (-4, 0.24))):
        b, n = skull.point(sph(side * 100, el), -0.03)
        plume("Head_Feather", "Head_Stripe", b, X(side, (0.55, -1, 0.3 - 0.25 * k)), X(side, (-0.2, 0, 1)),
              L, 0.095, curl=0.12, fold=0.2, sweep=0.0, thick=0.02)
    # narines
    p, n = snout.point(sph(side * 26, 32))
    add("Head_Pupil", ellipsoid("Nostril", p - n * 0.004, (0.022, 0.016, 0.01), 8, 5, n.to_track_quat("Z", "Y")))
# huppe : trois longues plumes blanches à pointe bleu-vert, au sommet et à l'arrière du crâne
for k, (az, el, L) in enumerate(((0, 70, 0.5), (-16, 52, 0.42), (16, 52, 0.42))):
    b, n = skull.point(sph(180 + az, el), -0.04)
    d = (BACK + UP * (0.5 - 0.2 * abs(az) / 16) + Vector((-az / 30, 0, 0))).normalized()
    plume("Head_Feather", "Head_Stripe", b, d, UP + BACK * 0.3, L, 0.115, curl=0.22, fold=0.2, thick=0.022)
# petit sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -30 + 9 * (abs(a) / 46) ** 2), 0.002)[0]
                                 for a in range(-44, 45, 8)], [0.009] * 12, bevel_res=1, res_u=2))

# ---------------------------------------------------------------- petites pattes (courtes, chaussons de plumes)
LEGS = {"FL": (-1, 0.3), "FR": (1, 0.3), "BL": (-1, -0.8), "BR": (1, -0.8)}
for tag, (side, y) in LEGS.items():
    g = "Leg" + tag
    s = sp.s_at(y)
    c = sp.center(s)
    hip = Vector((side * 0.12, y, c.z - 0.06))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.05, 0.0, -0.05)), (0.085, 0.11, 0.12))
    add(g + "_Skin", thigh.mesh("Thigh", 16, 10))
    ankle = Vector((side * 0.19, y + 0.02, 0.08))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.015, 0)), ankle],
                          [0.075, 0.065, 0.06], bevel_res=2, res_u=4))
    foot = Ell((side * 0.19, y + 0.07, 0.05), (0.08, 0.1, 0.05))
    add(g + "_Skin", foot.mesh("Foot", 14, 8))
    for a in (-30, 0, 30):
        b, n = foot.point(sph(a, 10), -0.01)
        add(g + "_Horn", cone("Claw", b, sph(a * 0.6, -35), 0.07, 0.024))
    # chausson de plumes blanches à la cheville
    for a in (-50, 0, 50, 130, 230):
        d = sph(side * 90 + a, 0)
        add(g + "_Feather", feather("Cuff", ankle + Vector((0, 0, 0.03)) + d * 0.04, d + UP * 0.35 + BACK * 0.3,
                                    UP, 0.085, 0.035, curl=0.25, fold=0.0, nl=4, nw=2, thick=0.016))

# ---------------------------------------------------------------- longues ailes légères (rémiges + voile)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S = X(side, (0.13, 0.24, 0.76))
    W = X(side, (0.5, 0.16, 1.16))
    H = X(side, (1.04, -0.16, 1.62))
    rig[g] = S
    arm = [S, (S + W) / 2 + Vector((0, 0.03, 0.04)), W, (W + H) / 2 + Vector((0, 0.02, 0.05)), H]
    add(g + "_Skin", tube("Arm", arm, [0.05, 0.045, 0.04, 0.03, 0.018], bevel_res=2, res_u=4))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.05, 0.05, 0.05), 12, 8))
    # rémiges : de la main vers l'épaule, de plus en plus courtes et de moins en moins écartées
    roots = []
    N = 8
    for k in range(N):
        t = k / (N - 1)
        b = H.lerp(W, min(1, t * 1.7)) if t < 0.59 else W.lerp(S, (t - 0.59) / 0.41 * 0.75)
        out_k = (1 - t) ** 1.4
        d = (X(side, (0.6 * out_k, 0, 0)) + BACK * (0.5 + 0.4 * t) - UP * (0.42 + 0.2 * t)).normalized()
        fn = (H - S).cross(d).normalized()     # normale de la plume : vers le haut et l'extérieur
        if fn.z < 0:
            fn = -fn
        L = 0.76 - 0.36 * t
        roots.append((b, d, L, fn))
        plume(g + "_Feather", g + "_Stripe", b - d * 0.04, d, fn, L, 0.13 - 0.03 * t, split=0.74, curl=-0.06,
              fold=0.12, sweep=side * 0.04 * (1 - t), thick=0.02)
    # couvertures menthe, plus courtes, qui couvrent la base des rémiges
    for k in range(N - 1):
        b0, d0, L0, n0 = roots[k]
        b1, d1, L1, n1 = roots[k + 1]
        nn = (n0 + n1).normalized()
        b = (b0 + b1) / 2 + nn * 0.025
        d = (d0 + d1).normalized()
        add(g + "_Skin", feather("Covert", b - d * 0.03, d, nn, (L0 + L1) * 0.24, 0.095, curl=-0.1, fold=0.1,
                                 nl=4, nw=2, thick=0.022))
    # voile translucide entre le bras et le corps (derrière les plumes)
    R = X(side, (0.1, -0.22, 0.76))
    edge = [r[0] + r[1] * r[2] * 0.55 for r in roots[3:]]
    outline = [S, W] + [H + roots[0][1] * 0.3] + edge + [R]
    add(g + "_Membrane", fan_membrane("Veil", S.lerp(W, 0.5) + BACK * 0.25, outline, 0.016, closed=True))
    # liseré de vent lumineux sur le bord d'attaque, qui se termine en petite boucle
    lead = [p + Vector((0, 0.045, 0.03)) for p in arm[1:]]
    tipd = (H - W).normalized()
    curl = [H + Vector((0, 0.05, 0.03)) + tipd * 0.08 + UP * 0.05, H + tipd * 0.1 + UP * 0.12 + BACK * 0.04,
            H + tipd * 0.04 + UP * 0.12 + BACK * 0.02]
    add(g + "_Glow", tube("Lead", lead + curl, [0.016, 0.017, 0.015, 0.012, 0.011, 0.009, 0.006],
                          bevel_res=1, res_u=4))
    add(g + "_Feather", cone("Thumb", W, X(side, (0.2, 0.6, 0.75)), 0.1, 0.03))

# ---------------------------------------------------------------- ruban de vent autour de la queue
pts, nrm, wid = [], [], []
M = 30
for k in range(M + 1):
    u = k / M
    s = sT + 0.01 + (0.97 - sT - 0.01) * u
    T, U, Sd = sp.frame(s)
    th = math.radians(-60 + 420 * u)
    radial = U * math.cos(th) + Sd * math.sin(th)
    pts.append(sp.center(s) + radial * (sp.r(s) + 0.07 + 0.03 * math.sin(math.pi * u)))
    nrm.append(T)
    wid.append(0.04 * math.sin(math.pi * min(1, u * 1.15)) ** 0.5 + 0.004)
add("Tail2_Glow", wind_ribbon("Ribbon", pts, wid, nrm))
# le ruban flotte autour de la queue sans la toucher : c'est voulu (pièces ancrées en jeu)

# ---------------------------------------------------------------- bout de la queue : éventail de plumes
tip = sp.center(1.0)
T, U, Sd = sp.frame(0.985)
rig["Gust"] = tip + T * 0.3
fanx = (U * 0.9 + Sd * 0.42).normalized()     # plan de l'éventail presque vertical : lisible de profil et de dos
for k, ang in enumerate((-62, -31, 0, 31, 62)):
    a = math.radians(ang)
    d = (T * math.cos(a) + fanx * math.sin(a)).normalized()
    L = 0.6 - 0.08 * abs(ang) / 31
    plume("Tail2_Feather", "Tail2_Stripe", tip - d * 0.08, d, fanx.cross(T), L, 0.14, split=0.7, curl=0.08,
          fold=0.15, thick=0.022)
add("Tail2_Skin", ellipsoid("TipBulb", tip, (0.07, 0.07, 0.07), 12, 8))
# deux rubans lumineux qui flottent derrière (queue de cerf-volant)
for side in (-1, 1):
    pts, nrm, wid = [], [], []
    for k in range(13):
        u = k / 12
        p = (tip + (T + BACK).normalized() * (0.05 + 0.42 * u) + Sd * (side * (0.08 + 0.1 * u))
             + UP * (0.07 * math.sin(u * 6 + side) - 0.12 * u))
        pts.append(p)
        nrm.append(U * math.cos(u * 2) + Sd * math.sin(u * 2) * side)
        wid.append(0.04 * (1 - u) ** 0.7 + 0.006)
    add("Tail2_Glow", wind_ribbon("Streamer", pts, wid, nrm))

parts = build_parts()
export("Skydancer", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        # les pièces nées d'un ellipsoïde orienté sont en mode QUATERNION : retour en XYZ obligatoire
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Skydancer", out, (0.05, -0.5, 0.8), [
    ("preview", (3.6, 3.9, 2.4)),
    ("side", (6.4, -0.5, 1.4)),
    ("back", (-3.4, -4.8, 3.0)),
])
dbg = os.environ.get("SKY_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.95, 1.35), [("head", (1.0, 2.7, 1.7))], size=480)
    render_previews("dbg", dbg, (0.0, -2.4, 0.8), [("tail", (2.6, -2.6, 1.4))], size=480)
print("[dragon] Skydancer ok")
