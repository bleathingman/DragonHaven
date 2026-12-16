# Dragon Haven : Emberwing, dragon de feu commun (design original, référence pour les autres espèces).
# Bébé volcanique : écailles charbon, plaques cramoisies, fissures de magma orange sur le poitrail,
# le cou et les pattes, grosse tête, yeux ambre, deux cornes d'obsidienne, petites ailes rouge sombre
# aux veines lumineuses, queue épaisse terminée par une flamme. Cohérent avec l'Ember Egg.
# Pièces séparées <Groupe>_<Matière>, animées en code dans Roblox (pas de squelette).
# Usage : blender --background --factory-startup --python make_emberwing.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(7)

set_palette({
    "Skin": (0.045, 0.03, 0.035, 0),      # charbon volcanique
    "Plates": (0.36, 0.025, 0.03, 0),     # cramoisi profond
    "Glow": (1.0, 0.3, 0.02, 1.8),        # magma orange
    "Horn": (0.015, 0.012, 0.02, 0),      # obsidienne
    "Membrane": (0.22, 0.02, 0.025, 0),   # rouge sombre
    "Eye": (1.0, 0.55, 0.05, 0.8),        # ambre
    "Pupil": (0.005, 0.005, 0.005, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
    "Flame": (1.0, 0.38, 0.03, 3.0),
    "FlameCore": (1.0, 0.8, 0.25, 3.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))

# ---------------------------------------------------------------- corps (bas et trapu)
body = Ell((0, 0, 0.6), (0.42, 0.6, 0.4))
chest = Ell((0, 0.3, 0.68), (0.39, 0.38, 0.41))
add("Body_Skin", body.mesh("Body"))
add("Body_Skin", chest.mesh("Chest"))

# ventre et poitrail : bandes de plaques cramoisies, le magma brille dans les joints
bands = [(-150, -122), (-118, -92), (-88, -62), (-58, -32), (-28, -4)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Plates", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=10, nb=4,
                                 lift=0.012, thick=0.03, dome=0.012))
add("Body_Glow", ell_patch("BellyGlow", body, sphx, -33, 33, -152, -60, na=10, nb=10,
                           lift=0.004, thick=0.012, dome=0.0))
add("Body_Glow", ell_patch("ChestGlow", chest, sphx, -33, 33, -64, -2, na=10, nb=8,
                           lift=0.004, thick=0.012, dome=0.0))

# dos : écailles cramoisies qui se chevauchent, de la nuque à la queue
for k, t in enumerate(range(28, 166, 19)):
    add("Body_Plates", ell_patch(f"Back{k}", body, sphx, -30, 30, t, t + 22, na=8, nb=4,
                                 lift=0.01 + 0.002 * k, thick=0.035, dome=0.022))

# fissures de magma sur le poitrail et les flancs (tracé organique, ramifié)
for side in (-1, 1):
    for u0, t0 in ((50, 30), (72, 5), (58, -30)):
        for o in magma("ChestCrack", chest, sphx(side * u0, t0), sphx(side * (u0 + 25), t0 - 40) - sphx(side * u0, t0),
                       6, rnd, step=0.13):
            add("Body_Glow", o)
    for o in magma("FlankCrack", body, sphx(side * 68, 165), sphx(side * 60, 120) - sphx(side * 68, 165), 5, rnd,
                   step=0.11, radius=0.011):
        add("Body_Glow", o)

# pointes dorsales d'obsidienne le long de l'échine
for k, t in enumerate(range(50, 160, 18)):
    p, n = body.point(sphx(0, t), 0.035)
    add("Body_Horn", cone("Spike", p - n * 0.02, (n + BACK * 0.7).normalized(), 0.17 - 0.01 * k, 0.05))

# ---------------------------------------------------------------- cou (court)
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.55, 0.98)), Vector((0, 0.64, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.23, 0.21, 0.19], bevel_res=3, res_u=6))
neck = Ell((0, 0.56, 0.97), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10, 15)):   # plaques de gorge
    add("Body_Plates", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=8, nb=3,
                                 lift=0.008, thick=0.025))
for side in (-1, 1):
    for o in magma("NeckCrack", neck, sphx(side * 62, 45), sphx(side * 70, -10) - sphx(side * 62, 45), 5, rnd,
                   step=0.16, radius=0.011, branches=1):
        add("Body_Glow", o)
