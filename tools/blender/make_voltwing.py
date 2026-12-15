# Dragon Haven : Voltwing, dragon électrique peu commun (design original, même finition que l'Emberwing).
# Bébé élancé et nerveux : peau bleu nuit (coque du Volt Egg), ventre en bandes bleu orage clair,
# crête lumineuse jaune en dents d'éclair du front jusqu'au bout de la queue, éclairs jaunes en zigzag
# sur les flancs et les cuisses, grands yeux cyan électrique, deux cornes de cuivre coudées en zigzag
# (rappel des rivets de cuivre de l'œuf), rivets de cuivre aux épaules et aux genoux, bracelets
# lumineux aux chevilles. Ailes pointues indigo au bord de fuite en marches d'éclair, liseré jaune
# lumineux et nervure en zigzag. Queue longue et fine terminée par un éclair plat (comme ceux de l'œuf).
# Plus fin que l'Emberwing : corps étroit, pattes plus hautes, cou un peu plus long.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Plates, Glow, Horn
#   Head  : Skin, Plates, Glow, Horn, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Glow, Horn
#   WingL / WingR : Skin, Membrane, Glow, Horn
#   Tail1 : Skin, Plates, Glow          Tail2 : Skin, Plates, Glow, Horn, Spark
# Matières : Skin bleu nuit, Plates bleu orage clair, Glow jaune volt (Neon), Horn cuivre (Metal),
#   Membrane indigo, Eye cyan, Pupil bleu-noir, Shine blanc, Spark jaune pâle (Neon, éclair de queue).
# Articulations (Voltwing_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2,
#   plus Spark (bout de la queue, point d'ancrage d'effets, comme Flame pour l'Emberwing).
# Usage : blender --background --factory-startup --python make_voltwing.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
from dragon_common import *
from egg_common import material, torus

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore) : reprises du Volt Egg (coque nuit, énergie jaune, rivets cuivre)
set_palette({
    "Skin": (0.014, 0.017, 0.105, 0),     # bleu nuit
    "Plates": (0.08, 0.17, 0.62, 0),       # bleu orage clair
    "Glow": (1.0, 0.75, 0.02, 2.0),       # jaune volt
    "Horn": (0.6, 0.17, 0.045, 0),        # cuivre (métal, réglé plus bas)
    "Membrane": (0.1, 0.045, 0.42, 0),    # indigo violacé
    "Eye": (0.1, 0.72, 1.0, 0.6),         # cyan électrique
    "Pupil": (0.004, 0.005, 0.02, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
    "Spark": (1.0, 0.82, 0.12, 1.2),      # jaune pâle, comme les éclairs de l'œuf
})
PALETTE["Horn"] = material("Horn", (0.6, 0.17, 0.045), rough=0.3, metal=0.85)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def flat_poly(name, pts, thick=0.04, bevel=0.008):
    """Forme plate (points coplanaires) triangulée puis épaissie : éclairs, dents de crête."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP")
    return solid_mesh(name, bm, thick, bevel, offset=0.0, smooth_deg=30)


def tooth(p, n, back, h, w):
    """Dent de crête en éclair : bord avant droit, pointe rejetée en arrière, marche sur le bord arrière.
    p = base sur la peau, n = normale, back = direction vers la queue (tangente), h = hauteur."""
    n = Vector(n).normalized()
    back = Vector(back)
    back = (back - n * back.dot(n)).normalized()
    sink = n * 0.035   # base enfoncée dans la peau
    pts = [p - back * w - sink,
           p + n * h + back * h * 0.7,
           p + n * h * 0.55 + back * h * 0.22,
           p + n * h * 0.42 + back * (w + h * 0.42),
           p + back * w - sink]
    return flat_poly("Tooth", pts, 0.034, 0.008)


def bolt_path(part, pts, r=0.019):
    """Éclair en zigzag posé sur la peau (tube à angles vifs)."""
    add(part, tube("Bolt", pts, [r * (1 - 0.35 * k / (len(pts) - 1)) for k in range(len(pts))],
                   bevel_res=1, poly=True))


# ---------------------------------------------------------------- corps (étroit, porté haut)
body = Ell((0, -0.04, 0.72), (0.33, 0.58, 0.32))
chest = Ell((0, 0.28, 0.82), (0.31, 0.34, 0.35))
add("Body_Skin", body.mesh("Body"))
add("Body_Skin", chest.mesh("Chest"))

# ventre et poitrail : bandes bleu orage clair
bands = [(-150, -126), (-121, -97), (-92, -68), (-62, -38), (-32, -8)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Plates", ell_patch(f"Belly{k}", e, sphx, -38, 38, t0, t1, na=10, nb=4,
                                 lift=0.012, thick=0.03, dome=0.012))


def spine(y):
    """Point du dos (corps ou poitrail, le plus haut) dans le plan médian, et sa normale."""
    best = None
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            p = Vector((0, y, e.c.z + e.r.z * math.sqrt(1 - dy * dy)))
            if best is None or p.z > best[0].z:
                best = (p, e.normal(p))
    return best


# crête lumineuse le long de l'échine : dents d'éclair, de plus en plus petites vers la queue
for k, y in enumerate((0.3, 0.17, 0.04, -0.09, -0.22, -0.35, -0.48)):
    p, n = spine(y)
    add("Body_Glow", tooth(p, n, BACK, 0.22 - 0.014 * k, 0.065))


def zigband(amp=7.0, period=24.0):
    """Directions d'une bande en zigzag qui traverse le dos (bord en dents, comme les segments de l'œuf)."""
    def tri(x):
        return 2 * abs(2 * (x - math.floor(x + 0.5))) - 1
    return lambda a, b: sphx(a, b + amp * tri(a / period) + 0.18 * abs(a))


# bandes bleu orage en zigzag en travers du dos, sous la crête
for k, t in enumerate((96, 121, 146)):
    add("Body_Plates", ell_patch(f"BackBand{k}", body, zigband(), -64, 64, t - 6, t + 6, na=16, nb=2,
                                 lift=0.006, thick=0.024, dome=0.006))

# éclairs en zigzag sur les flancs, avec une petite ramification
for side in (-1, 1):
    path = [(68, 26), (86, 8), (94, 18), (116, -4), (124, 7), (150, -16)]
    bolt_path("Body_Glow", [body.point(sph(side * a, e), 0.004)[0] for a, e in path])
    bolt_path("Body_Glow", [body.point(sph(side * a, e), 0.004)[0] for a, e in ((94, 18), (104, 30), (112, 26))],
              0.013)
    # rivets de cuivre aux épaules (comme sur l'œuf)
    for a, e in ((48, 34), (58, 18)):
        p, n = chest.point(sph(side * a, e), 0.0)
        add("Body_Horn", ellipsoid("Rivet", p, (0.035, 0.035, 0.022), 12, 6, n.to_track_quat("Z", "Y")))

# ---------------------------------------------------------------- cou (un peu plus long et fin)
neck_pts = [Vector((0, 0.4, 0.95)), Vector((0, 0.54, 1.15)), Vector((0, 0.66, 1.34))]
add("Body_Skin", tube("Neck", neck_pts, [0.2, 0.18, 0.16], bevel_res=3, res_u=6))
neck = Ell((0, 0.54, 1.14), (0.18, 0.18, 0.21))
for k, t in enumerate((-35, -10, 15)):   # plaques de gorge
    add("Body_Plates", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=8, nb=3,
                                 lift=0.008, thick=0.025))
nd = (neck_pts[2] - neck_pts[0]).normalized()
nback = Vector((0, -nd.z, nd.y))   # perpendiculaire au cou, vers le dos
for s, h in ((0.3, 0.2), (0.72, 0.18)):
    c = neck_pts[0].lerp(neck_pts[2], s)
    add("Body_Glow", tooth(c + nback * (0.2 - 0.04 * s), nback, -nd, h, 0.06))

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.8, 1.56), (0.32, 0.31, 0.28))
snout = Ell((0, 1.07, 1.45), (0.2, 0.25, 0.14))
jaw = Ell((0, 1.0, 1.36), (0.18, 0.21, 0.1))
add("Head_Skin", skull.mesh("Skull"))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Skin", jaw.mesh("Jaw", 20, 10))
rig["Head"] = Vector((0, 0.64, 1.32))

# crête lumineuse en éclair, du front à la nuque (la plus haute sur le dessus du crâne)
for t, h in ((40, 0.15), (64, 0.24), (90, 0.3), (116, 0.26), (142, 0.19), (166, 0.13)):
    p, n = skull.point(sphx(0, t))
    tang = Vector((0, -math.sin(math.radians(t)), math.cos(math.radians(t))))
    add("Head_Glow", tooth(p, n, tang, h, 0.07))

add("Head_Plates", ell_patch("SnoutPlate", snout, sph, -20, 20, 25, 68, na=6, nb=5, lift=0.006, thick=0.025,
                             dome=0.012))
for side in (-1, 1):
    # arcades bleu orage
    add("Head_Plates", ell_patch("BrowRidge", skull, sph, side * 22, side * 54, 31, 42, na=6, nb=2,
                                 lift=0.01, thick=0.04, dome=0.016))
    # grands yeux cyan, pupille ronde, deux reflets
    p, n = skull.point(sph(side * 36, 12))
    q = n.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - n * 0.02, (0.108, 0.124, 0.072), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + n * 0.036, (0.058, 0.078, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + n * 0.056 + Vector((side * 0.012, 0.0, 0.04)), (0.024,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + n * 0.058 + Vector((-side * 0.02, 0.0, -0.026)), (0.011,) * 3, 8, 5))
    # cornes de cuivre fines, coudées en zigzag comme un éclair
    b, _ = skull.point(sph(side * 30, 50), -0.03)
    add("Head_Horn", tube("Horn", [b, b + X(side, (0.03, -0.05, 0.13)), b + X(side, (0.09, -0.1, 0.15)),
                                   b + X(side, (0.12, -0.2, 0.3))],
                          [0.05, 0.036, 0.03, 0.006], bevel_res=1, poly=True))
    # pointes de joue bleu orage, rejetées vers l'arrière
    for k, el in enumerate((14, -8)):
        b, n = skull.point(sph(side * 104, el), -0.02)
        add("Head_Plates", cone("Cheek", b, X(side, (0.55, -1, 0.25 - 0.1 * k)), 0.17 - 0.035 * k, 0.045))
    # narines
    p, n = snout.point(sph(side * 26, 32))
    add("Head_Pupil", ellipsoid("Nostril", p - n * 0.004, (0.022, 0.016, 0.01), 8, 5, n.to_track_quat("Z", "Y")))
# petit sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -33 + 9 * (abs(a) / 50) ** 2), 0.002)[0]
                                 for a in range(-40, 41, 8)], [0.009] * 11, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes (hautes et fines)
LEGS = {"FL": (-1, 0.3), "FR": (1, 0.3), "BL": (-1, -0.32), "BR": (1, -0.32)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.24, y, 0.62))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.06, -0.02 if back else 0.02, -0.08)),
                (0.13, 0.21, 0.22) if back else (0.12, 0.15, 0.19))
    add(g + "_Skin", thigh.mesh("Thigh", 18, 10))
    ankle = Vector((side * 0.3, y + 0.03, 0.1))
    knee = (thigh.c + ankle) / 2 + Vector((0, 0.04 if back else -0.02, 0))
    add(g + "_Skin", tube("Shin", [thigh.c, knee, ankle], [0.11, 0.09, 0.08], bevel_res=2, res_u=4))
    foot = Ell((side * 0.3, y + 0.08, 0.062), (0.11, 0.15, 0.068))
    add(g + "_Skin", foot.mesh("Foot", 16, 8))
    for a in (-30, 0, 30):
        b, n = foot.point(sph(a, 10), -0.012)
        add(g + "_Horn", cone("Claw", b, sph(a * 0.6, -35), 0.1, 0.032))
    # plaque de genou avec un rivet de cuivre
    add(g + "_Plates", ell_patch("Knee", thigh, sph, -36, 36, -14, 30, na=6, nb=4, lift=0.008, thick=0.03,
                                 dome=0.015))
    p, n = thigh.point(sph(0, 8), 0.03)
    add(g + "_Horn", ellipsoid("KneeRivet", p, (0.03, 0.03, 0.02), 12, 6, n.to_track_quat("Z", "Y")))
    # éclair sur la cuisse et bracelet lumineux à la cheville
    path = [(92, 50), (100, 22), (86, 14), (96, -18), (84, -40)]
    bolt_path(g + "_Glow", [thigh.point(sph(side * a, e), 0.004)[0] for a, e in path], 0.014)
    ring = torus(0.082, 0.016, location=ankle + Vector((0, 0, 0.03)), seg=24, minor_seg=6)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    add(g + "_Glow", ring)

# ---------------------------------------------------------------- ailes en éclair (pointues, bord en marches)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.22, 0.22, 1.0)), X(side, (0.62, 0.12, 1.38))
    F = [X(side, (1.24, -0.08, 1.62)), X(side, (1.28, -0.42, 1.18)), X(side, (0.84, -0.62, 0.95))]
    R = X(side, (0.2, -0.22, 0.98))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.06, 0.05, 0.04], bevel_res=2))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f], [0.034, 0.024, 0.01],
                              bevel_res=1))
    add(g + "_Horn", cone("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.12, 0.034))

    def zig(a, b, deep=0.26, step=0.06):
        """Bord de fuite en marche d'éclair entre deux bouts de doigts : encoche profonde puis dent vive."""
        m1, m2 = a.lerp(b, 0.42), a.lerp(b, 0.62)
        return [m1 + (W - m1) * deep, m2 + (W - m2) * step]

    edge = [F[0]] + zig(F[0], F[1]) + [F[1]] + zig(F[1], F[2], 0.24, 0.04) + [F[2]] + zig(F[2], R, 0.18, 0.02)
    outline = [S, W] + edge + [R]
    C = W.lerp((F[1] + F[2]) / 2, 0.35)
    add(g + "_Membrane", fan_membrane("Membrane", C, outline, 0.026, closed=True))
    # liseré lumineux en marches sur tout le bord de fuite
    add(g + "_Glow", tube("Edge", edge, [0.016] * len(edge), bevel_res=1, poly=True))
    # nervure en éclair au milieu de la membrane, sur le dessus
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    tip = W.lerp((F[1] + F[2]) / 2, 0.8)
    d = tip - W
    sd = d.cross(n).normalized()
    vein = [W + d * 0.12, W + d * 0.42 + sd * 0.07, W + d * 0.5 - sd * 0.04, W + d * 0.82 + sd * 0.05]
    add(g + "_Glow", tube("Vein", [v + n * 0.016 for v in vein], [0.012, 0.01, 0.008, 0.004], bevel_res=1,
                          poly=True))

