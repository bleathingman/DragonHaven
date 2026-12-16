# Dragon Haven : Vaporis, dragon hybride Feu + Eau, rare (design original).
# « Born where lava meets the sea. It hides inside its own cloud of steam. »
# Croisement de l'Emberwing (Feu) et de l'Aquafin (Eau), mais espèce à part entière :
#   - peau de basalte refroidi (ardoise bleu-gris), quatre pattes trapues comme l'Emberwing ;
#   - dos couvert de « pillow lava » : galets de basalte bleu-vert bombés, le magma adouci
#     luit dans les joints entre eux (rappel des plaques de l'Emberwing, des écailles de l'Aquafin) ;
#   - ventre en bandes corail (lave qui refroidit), braise douce dans les joints ;
#   - crête dorsale, nageoires-oreilles, nageoire de nuque et ailes-nageoires translucides
#     turquoise aux rayons de braise (héritage de l'Aquafin, veines de l'Emberwing) ;
#   - signature de l'espèce : deux petites cheminées volcaniques en pierre ponce sur le crâne
#     qui crachent de la vapeur, des branchies-fumerolles lumineuses sur le cou d'où partent des
#     volutes de vapeur qui s'enroulent le long des flancs, et une queue terminée par une
#     nageoire horizontale (fluke) avec un évent qui souffle un panache de vapeur ;
#   - grosse tête de bébé, grands yeux turquoise clair, sourire de braise, taches de braise sur les joues.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Plates, Belly, Glow, Fin, Steam
#   Head  : Skin, Plates, Horn, Glow, Eye, Pupil, Shine, Fin, Steam
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Horn, Glow
#   WingL / WingR (ailes-nageoires) : Skin, Fin, Glow
#   Tail1 : Skin, Plates, Glow        Tail2 : Skin, Plates, Fin, Glow, Steam
# Articulations (Vaporis_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Les fonctions propres à ce dragon (bouffées et volutes de vapeur, galets) sont écrites ici :
# dragon_common.py n'est pas modifié.
# Usage : blender --background --factory-startup --python make_vaporis.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Quaternion, noise
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore, voir le tableau du rapport)
set_palette({
    "Skin": (0.055, 0.07, 0.1, 0),        # basalte refroidi, ardoise bleutée
    "Plates": (0.07, 0.25, 0.29, 0),      # galets de basalte bleu-vert (pillow lava)
    "Belly": (0.86, 0.42, 0.32, 0),       # corail : lave qui refroidit
    "Glow": (1.0, 0.3, 0.09, 1.3),        # magma adouci, orange corail
    "Fin": (0.12, 0.62, 0.66, 0.1),       # turquoise translucide
    "Horn": (0.4, 0.34, 0.31, 0),         # pierre ponce brune (cheminées, ongles)
    "Steam": (0.95, 0.97, 1.0, 0.15),     # vapeur blanche translucide
    "Eye": (0.35, 0.92, 0.86, 0.5),       # turquoise clair
    "Pupil": (0.005, 0.01, 0.02, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Fin", 0.62)
set_alpha("Steam", 0.6)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def rays(part, root, tips, r0=0.014, r1=0.004, start=0.06, end=0.9):
    """Rayons d'une nageoire : tubes fins de la racine vers chaque bout."""
    for t in tips:
        d = t - root
        add(part, tube("Ray", [root + d * start, root + d * ((start + end) / 2), root + d * end],
                       [r0, (r0 + r1) / 2, r1], bevel_res=1, res_u=2))


# ---------------------------------------------------------------- vapeur (fonctions propres à Vaporis)
def puff(name, c, r, squash=0.82, seg=14, rings=9, bump=0.13):
    """Bouffée de vapeur : sphère aplatie, bosselée par un bruit doux (pas une boule lisse)."""
    o = ellipsoid(name, c, (r, r, r * squash), seg, rings)
    off = Vector((rnd.uniform(0, 50), rnd.uniform(0, 50), rnd.uniform(0, 50)))
    c = Vector(c)
    for v in o.data.vertices:
        d = v.co - c
        v.co = c + d * (1 + bump * noise.noise(d / r * 1.6 + off))
    return o


def plume(part, base, rise, drift, r0, lateral=None):
    """Panache de vapeur : bouffées qui se chevauchent, montent puis dérivent vers drift
    (un seul nuage qui s'étire, pas une pile de boules)."""
    base, rise, drift = Vector(base), Vector(rise).normalized(), Vector(drift).normalized()
    lat = Vector(lateral) if lateral is not None else rise.cross(drift).normalized()
    steps = [(0.55, rise, 0.0, 0.72), (1.0, rise * 0.8 + drift * 0.6, 0.35, 1.0),
             (1.05, rise * 0.45 + drift, -0.3, 0.82), (0.95, rise * 0.15 + drift, 0.25, 0.56)]
    p = base
    for dist, d, l, s in steps:
        p = p + d.normalized() * r0 * dist * 1.25 + lat * r0 * l
        r = r0 * s
        add(part, puff("Puff", p, r, seg=11 if r > 0.07 else 9, rings=7 if r > 0.07 else 6))
    return p


def trail(part, pts, radii):
    """Traînée de vapeur : bouffées qui se chevauchent le long d'un chemin."""
    for p, r in zip(pts, radii):
        add(part, puff("Puff", Vector(p), r, seg=11 if r > 0.07 else 9, rings=7 if r > 0.07 else 6))


def wisp(part, pts, r0, r1, curl_dir, curl_r, turns=1.15, n=10):
    """Volute de vapeur : tige souple (pts) qui finit en spirale qui s'enroule (style dessin animé).
    curl_dir : vecteur perpendiculaire à la fin de la tige, côté où la spirale tourne."""
    pts = [Vector(p) for p in pts]
    end = pts[-1]
    t = (pts[-1] - pts[-2]).normalized()
    u = Vector(curl_dir)
    u = (u - t * u.dot(t)).normalized()
    c = end + u * curl_r
    spiral = []
    for k in range(1, n + 1):
        a = math.pi * 2 * turns * k / n
        rr = curl_r * (1 - 0.6 * k / n)
        # départ : direction -u depuis le centre, on tourne vers t
        spiral.append(c + (-u * math.cos(a) + t * math.sin(a)) * rr)
    path = pts + spiral
    m = len(path)
    radii = [r0 + (r1 - r0) * (k / (m - 1)) ** 0.8 for k in range(m)]
    add(part, tube("Wisp", path, radii, bevel_res=1, res_u=3))


def pebble(part, c, r, d, up, name="Pebble"):
    """Galet de basalte bombé posé à plat (axe d = longueur, up = normale)."""
    d = Vector(d).normalized()
    up = (Vector(up) - d * Vector(up).dot(d)).normalized()
    q = d.to_track_quat("Y", "Z")
    # on aligne Z local sur up : rotation autour de d
    zloc = q @ Vector((0, 0, 1))
    ang = zloc.angle(up)
    if zloc.cross(up).dot(d) < 0:
        ang = -ang
    q = Quaternion(d, ang) @ q
    add(part, ellipsoid(name, c, r, 9, 5, q))


# ---------------------------------------------------------------- corps (trapu, quatre pattes)
body = Ell((0, 0, 0.6), (0.42, 0.6, 0.4))
chest = Ell((0, 0.3, 0.68), (0.39, 0.38, 0.41))
add("Body_Skin", body.mesh("Body", 22, 13))
add("Body_Skin", chest.mesh("Chest", 22, 13))

# ventre et poitrail : bandes corail, la braise luit dans les joints (plus douce que l'Emberwing)
bands = [(-150, -124), (-120, -95), (-91, -66), (-62, -37), (-33, -9)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -38, 38, t0, t1, na=6, nb=3,
                                lift=0.012, thick=0.03, dome=0.014))
add("Body_Glow", ell_patch("BellyGlow", body, sphx, -34, 34, -152, -62, na=6, nb=5,
                           lift=0.004, thick=0.012, dome=0.0))
add("Body_Glow", ell_patch("ChestGlow", chest, sphx, -34, 34, -66, -6, na=6, nb=4,
                           lift=0.004, thick=0.012, dome=0.0))

# dos : galets de basalte (pillow lava) en quinconce, le magma luit dans les joints
add("Body_Glow", ell_patch("BackGlow", body, sphx, -46, 46, 34, 162, na=6, nb=8,
                           lift=0.003, thick=0.01, dome=0.0))
rows = [(40, 62), (66, 88), (92, 114), (118, 140), (144, 166)]
for k, (t0, t1) in enumerate(rows):
    cols = ((8, 27), (30, 49)) if k % 2 == 0 else ((10, 33), (36, 50))
    for side in (-1, 1):
        for u0, u1 in cols:
            a0, a1 = sorted((side * u0, side * u1))
            add("Body_Plates", ell_patch(f"Pillow{k}", body, sphx, a0, a1, t0, t1, na=4, nb=3,
                                         lift=0.012, thick=0.03, dome=0.045, bevel=0.0))

# deux fissures adoucies sur chaque flanc (courtes, peu ramifiées)
for side in (-1, 1):
    for o in magma("FlankCrack", body, sphx(side * 70, 150), sphx(side * 62, 115) - sphx(side * 70, 150), 4, rnd,
                   step=0.11, radius=0.01, branches=1):
        add("Body_Glow", o)
    for o in magma("ChestCrack", chest, sphx(side * 62, 20), sphx(side * 70, -20) - sphx(side * 62, 20), 4, rnd,
                   step=0.12, radius=0.01, branches=0):
        add("Body_Glow", o)


def top_z(y):
    """Hauteur du dos (corps + poitrail) dans le plan médian."""
    z = 0.0
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            z = max(z, e.c.z + e.r.z * math.sqrt(1 - dy * dy))
    return z


# crête dorsale en nageoire translucide entre les deux colonnes de galets
LEAN = Vector((0, -0.5, 1)).normalized()
n = 25
base, top, peaks = [], [], []
for k in range(n):
    s = k / (n - 1)
    y = 0.22 - 0.82 * s
    b = Vector((0, y, top_z(y) - 0.03))
    h = (0.05 + 0.15 * math.sin(math.pi * (0.08 + 0.86 * s)) ** 1.2) * (0.75 + 0.25 * math.cos(2 * math.pi * 4 * s))
    base.append(b)
    top.append(b + LEAN * (h + 0.04))
    if k % 6 == 3:
        peaks.append((b, top[-1]))
add("Body_Fin", strip_fin("Dorsal", base, top, 0.022))
for b, t in peaks:
    add("Body_Plates", tube("DorsalRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.92)], [0.016, 0.012, 0.006],
                            bevel_res=1, res_u=2))

# ---------------------------------------------------------------- cou (court) et branchies-fumerolles
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.55, 0.98)), Vector((0, 0.64, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.235, 0.215, 0.195], bevel_res=3, res_u=6))
neck = Ell((0, 0.56, 0.97), (0.215, 0.215, 0.22))
for k, t in enumerate((-35, -10, 15)):   # plaques de gorge corail
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -40, 40, t - 11, t + 11, na=8, nb=3,
                                lift=0.008, thick=0.025, bevel=0.0))
