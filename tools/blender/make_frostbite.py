# Dragon Haven : Frostbite, dragon de glace peu commun (design original, même finition que l'Emberwing).
# Bébé des neiges : peau bleu glacier, ventre en bandes de neige avec une lumière froide dans les joints,
# rayures bleu nuit qui descendent de l'échine, flocons lumineux sur les flancs et les cuisses.
# Silhouette : grappes de cristaux de glace translucides sur les épaules, rangée de cristaux le long du dos
# et de la queue, cornes en cristal, queue terminée par une fleur de cristaux autour d'un cœur lumineux.
# Collerette de neige duveteuse autour du cou, favoris de neige sur les joues, « bottes » de neige aux
# chevilles. Grosse tête, grands yeux bleu glacier, flocon lumineux sur le front, deux petits crocs blancs
# et une volute de souffle givré lumineuse devant la gueule (pièce Head). Ailes de glace translucides
# au bord dentelé en stalactites. Palette reprise du Frost Egg (glace, lumière froide, neige, éclats).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Frost, Plates, Glow, Crystal
#   Head  : Skin, Frost, Plates, Glow, Crystal, Eye, Pupil, Shine, Breath
#   LegFL / LegFR / LegBL / LegBR : Skin, Frost, Plates, Glow
#   WingL / WingR : Skin, Membrane, Glow, Crystal
#   Tail1 : Skin, Plates, Crystal        Tail2 : Skin, Plates, Crystal, Glow
# Articulations (Frostbite_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2, TailTip.
# Usage : blender --background --factory-startup --python make_frostbite.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore) : reprises du Frost Egg (glace, lumière froide, neige, éclats)
set_palette({
    "Skin": (0.09, 0.34, 0.74, 0),        # bleu glacier
    "Frost": (0.86, 0.93, 1.0, 0.05),     # neige (ventre, collerette, favoris, bottes, crocs)
    "Plates": (0.018, 0.075, 0.36, 0),    # bleu nuit (rayures, arcades, griffes)
    "Glow": (0.58, 0.91, 1.0, 1.8),       # lumière froide
    "Crystal": (0.42, 0.84, 1.0, 0.25),   # glace translucide
    "Membrane": (0.32, 0.74, 0.96, 0.12), # aile de glace translucide
    "Breath": (0.5, 0.88, 1.0, 1.5),      # souffle givré
    "Eye": (0.04, 0.42, 1.0, 0.5),        # bleu glacier vif
    "Pupil": (0.004, 0.008, 0.045, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Crystal", 0.78)
set_alpha("Membrane", 0.68)
set_alpha("Breath", 0.7)
PALETTE["Crystal"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.08

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- fonctions propres au Frostbite
def shard(name, base, direction, length, radius, sides=6, neck=0.7, taper=0.82, spin=0.0, sink=0.4):
    """Cristal de glace à facettes (ombrage plat) : prisme qui s'affine puis pointe, posé sur base,
    pointe vers direction. sink enfonce un peu le pied dans la surface."""
    q = Vector(direction).normalized().to_track_quat("Z", "Y")
    base = Vector(base)
    bm = bmesh.new()
    r0, r1 = [], []
    for k in range(sides):
        a = spin + 2 * math.pi * k / sides
        c, s = math.cos(a), math.sin(a)
        r0.append(bm.verts.new(base + q @ Vector((radius * c, radius * s, -radius * sink))))
        r1.append(bm.verts.new(base + q @ Vector((radius * taper * c, radius * taper * s, length * neck))))
    tip = bm.verts.new(base + q @ Vector((0, 0, length)))
    for k in range(sides):
        j = (k + 1) % sides
        bm.faces.new((r0[k], r0[j], r1[j], r1[k]))
        bm.faces.new((r1[k], r1[j], tip))
    bm.faces.new(r0[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def cluster(part, base, normal, lean, sizes, radius, spread=34, seed=0):
    """Grappe de cristaux : un grand cristal le long de normal penché vers lean, les autres autour."""
    r = random.Random(seed)
    n = Vector(normal).normalized()
    main = (n + Vector(lean)).normalized()
    side_a = main.cross(UP if abs(main.z) < 0.95 else FWD).normalized()
    add(part, shard("Shard", base, main, sizes[0], radius, spin=r.uniform(0, 1)))
    k = len(sizes) - 1
    for i, L in enumerate(sizes[1:]):
        ang = 2 * math.pi * i / max(1, k) + r.uniform(-0.3, 0.3)
        axis = Quaternion(main, ang) @ side_a
        d = Quaternion(axis, math.radians(spread * r.uniform(0.8, 1.15))) @ main
        off = (Quaternion(main, ang) @ side_a) * radius * 0.9
        add(part, shard("Shard", base + off, d, L, radius * (0.55 + 0.45 * L / sizes[0]), spin=r.uniform(0, 1)))


def puff(part, c, n, r, flat=0.72):
    """Touffe de neige duveteuse : petite boule aplatie le long de la normale."""
    add(part, ellipsoid("Puff", c, (r, r, r * flat), 8, 6, Vector(n).normalized().to_track_quat("Z", "Y")))


def snowflake_on(part, ell, d, size, radius=0.009, twigs=True, res=1, spin=0.0):
    """Flocon lumineux à six branches posé sur un ellipsoïde (rappel des flocons du Frost Egg).
    twigs=False : simple étoile à six branches ; res=0 : tubes à 4 côtés (moins de triangles)."""
    p, n = ell.point(d, 0.0)
    t1 = n.cross(UP if abs(n.z) < 0.95 else FWD).normalized()
    t2 = n.cross(t1)

    def on(q):
        return ell.point(q - ell.c, 0.004)[0]
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 2 + spin
        u = t1 * math.cos(a) + t2 * math.sin(a)
        w = n.cross(u)
        add(part, tube("Arm", [on(p), on(p + u * size * 0.5), on(p + u * size)], [radius] * 3, bevel_res=res, poly=True))
        if twigs:
            base = p + u * size * 0.55
            for s in (-1, 1):
                tw = base + (u * 0.6 + w * s * 0.8).normalized() * size * 0.32
                add(part, tube("Twig", [on(base), on(tw)], [radius * 0.8] * 2, bevel_res=res, poly=True))
    add(part, ellipsoid("FlakeCore", p, (radius * 2.2,) * 3, 6, 4))


def sparkle(part, c, size):
    """Petite étincelle de givre : deux octaèdres croisés (étoile à 4 branches)."""
    for q in (Quaternion(), Quaternion(Vector((1, 1, 0)).normalized(), math.radians(45))):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
        o = bpy.context.active_object
        o.scale = (size * 0.28, size * 0.28, size)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = q
        o.location = c
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        add(part, o)


# ---------------------------------------------------------------- corps (bas et dodu)
body = Ell((0, 0, 0.6), (0.43, 0.6, 0.41))
chest = Ell((0, 0.3, 0.69), (0.4, 0.38, 0.41))
add("Body_Skin", body.mesh("Body"))
add("Body_Skin", chest.mesh("Chest"))

# ventre : bandes de neige, la lumière froide brille dans les joints (comme entre les facettes de l'œuf)
bands = [(-150, -122), (-118, -92), (-88, -62), (-58, -32), (-28, -4)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Frost", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=8, nb=3,
                                lift=0.012, thick=0.03, dome=0.014))
add("Body_Glow", ell_patch("BellyGlow", body, sphx, -33, 33, -152, -60, na=6, nb=8,
                           lift=0.004, thick=0.012, dome=0.0))
add("Body_Glow", ell_patch("ChestGlow", chest, sphx, -33, 33, -64, -2, na=6, nb=6,
                           lift=0.004, thick=0.012, dome=0.0))

# rayures bleu nuit qui descendent de l'échine et s'affinent sur les flancs
for side in (-1, 1):
    for k, t in enumerate((62, 88, 114, 140)):
        us = range(10, 62 - 4 * k, 6)
        pts = [body.point(sphx(side * u, t + 0.35 * u), -0.006)[0] for u in us]
        add("Body_Plates", tube("Stripe", pts, [0.042 * (1 - 0.8 * i / len(pts)) + 0.006 for i in range(len(pts))],
                                bevel_res=1, res_u=2))

# flocons lumineux sur les flancs, entre les pattes (comme ceux du Frost Egg)
for side in (-1, 1):
    snowflake_on("Body_Glow", body, sph(side * 96, -4), 0.085, 0.011, res=0)
    snowflake_on("Body_Glow", body, sph(side * 122, 14), 0.055, 0.009, res=0, spin=0.3)

# rangée de cristaux le long de l'échine
for k, t in enumerate(range(62, 160, 16)):
    p, n = body.point(sphx(0, t), 0.0)
    add("Body_Crystal", shard("Spine", p, (n + BACK * 0.6).normalized(), 0.19 - 0.018 * k, 0.045 - 0.003 * k,
                              spin=0.3 * k))

# grappes de cristaux de glace sur les épaules (le trait principal de la silhouette)
for side in (-1, 1):
    p, n = chest.point(sph(side * 84, 40), -0.02)
    cluster("Body_Crystal", p, n, X(side, (0.3, -0.2, 0.6)), (0.48, 0.32, 0.27, 0.22, 0.17), 0.07, seed=3 + side)

# ---------------------------------------------------------------- cou (court) et collerette de neige
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.55, 0.98)), Vector((0, 0.64, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.23, 0.21, 0.19], bevel_res=3, res_u=6))
neck = Ell((0, 0.56, 0.97), (0.21, 0.21, 0.22))
axis = Vector((0, 0.55, 0.83)).normalized()
e1 = Vector((1, 0, 0))
e2 = axis.cross(e1)   # vers l'avant-bas
cc = Vector((0, 0.5, 0.9))
for k in range(11):
    a = math.radians(-150 + 300 * k / 10)
    rdir = (e2 * math.cos(a) + e1 * math.sin(a)).normalized()
    sz = 0.1 + 0.02 * math.cos(a)
    puff("Body_Frost", cc + rdir * 0.2 - axis * 0.02, rdir + axis * 0.2 - UP * 0.25, sz)
    if k % 2 == 0:   # deuxième rang, plus bas, pour un effet duveteux
        puff("Body_Frost", cc + rdir * 0.22 - axis * 0.09, rdir - UP * 0.5, sz * 0.8)

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.78, 1.35), (0.35, 0.33, 0.31))
snout = Ell((0, 1.05, 1.24), (0.23, 0.25, 0.155))
jaw = Ell((0, 0.98, 1.14), (0.2, 0.22, 0.1))
add("Head_Skin", skull.mesh("Skull"))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Frost", jaw.mesh("Jaw", 20, 10))       # menton de neige
rig["Head"] = Vector((0, 0.62, 1.12))