# ---------------------------------------------------------------- queue longue et fine (deux segments)
T1 = [(0, -0.5, 0.7), (0, -0.84, 0.6), (0, -1.1, 0.5), (0.02, -1.32, 0.46)]
T2 = [(0.015, -1.26, 0.47), (0.08, -1.57, 0.4), (0.3, -1.83, 0.47), (0.44, -1.94, 0.72)]
R1, R2 = (0.21, 0.125), (0.125, 0.06)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s ** 0.9


def tail_frame(T, s):
    """Point de l'axe, direction (vers le bout) et dessus (perpendiculaire à l'axe) de la queue."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    up = (UP - d * UP.dot(d)).normalized()
    return p, d, up


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    # bandes bleu orage sous la queue (continuité du ventre)
    for s in ((0.2, 0.5, 0.8) if g == "Tail1" else (0.2, 0.55)):
        p, d, up = tail_frame(T, s)
        r = tail_r(R, s)
        w = math.degrees(0.045 / r)
        o = ell_patch("TailBand", Ell(p, (r, r, r)), sphx, -50, 50, -90 - w, -90 + w, na=8, nb=1,
                      lift=0.006, thick=0.022, dome=0.0, bevel=0.0)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Plates", o)
    # la crête lumineuse continue sur la queue
    for k, s in enumerate((0.12, 0.38, 0.64, 0.9) if g == "Tail1" else (0.2, 0.5)):
        p, d, up = tail_frame(T, s)
        h = (0.13 - 0.014 * k) if g == "Tail1" else (0.08 - 0.01 * k)
        add(g + "_Glow", tooth(p + up * tail_r(R, s), up, d, h, 0.04 if g == "Tail1" else 0.03))

# éclair plat au bout de la queue (même dessin que les éclairs du Volt Egg), bague de cuivre
tip = bez3(*T2, 1.0)
d = (tip - bez3(*T2, 0.92)).normalized()
v_ax = (d + UP * 0.9).normalized()
side_n = d.cross(UP).normalized()
u_ax = side_n.cross(v_ax).normalized()
BOLT = [(-0.04, 0.0), (0.1, 0.0), (0.03, 0.17), (0.11, 0.17), (-0.06, 0.42), (0.0, 0.24), (-0.08, 0.24)]
k = 1.5
add("Tail2_Spark", flat_poly("TailBolt", [tip - v_ax * 0.04 + u_ax * (x * k) + v_ax * (y * k) for x, y in BOLT],
                             0.05, 0.01))
add("Tail2_Horn", tube("TailRing", [tip - d * 0.05, tip + d * 0.03], [0.072, 0.07], bevel_res=2, res_u=2))
rig["Spark"] = tip + v_ax * 0.3

parts = build_parts()
export("Voltwing", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Voltwing", out, (0.05, -0.35, 0.85), [
    ("preview", (2.9, 3.5, 2.0)),
    ("side", (5.4, -0.45, 1.3)),
    ("back", (-2.7, -3.5, 2.5)),
])
print("[dragon] Voltwing ok")