for side in (-1, 1):
    # trois branchies lumineuses, légèrement arquées, sur le côté du cou
    for k, az in enumerate((78, 98, 118)):
        path = [neck.point(sph(side * (az + 6 * math.sin(math.radians(el * 4))), el), 0.004)[0]
                for el in (-26, -13, 0, 13, 26)]
        add("Body_Glow", tube("Gill", path, [0.011, 0.016, 0.018, 0.016, 0.011], bevel_res=1, res_u=2))
        # rebord de basalte au-dessus de chaque branchie
        path = [neck.point(sph(side * (az - 7 + 6 * math.sin(math.radians(el * 4))), el), 0.012)[0]
                for el in (-24, -8, 8, 24)]
        add("Body_Plates", tube("GillLip", path, [0.012, 0.018, 0.018, 0.012], bevel_res=1, res_u=2))
    # vapeur qui sort des branchies : traînée de bouffées le long de l'épaule, finie par une volute
    g0 = neck.point(sph(side * 105, 2), 0.04)[0]
    trail("Body_Steam", [g0, X(side, (0.36, 0.4, 0.9)), X(side, (0.46, 0.27, 0.84)), X(side, (0.52, 0.14, 0.79))],
          [0.07, 0.088, 0.078, 0.062])
    wisp("Body_Steam", [X(side, (0.53, 0.12, 0.79)), X(side, (0.56, 0.02, 0.77)), X(side, (0.57, -0.08, 0.78))],
         0.034, 0.014, Vector((0, 0, 1)), 0.06, turns=1.0, n=8)
    # nuage bas entre les pattes : il se cache dans sa propre vapeur
    trail("Body_Steam", [X(side, (0.44, -0.04, 0.16)), X(side, (0.42, 0.12, 0.13)), X(side, (0.45, -0.19, 0.12))],
          [0.13, 0.095, 0.1])

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.79, 1.35), (0.35, 0.335, 0.305))
snout = Ell((0, 1.06, 1.245), (0.235, 0.24, 0.155))
jaw = Ell((0, 0.99, 1.145), (0.21, 0.21, 0.105))
add("Head_Skin", skull.mesh("Skull", 22, 13))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Skin", jaw.mesh("Jaw", 20, 10))
rig["Head"] = Vector((0, 0.62, 1.12))