for k in range(2):
    p, n = neck.point(sphx(0, 105 + 25 * k), 0.02)
    add("Body_Horn", cone("NeckSpike", p - n * 0.02, (n + BACK * 0.6).normalized(), 0.12, 0.042))

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.78, 1.34), (0.34, 0.33, 0.3))
snout = Ell((0, 1.05, 1.24), (0.23, 0.25, 0.16))
jaw = Ell((0, 0.98, 1.14), (0.2, 0.22, 0.11))
add("Head_Skin", skull.mesh("Skull"))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Skin", jaw.mesh("Jaw", 20, 10))
rig["Head"] = Vector((0, 0.62, 1.12))

# plaque frontale cramoisie, plaque du museau, arcades au-dessus des yeux
add("Head_Plates", ell_patch("Brow", skull, sph, -22, 22, 30, 72, na=8, nb=6, lift=0.008, thick=0.03, dome=0.02))
add("Head_Plates", ell_patch("SnoutPlate", snout, sph, -22, 22, 25, 70, na=6, nb=5, lift=0.006, thick=0.025,
                             dome=0.012))
for k in range(3):   # petites pointes à l'arrière du crâne
    p, n = skull.point(sph(180, 30 - 22 * k), 0.0)
    add("Head_Horn", cone("NapeSpike", p - n * 0.02, (n + BACK * 0.5).normalized(), 0.12 - 0.02 * k, 0.04))
for side in (-1, 1):
    add("Head_Plates", ell_patch("BrowRidge", skull, sph, side * 22, side * 54, 30, 43, na=6, nb=2,
                                 lift=0.01, thick=0.045, dome=0.018))
    # yeux : grands, ambre, pupille fendue et reflet blanc
    p, n = skull.point(sph(side * 36, 12))
    q = n.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - n * 0.02, (0.1, 0.118, 0.07), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + n * 0.04, (0.03, 0.085, 0.03), 12, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + n * 0.052 + Vector((side * 0.012, 0.01, 0.045)), (0.022,) * 3, 10, 6))
    # cornes d'obsidienne courtes, recourbées vers l'arrière
    b, _ = skull.point(sph(side * 38, 52), -0.03)
    add("Head_Horn", curved_cone("Horn", [b, b + Vector((side * 0.05, -0.08, 0.13)),
                                          b + Vector((side * 0.09, -0.22, 0.2)), b + Vector((side * 0.1, -0.36, 0.17))],
                                 0.075, sides_res=2))
    # collerette de petites pointes cramoisies derrière les joues
    for k, el in enumerate((10, -12)):
        b, n = skull.point(sph(side * 105, el), -0.02)
        add("Head_Plates", cone("Frill", b, (side * 0.6, -1, 0.15 + 0.2 * k), 0.16 - 0.03 * k, 0.05))
    # narines
    p, n = snout.point(sph(side * 30, 26))
    add("Head_Horn", ellipsoid("Nostril", p - n * 0.006, (0.034, 0.024, 0.018), 10, 6, n.to_track_quat("Z", "Y")))
# sourire de braise le long de la gueule
add("Head_Glow", tube("Mouth", [snout.point(sph(a, -32), 0.002)[0] for a in range(-60, 61, 12)],
                      [0.009] * 11, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes (courtes et solides)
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
        add(g + "_Horn", cone("Claw", b, sph(a * 0.6, -35), 0.11, 0.038))
    # plaque de genou et fissure de magma sur la cuisse
    add(g + "_Plates", ell_patch("Knee", thigh, sph, -38, 38, -12, 32, na=6, nb=4, lift=0.008, thick=0.03,
                                 dome=0.015))
    for o in magma("LegCrack", thigh, sph(side * 95, 55), sph(side * 85, -40) - sph(side * 95, 55), 5, rnd,
                   step=0.2, radius=0.012):
        add(g + "_Glow", o)

# ---------------------------------------------------------------- ailes (compactes, entrouvertes)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    X = lambda v: Vector((side * v[0], v[1], v[2]))
    S, W = X((0.24, 0.2, 0.92)), X((0.66, 0.12, 1.26))
    F = [X((1.12, -0.16, 1.3)), X((1.08, -0.48, 0.98)), X((0.72, -0.56, 0.82))]
    R = X((0.22, -0.3, 0.9))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.065, 0.055, 0.042], bevel_res=2))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f], [0.038, 0.027, 0.012], bevel_res=1))
    add(g + "_Horn", cone("Thumb", W, X((0.3, 0.6, 0.7)), 0.13, 0.038))

    def dip(a, b, k=0.28):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k
    outline = [S, W, F[0]]
    outline += bezier_pts(F[0], dip(F[0], F[1]), F[1], 4)[1:]
    outline += bezier_pts(F[1], dip(F[1], F[2]), F[2], 4)[1:]
    outline += bezier_pts(F[2], dip(F[2], R, 0.2), R, 4)[1:]
    outline += [S]
    add(g + "_Membrane", membrane("Membrane", outline, 0.026))
    # veines lumineuses discrètes, sur le dessus de la membrane
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], R)):
        tip = W + (dip(a, b, 0.0) - W) * 0.82
        add(g + "_Glow", tube("Vein", [W + n * 0.016, (W + tip) / 2 + n * 0.016, tip + n * 0.016],
                              [0.01, 0.007, 0.004], bevel_res=1))