# flocon lumineux sur le front
snowflake_on("Head_Glow", skull, sph(0, 46), 0.085)

# petits cristaux de nuque qui annoncent ceux du dos
for k in range(3):
    p, n = skull.point(sph(180, 34 - 20 * k), 0.0)
    add("Head_Crystal", shard("NapeShard", p, (n + BACK * 0.5).normalized(), 0.13 - 0.025 * k, 0.04, spin=0.4 * k))

for side in (-1, 1):
    # arcades sourcilières bleu nuit
    add("Head_Plates", ell_patch("Brow", skull, sph, side * 20, side * 52, 31, 41, na=6, nb=2,
                                 lift=0.008, thick=0.035, dome=0.016))
    # grands yeux bleu glacier, pupille ronde un peu ovale, deux reflets
    p, nrm = skull.point(sph(side * 36, 12))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.11, 0.128, 0.074), 16, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.058, 0.08, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # cornes de cristal : une grande vers l'arrière, une petite vers l'extérieur
    b, nb = skull.point(sph(side * 30, 52), -0.02)
    add("Head_Crystal", shard("Horn", b, X(side, (0.3, -0.6, 1.0)), 0.36, 0.06, neck=0.62, taper=0.78, spin=0.2))
    b2, _ = skull.point(sph(side * 52, 40), -0.02)
    add("Head_Crystal", shard("Horn2", b2, X(side, (0.95, -0.45, 0.55)), 0.18, 0.042, spin=0.5))
    # favoris de neige duveteux derrière les joues
    for k, (az, el, r) in enumerate(((102, 2, 0.085), (112, -16, 0.075), (96, -22, 0.07), (120, 12, 0.06))):
        c, nrm = skull.point(sph(side * az, el), 0.0)
        puff("Head_Frost", c, nrm + BACK * 0.4, r)
    # narines
    p, nrm = snout.point(sph(side * 26, 30))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.026, 0.018, 0.011), 8, 5, nrm.to_track_quat("Z", "Y")))
    # deux petits crocs de neige qui dépassent de la lèvre
    b, _ = snout.point(sph(side * 20, -40), -0.01)
    add("Head_Frost", cone("Fang", b, (0, 0.25, -1), 0.06, 0.022, verts=8, smooth=True))