# galet frontal, galet du museau
add("Head_Plates", ell_patch("Brow", skull, sph, -20, 20, 32, 70, na=5, nb=5, lift=0.008, thick=0.03, dome=0.03))
add("Head_Plates", ell_patch("SnoutPlate", snout, sph, -18, 18, 30, 68, na=5, nb=4, lift=0.006, thick=0.025,
                             dome=0.015))
# nageoire de nuque (rappel de l'Aquafin), rayons de basalte
hb, ht, hpk = [], [], []
for k in range(11):
    s = k / 10
    b, nr = skull.point(sphx(0, 122 + 72 * s), -0.03)
    h = (0.05 + 0.09 * math.sin(math.pi * (0.15 + 0.8 * s))) * (0.8 + 0.2 * math.cos(2 * math.pi * 3 * s))
    hb.append(b)
    ht.append(b + (nr + BACK * 0.5).normalized() * (h + 0.03))
    if k in (2, 6):
        hpk.append((b, ht[-1]))
add("Head_Fin", strip_fin("NapeFin", hb, ht, 0.022))
for b, t in hpk:
    add("Head_Plates", tube("NapeRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.92)], [0.014, 0.011, 0.005],
                            bevel_res=1, res_u=2))

for side in (-1, 1):
    # arcades sourcilières
    add("Head_Plates", ell_patch("BrowRidge", skull, sph, side * 22, side * 52, 31, 41, na=6, nb=2,
                                 lift=0.009, thick=0.04, dome=0.016))
    # grands yeux turquoise clair, pupille ovale (entre la fente du feu et le rond de l'eau), deux reflets
    p, nrm = skull.point(sph(side * 36, 12))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.11, 0.125, 0.072), 16, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.052, 0.082, 0.03), 12, 7, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.056 + Vector((side * 0.012, 0.0, 0.04)), (0.025,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.058 + Vector((-side * 0.02, 0.0, -0.03)), (0.012,) * 3, 8, 5))
    # cheminées volcaniques en pierre ponce : cône court, cratère lumineux, vapeur qui s'échappe
    b, nb_ = skull.point(sph(side * 30, 52), -0.03)
    ax = (nb_ + BACK * 0.35 + X(side, (0.25, 0, 0))).normalized()
    top_c = b + ax * 0.2
    add("Head_Horn", tube("Chimney", [b, b + ax * 0.1, top_c], [0.085, 0.064, 0.056], bevel_res=2, res_u=3))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.022, major_segments=12, minor_segments=6)
    rim = bpy.context.active_object
    rim.rotation_mode = "QUATERNION"
    rim.rotation_quaternion = ax.to_track_quat("Z", "Y")
    rim.location = top_c
    select_only(rim)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    add("Head_Horn", rim)
    add("Head_Glow", ellipsoid("Crater", top_c + ax * 0.008, (0.04, 0.04, 0.012), 12, 6, ax.to_track_quat("Z", "Y")))
    plume("Head_Steam", top_c, ax, BACK + X(side, (0.35, 0, 0)), 0.072)
    # nageoires-oreilles en éventail, rayons de basalte, bout de chaque rayon en braise
    root, nr = skull.point(sph(side * 112, 18), -0.03)
    chain, tips = fan_fin(root, X(side, (0.6, -0.15, 0.85)), X(side, (0.5, -1, -0.3)), (0, 32, 64, 96),
                          (0.28, 0.33, 0.3, 0.2), dip=0.26)
    add("Head_Fin", fan_membrane("EarFin", root, chain, 0.022))
    add("Head_Skin", tube("EarSpine", [root, root.lerp(tips[0], 0.5), tips[0]], [0.024, 0.018, 0.008],
                          bevel_res=1, res_u=2))
    rays("Head_Plates", root, tips[1:], 0.013, 0.005)
    for t in tips[1:3]:
        add("Head_Glow", ellipsoid("RayTip", root.lerp(t, 0.9), (0.017,) * 3, 8, 5))
    # taches de braise sur les joues
    for k in range(3):
        p, nrm = skull.point(sph(side * (52 + 9 * k), -7 + 4 * k), 0.0)
        add("Head_Glow", ellipsoid("Freckle", p, (0.019, 0.019, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
    # narines
    p, nrm = snout.point(sph(side * 24, 36))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.026, 0.018, 0.012), 8, 5, nrm.to_track_quat("Z", "Y")))
