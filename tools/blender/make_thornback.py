# Dragon Haven : Thornback, dragon de nature commun (design original, même finition que l'Emberwing).
# Bébé trapu et costaud : corps large et bas, pattes courtes et épaisses, cou court, grosse tête
# ronde au museau large et aux joues rebondies, grands yeux miel à pupille ronde.
# Peau vert mousse, selle de plaques vert forêt sur le dos, ventre en bandes d'écorce claire,
# marques vert forêt en forme de feuille sur les flancs. Signature : une rangée d'épines-feuilles
# dentelées (bord en dents de scie, nervures de sève lumineuses) de la nuque au bout de la queue.
# Petites cornes d'écorce annelées d'où pousse une feuille, oreilles en feuilles tombantes, fleur
# rose près de la corne droite. Ailes faites de trois grandes feuilles nervurées sur un bras court.
# Liane enroulée autour des pattes avant. La queue se termine par un bouquet de feuilles et une fleur.
# Cohérent avec le Verdant Egg (coque mousse, sève vert-doré, feuilles, fleurs roses).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Moss, Belly, Leaf, Glow
#   Head  : Skin, Moss, Belly, Bark, Leaf, Glow, Flower, Eye, Pupil, Shine
#   LegFL / LegFR : Skin, Bark, Leaf (liane)    LegBL / LegBR : Skin, Bark
# Total : 42 pièces, environ 26 000 triangles (plus grosse pièce : Body_Leaf, ~2 500).
# Aperçus : les gros plans de contrôle s'obtiennent avec la variable THORN_DEBUG=<dossier>.
#   WingL / WingR (ailes-feuilles) : Skin, Bark, Leaf, Glow
#   Tail1 : Skin, Belly, Leaf, Glow             Tail2 : Skin, Belly, Leaf, Glow, Flower
# Articulations (Thornback_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Pas de Flame : le bout de la queue porte un bouquet de feuilles (groupe Tail2).
# Usage : blender --background --factory-startup --python make_thornback.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()

# couleurs d'aperçu (Roblox recolore) : reprises du Verdant Egg (coque mousse, sève, feuilles, fleurs)
set_palette({
    "Skin": (0.032, 0.16, 0.035, 0),      # vert mousse (coque du Verdant Egg, un ton plus profond)
    "Moss": (0.01, 0.055, 0.016, 0),      # vert forêt (selle du dos, arcades, genoux)
    "Leaf": (0.3, 0.72, 0.06, 0),         # vert feuille tendre (épines-feuilles, taches)
    "Belly": (0.6, 0.4, 0.17, 0),         # écorce claire (ventre, menton)
    "Bark": (0.1, 0.045, 0.02, 0),        # écorce sombre (cornes, griffes)
    "Glow": (0.6, 1.0, 0.1, 1.6),         # sève vert-doré
    "Flower": (1.0, 0.27, 0.52, 0),       # rose (fleurs de l'œuf)
    "Eye": (1.0, 0.6, 0.06, 0.5),         # miel
    "Pupil": (0.01, 0.008, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Thornback
class Leaf:
    """Feuille pointue posée à base, qui pousse vers axis. normal = côté creux (le bord se relève
    vers lui : fold) et vers lequel la pointe s'enroule (curl, négatif = pointe qui retombe).
    W = demi-largeur maximale. teeth > 0 : bord en dents de scie (épines-feuilles).
    point(t, s, lift) : point de la feuille (t = 0 base -> 1 pointe, s = -1..1 d'un bord à l'autre,
    lift = décalage vers le creux), pour poser nervures et fleurs."""

    def __init__(self, name, base, axis, normal, L, W, fold=0.25, curl=0.12, teeth=0, amp=0.35,
                 thick=0.03, nl=10, nw=2, shape=(0.55, 0.95)):
        self.base, self.L, self.W, self.fold, self.curl = Vector(base), L, W, fold, curl
        self.teeth, self.amp, self.shape = teeth, amp, shape
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        a, b = shape
        tm = a / (a + b)
        self.norm = tm ** a * (1 - tm) ** b
        ts = [i / nl for i in range(nl + 1)]
        for k in range(1, teeth + 1):          # deux rangées serrées à chaque cran : dent bien nette
            td = (k - 0.35) / teeth
            if 0.1 < td < 0.93:
                ts += [td - 0.014, td + 0.004]
        ts.sort()
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(t, j / nw)) for j in range(-nw, nw + 1)] for t in ts]
        for i in range(len(ts) - 1):
            for j in range(2 * nw):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=60)

    def width(self, t):
        a, b = self.shape
        w = self.W * (t ** a * (1 - t) ** b) / self.norm
        if self.teeth and 0.1 < t < 0.93:
            w *= 1 + self.amp * ((t * self.teeth + 0.35) % 1.0)   # dents tournées vers la pointe
        return max(w, 0.004)

    def point(self, t, s, lift=0.0):
        w = self.width(t)
        return (self.base + self.axis * (t * self.L) + self.n * (self.curl * self.L * t * t)
                + self.side * (s * w) + self.n * (self.fold * abs(s) ** 1.5 * w + lift))


