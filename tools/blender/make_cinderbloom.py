# Dragon Haven : Cinderbloom, hybride Feu + Nature, rare (design original, même finition que l'Emberwing).
# « Des fleurs aux pétales de feu poussent sur son dos. Elles ne brûlent jamais les plantes autour. »
# Né du croisement Emberwing x Thornback : il garde le corps trapu et végétal du Thornback (peau d'écorce
# rousse, selle de mousse sur le dos, ventre en bandes d'écorce claire) et la braise de l'Emberwing
# (fissures de braise sur les flancs et les cuisses, lueur entre les bandes du ventre, sourire de braise).
# Signature : trois grandes fleurs-flammes sur le dos (pétales de feu en tulipe, cœur doré), chacune posée
# sur une collerette de feuilles vertes intactes. Toutes ses feuilles ont le bord qui rougeoie comme une
# braise (sans jamais se consumer). Grosse tête ronde, grands yeux vert tendre, cornes d'écorce annelées,
# oreilles-feuilles tombantes, un bouton de fleur-flamme sur le front. Ailes en « branche » : doigts de
# brindilles d'écorce, membrane vert feuille nervurée de braise, bord de fuite rougeoyant.
# La queue se termine par la plus grande fleur-flamme, sur un calice de feuilles.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Moss, Belly, Leaf, Glow, Flame, FlameCore
#   Head  : Skin, Belly, Bark, Leaf, Glow, Flame, FlameCore, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Bark, Glow
#   WingL / WingR : Skin (bras), Bark (doigts-brindilles), Leaf (membrane), Glow (nervures, bord)
#   Tail1 : Skin, Leaf, Glow                    Tail2 : Skin, Leaf, Glow, Flame, FlameCore
# Total : 45 pièces, environ 25 300 triangles (plus grosse pièce : Body_Glow, ~2 700). Flame / FlameCore / Glow / Eye / Shine deviennent du Neon dans Roblox.
# Articulations (Cinderbloom_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Aperçus de contrôle facultatifs : variable CINDER_DEBUG=<dossier> (gros plans tête et queue).
# Usage : blender --background --factory-startup --python make_cinderbloom.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore) : écorce rousse du Thornback brûlé, braise de l'Emberwing
set_palette({
    "Skin": (0.12, 0.042, 0.02, 0),        # écorce rousse foncée (bois chaud)
    "Moss": (0.03, 0.14, 0.025, 0),       # mousse vert forêt (selle du dos)
    "Belly": (0.62, 0.4, 0.18, 0),         # écorce claire (ventre, gorge, menton)
    "Bark": (0.055, 0.025, 0.012, 0),      # écorce sombre (cornes, griffes, doigts d'aile)
    "Leaf": (0.2, 0.55, 0.05, 0),          # vert feuille (feuilles, membrane des ailes)
    "Glow": (1.0, 0.36, 0.03, 1.3),        # braise orange (bords de feuilles, fissures, nervures)
    "Flame": (1.0, 0.13, 0.02, 1.0),        # pétales de feu
    "FlameCore": (1.0, 0.75, 0.15, 2.4),    # cœur doré des fleurs
    "Eye": (0.55, 0.95, 0.15, 0.5),        # vert tendre
    "Pupil": (0.01, 0.006, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def basis(nrm):
    """Deux directions perpendiculaires à nrm (pour poser des couronnes de pétales / feuilles)."""
    nrm = Vector(nrm).normalized()
    ref = Vector((1, 0, 0)) if abs(nrm.x) < 0.9 else Vector((0, 1, 0))
    u = (ref - nrm * ref.dot(nrm)).normalized()
    return nrm, u, nrm.cross(u)


# ---------------------------------------------------------------- feuille (même gabarit que le Thornback)
class Leaf:
    """Feuille pointue posée à base, qui pousse vers axis. normal = côté creux (le bord se relève
    vers lui : fold) et vers lequel la pointe s'enroule (curl, négatif = pointe qui retombe).
    W = demi-largeur maximale. point(t, s, lift) : t = 0 base -> 1 pointe, s = -1..1 d'un bord à l'autre."""

    def __init__(self, name, base, axis, normal, L, W, fold=0.25, curl=0.12, thick=0.03, nl=8, nw=1,
                 shape=(0.55, 0.95)):
        self.base, self.L, self.W, self.fold, self.curl, self.shape = Vector(base), L, W, fold, curl, shape
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        a, b = shape
        tm = a / (a + b)
        self.norm = tm ** a * (1 - tm) ** b
        ts = [i / nl for i in range(nl + 1)]
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(t, j / nw)) for j in range(-nw, nw + 1)] for t in ts]
        for i in range(len(ts) - 1):
            for j in range(2 * nw):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=60)

    def width(self, t):
        a, b = self.shape
        return max(self.W * (t ** a * (1 - t) ** b) / self.norm, 0.004)

    def point(self, t, s, lift=0.0):
        w = self.width(t)
        return (self.base + self.axis * (t * self.L) + self.n * (self.curl * self.L * t * t)
                + self.side * (s * w) + self.n * (self.fold * abs(s) ** 1.5 * w + lift))