# sourire de braise, coins relevés
add("Head_Glow", tube("Mouth", [snout.point(sph(a, -33 + 9 * (abs(a) / 54) ** 2), 0.002)[0]
                                for a in range(-54, 55, 9)], [0.009] * 13, bevel_res=1, res_u=2))

# ---------------------------------------------------------------- pattes (courtes, pieds palmés, ongles de ponce)
LEGS = {"FL": (-1, 0.28), "FR": (1, 0.28), "BL": (-1, -0.34), "BR": (1, -0.34)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.28, y, 0.5))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.17, 0.26, 0.25) if back else (0.15, 0.19, 0.21))
    add(g + "_Skin", thigh.mesh("Thigh", 14, 8))
    ankle = Vector((side * 0.37, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.14, 0.125, 0.11], bevel_res=2, res_u=4))
    foot = Ell((side * 0.37, y + 0.1, 0.07), (0.15, 0.19, 0.075))
    add(g + "_Skin", foot.mesh("Paw", 14, 7))
    for a in (-34, 0, 34):
        b, _ = foot.point(sph(a, 6), -0.012)
        add(g + "_Skin", ellipsoid("Toe", b, (0.048, 0.05, 0.042), 8, 5))
        d = sph(a * 0.8, -14)
        add(g + "_Horn", ellipsoid("Nail", b + d * 0.045, (0.03, 0.045, 0.022), 8, 5, d.to_track_quat("Y", "Z")))
    # galet de genou et fissure de braise sur la cuisse
    add(g + "_Plates", ell_patch("Knee", thigh, sph, -36, 36, -10, 30, na=5, nb=4, lift=0.008, thick=0.03,
                                 dome=0.03))
    for o in magma("LegCrack", thigh, sph(side * 95, 50), sph(side * 85, -40) - sph(side * 95, 50), 4, rnd,
                   step=0.2, radius=0.011, branches=0):
        add(g + "_Glow", o)