# petit sourire bleu nuit, coins relevés
add("Head_Plates", tube("Mouth", [snout.point(sph(a, -34 + 9 * (abs(a) / 55) ** 2), 0.002)[0]
                                  for a in range(-55, 56, 11)], [0.009] * 11, bevel_res=1, res_u=3))

# souffle givré : petites bouffées qui sortent du coin gauche de la gueule (vers l'avant et le côté),
# puis une volute qui monte et s'enroule sur elle-même, avec deux étincelles de givre.
# Compact (moins de 0,2 devant le museau) pour ne pas allonger la boîte englobante du modèle.
m0 = snout.point(sph(-22, -30), 0.01)[0]
puffs = [((-0.04, 0.05, -0.005), 0.05), ((-0.09, 0.1, 0.01), 0.044), ((-0.14, 0.13, 0.04), 0.038)]
for off, r in puffs:
    add("Head_Breath", ellipsoid("BreathPuff", m0 + Vector(off), (r, r, r * 0.85), 10, 7))
wisp = [(-0.14, 0.13, 0.04), (-0.19, 0.15, 0.08), (-0.22, 0.16, 0.15), (-0.21, 0.15, 0.22), (-0.16, 0.13, 0.25),
        (-0.12, 0.12, 0.22), (-0.12, 0.13, 0.18), (-0.15, 0.14, 0.17), (-0.17, 0.145, 0.19)]