def leaf(part, glow, *args, rib=0.012, veins=0, lifts=(0.0,), vr=0.006, **kw):
    """Feuille + nervure centrale lumineuse (+ nervures secondaires) ajoutées aux pièces.
    La nervure centrale est dans le plan médian : rib > demi-épaisseur pour dépasser des deux faces.
    Les nervures secondaires (rayon vr) sont posées sur les faces données par lifts (+ creux, - dos)."""
    lf = Leaf(*args, **kw)
    add(part, lf.obj)
    ts = (0.02, 0.3, 0.6, 0.86)
    add(glow, tube("Rib", [lf.point(t, 0) for t in ts], [rib * 1.1, rib * 0.95, rib * 0.72, rib * 0.4],
                   bevel_res=0, res_u=2))
    for k in range(veins):
        t = 0.2 + 0.46 * k / max(1, veins - 1) if veins > 1 else 0.32
        for s in (-1, 1):
            for lift in lifts:
                add(glow, tube("Vein", [lf.point(t, 0, lift), lf.point(t + 0.1, s * 0.45, lift),
                                        lf.point(t + 0.17, s * 0.74, lift)], [vr, vr * 0.8, vr * 0.5],
                               bevel_res=0, poly=True))
    return lf


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def flower(petal_part, heart_part, c, nrm, r, spin=0.0, petals=5):
    """Fleur à cinq pétales arrondis autour de nrm, cœur de sève lumineux (comme sur l'œuf)."""
    nrm = Vector(nrm).normalized()
    ref = Vector((1, 0, 0)) if abs(nrm.x) < 0.9 else Vector((0, 1, 0))
    u = (ref - nrm * ref.dot(nrm)).normalized()
    v = nrm.cross(u)
    for k in range(petals):
        a = spin + 2 * math.pi * k / petals
        d = u * math.cos(a) + v * math.sin(a)
        dd = (d + nrm * 0.3).normalized()
        add(petal_part, ellipsoid("Petal", c + dd * r * 0.62, (r * 0.42, r * 0.64, r * 0.18), 8, 5,
                                  frame(nrm, dd)))
    add(heart_part, ellipsoid("Heart", c + nrm * r * 0.14, (r * 0.32,) * 3, 10, 6))


def dapple(part, p, nrm, rx, ry, fwd=(0, 1, 0)):
    """Tache aplatie posée sur la peau."""
    add(part, ellipsoid("Dapple", p, (rx, ry, 0.014), 10, 5, frame(nrm, fwd)))


def top_z(y):
    """Hauteur du dos (corps + poitrail) dans le plan médian."""
    z = 0.0
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            z = max(z, e.c.z + e.r.z * math.sqrt(1 - dy * dy))
    return z


# ---------------------------------------------------------------- corps (large, bas et trapu)
body = Ell((0, -0.06, 0.56), (0.5, 0.62, 0.42))
chest = Ell((0, 0.3, 0.64), (0.45, 0.38, 0.42))
add("Body_Skin", body.mesh("Body", 24, 12))
add("Body_Skin", chest.mesh("Chest", 22, 12))