# ---------------------------------------------------------------- ailes-nageoires (membrane translucide)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.24, 0.2, 0.93)), X(side, (0.64, 0.1, 1.28))
    F = [X(side, (1.1, -0.12, 1.36)), X(side, (1.14, -0.42, 1.08)), X(side, (0.86, -0.6, 0.86))]
    R = X(side, (0.22, -0.3, 0.9))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.068, 0.056, 0.044], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.05,) * 3, 12, 8))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.035)), f], [0.034, 0.025, 0.012],
                              bevel_res=1))
        add(g + "_Skin", ellipsoid("FingerTip", f, (0.02,) * 3, 8, 5))

    def dip(a, b, k=0.34):   # bord festonné profond, comme une nageoire
        m = (a + b) / 2
        return m + (W - m) * k
    outline = [S, W, F[0]]
    outline += bezier_pts(F[0], dip(F[0], F[1]), F[1], 5)[1:]
    outline += bezier_pts(F[1], dip(F[1], F[2]), F[2], 5)[1:]
    outline += bezier_pts(F[2], dip(F[2], R, 0.22), R, 5)[1:]
    outline += [S]
    add(g + "_Fin", membrane("Membrane", outline, 0.026))
    # rayons de braise entre les doigts (veines de l'Emberwing, rayons de l'Aquafin)
    nrm = (F[0] - W).cross(F[2] - W).normalized()
    if nrm.z < 0:
        nrm = -nrm
    for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], R)):
        tip = W + ((a + b) / 2 - W) * 0.78
        add(g + "_Glow", tube("Vein", [W + nrm * 0.016, (W + tip) / 2 + nrm * 0.016, tip + nrm * 0.016],
                              [0.01, 0.007, 0.004], bevel_res=1))

