# Dragon Haven : Aquafin, dragon d'eau commun (design original, même finition que l'Emberwing).
# Bébé marin : peau bleu océan, ventre écume en bandes, rayures bleu abysse en chevrons sur le dos
# et la queue, grosse tête ronde, grands yeux turquoise à pupille ronde, petite perle sur le front,
# deux cornes de corail blanc, nageoires-oreilles et barbillons à bulbe lumineux.
# Pas de pattes arrière : l'arrière du corps repose au sol comme un phoque. Deux pattes avant
# palmées (ongles nacrés, petite nageoire au coude). Nageoires pectorales turquoise translucides
# aux veines lumineuses à la place des ailes, crête dorsale en nageoire, queue de poisson terminée
# par une nageoire caudale en croissant (à la place de la flamme). Cohérent avec l'Aqua Egg.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Scales, Glow, Fin
#   Head  : Skin, Belly, Scales, Fin, Pearl, Eye, Pupil, Shine, Glow
#   LegFL / LegFR : Skin, Pearl, Fin, Scales
#   WingL / WingR (nageoires pectorales) : Skin, Fin, Glow
#   Tail1 : Skin, Scales, Fin, Glow        Tail2 : Skin, Scales, Fin, Glow
# Articulations (Aquafin_rig.json) : Head, LegFL, LegFR, WingL, WingR, Tail1, Tail2.
# Pas de LegBL / LegBR ni de Flame : ces groupes n'existent pas pour cette espèce.
# Usage : blender --background --factory-startup --python make_aquafin.py -- <dossier_sortie>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from dragon_common import *

out = out_dir()
reset()

# couleurs d'aperçu (Roblox recolore) : reprises de l'Aqua Egg (coque océan, cœur aqua, écume, perles)
set_palette({
    "Skin": (0.02, 0.14, 0.5, 0),         # bleu océan (coque de l'Aqua Egg)
    "Belly": (0.72, 0.93, 0.97, 0),       # écume
    "Scales": (0.01, 0.07, 0.26, 0),      # bleu abysse (rayures, rayons de crête)
    "Fin": (0.03, 0.55, 0.68, 0.1),       # turquoise translucide
    "Glow": (0.3, 0.95, 1.0, 1.8),        # aqua lumineux
    "Pearl": (0.93, 0.96, 1.0, 0),        # nacre (cornes de corail, ongles, perle)
    "Eye": (0.12, 0.78, 0.95, 0.5),       # turquoise
    "Pupil": (0.005, 0.01, 0.035, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Fin", 0.62)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def chevron(k=0.3):
    """Directions d'une rayure en chevron : la bande recule sur les flancs."""
    return lambda a, b: sphx(a, b + k * abs(a))


def rays(part, root, tips, r0=0.014, r1=0.004, start=0.06, end=0.9):
    """Rayons d'une nageoire : tubes fins de la racine vers chaque bout, noyés dans la membrane."""
    for t in tips:
        d = t - root
        add(part, tube("Ray", [root + d * start, root + d * ((start + end) / 2), root + d * end],
                       [r0, (r0 + r1) / 2, r1], bevel_res=1, res_u=2))


# ---------------------------------------------------------------- corps (avant relevé, arrière au sol)
body = Ell((0, -0.1, 0.48), (0.43, 0.6, 0.4))
chest = Ell((0, 0.28, 0.68), (0.37, 0.36, 0.4))
add("Body_Skin", body.mesh("Body"))
add("Body_Skin", chest.mesh("Chest"))

# ventre et poitrail : bandes d'écume
bands = [(-150, -124), (-120, -96), (-92, -68), (-64, -40), (-36, -12)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -40, 40, t0, t1, na=8, nb=3,
                                lift=0.01, thick=0.03, dome=0.012))

# dos : rayures bleu abysse en chevrons, comme un poisson
for k, t in enumerate((96, 121, 146)):
    add("Body_Scales", ell_patch(f"Stripe{k}", body, chevron(), -60, 60, t - 6, t + 6, na=10, nb=2,
                                 lift=0.006, thick=0.022, dome=0.006))

# ligne de vague lumineuse sur chaque flanc (rappel des bandes aqua de l'œuf)
for side in (-1, 1):
    azs = list(range(62, 167, 5))
    pts = [body.point(sph(side * az, 2 + 8 * math.sin(math.radians(az - 62) * 4.2)), 0.004)[0] for az in azs]
    add("Body_Glow", tube("FlankWave", pts, [0.016 - 0.007 * k / len(pts) for k in range(len(pts))],
                          bevel_res=1, res_u=2))


def top_z(y):
    """Hauteur du dos (corps + poitrail) dans le plan médian."""
    z = 0.0
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            z = max(z, e.c.z + e.r.z * math.sqrt(1 - dy * dy))
    return z


# crête dorsale en nageoire : bord festonné, rayons bleu abysse
LEAN = Vector((0, -0.55, 1)).normalized()
n = 31
base, top, peaks = [], [], []
for k in range(n):
    s = k / (n - 1)
    y = 0.3 - 0.96 * s
    b = Vector((0, y, top_z(y) - 0.04))
    h = (0.06 + 0.2 * math.sin(math.pi * (0.1 + 0.85 * s)) ** 1.2) * (0.78 + 0.22 * math.cos(2 * math.pi * 5 * s))
    base.append(b)
    top.append(b + LEAN * (h + 0.04))
    if k % 6 == 0 and 0 < k < n - 1:
        peaks.append((b, top[-1]))
add("Body_Fin", strip_fin("Dorsal", base, top, 0.024))
for b, t in peaks:
    add("Body_Scales", tube("DorsalRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.93)], [0.016, 0.012, 0.006],
                           bevel_res=1, res_u=2))

# ---------------------------------------------------------------- cou (court)
neck_pts = [Vector((0, 0.4, 0.8)), Vector((0, 0.53, 0.98)), Vector((0, 0.64, 1.13))]
add("Body_Skin", tube("Neck", neck_pts, [0.24, 0.22, 0.2], bevel_res=3, res_u=6))
neck = Ell((0, 0.55, 0.97), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10, 15)):   # gorge écume
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=8, nb=3,
                                lift=0.008, thick=0.025))

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.8, 1.36), (0.36, 0.34, 0.31))
snout = Ell((0, 1.08, 1.25), (0.24, 0.23, 0.15))
jaw = Ell((0, 1.0, 1.15), (0.22, 0.2, 0.1))
add("Head_Skin", skull.mesh("Skull"))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))       # menton clair
rig["Head"] = Vector((0, 0.62, 1.12))