def ember_leaf(part, glow, name, base, axis, normal, L, W, rim=0.012, rib=0.011, rim_from=0.22, veins=0,
               **kw):
    """Feuille verte au bord de braise : la feuille (part) + un liseré lumineux le long du bord, de rim_from
    jusqu'à la pointe des deux côtés, et une nervure centrale lumineuse (glow).
    Le liseré est centré sur le bord : il dépasse sur les deux faces (lisible de partout)."""
    lf = Leaf(name, base, axis, normal, L, W, **kw)
    add(part, lf.obj)
    n = 6
    ts = [rim_from + (1 - rim_from) * k / n for k in range(n + 1)]
    pts = [lf.point(t, -1) for t in ts] + [lf.point(t, 1) for t in reversed(ts[:-1])]
    # la braise s'épaissit vers la pointe (c'est là qu'elle « couve »)
    rr = [rim * (0.55 + 0.45 * t) for t in ts] + [rim * (0.55 + 0.45 * t) for t in reversed(ts[:-1])]
    add(glow, tube("Rim", pts, rr, bevel_res=0, poly=True))
    if rib:
        add(glow, tube("Rib", [lf.point(t, 0) for t in (0.02, 0.35, 0.7)], [rib, rib * 0.8, rib * 0.45],
                       bevel_res=0, poly=True))
    for k in range(veins):
        t = 0.25 + 0.3 * k
        for s in (-1, 1):
            add(glow, tube("Vein", [lf.point(t, 0, 0.012), lf.point(t + 0.12, s * 0.6, 0.012)],
                           [rib * 0.6, rib * 0.35], bevel_res=0, poly=True))
    return lf


# ---------------------------------------------------------------- fleur-flamme (signature)
def petal(part, base, ax, inward, h, w, side=1, curl=0.15, thick=0.5):
    """Pétale de feu : langue de flamme (même forme que les flammes de l'Ember Egg), face vers le cœur."""
    f = tongue(h, w, side=side, curl=curl, thick=thick, seg=8, rings=6)
    select_only(f)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    f.rotation_mode = "QUATERNION"
    f.rotation_quaternion = frame(ax, inward)
    f.location = base
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    add(part, f)