# ---------------------------------------------------------------- queue (deux segments), fluke et évent
T1 = [(0, -0.48, 0.6), (0, -0.82, 0.5), (0.02, -1.06, 0.42), (0.05, -1.24, 0.4)]
T2 = [(0.04, -1.18, 0.405), (0.1, -1.46, 0.36), (0.3, -1.68, 0.37), (0.52, -1.78, 0.44)]
R1, R2 = (0.26, 0.16), (0.16, 0.075)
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
    # filet de braise le long du dessus, visible entre les galets
    gl = [bez3(*T, s) + UP * (tail_r(R, s) - 0.008) for s in (0.02, 0.35, 0.7, 0.98)]
    add(g + "_Glow", tube("TailSeam", gl, [0.016] * 4, bevel_res=1, res_u=3))
    # galets en paires de part et d'autre de l'échine
    for s in ((0.12, 0.4, 0.68, 0.93) if g == "Tail1" else (0.12, 0.42, 0.7)):
        p, d, sd = tail_frame(T, s)
        r = tail_r(R, s)
        for side in (-1, 1):
            nr = (UP + sd * side * 0.75).normalized()
            pebble(g + "_Plates", p + nr * r * 0.93, (r * 0.42, r * 0.62, r * 0.2), d, nr)
    # deux fissures adoucies sur les côtés de la première partie
    if g == "Tail1":
        for side in (-1, 1):
            pts = []
            for s in (0.15, 0.3, 0.45, 0.6):
                p, d, sd = tail_frame(T, s)
                r = tail_r(R, s)
                nr = (sd * side + UP * (0.15 * math.sin(s * 20))).normalized()
                pts.append(p + nr * (r + 0.003))
            add(g + "_Glow", tube("TailCrack", pts, [0.011, 0.011, 0.009, 0.007], bevel_res=1, poly=True))

# fluke horizontale (deux lobes en croissant), rayons de braise
T = bez3(*T2, 1.0)
d = T - bez3(*T2, 0.9)
dh = Vector((d.x, d.y, 0)).normalized()
sd = dh.cross(UP).normalized()


def F(u, v):
    return T + dh * u + sd * v - UP * 0.02


Rl, Ul, N, Ur, Rr = F(-0.05, -0.07), F(0.3, -0.31), F(0.16, 0.0), F(0.3, 0.31), F(-0.05, 0.07)
edge_l = bezier_pts(Rl, F(0.02, -0.26), Ul, 6)
trail_l = bezier_pts(Ul, F(0.18, -0.16), N, 4)
trail_r = bezier_pts(N, F(0.18, 0.16), Ur, 4)
edge_r = bezier_pts(Ur, F(0.02, 0.26), Rr, 6)
chain = edge_l + trail_l[1:] + trail_r[1:] + edge_r[1:-1]
C = F(0.04, 0.0)
add("Tail2_Fin", fan_membrane("Fluke", C, chain, 0.026, closed=True))
rays("Tail2_Glow", C + UP * 0.016, [Ul + UP * 0.016, trail_l[2] + UP * 0.016, trail_r[2] + UP * 0.016,
                                    Ur + UP * 0.016], 0.014, 0.005, start=0.0, end=0.86)
add("Tail2_Skin", ellipsoid("TailKnob", T, (0.085, 0.09, 0.075), 14, 8))
# évent : anneau de basalte, cœur de braise et panache de vapeur
vent = T + UP * 0.06
bpy.ops.mesh.primitive_torus_add(major_radius=0.045, minor_radius=0.018, major_segments=12, minor_segments=6)
ring = bpy.context.active_object
ring.location = vent
select_only(ring)
bpy.ops.object.transform_apply(location=True)
bpy.ops.object.shade_smooth()
add("Tail2_Plates", ring)
add("Tail2_Glow", ellipsoid("VentCore", vent + UP * 0.004, (0.034, 0.034, 0.012), 12, 6))
end = plume("Tail2_Steam", vent, UP, -dh * 0.4 + BACK * 0.6, 0.1)
wisp("Tail2_Steam", [end + UP * 0.03, end + UP * 0.12 - dh * 0.06, end + UP * 0.2 - dh * 0.04],
     0.03, 0.012, -sd, 0.055, turns=1.0, n=8)

parts = build_parts()
export("Vaporis", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Vaporis", out, (0.05, 0.0, 0.75), [
    ("preview", (2.8, 3.4, 1.9)),
    ("side", (4.2, 0.0, 1.2)),
    ("back", (-2.6, -3.4, 2.4)),
])
print("[dragon] Vaporis ok")