# ---------------------------------------------------------------- queue épaisse (deux segments) et flamme
t1 = [Vector((0, -0.48, 0.62)), Vector((0, -0.85, 0.48)), Vector((0.05, -1.18, 0.4))]
t2 = [Vector((0.04, -1.12, 0.41)), Vector((0.2, -1.5, 0.36)), Vector((0.46, -1.74, 0.44)), Vector((0.62, -1.8, 0.66))]
rig["Tail1"], rig["Tail2"] = t1[0], t2[0]
add("Tail1_Skin", tube("Tail1", t1, [0.25, 0.2, 0.165], bevel_res=3, res_u=6))
add("Tail2_Skin", tube("Tail2", t2, [0.168, 0.135, 0.1, 0.075], bevel_res=2, res_u=6))
for g, pts, r0 in (("Tail1", t1, 0.22), ("Tail2", t2, 0.14)):
    for k in range(len(pts) - 1):
        for s in (0.25, 0.75):
            p = pts[k].lerp(pts[k + 1], s)
            r = r0 * (1 - 0.3 * (k + s) / len(pts))
            add(g + "_Horn", cone("TailSpike", p + UP * r * 0.75, (0, -0.7, 1), 0.06 + r * 0.35, 0.028 + r * 0.12))
# magma qui affleure sous la queue, de plus en plus vif vers la flamme
for k in range(3):
    p = t2[1].lerp(t2[3], 0.15 + 0.3 * k)
    d = (t2[3] - t2[1]).normalized()
    add("Tail2_Glow", ellipsoid("TailEmber", p - UP * (0.065 - 0.012 * k), (0.07 - 0.012 * k, 0.05, 0.03), 12, 6,
                                d.to_track_quat("Y", "Z")))
# flamme au bout de la queue (mêmes langues de feu que l'Ember Egg)
tip = t2[-1]
tipdir = (t2[-1] - t2[-2]).normalized()
up = (tipdir + UP * 1.4).normalized()
for layer, (h, w, mat) in enumerate(((0.56, 0.16, "Flame"), (0.34, 0.095, "FlameCore"))):
    for k, (tilt, s) in enumerate(((0, 1), (0.55, 0.62), (-0.55, 0.62))):
        f = tongue(h * s, w * s, tilt=tilt, side=1 if k != 2 else -1, curl=0.18, thick=0.6)
        select_only(f)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        f.rotation_mode = "QUATERNION"
        f.rotation_quaternion = up.to_track_quat("Z", "Y")
        f.location = tip - up * 0.04 + UP * 0.01 * layer
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        add("Tail2_" + mat, f)
add("Tail2_Plates", ellipsoid("TailBulb", tip, (0.09, 0.09, 0.09), 14, 8))
rig["Flame"] = tip

parts = build_parts()
export("Emberwing", parts, out, rig)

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
render_previews("Emberwing", out, (0.05, 0.0, 0.7), [
    ("preview", (2.8, 3.4, 1.9)),
    ("side", (4.2, 0.0, 1.2)),
    ("back", (-2.6, -3.4, 2.4)),
])
print("[dragon] Emberwing ok")