# ventre et poitrail : bandes d'écorce claire qui se chevauchent
bands = [(-150, -124), (-120, -95), (-91, -66), (-62, -37), (-33, -8)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -38, 38, t0, t1, na=6, nb=3,
                                lift=0.012, thick=0.032, dome=0.014))

# dos : selle de plaques vert forêt d'où sortent les épines-feuilles
for k, t in enumerate(range(26, 166, 20)):
    add("Body_Moss", ell_patch(f"Back{k}", body, sphx, -32, 32, t, t + 23, na=6, nb=2,
                               lift=0.01 + 0.002 * k, thick=0.035, dome=0.022))

# marques vert forêt en forme de feuille qui descendent de la selle sur les flancs (camouflage
# de sous-bois), chacune avec une nervure vert tendre
def leaf_mark(side, az0, el0, length, half, lean=10):
    def fn(a, b):
        w = max(0.6, half * math.sin(math.pi * min(1.0, a ** 0.75)) ** 0.8)
        return sph(side * (az0 + lean * a + b * w), el0 - a * length)
    add("Body_Moss", ell_patch("LeafMark", body, fn, 0.0, 1.0, -1, 1, na=7, nb=2, lift=0.006, thick=0.02,
                               dome=0.006, bevel=0.0))
    pts = [body.point(fn(a, 0), 0.02)[0] for a in (0.08, 0.35, 0.62, 0.86)]
    add("Body_Leaf", tube("MarkRib", pts, [0.011, 0.009, 0.007, 0.004], bevel_res=1, res_u=2))


for side in (-1, 1):
    for az0, el0, length, half in ((74, 50, 38, 10), (104, 52, 44, 12), (134, 48, 36, 10)):
        leaf_mark(side, az0, el0, length, half)
    p, nrm = chest.point(sph(side * 64, 36), 0.004)     # une tache vert tendre sur l'épaule
    dapple("Body_Leaf", p, nrm, 0.045, 0.06)

# rangée d'épines-feuilles dentelées le long de l'échine (penchées vers l'arrière, en quinconce)
n_sp = 6
for k in range(n_sp):
    s = k / (n_sp - 1)
    y = 0.34 - 0.84 * s
    L = 0.3 + 0.18 * math.sin(math.pi * (0.25 + 0.7 * s))
    side = 1 if k % 2 else -1
    base = Vector((0, y, top_z(y) - 0.06))
    leaf("Body_Leaf", "Body_Glow", "Spine", base, Vector((side * 0.1, -0.62, 1)), (side, 0, 0), L, 0.3 * L,
         fold=0.14, curl=0.05, teeth=3, thick=0.03, nl=8, nw=2, rib=0.022, veins=1, lifts=(0.016, -0.016),
         vr=0.0075)

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.42, 0.78)), Vector((0, 0.55, 0.95)), Vector((0, 0.64, 1.08))]
add("Body_Skin", tube("Neck", neck_pts, [0.27, 0.25, 0.22], bevel_res=3, res_u=5))
neck = Ell((0, 0.56, 0.94), (0.23, 0.22, 0.23))
for k, t in enumerate((-35, -10, 15)):   # gorge en écorce claire
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=6, nb=2,
                                lift=0.008, thick=0.026))
p, nrm = neck.point(sphx(0, 125), -0.05)   # la rangée continue sur la nuque
leaf("Body_Leaf", "Body_Glow", "NeckSpine", p, Vector((0.1, -0.7, 1)), (1, 0, 0), 0.24, 0.07,
     fold=0.14, curl=0.05, teeth=2, thick=0.028, nl=10, nw=1, rib=0.018)

# ---------------------------------------------------------------- tête (grosse, ronde, museau large)
skull = Ell((0, 0.8, 1.32), (0.38, 0.34, 0.3))
snout = Ell((0, 1.08, 1.2), (0.28, 0.25, 0.16))
jaw = Ell((0, 1.0, 1.1), (0.24, 0.22, 0.105))
add("Head_Skin", skull.mesh("Skull", 24, 12))
add("Head_Skin", snout.mesh("Snout", 22, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))        # menton écorce claire
rig["Head"] = Vector((0, 0.62, 1.1))