wisp = [m0 + Vector(p) for p in wisp]
add("Head_Breath", tube("BreathCurl", wisp, [0.032 * (1 - 0.7 * k / (len(wisp) - 1)) + 0.006 for k in range(len(wisp))],
                        bevel_res=1, res_u=4))
for off, s in (((-0.27, 0.2, 0.06), 0.045), ((-0.08, 0.17, 0.3), 0.034)):
    sparkle("Head_Breath", m0 + Vector(off), s)

# ---------------------------------------------------------------- pattes (courtes, bottes de neige)
LEGS = {"FL": (-1, 0.28), "FR": (1, 0.28), "BL": (-1, -0.34), "BR": (1, -0.34)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.28, y, 0.5))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.17, 0.26, 0.25) if back else (0.15, 0.19, 0.21))
    add(g + "_Skin", thigh.mesh("Thigh", 18, 10))
    ankle = Vector((side * 0.37, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.14, 0.125, 0.11], bevel_res=2, res_u=4))
    foot = Ell((side * 0.37, y + 0.09, 0.075), (0.14, 0.18, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 16, 8))
    for a in (-30, 0, 30):
        b, n = foot.point(sph(a, 10), -0.012)
        add(g + "_Plates", cone("Claw", b, sph(a * 0.6, -35), 0.1, 0.036, verts=8))
    # botte de neige : anneau de touffes autour de la cheville
    ac = Vector((side * 0.37, y + 0.05, 0.16))
    for k in range(8):
        a = 2 * math.pi * k / 8
        rd = Vector((math.sin(a), math.cos(a), 0))
        puff(g + "_Frost", ac + rd * 0.115, rd + UP * 0.3, 0.068 + 0.01 * (k % 2))
    # deux rayures bleu nuit sur le haut de la cuisse (suite de celles du dos)
    for k, el in enumerate((62, 40)):
        pts = [thigh.point(sph(side * az, el - 0.25 * (az - 60)), -0.006)[0] for az in range(60, 128 - 14 * k, 8)]
        add(g + "_Plates", tube("LegStripe", pts, [0.034 * (1 - 0.75 * i / len(pts)) + 0.006 for i in range(len(pts))],
                                bevel_res=1, res_u=2))
    # petite étoile de givre lumineuse sur l'extérieur de la cuisse
    snowflake_on(g + "_Glow", thigh, sph(side * (100 if back else 92), 12), 0.06, 0.01, twigs=False, res=0)