def fire_flower(g, c, nrm, R, n_out=5, n_in=3, spin=0.0, tilt=30, calyx=5, calyx_len=1.0, calyx_tilt=74):
    """Fleur aux pétales de feu en tulipe ouverte : n_out pétales Flame, n_in pétales FlameCore plus droits,
    cœur doré ; dessous, une collerette de feuilles vertes au bord de braise (calice) qui ne brûle pas."""
    nrm, u, v = basis(nrm)
    for k in range(n_out):
        a = spin + 2 * math.pi * k / n_out
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(tilt + (6 if k % 2 else 0))
        ax = nrm * math.cos(t) + radial * math.sin(t)
        inward = nrm * math.sin(t) - radial * math.cos(t)
        petal(g + "_Flame", c + radial * R * 0.12, ax, inward, R * (1.15 if k % 2 == 0 else 1.0), R * 0.38,
              side=1 if k % 2 else -1, curl=0.2)
    for k in range(n_in):
        a = spin + math.pi / n_out + 2 * math.pi * k / n_in
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(9)
        ax = nrm * math.cos(t) + radial * math.sin(t)
        inward = nrm * math.sin(t) - radial * math.cos(t)
        petal(g + "_FlameCore", c + radial * R * 0.05, ax, inward, R * 0.82, R * 0.28,
              side=1 if k % 2 else -1, curl=0.2)
    add(g + "_FlameCore", ellipsoid("Heart", c + nrm * R * 0.1, (R * 0.17,) * 3, 10, 6))
    for k in range(calyx):
        a = spin + math.pi / calyx + 2 * math.pi * k / calyx
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(calyx_tilt)
        ax = nrm * math.cos(t) + radial * math.sin(t)
        L = R * 1.05 * calyx_len * (1.0 if k % 2 == 0 else 0.88)
        ember_leaf(g + "_Leaf", g + "_Glow", "Calyx", c - nrm * R * 0.06 + radial * R * 0.08, ax, nrm, L,
                   0.34 * L, fold=0.3, curl=0.12, thick=0.024, nl=7, nw=1, rim=0.011, rib=0.01)


def top_z(y):
    """Hauteur du dos (corps + poitrail) dans le plan médian."""
    z = 0.0
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            z = max(z, e.c.z + e.r.z * math.sqrt(1 - dy * dy))
    return z


# ---------------------------------------------------------------- corps (trapu, entre les deux parents)
body = Ell((0, -0.04, 0.57), (0.47, 0.61, 0.41))
chest = Ell((0, 0.3, 0.65), (0.43, 0.38, 0.41))
add("Body_Skin", body.mesh("Body", 24, 12))
add("Body_Skin", chest.mesh("Chest", 22, 12))

# ventre : bandes d'écorce claire ; la braise couve dans les joints (comme le magma de l'Emberwing)
bands = [(-150, -123), (-119, -94), (-90, -65), (-61, -36), (-32, -7)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -37, 37, t0, t1, na=5, nb=2,
                                lift=0.012, thick=0.03, dome=0.013))
add("Body_Glow", ell_patch("BellyGlow", body, sphx, -34, 34, -152, -62, na=6, nb=6,
                           lift=0.004, thick=0.012, dome=0.0))
add("Body_Glow", ell_patch("ChestGlow", chest, sphx, -34, 34, -64, -4, na=6, nb=5,
                           lift=0.004, thick=0.012, dome=0.0))

# dos : selle de mousse vert forêt d'où poussent les fleurs
for k, t in enumerate(range(30, 166, 22)):
    add("Body_Moss", ell_patch(f"Back{k}", body, sphx, -30, 30, t, t + 25, na=4, nb=2,
                               lift=0.01 + 0.002 * k, thick=0.034, dome=0.022))

# fissures de braise dans l'écorce des flancs et du poitrail (tracé organique de l'Emberwing)
for side in (-1, 1):
    for u0, t0 in ((56, 10),):
        for o in magma("ChestCrack", chest, sphx(side * u0, t0),
                       sphx(side * (u0 + 25), t0 - 40) - sphx(side * u0, t0), 5, rnd, step=0.13):
            add("Body_Glow", o)
    for u0, t0 in ((68, 140),):
        for o in magma("FlankCrack", body, sphx(side * u0, t0), sphx(side * (u0 - 6), t0 - 45) - sphx(side * u0, t0),
                       5, rnd, step=0.11, radius=0.011):
            add("Body_Glow", o)
    # tache de mousse sur l'épaule
    p, nrm = chest.point(sph(side * 64, 34), 0.004)
    add("Body_Moss", ellipsoid("Dapple", p, (0.05, 0.065, 0.014), 10, 5, frame(nrm, (0, 1, 0))))

# trois fleurs-flammes sur le dos, la plus grande au milieu
for y, R, spin in ((0.15, 0.3, 0.3), (-0.2, 0.4, 0.9), (-0.56, 0.29, 0.1)):
    c = Vector((0, y, top_z(y) + 0.02))
    nrm = (body.normal(c) + UP).normalized()      # la fleur suit la courbe du dos
    fire_flower("Body", c, nrm, R, spin=spin, calyx=4 if R > 0.35 else 3)