# bande vert forêt du front à la nuque, deux épines-feuilles sur le crâne
add("Head_Moss", ell_patch("Cap", skull, sphx, -17, 17, 46, 150, na=3, nb=10, lift=0.006, thick=0.026,
                           dome=0.014))
for k, t in enumerate((92, 122)):
    p, nrm = skull.point(sphx(0, t), -0.04)
    side = 1 if k % 2 else -1
    L = 0.2 + 0.04 * k
    leaf("Head_Leaf", "Head_Glow", "CrownSpine", p, Vector((side * 0.1, -0.5, 1)), (side, 0, 0), L, 0.3 * L,
         fold=0.14, curl=0.05, teeth=2, thick=0.028, nl=10, nw=1, rib=0.017)

for side in (-1, 1):
    # arcades sourcilières vert forêt
    add("Head_Moss", ell_patch("Brow", skull, sph, side * 20, side * 52, 30, 40, na=6, nb=2,
                               lift=0.008, thick=0.038, dome=0.016))
    # grands yeux miel, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 35, 11))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.115, 0.13, 0.075), 18, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.068, 0.08, 0.03), 12, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # petites cornes d'écorce annelées, courbées vers l'arrière ; une feuille pousse sur chacune
    b, _ = skull.point(sph(side * 32, 50), -0.03)
    hp = [b, b + X(side, (0.03, -0.04, 0.1)), b + X(side, (0.07, -0.12, 0.17)), b + X(side, (0.09, -0.22, 0.18))]
    add("Head_Bark", curved_cone("Horn", hp, 0.075, sides_res=2))
    for k, r in enumerate((0.066, 0.05)):
        c = bez3(hp[0], hp[1], hp[2], hp[3], 0.18 + 0.27 * k)
        dn = bez3(hp[0], hp[1], hp[2], hp[3], 0.22 + 0.27 * k) - c
        add("Head_Bark", ellipsoid("HornRing", c, (r, r, r * 0.38), 10, 3, frame(dn, (0, 1, 0))))
    hb = bez3(hp[0], hp[1], hp[2], hp[3], 0.55) + X(side, (0.03, 0.0, 0.0))
    leaf("Head_Leaf", "Head_Glow", "HornLeaf", hb, X(side, (1, 0.25, 0.75)), X(side, (-0.2, 0.9, 0.3)),
         0.2, 0.07, fold=0.3, curl=0.15, thick=0.022, nl=8, nw=1, rib=0.013)
    # oreilles en feuilles tombantes derrière les joues, face tournée vers l'avant
    root, nr = skull.point(sph(side * 106, 16), -0.04)
    leaf("Head_Leaf", "Head_Glow", "EarLeaf", root, X(side, (1, -0.35, -0.12)), X(side, (0.15, 0.85, 0.5)),
         0.36, 0.12, fold=0.32, curl=-0.1, thick=0.026, nl=10, nw=1, rib=0.015, veins=2, lifts=(0.014,))
    root2, _ = skull.point(sph(side * 122, 36), -0.04)
    leaf("Head_Leaf", "Head_Glow", "EarLeaf2", root2, X(side, (0.8, -0.6, 0.4)), X(side, (0.0, 0.7, 0.7)),
         0.24, 0.08, fold=0.32, curl=-0.08, thick=0.024, nl=8, nw=1, rib=0.013)
    # joues rebondies (bébé trapu)
    p, nrm = skull.point(sph(side * 58, -22), -0.06)
    add("Head_Skin", ellipsoid("Cheek", p, (0.12, 0.12, 0.1), 12, 8))
    # narines
    p, nrm = snout.point(sph(side * 24, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.024, 0.017, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# grand sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -22 + 9 * (abs(a) / 32) ** 2), 0.002)[0]
                                 for a in range(-32, 33, 8)], [0.01] * 9, bevel_res=1, res_u=1))