# bande bleu abysse du front à la nuque, perle nacrée sur le front
add("Head_Scales", ell_patch("Cap", skull, sphx, -15, 15, 48, 150, na=4, nb=10, lift=0.006, thick=0.024,
                             dome=0.012))
p, nrm = skull.point(sphx(0, 40), 0.0)
add("Head_Pearl", ellipsoid("ForeheadPearl", p + nrm * 0.02, (0.048,) * 3, 14, 8))

# petite crête de nuque qui annonce la nageoire dorsale
hb, ht, hpk = [], [], []
for k in range(13):
    s = k / 12
    b, nr = skull.point(sphx(0, 128 + 70 * s), -0.03)
    h = (0.05 + 0.1 * math.sin(math.pi * (0.15 + 0.8 * s))) * (0.8 + 0.2 * math.cos(2 * math.pi * 3 * s))
    hb.append(b)
    ht.append(b + (nr + BACK * 0.5).normalized() * (h + 0.03))
    if k in (2, 6, 10):
        hpk.append((b, ht[-1]))
add("Head_Fin", strip_fin("NapeFin", hb, ht, 0.022))
for b, t in hpk:
    add("Head_Scales", tube("NapeRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.92)], [0.014, 0.011, 0.005],
                           bevel_res=1, res_u=2))