# petites feuilles de braise entre les fleurs, en quinconce sur l'échine
for k, y in enumerate((0.38, -0.02, -0.38, -0.6)):
    side = 1 if k % 2 else -1
    base = Vector((side * 0.06, y, top_z(y) - 0.03))
    ember_leaf("Body_Leaf", "Body_Glow", "Sprig", base, Vector((side * 0.5, -0.5, 1)), (side, 0.2, 0.3), 0.16,
               0.055, fold=0.3, curl=0.1, thick=0.022, nl=6, nw=1, rim=0.009, rib=0.0)

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.42, 0.78)), Vector((0, 0.55, 0.96)), Vector((0, 0.64, 1.1))]
add("Body_Skin", tube("Neck", neck_pts, [0.25, 0.23, 0.205], bevel_res=3, res_u=5))
neck = Ell((0, 0.56, 0.95), (0.22, 0.21, 0.225))
for k, t in enumerate((-35, -10, 15)):   # gorge en écorce claire
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=5, nb=2,
                                lift=0.008, thick=0.026))
for side in (-1, 1):
    for o in magma("NeckCrack", neck, sphx(side * 62, 45), sphx(side * 70, -10) - sphx(side * 62, 45), 4, rnd,
                   step=0.16, radius=0.01, branches=0):
        add("Body_Glow", o)

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.79, 1.33), (0.36, 0.335, 0.3))
snout = Ell((0, 1.06, 1.21), (0.26, 0.25, 0.16))
jaw = Ell((0, 0.99, 1.11), (0.22, 0.22, 0.105))
add("Head_Skin", skull.mesh("Skull", 24, 12))
add("Head_Skin", snout.mesh("Snout", 22, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))        # menton écorce claire
rig["Head"] = Vector((0, 0.62, 1.11))