# fleur rose près de la corne droite (côté visible de l'aperçu)
p, nrm = skull.point(sph(58, 40), 0.0)
flower("Head_Flower", "Head_Glow", p + nrm * 0.02, (nrm + UP * 0.4), 0.09, spin=0.4)

# ---------------------------------------------------------------- pattes (courtes, épaisses, écartées)
LEGS = {"FL": (-1, 0.3), "FR": (1, 0.3), "BL": (-1, -0.36), "BR": (1, -0.36)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.33, y, 0.46))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.2, 0.28, 0.26) if back else (0.18, 0.21, 0.22))
    add(g + "_Skin", thigh.mesh("Thigh", 14, 10))
    ankle = Vector((side * 0.43, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.16, 0.145, 0.13], bevel_res=2, res_u=4))
    foot = Ell((side * 0.43, y + 0.08, 0.075), (0.165, 0.19, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 12, 8))
    # trois gros orteils ronds, griffes d'écorce émoussées
    for a in (-36, 0, 36):
        b, _ = foot.point(sph(a, 6), -0.014)
        add(g + "_Skin", ellipsoid("Toe", b, (0.052, 0.055, 0.046), 8, 4))
        d = sph(a * 0.8, -14)
        add(g + "_Bark", cone("Claw", b + d * 0.035, d, 0.075, 0.03, verts=8, smooth=True))
    if not back:
        # liane enroulée autour de la patte avant, deux petites feuilles
        c0 = thigh.c + Vector((0, 0, -0.04))
        pts = []
        for k in range(11):
            s = k / 10
            c = c0.lerp(ankle + Vector((0, 0, 0.04)), s)
            r = 0.155 - 0.02 * s + 0.01
            a = math.radians(-60 + 380 * s) * side
            pts.append(c + Vector((math.sin(a) * r, math.cos(a) * r, 0)))
        add(g + "_Leaf", tube("Vine", pts, [0.02] * 11, bevel_res=1, res_u=1))
        for i in (3, 8):
            d = pts[i] - c0.lerp(ankle, i / 10)
            d.z = 0
            d.normalize()
            lf = Leaf("VineLeaf", pts[i], d + UP * 0.5, -d + UP * 0.6, 0.15, 0.05,
                      fold=0.3, curl=0.15, thick=0.02, nl=6, nw=1)
            add(g + "_Leaf", lf.obj)

# ---------------------------------------------------------------- ailes-feuilles (trois grandes feuilles)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.3, 0.2, 0.9)), X(side, (0.54, 0.12, 1.13))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.03, 0.04)), W], [0.075, 0.064, 0.05], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.06,) * 3, 12, 8))
    add(g + "_Bark", cone("Thumb", W + X(side, (0.0, 0.03, 0.02)), X(side, (0.3, 0.7, 0.6)), 0.11, 0.035, verts=8,
                          smooth=True))
    dirs = (X(side, (0.75, -0.1, 0.8)), X(side, (0.95, -0.55, 0.35)), X(side, (0.6, -0.95, 0.0)))
    nw_ = dirs[0].cross(dirs[2]).normalized()
    if nw_.z < 0:
        nw_ = -nw_
    for k, (d, L, Wd) in enumerate(zip(dirs, (0.66, 0.6, 0.46), (0.19, 0.17, 0.13))):
        leaf(g + "_Leaf", g + "_Glow", "WingLeaf", W + nw_ * (0.014 * (k - 1)), d, nw_, L, Wd,
             fold=0.2, curl=-0.08, thick=0.026, nl=10, nw=2, rib=0.016, veins=2, lifts=(0.014, -0.014),
             vr=0.0065)

# ---------------------------------------------------------------- queue épaisse (deux segments) et bouquet
T1 = [(0, -0.56, 0.5), (0, -0.86, 0.38), (0, -1.08, 0.28), (0.02, -1.26, 0.25)]
T2 = [(0.02, -1.2, 0.26), (0.06, -1.44, 0.22), (0.2, -1.64, 0.25), (0.36, -1.75, 0.37)]
R1, R2 = (0.28, 0.17), (0.17, 0.085)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s ** 0.9