for side in (-1, 1):
    # arcades sourcilières bleu abysse
    add("Head_Scales", ell_patch("Brow", skull, sph, side * 22, side * 50, 31, 40, na=6, nb=2,
                                 lift=0.008, thick=0.035, dome=0.014))
    # grands yeux turquoise, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 36, 12))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.115, 0.13, 0.075), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.07, 0.083, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # nageoires-oreilles : éventail turquoise derrière les yeux, veines lumineuses
    root, nr = skull.point(sph(side * 112, 24), -0.03)
    chain, tips = fan_fin(root, X(side, (0.55, -0.2, 1)), X(side, (0.5, -1, -0.25)), (0, 30, 60, 90),
                          (0.3, 0.36, 0.33, 0.24), dip=0.24)
    add("Head_Fin", fan_membrane("EarFin", root, chain, 0.022))
    add("Head_Skin", tube("EarSpine", [root, root.lerp(tips[0], 0.5), tips[0]], [0.024, 0.018, 0.008],
                          bevel_res=1, res_u=2))
    rays("Head_Glow", root, tips[1:], 0.013, 0.004)
    # cornes de corail blanc : une branche principale et un rameau, bouts arrondis
    b, _ = skull.point(sph(side * 27, 54), -0.03)
    main = [b, b + X(side, (0.03, -0.04, 0.1)), b + X(side, (0.07, -0.1, 0.18)), b + X(side, (0.1, -0.18, 0.22))]
    add("Head_Pearl", tube("Coral", main, [0.046, 0.038, 0.03, 0.022], bevel_res=1, res_u=3))
    add("Head_Pearl", ellipsoid("CoralTip", main[-1], (0.026,) * 3, 10, 6))
    br = [main[1], main[1] + X(side, (0.07, 0.0, 0.055)), main[1] + X(side, (0.12, -0.03, 0.08))]
    add("Head_Pearl", tube("CoralBranch", br, [0.03, 0.024, 0.018], bevel_res=1, res_u=3))
    add("Head_Pearl", ellipsoid("CoralTip", br[-1], (0.021,) * 3, 10, 6))
    # barbillons souples terminés par un bulbe lumineux
    b, _ = snout.point(sph(side * 74, 2), -0.012)
    bar = [b, b + X(side, (0.07, -0.03, -0.01)), b + X(side, (0.12, -0.07, -0.06)), b + X(side, (0.13, -0.1, -0.11))]
    add("Head_Skin", tube("Barbel", bar, [0.022, 0.017, 0.013, 0.011], bevel_res=1, res_u=3))
    add("Head_Glow", ellipsoid("BarbelBulb", bar[-1], (0.03,) * 3, 12, 8))
    # taches de rousseur lumineuses sous les yeux
    for k in range(3):
        p, nrm = skull.point(sph(side * (50 + 9 * k), -6 + 3 * k), 0.0)
        add("Head_Glow", ellipsoid("Freckle", p, (0.02, 0.02, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
    # narines
    p, nrm = snout.point(sph(side * 22, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.022, 0.016, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# petit sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -33 + 9 * (abs(a) / 50) ** 2), 0.002)[0]
                                 for a in range(-50, 51, 10)], [0.009] * 11, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes avant palmées (pas de pattes arrière)
for tag, side in (("FL", -1), ("FR", 1)):
    g = "Leg" + tag
    hip = X(side, (0.27, 0.3, 0.46))
    rig[g] = hip
    arm = Ell(hip + X(side, (0.07, 0.02, -0.06)), (0.15, 0.18, 0.2))
    add(g + "_Skin", arm.mesh("UpperArm", 18, 10))
    ankle = X(side, (0.36, 0.36, 0.1))
    add(g + "_Skin", tube("Forearm", [arm.c, (arm.c + ankle) / 2 + Vector((0, -0.02, 0)), ankle],
                          [0.13, 0.115, 0.1], bevel_res=2, res_u=4))
    foot = Ell(X(side, (0.37, 0.43, 0.065)), (0.15, 0.19, 0.075))
    add(g + "_Skin", foot.mesh("Paw", 16, 8))
    for a in (-34, 0, 34):
        b, _ = foot.point(sph(a, 6), -0.012)
        add(g + "_Skin", ellipsoid("Toe", b, (0.048, 0.05, 0.042), 10, 6))
        d = sph(a * 0.8, -12)
        add(g + "_Pearl", ellipsoid("Nail", b + d * 0.045, (0.03, 0.042, 0.022), 10, 6, d.to_track_quat("Y", "Z")))
    # petite nageoire au coude, rayons bleu abysse
    root, _ = arm.point(sph(side * 125, 10), -0.03)
    chain, tips = fan_fin(root, X(side, (0.45, -0.35, 0.8)), X(side, (0.3, -1, -0.2)), (0, 38, 76),
                          (0.2, 0.25, 0.19), dip=0.25)
    add(g + "_Fin", fan_membrane("ElbowFin", root, chain, 0.02))
    rays(g + "_Scales", root, tips, 0.012, 0.004)

# ---------------------------------------------------------------- nageoires pectorales (à la place des ailes)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.27, 0.24, 0.86)), X(side, (0.43, 0.2, 0.95))
    rig[g] = S
    add(g + "_Skin", tube("Shoulder", [S, (S + W) / 2 + Vector((0, 0, 0.02)), W], [0.075, 0.065, 0.05],
                          bevel_res=2))
    chain, tips = fan_fin(W, X(side, (1, 0.2, 0.62)), X(side, (0.2, -1, -0.15)), (0, 24, 48, 72, 96),
                          (0.62, 0.7, 0.66, 0.56, 0.42), dip=0.22, bend=Vector((0, -0.08, -0.1)))
    chain.append(W + X(side, (-0.04, -0.16, -0.05)))
    add(g + "_Fin", fan_membrane("Fin", W, chain, 0.022))
    # bord d'attaque solide (couleur peau) et veines lumineuses
    add(g + "_Skin", tube("LeadEdge", [W, W.lerp(tips[0], 0.5) + Vector((0, 0, 0.015)), tips[0]],
                          [0.036, 0.026, 0.01], bevel_res=1, res_u=3))
    rays(g + "_Glow", W, tips[1:], 0.015, 0.005)

# ---------------------------------------------------------------- queue de poisson (deux segments)
T1 = [(0, -0.5, 0.47), (0, -0.8, 0.36), (0, -1.02, 0.25), (0.03, -1.22, 0.23)]
T2 = [(0.02, -1.16, 0.235), (0.06, -1.5, 0.2), (0.26, -1.8, 0.21), (0.5, -1.95, 0.31)]
R1, R2 = (0.27, 0.155), (0.155, 0.065)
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
    # rayures en chevrons, comme sur le dos
    for s in ((0.3, 0.62, 0.92) if g == "Tail1" else (0.2, 0.45, 0.7)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        w = math.degrees(0.034 / r)   # demi-largeur constante (~3,4 cm) quel que soit le rayon
        o = ell_patch("TailStripe", Ell(p, (r, r, r)), chevron(0.45), -48, 48, 90 - w, 90 + w, na=8, nb=1,
                      lift=0.006, thick=0.02, dome=0.0, bevel=0.0)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Scales", o)
    # points lumineux sur les côtés
    for k, s in enumerate((0.35, 0.72) if g == "Tail1" else (0.2, 0.5, 0.8)):
        p, d, sd = tail_frame(T, s)
        r = tail_r(R, s)
        for side in (-1, 1):
            nr = (sd * side * 0.95 + UP * 0.3).normalized()
            sz = 0.034 * (1 - 0.15 * k) * (1 if g == "Tail1" else 0.8)
            add(g + "_Glow", ellipsoid("TailDot", p + nr * r, (sz, sz, sz * 0.45), 10, 6,
                                       nr.to_track_quat("Z", "Y")))

# crête qui continue sur la première moitié de la queue
base, top, peaks = [], [], []
n = 19
for k in range(n):
    s = 0.04 + 0.9 * k / (n - 1)
    p, d, _ = tail_frame(T1, s)
    b = p + UP * (tail_r(R1, s) - 0.04)
    h = (0.13 - 0.08 * s) * (0.8 + 0.2 * math.cos(2 * math.pi * 3 * k / (n - 1)))
    base.append(b)
    top.append(b + (UP - d * 0.5).normalized() * (h + 0.04))
    if k in (6, 12):
        peaks.append((b, top[-1]))
add("Tail1_Fin", strip_fin("TailCrest", base, top, 0.022))
for b, t in peaks:
    add("Tail1_Scales", tube("CrestRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.92)], [0.014, 0.011, 0.005],
                            bevel_res=1, res_u=2))

# nageoire caudale verticale en croissant (deux lobes), veines lumineuses
T = bez3(*T2, 1.0)
d = T - bez3(*T2, 0.9)
dh = Vector((d.x, d.y, 0)).normalized()


def F(u, v):
    return T + dh * u + UP * v


Rt, U, N, L, Rb = F(-0.06, 0.07), F(0.38, 0.47), F(0.24, 0.04), F(0.36, -0.22), F(-0.06, -0.06)
up_edge = bezier_pts(Rt, F(0.04, 0.32), U, 6)
trail_up = bezier_pts(U, F(0.2, 0.2), N, 4)
trail_lo = bezier_pts(N, F(0.2, -0.06), L, 3)
lo_edge = bezier_pts(L, F(0.08, -0.2), Rb, 4)
chain = up_edge + trail_up[1:] + trail_lo[1:] + lo_edge[1:-1]
C = F(0.04, 0.02)
add("Tail2_Fin", fan_membrane("Caudal", C, chain, 0.024, closed=True))
rays("Tail2_Glow", C, [U, trail_up[2], N, trail_lo[2], L], 0.015, 0.005, start=0.0, end=0.88)
add("Tail2_Skin", ellipsoid("TailKnob", T, (0.07, 0.07, 0.07), 12, 8))

parts = build_parts()
export("Aquafin", parts, out, rig)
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
render_previews("Aquafin", out, (0.05, 0.0, 0.7), [
    ("preview", (2.8, 3.4, 1.9)),
    ("side", (4.2, 0.0, 1.2)),
    ("back", (-2.6, -3.4, 2.4)),
])
print("[dragon] Aquafin ok")