for side in (-1, 1):
    # arcades sourcilières d'écorce sombre
    add("Head_Bark", ell_patch("Brow", skull, sph, side * 20, side * 54, 30, 41, na=6, nb=2,
                               lift=0.008, thick=0.036, dome=0.016))
    # grands yeux vert tendre, pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 35, 11))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.112, 0.128, 0.075), 16, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.064, 0.078, 0.03), 12, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # cornes d'écorce annelées courbées vers l'arrière, bout de braise
    b, _ = skull.point(sph(side * 34, 50), -0.03)
    hp = [b, b + X(side, (0.04, -0.05, 0.11)), b + X(side, (0.08, -0.15, 0.18)), b + X(side, (0.1, -0.27, 0.17))]
    add("Head_Bark", curved_cone("Horn", hp, 0.072, sides_res=2))
    for k, r in enumerate((0.064, 0.049)):
        c = bez3(hp[0], hp[1], hp[2], hp[3], 0.18 + 0.27 * k)
        dn = bez3(hp[0], hp[1], hp[2], hp[3], 0.22 + 0.27 * k) - c
        add("Head_Bark", ellipsoid("HornRing", c, (r, r, r * 0.38), 10, 3, frame(dn, (0, 1, 0))))
    add("Head_Glow", ellipsoid("HornEmber", bez3(hp[0], hp[1], hp[2], hp[3], 0.93), (0.02,) * 3, 8, 5))
    # oreilles-feuilles tombantes au bord de braise
    root, _ = skull.point(sph(side * 104, 14), -0.04)
    ember_leaf("Head_Leaf", "Head_Glow", "EarLeaf", root, X(side, (1, -0.35, -0.12)), X(side, (0.15, 0.85, 0.5)),
               0.36, 0.12, fold=0.32, curl=-0.1, thick=0.026, nl=8, nw=1, rim=0.012, rib=0.013, veins=1)
    root2, _ = skull.point(sph(side * 122, 36), -0.04)
    ember_leaf("Head_Leaf", "Head_Glow", "EarLeaf2", root2, X(side, (0.8, -0.6, 0.4)), X(side, (0.0, 0.7, 0.7)),
               0.24, 0.08, fold=0.32, curl=-0.08, thick=0.024, nl=7, nw=1, rim=0.011, rib=0.011)
    # joues rebondies
    p, nrm = skull.point(sph(side * 58, -22), -0.06)
    add("Head_Skin", ellipsoid("Cheek", p, (0.12, 0.12, 0.1), 12, 8))
    # narines
    p, nrm = snout.point(sph(side * 24, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.024, 0.017, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# sourire de braise, coins relevés
add("Head_Glow", tube("Mouth", [snout.point(sph(a, -24 + 9 * (abs(a) / 34) ** 2), 0.002)[0]
                                for a in range(-34, 35, 8)], [0.01] * 9, bevel_res=1, res_u=1))
# bouton de fleur-flamme sur le front (entre les cornes), sur deux petites feuilles
p, nrm = skull.point(sphx(0, 64), -0.01)
fire_flower("Head", p, nrm + BACK * 0.15, 0.17, n_out=5, n_in=3, spin=0.6, tilt=34, calyx=4, calyx_len=1.1,
            calyx_tilt=70)

# ---------------------------------------------------------------- pattes (courtes, épaisses, écartées)
LEGS = {"FL": (-1, 0.3), "FR": (1, 0.3), "BL": (-1, -0.36), "BR": (1, -0.36)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.31, y, 0.47))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.19, 0.27, 0.26) if back else (0.17, 0.2, 0.22))
    add(g + "_Skin", thigh.mesh("Thigh", 12, 8))
    ankle = Vector((side * 0.41, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.15, 0.135, 0.12], bevel_res=2, res_u=4))
    foot = Ell((side * 0.41, y + 0.08, 0.075), (0.155, 0.185, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 10, 7))
    for a in (-34, 0, 34):   # orteils ronds et griffes d'écorce
        b, _ = foot.point(sph(a, 6), -0.014)
        add(g + "_Skin", ellipsoid("Toe", b, (0.05, 0.053, 0.044), 8, 4))
        d = sph(a * 0.8, -14)
        add(g + "_Bark", cone("Claw", b + d * 0.035, d, 0.075, 0.03, verts=8, smooth=True))
    # plaque de genou en écorce sombre et fissure de braise sur la cuisse
    add(g + "_Bark", ell_patch("Knee", thigh, sph, -36, 36, -10, 30, na=5, nb=3, lift=0.008, thick=0.03,
                               dome=0.015))
    for o in magma("LegCrack", thigh, sph(side * 95, 55), sph(side * 85, -40) - sph(side * 95, 55), 4, rnd,
                   step=0.2, radius=0.012):
        add(g + "_Glow", o)

# ---------------------------------------------------------------- ailes-branches (structure de l'Emberwing)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.28, 0.24, 0.92)), X(side, (0.66, 0.14, 1.22))
    F = [X(side, (1.08, -0.12, 1.28)), X(side, (1.05, -0.44, 0.98)), X(side, (0.72, -0.54, 0.82))]
    R = X(side, (0.24, -0.22, 0.9))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.068, 0.058, 0.045], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.055,) * 3, 12, 8))
    # doigts en brindilles d'écorce, avec un petit nœud au milieu
    for f in F:
        m = (W + f) / 2 + Vector((0, 0, 0.03))
        add(g + "_Bark", tube("Finger", [W, m, f], [0.036, 0.026, 0.011], bevel_res=1))
        add(g + "_Bark", ellipsoid("Knot", m, (0.03,) * 3, 8, 5))
    add(g + "_Bark", cone("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.12, 0.036, verts=8, smooth=True))

    def dip(a, b, k=0.26):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k
    edge = [F[0]]
    edge += bezier_pts(F[0], dip(F[0], F[1]), F[1], 4)[1:]
    edge += bezier_pts(F[1], dip(F[1], F[2]), F[2], 4)[1:]
    edge += bezier_pts(F[2], dip(F[2], R, 0.2), R, 4)[1:]
    add(g + "_Leaf", membrane("Membrane", [S, W] + edge + [S], 0.026))
    # bord de fuite qui rougeoie comme une feuille de braise
    add(g + "_Glow", tube("Rim", edge, [0.016] * len(edge), bevel_res=0, poly=True))
    # nervures de braise des deux côtés de la membrane (comme une feuille)
    n = (F[0] - W).cross(F[2] - W).normalized()
    for sgn in (1, -1):
        for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], R)):
            tip = W + (dip(a, b, 0.0) - W) * 0.8
            add(g + "_Glow", tube("Vein", [W + n * 0.016 * sgn, (W + tip) / 2 + n * 0.016 * sgn,
                                           tip + n * 0.016 * sgn], [0.01, 0.007, 0.004], bevel_res=0, poly=True))