def tail_frame(T, s):
    """Point de l'axe, direction (vers le bout) et côté (+X local) de la queue."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, d.cross(UP).normalized()


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    # plaques d'écorce claire sous la queue (le ventre continue)
    for s in ((0.15, 0.45, 0.75) if g == "Tail1" else (0.12, 0.42, 0.72)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        w = math.degrees(0.05 / r)
        o = ell_patch("TailBelly", Ell(p, (r, r, r)), sphx, -50, 50, -90 - w, -90 + w, na=6, nb=1,
                      lift=0.008, thick=0.024, dome=0.008, bevel=0.006)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Belly", o)
    # une tache vert tendre de chaque côté
    p, d, sd = tail_frame(T, 0.5)
    r = tail_r(R, 0.5)
    for side in (-1, 1):
        nr = (sd * side * 0.9 + UP * 0.45).normalized()
        sz = 0.05 * (1 if g == "Tail1" else 0.7)
        add(g + "_Leaf", ellipsoid("TailDapple", p + nr * r, (sz, sz * 1.35, sz * 0.28), 10, 5, frame(nr, d)))
    # épines-feuilles qui continuent sur la queue
    for k, s in enumerate((0.15, 0.6) if g == "Tail1" else (0.2, 0.62)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        side = 1 if (k + (g == "Tail2")) % 2 else -1
        L = (0.3 - 0.06 * k) if g == "Tail1" else (0.17 - 0.03 * k)
        leaf(g + "_Leaf", g + "_Glow", "TailSpine", p + UP * (r - 0.05),
             (UP - d * 0.7 + Vector((side * 0.1, 0, 0))), (side, 0, 0), L, 0.3 * L, fold=0.14, curl=0.05,
             teeth=3 if g == "Tail1" else 2, thick=0.028, nl=10, nw=1, rib=0.019 if g == "Tail1" else 0.016)

# bouquet de feuilles au bout de la queue, avec une fleur rose au cœur
tip, d, sd = tail_frame(T2, 1.0)
add("Tail2_Skin", ellipsoid("TailKnob", tip, (0.085,) * 3, 14, 8))
# le bouquet se dresse vers le haut comme une jeune pousse : 5 feuilles en couronne, creux vers
# l'intérieur, pointes qui s'ouvrent vers l'extérieur ; la fleur s'ouvre au milieu
updir = (d * 0.45 + UP).normalized()
u = (sd - updir * sd.dot(updir)).normalized()
v = updir.cross(u)
for k in range(5):
    ar = math.radians(18 + 72 * k)
    radial = u * math.cos(ar) + v * math.sin(ar)
    tilt = math.radians(52 if k % 2 else 44)
    ax = updir * math.cos(tilt) + radial * math.sin(tilt)
    inward = updir * math.sin(tilt) - radial * math.cos(tilt)
    L = 0.42 if k % 2 == 0 else 0.35
    leaf("Tail2_Leaf", "Tail2_Glow", "TuftLeaf", tip + radial * 0.045, ax, inward, L, 0.3 * L,
         fold=0.2, curl=-0.14, thick=0.026, nl=10, nw=2, rib=0.015, veins=2, lifts=(0.014,), vr=0.006)
flower("Tail2_Flower", "Tail2_Glow", tip + updir * 0.17, updir + d * 0.25, 0.13, spin=0.3)

parts = build_parts()
export("Thornback", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        # les pièces nées d'un ellipsoïde orienté (yeux, pupilles) sont en mode QUATERNION :
        # sans ce retour en XYZ, rotation_euler ne les tournerait pas avec le reste de la tête
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Thornback", out, (0.05, -0.3, 0.7), [
    ("preview", (2.9, 3.15, 1.9)),
    ("side", (5.4, -0.3, 1.3)),
    ("back", (-3.0, -4.1, 2.6)),
])
dbg = os.environ.get("THORN_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.9, 1.2), [("head", (0.9, 2.6, 1.5))], size=480)
    render_previews("dbg", dbg, (0.35, -1.95, 0.4), [("tail", (1.6, -2.2, 1.3)), ("tail2", (-0.6, -3.2, 1.2))],
                    size=480)
print("[dragon] Thornback ok")