# ---------------------------------------------------------------- ailes de glace (compactes, entrouvertes)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.24, 0.06, 0.95)), X(side, (0.64, -0.02, 1.3))
    F = [X(side, (1.1, -0.3, 1.34)), X(side, (1.08, -0.6, 1.02)), X(side, (0.72, -0.7, 0.86))]
    R = X(side, (0.22, -0.4, 0.92))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.065, 0.055, 0.042], bevel_res=2))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f], [0.038, 0.027, 0.012],
                              bevel_res=1))
    # pouce en cristal et petits éclats le long du bras
    add(g + "_Crystal", shard("Thumb", W, X(side, (0.3, 0.55, 0.8)), 0.17, 0.04))
    for k, s in enumerate((0.35, 0.7)):
        p = S.lerp(W, s) + Vector((0, 0, 0.04))
        add(g + "_Crystal", shard("ArmShard", p, X(side, (0.2, -0.5, 1)), 0.1 - 0.02 * k, 0.03))

    def dip(a, b, k=0.26):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k

    def icicles(a, b, k=0.26, n=4, depth=0.085):
        """Bord dentelé en stalactites : entre deux points du bord creusé, une pointe qui sort
        vers l'extérieur de l'aile (plus longue au milieu de chaque creux)."""
        pts = bezier_pts(a, dip(a, b, k), b, n)
        res = []
        for i in range(len(pts) - 1):
            res.append(pts[i])
            m = (pts[i] + pts[i + 1]) / 2
            outw = (m - W).normalized()
            res.append(m + outw * depth * (0.6 + 0.7 * math.sin(math.pi * (i + 0.5) / (len(pts) - 1))))
        res.append(pts[-1])
        return res[1:]
    # membrane en éventail depuis le poignet : le bord dentelé reste propre (pas de triangles croisés)
    chain = [F[0]] + icicles(F[0], F[1]) + icicles(F[1], F[2]) + icicles(F[2], R, 0.18, 4, 0.07) + [S]
    add(g + "_Membrane", fan_membrane("Membrane", W, chain, 0.026))
    # veines de lumière froide sur le dessus de la membrane
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], R)):
        tip = W + (dip(a, b, 0.0) - W) * 0.8
        add(g + "_Glow", tube("Vein", [W + n * 0.016, (W + tip) / 2 + n * 0.016, tip + n * 0.016],
                              [0.01, 0.007, 0.004], bevel_res=1))

# ---------------------------------------------------------------- queue (deux segments) et fleur de cristaux
T1 = [(0, -0.48, 0.62), (0, -0.76, 0.52), (0, -0.98, 0.43), (0.04, -1.2, 0.4)]
T2 = [(0.03, -1.14, 0.41), (0.18, -1.5, 0.36), (0.42, -1.74, 0.42), (0.56, -1.82, 0.6)]
R1, R2 = (0.25, 0.165), (0.165, 0.075)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s ** 0.9


def tail_frame(T, s):
    """Point de l'axe, direction (vers le bout) et côté (+X local) de la queue."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, d.cross(UP).normalized()


def chevron(k=0.45):
    return lambda a, b: sphx(a, b + k * abs(a))


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    # anneaux bleu nuit en chevrons, dans la continuité des rayures du dos
    for s in ((0.25, 0.6, 0.92) if g == "Tail1" else (0.25, 0.55, 0.82)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        w = math.degrees(0.032 / r)
        o = ell_patch("TailBand", Ell(p, (r, r, r)), chevron(), -62, 62, 90 - w, 90 + w, na=10, nb=1,
                      lift=0.005, thick=0.02, dome=0.0, bevel=0.0)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Plates", o)
    # cristaux sur le dessus, entre les anneaux
    for k, s in enumerate((0.1, 0.42, 0.76) if g == "Tail1" else (0.1, 0.4, 0.68)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        add(g + "_Crystal", shard("TailShard", p + UP * r * 0.85, (UP - d * 0.7).normalized(), 0.05 + r * 0.5,
                                  0.02 + r * 0.14, spin=0.5 * k))

# fleur de cristaux au bout de la queue, autour d'un cœur de lumière froide
tip = bez3(*T2, 1.0)
tipdir = (tip - bez3(*T2, 0.9)).normalized()
up = (tipdir + UP * 2.2).normalized()
add("Tail2_Plates", ellipsoid("TailBulb", tip, (0.085, 0.085, 0.085), 14, 8))
add("Tail2_Glow", ellipsoid("TailCore", tip + up * 0.09, (0.065, 0.065, 0.075), 14, 8,
                            up.to_track_quat("Z", "Y")))
cluster("Tail2_Crystal", tip + up * 0.03, up, (0, 0, 0), (0.38, 0.25, 0.25, 0.23, 0.21), 0.055, spread=30, seed=5)
rig["TailTip"] = tip

parts = build_parts()
export("Frostbite", parts, out, rig)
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
render_previews("Frostbite", out, (0.05, 0.0, 0.7), [
    ("preview", (2.8, 3.4, 1.9)),
    ("side", (4.2, 0.0, 1.2)),
    ("back", (-2.6, -3.4, 2.4)),
])
print("[dragon] Frostbite ok")