# ---------------------------------------------------------------- queue épaisse (deux segments) et fleur
T1 = [(0, -0.55, 0.52), (0, -0.86, 0.4), (0, -1.06, 0.32), (0.02, -1.24, 0.3)]
T2 = [(0.02, -1.18, 0.31), (0.08, -1.46, 0.27), (0.26, -1.68, 0.32), (0.4, -1.78, 0.5)]
R1, R2 = (0.26, 0.16), (0.165, 0.085)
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
    # petites feuilles de braise qui continuent la rangée du dos
    for k, s in enumerate((0.2, 0.65) if g == "Tail1" else (0.25,)):
        p, d, sd = tail_frame(T, s)
        r = tail_r(R, s)
        side = 1 if (k + (g == "Tail2")) % 2 else -1
        L = 0.22 - 0.04 * k if g == "Tail1" else 0.14
        ember_leaf(g + "_Leaf", g + "_Glow", "TailSprig", p + UP * (r - 0.04), (UP - d * 0.7 + sd * side * 0.4),
                   sd * side + UP * 0.2, L, 0.33 * L, fold=0.3, curl=0.1, thick=0.024, nl=6, nw=1, rim=0.01, rib=0.0)
    # fissures de braise sur les flancs de la queue
    for side in (-1, 1):
        p0, d, sd = tail_frame(T, 0.15)
        p1, _, _ = tail_frame(T, 0.75)
        r0, r1 = tail_r(R, 0.15), tail_r(R, 0.75)
        pts = []
        a = math.radians(rnd.uniform(5, 25))
        for k in range(5):
            s = k / 4
            pp, dd, sdd = tail_frame(T, 0.15 + 0.6 * s)
            rr = tail_r(R, 0.15 + 0.6 * s)
            a += math.radians(rnd.uniform(-14, 14))
            nr = (sdd * side * math.cos(a) + UP * math.sin(a)).normalized()
            pts.append(pp + nr * (rr + 0.002))
        add(g + "_Glow", tube("TailCrack", pts, [0.011 * (1 - 0.4 * k / 4) for k in range(5)], bevel_res=0, poly=True))

# la plus grande fleur-flamme au bout de la queue, sur un calice de feuilles
tip, d, sd = tail_frame(T2, 1.0)
add("Tail2_Skin", ellipsoid("TailKnob", tip, (0.08,) * 3, 14, 8))
updir = (d * 0.5 + UP).normalized()
fire_flower("Tail2", tip + updir * 0.03, updir, 0.3, n_out=6, n_in=3, spin=0.2, tilt=40, calyx=5, calyx_len=1.15,
            calyx_tilt=66)

parts = build_parts()
export("Cinderbloom", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:18s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"   # les pièces nées d'un ellipsoïde orienté sont en QUATERNION
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Cinderbloom", out, (0.05, -0.25, 0.75), [
    ("preview", (2.9, 3.15, 1.95)),
    ("side", (5.4, -0.25, 1.3)),
    ("back", (-3.0, -4.1, 2.6)),
])
dbg = os.environ.get("CINDER_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.85, 1.3), [("head", (0.9, 2.6, 1.6))], size=480)
    render_previews("dbg", dbg, (0.0, -0.25, 1.0), [("top", (1.2, 0.6, 3.2))], size=480)
    render_previews("dbg", dbg, (0.35, -1.75, 0.6), [("tail", (1.6, -2.3, 1.4))], size=480)
print("[dragon] Cinderbloom ok")
