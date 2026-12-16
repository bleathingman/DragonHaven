# Dragon Haven : Emberwing V2, dragon de feu commun (design original).
# Bébé dragon « chibi » en style low-poly facetté : facettes planes bien visibles, ombrage plat.
# - Très grosse tête (environ 40 % de la hauteur), grands yeux ambre cerclés de noir, grosse pupille
#   sombre et deux reflets blancs, museau court, petite bouche, sourcils sombres un peu décidés.
# - Peau rouge braise tachée de facettes charbon (dos, masque des yeux, bas des pattes).
# - Fissures de lave jaune-orangé sur le poitrail, les flancs, les cuisses, le front et les cornes ;
#   ventre en plaques rouges séparées par des joints de lave.
# - Deux cornes noires recourbées vers l'arrière, une paire de petites cornes, crête du crâne,
#   épines des joues, crête d'épines noires du cou au bout de la queue.
# - Petites ailes de chauve-souris : os charbon, membrane rouge sombre, veines de braise.
# - Pattes courtes et trapues, griffes noires. Queue qui s'enroule sur le côté, terminée par une
#   flamme facettée (orange autour, jaune au cœur) posée sur une braise.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin (facettes charbon, PrimaryPart qui porte les articulations), Plates (facettes rouges
#           et plaques du ventre), Glow (fissures et joints de lave), Horn (crête dorsale)
#   Head  : Skin, Plates, Glow, Horn (cornes, épines, contour des yeux, narines, bouche), Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Glow, Horn (griffes)
#   WingL / WingR : Skin (os), Membrane, Glow (veines), Horn (griffe du pouce)
#   Tail1 : Skin, Plates, Glow, Horn
#   Tail2 : Skin, Plates, Glow (fissures et braise du bout), Horn, Flame, FlameCore
# Articulations (Emberwing_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2, Flame.
# 45 pièces : toutes celles de la V1 (mêmes noms, mêmes articulations) plus Tail1_Plates et Tail1_Glow,
# animées d'office avec leur groupe : DragonBuilder et DragonRig n'ont rien à changer.
# Total : environ 8 300 triangles (plus grosse pièce : Body_Glow, ~1 500). Longueur 2,6 unités, hauteur 2,2.
# Matières lumineuses (Neon dans Roblox) : Glow, Flame, FlameCore, Shine (comme la V1).
# Couleurs Roblox conseillées : Skin (28, 22, 26), Plates (165, 30, 28), Glow Neon (255, 140, 30),
#   Horn (18, 16, 20), Membrane (120, 22, 24), Eye (255, 170, 30), Pupil (10, 8, 8), Shine Neon blanc,
#   Flame Neon (255, 100, 20), FlameCore Neon (255, 210, 90).
# Le style facetté vient des fonctions lp_* de dragon_common (fusion voxel + réduction, ombrage plat) :
# importer le FBX tel quel, sans lisser les normales.
# Vues de contrôle facultatives (face, dessus, contre-plongée) : variable EMBERWING_DEBUG=<dossier>.
# Usage : blender --background --factory-startup --python make_emberwing.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore chaque matière)
set_palette({
    "Skin": (0.028, 0.02, 0.024, 0),      # charbon
    "Plates": (0.34, 0.022, 0.016, 0),    # rouge braise
    "Glow": (1.0, 0.36, 0.02, 2.0),       # lave jaune-orangé
    "Horn": (0.012, 0.01, 0.014, 0),      # obsidienne
    "Membrane": (0.2, 0.016, 0.014, 0),   # rouge sombre
    "Eye": (1.0, 0.4, 0.02, 0.45),        # ambre doré
    "Pupil": (0.005, 0.004, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
    "Flame": (1.0, 0.22, 0.01, 2.4),
    "FlameCore": (1.0, 0.7, 0.12, 3.0),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def two_tone(group, obj, pick):
    """Facettes charbon (pick) dans <group>_Skin, le reste en rouge dans <group>_Plates."""
    dark = lp_split(obj, pick, group + "Dark")
    if dark is not None:
        add(group + "_Skin", dark)
    add(group + "_Plates", obj)


def curve_pt(pts, s):
    """Point d'un axe de queue (3 ou 4 points de contrôle) : Bézier quadratique ou cubique."""
    if len(pts) == 4:
        return bez3(*pts, s)
    p0, p1, p2 = pts
    return (1 - s) ** 2 * p0 + 2 * (1 - s) * s * p1 + s * s * p2


def zigzag_line(name, surf, path, n, amp, side_fn, w, rnd):
    """Fissure en zigzag plaquée le long d'un trajet : path(s) donne le point, side_fn(s) la direction
    du décalage alterné. Suit les courbes (queue, cornes) au lieu de couper en ligne droite."""
    pts = []
    for k in range(n + 1):
        s = k / n
        p = path(s)
        if 0 < k < n:
            p += side_fn(s) * amp * (1 if k % 2 else -1) * rnd.uniform(0.5, 1.1)
        pts.append(p)
    ws = [w * (0.4 + 0.6 * math.sin(math.pi * k / n)) for k in range(n + 1)]
    ws[-1] = w * 0.15
    return lp_ribbon(name, surf, pts, ws)


# ================================================================ corps (court, poitrail relevé)
belly = Ell((0, -0.15, 0.56), (0.4, 0.43, 0.38))
chest = Ell((0, 0.2, 0.74), (0.36, 0.33, 0.42))
neck = Ell((0, 0.34, 1.0), (0.25, 0.24, 0.26))
body = lp_fuse("Body", [belly.mesh("Belly", 24, 14), chest.mesh("Chest", 24, 14), neck.mesh("Neck", 20, 12)],
               voxel=0.028, tris=400, jitter=0.01, seed=1)
bs = LpSurface(body)
# facettes charbon : une bande le long de l'échine, quelques taches sur le dessus, des facettes isolées,
# et le dessous du ventre (caché entre les pattes) : la boîte de Body_Skin couvre tout le corps, le pivot
# du modèle reste au centre du corps comme pour la V1
two_tone("Body", body, lambda c, n: (n.z > 0.55 and abs(c.x) < 0.13 + 0.06 * lp_noise(c, 5, 3))
         or (n.z > 0.35 and lp_noise(c, 3.0, 1) > 0.3) or (n.z > 0 and rnd.random() < 0.035) or n.z < -0.55)

# ventre : bandes de plaques rouges, la lave brille dans les joints étroits
bands = [(chest, 10, -14), (chest, -19, -41), (chest, -46, -68), (belly, -72, -94), (belly, -99, -121)]
for k, (e, t0, t1) in enumerate(bands):
    add("Body_Plates", lp_patch(f"Belly{k}", bs, e, sphx, -32, 32, t0, t1, na=4, nb=1, lift=0.014,
                                thick=0.04, dome=0.016))
    if k and bands[k - 1][0] is e:
        tm = (bands[k - 1][2] + t0) / 2
        pts = [e.point(sphx(u, tm))[0] for u in range(-30, 31, 10)]
        add("Body_Glow", lp_ribbon("BellySeam", bs, pts, [0.012, 0.018, 0.022, 0.024, 0.022, 0.018, 0.008],
                                   lift=0.006))

# fissures de lave sur le poitrail, les épaules et les flancs
for side in (-1, 1):
    for d0, h in ((sph(side * 58, 22), (side * 0.3, -0.4, -1)), (sph(side * 80, -15), (0, -1, -0.4))):
        for o in lp_crack("ChestCrack", bs, chest, d0, h, 6, rnd, step=0.14, width=0.03):
            add("Body_Glow", o)
    for d0, h in ((sph(side * 100, 15), (0, -1, -0.5)), (sph(side * 140, 35), (0, -0.6, 1))):
        for o in lp_crack("FlankCrack", bs, belly, d0, h, 6, rnd, step=0.13, width=0.028):
            add("Body_Glow", o)

# crête dorsale : pointes noires aplaties, du garrot jusqu'à la queue
for k, t in enumerate(range(70, 168, 14)):
    e = chest if t < 85 else belly
    p, n = bs.snap(e.point(sphx(0, t))[0])
    add("Body_Horn", lp_spike("Spike", p - n * 0.03, (n + BACK * 0.5).normalized(), 0.2 - 0.008 * k, 0.07,
                              along=FWD, thin=0.4, bend=0.3))

# ================================================================ tête (énorme : bébé chibi)
skull = Ell((0, 0.5, 1.47), (0.46, 0.42, 0.4))
snout = Ell((0, 0.86, 1.29), (0.26, 0.23, 0.165))
jaw = Ell((0, 0.76, 1.17), (0.22, 0.2, 0.1))
vols = [skull.mesh("Skull", 24, 14), snout.mesh("Snout", 20, 12), jaw.mesh("Jaw", 20, 10)]
for side in (-1, 1):
    vols.append(ellipsoid("Cheek", X(side, (0.27, 0.6, 1.27)), (0.2, 0.2, 0.17), 16, 10))
    # arcade sourcilière, l'intérieur un peu plus bas : regard décidé
    vols.append(ellipsoid("Brow", X(side, (0.2, 0.77, 1.62)), (0.16, 0.1, 0.055), 14, 8,
                          Quaternion(FWD, math.radians(side * 14))))
head = lp_fuse("Head", vols, voxel=0.024, tris=560, jitter=0.008, seed=2)
hs = LpSurface(head)
rig["Head"] = Vector((0, 0.36, 1.08))

eyes = []
for side in (-1, 1):
    p, n = hs.snap(skull.point(sph(side * 31, 3))[0])
    eyes.append((side, p, n))
# facettes charbon : masque autour des yeux et sourcils, taches sur le crâne, facettes isolées
two_tone("Head", head, lambda c, n: any((c - p).length < 0.2 and (c - p).dot(UP) > -0.1 and abs(c.x) > 0.1
                                            for _, p, _ in eyes)
         or (n.z > 0.3 and c.y < 0.5 and lp_noise(c, 3.5, 7) > 0.2)
         or (c.y < 0.32 and abs(c.x) < 0.1 + 0.05 * lp_noise(c, 6, 8))   # la bande de l'échine monte sur la nuque
         or rnd.random() < 0.03)

for side, p, n in eyes:
    q = n.to_track_quat("Z", "Y")
    ec = p - n * 0.035
    eye = ellipsoid("Eye", ec, (0.145, 0.17, 0.085), 18, 10, q)
    add("Head_Eye", eye)
    es = LpSurface(eye)
    # pupille : disque sombre plaqué sur l'œil (reste visible sur toute sa largeur)
    ex, ey = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    front = ec + n * 0.085
    add("Head_Pupil", lp_decal("Pupil", es, front, ex, ey, 0.062, 0.086))
    # reflets : un gros en haut côté extérieur, un petit en bas
    for (dx, dy, r) in ((side * 0.055, 0.065, 0.034), (-side * 0.045, -0.06, 0.017)):
        sp, sn = es.snap(front + ex * dx + ey * dy, 0.008)
        add("Head_Shine", ellipsoid("Shine", sp, (r, r, r * 0.5), 8, 5, sn.to_track_quat("Z", "Y")))
    # contour noir de l'œil
    add("Head_Horn", lp_ring("EyeRim", p + n * 0.006, q, 0.138, 0.162, 0.025, seg=16, minor_seg=4))

# cornes principales : noires, épaisses, recourbées vers l'arrière, fendues d'une fissure de lave
for side in (-1, 1):
    b, n = hs.snap(skull.point(sph(side * 36, 50))[0])
    b -= n * 0.03
    hp = [b, b + X(side, (0.07, 0.0, 0.22)), b + X(side, (0.15, -0.2, 0.38)), b + X(side, (0.12, -0.44, 0.36))]
    horn, frames = lp_horn("Horn", hp, 0.1, sides=5, segs=6, up=(0, 1, 0))
    add("Head_Horn", horn)
    out_dir_h = X(side, (1, 0.25, 0.2)).normalized()
    add("Head_Glow", zigzag_line("HornCrack", LpSurface(horn), lambda s: bez3(*hp, s * 0.78) + out_dir_h * 0.1 * (
        1 - s * 0.78), 6, 0.045, lambda s: UP, 0.022, rnd))
    # petite corne secondaire, plus bas et plus en arrière
    b2, n2 = hs.snap(skull.point(sph(side * 62, 34))[0])
    b2 -= n2 * 0.02
    add("Head_Horn", lp_horn("Horn2", [b2, b2 + X(side, (0.08, -0.06, 0.08)), b2 + X(side, (0.1, -0.2, 0.08))],
                             0.045, sides=4, segs=3)[0])
    # épines des joues
    for k, (az, el) in enumerate(((100, 8), (108, -14), (98, -32))):
        c, n3 = hs.snap(skull.point(sph(side * az, el))[0])
        add("Head_Horn", lp_spike("CheekSpike", c - n3 * 0.02, X(side, (0.8, -0.8, 0.1 - 0.1 * k)),
                                  0.17 - 0.03 * k, 0.05, along=FWD, thin=0.45, bend=0.15))
    # narines
    c, n4 = hs.snap(snout.point(sph(side * 26, 34))[0])
    add("Head_Horn", ellipsoid("Nostril", c, (0.03, 0.02, 0.014), 6, 4, n4.to_track_quat("Z", "Y"), smooth=False))

# crête du crâne : petites pointes du front à la nuque, et deux rangées plus courtes de part et d'autre
for k, d in enumerate((sph(0, 72), sph(180, 80), sph(180, 60), sph(180, 40), sph(180, 18))):
    c, n = hs.snap(skull.point(d)[0])
    add("Head_Horn", lp_spike("CrestSpike", c - n * 0.02, (n + BACK * 0.6).normalized(), 0.14 - 0.012 * k, 0.05,
                              along=FWD, thin=0.4, bend=0.3))
for side in (-1, 1):
    for k, (az, el) in enumerate(((150, 52), (158, 30))):
        c, n = hs.snap(skull.point(sph(side * az, el))[0])
        add("Head_Horn", lp_spike("NapeSpike", c - n * 0.02, (n + BACK * 0.7).normalized(), 0.1 - 0.015 * k, 0.04,
                                  along=FWD, thin=0.4, bend=0.3))

# petite bouche : trait sombre, sourire léger
mouth = [snout.point(sph(a, -36 + 0.12 * abs(a)))[0] for a in range(-50, 51, 10)]
add("Head_Horn", lp_ribbon("Mouth", hs, mouth, [0.012] * len(mouth), lift=0.004))

# fissures de lave : front, joues
for o in lp_crack("BrowCrack", hs, skull, sph(0, 62), (0, -1, 0.3), 5, rnd, step=0.14, width=0.026):
    add("Head_Glow", o)
for side in (-1, 1):
    for o in lp_crack("CheekCrack", hs, skull, sph(side * 80, -22), (0, -1, 0.5), 4, rnd, step=0.14,
                      width=0.022, branches=0):
        add("Head_Glow", o)

# ================================================================ pattes (courtes et trapues)
LEGS = {"FL": (-1, True), "FR": (1, True), "BL": (-1, False), "BR": (1, False)}
for tag, (side, front) in LEGS.items():
    g = "Leg" + tag
    if front:
        hip = X(side, (0.24, 0.28, 0.56))
        top = Ell(X(side, (0.29, 0.3, 0.42)), (0.17, 0.18, 0.22))
        ankle = X(side, (0.33, 0.36, 0.11))
        paw = Ell(X(side, (0.33, 0.43, 0.075)), (0.15, 0.18, 0.085))
    else:
        hip = X(side, (0.27, -0.3, 0.52))
        top = Ell(X(side, (0.33, -0.28, 0.4)), (0.2, 0.28, 0.27))
        ankle = X(side, (0.38, -0.12, 0.11))
        paw = Ell(X(side, (0.38, -0.05, 0.075)), (0.16, 0.19, 0.085))
    rig[g] = hip
    shin = tube("Shin", [top.c, (top.c + ankle) / 2, ankle], [0.15, 0.135, 0.12], bevel_res=2, res_u=4)
    leg = lp_fuse(g, [top.mesh("Top", 18, 10), shin, paw.mesh("Paw", 16, 8)], voxel=0.022, tris=170,
                  jitter=0.008, seed=3 + len(rig))
    ls = LpSurface(leg)
    two_tone(g, leg, lambda c, n: c.z < 0.16 + 0.04 * lp_noise(c, 6, 2) or rnd.random() < 0.06)
    # griffes noires
    for a in (-32, 0, 32):
        c, n = ls.snap(paw.point(sph(a, 5))[0])
        add(g + "_Horn", lp_spike("Claw", c - n * 0.015, sph(a * 0.6, -25), 0.1, 0.035, along=UP, thin=0.8,
                                  bend=0.35))
    # fissure de lave sur la cuisse / l'épaule
    for o in lp_crack("LegCrack", ls, top, sph(side * 90, 50), (0, 0.2 if front else -0.3, -1), 5, rnd,
                      step=0.2, width=0.026):
        add(g + "_Glow", o)

# ================================================================ ailes (petites, chauve-souris)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.2, -0.02, 1.0)), X(side, (0.48, -0.06, 1.34))
    F = [X(side, (0.92, -0.16, 1.52)), X(side, (1.0, -0.38, 1.2)), X(side, (0.78, -0.52, 0.92))]
    R = X(side, (0.22, -0.28, 0.94))
    rig[g] = S
    add(g + "_Skin", lp_shade_flat(tube("Arm", [S, (S + W) / 2 + Vector((0, 0.03, 0.04)), W],
                                        [0.065, 0.05, 0.04], bevel_res=0, res_u=2)))
    for f in F:
        add(g + "_Skin", lp_shade_flat(tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f],
                                            [0.034, 0.024, 0.008], bevel_res=0, res_u=2)))
    add(g + "_Horn", lp_spike("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.12, 0.035, along=UP, thin=0.7))

    def dip(a, b, k=0.3):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k
    outline = [S, W, F[0]]
    outline += bezier_pts(F[0], dip(F[0], F[1]), F[1], 3)[1:]
    outline += bezier_pts(F[1], dip(F[1], F[2]), F[2], 3)[1:]
    outline += bezier_pts(F[2], dip(F[2], R, 0.2), R, 3)[1:]
    outline += [S]
    add(g + "_Membrane", lp_shade_flat(membrane("Membrane", outline, 0.022)))
    # veines de braise sur le dessus de la membrane
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2])):
        tip = W + (dip(a, b, 0.0) - W) * 0.8
        add(g + "_Glow", lp_shade_flat(tube("Vein", [W + n * 0.014, (W + tip) / 2 + n * 0.014, tip + n * 0.014],
                                            [0.012, 0.008, 0.003], bevel_res=0, res_u=2)))

# ================================================================ queue (s'enroule sur le côté) et flamme
t1 = [Vector((0, -0.48, 0.52)), Vector((0, -0.82, 0.36)), Vector((0.08, -1.12, 0.3))]
t2 = [Vector((0.06, -1.08, 0.3)), Vector((0.28, -1.4, 0.28)), Vector((0.6, -1.5, 0.42)), Vector((0.74, -1.34, 0.7))]
rig["Tail1"], rig["Tail2"] = t1[0], t2[0]
for g, pts, radii, tris in (("Tail1", t1, [0.22, 0.17, 0.14], 200), ("Tail2", t2, [0.145, 0.11, 0.08, 0.06], 180)):
    tail = lp_fuse(g, [tube(g, pts, radii, bevel_res=3, res_u=6)], voxel=0.022, tris=tris, jitter=0.005,
                   seed=len(g) + len(pts))
    ts = LpSurface(tail)
    # la bande charbon de l'échine continue sur le dessus de la queue
    two_tone(g, tail, lambda c, n: (n.z > 0.6 and lp_noise(c, 4, 5) > -0.25) or rnd.random() < 0.03)
    # crête d'épines sur le dessus
    m = len(pts) - 1
    for k in range(5 if g == "Tail1" else 4):
        s = (k + 0.5) / (5 if g == "Tail1" else 4)
        i = min(int(s * m), m - 1)
        p = pts[i].lerp(pts[i + 1], s * m - i)
        tang = (pts[i + 1] - pts[i]).normalized()
        c, n = ts.snap(p + UP * 0.3)
        add(g + "_Horn", lp_spike("TailSpike", c - n * 0.02, (n - tang * 0.4).normalized(), 0.15 - 0.03 * s - (
            0.04 if g == "Tail2" else 0), 0.055 if g == "Tail1" else 0.04, along=-tang, thin=0.4, bend=0.3))
    # fissures en zigzag sur les deux flancs
    def lat(s, side, pts=pts):   # direction latérale de la queue au point s
        a, b = curve_pt(pts, max(0, s - 0.05)), curve_pt(pts, min(1, s + 0.05))
        return (b - a).cross(UP).normalized() * side
    # deux tronçons par flanc, décalés d'un flanc à l'autre (pas de rayure continue)
    for side in (-1, 1):
        for s0, s1 in (((0.04, 0.4), (0.5, 0.9)) if side < 0 else ((0.15, 0.55), (0.62, 0.95))):
            add(g + "_Glow", zigzag_line(
                "TailCrack", ts, lambda s, side=side, s0=s0, s1=s1: curve_pt(pts, s0 + (s1 - s0) * s) + lat(
                    s0 + (s1 - s0) * s, side) * 0.3 + UP * 0.03 * math.sin(math.pi * s), 4, 0.05, lambda s: UP,
                0.024, rnd))

# braise au bout de la queue et flamme facettée
tip = t2[-1]
tipdir = (t2[-1] - t2[-2]).normalized()
up = (tipdir + UP * 1.4).normalized()
add("Tail2_Glow", lp_shade_flat(ellipsoid("TailEmber", tip, (0.085, 0.085, 0.085), 7, 5, smooth=False)))
for layer, (h, w, mat) in enumerate(((0.7, 0.17, "Flame"), (0.42, 0.1, "FlameCore"))):
    for k, (tilt, s) in enumerate(((0, 1), (0.6, 0.62), (-0.6, 0.62))):
        if mat == "FlameCore" and k == 2:
            continue
        f = tongue(h * s, w * s, tilt=tilt, side=1 if k != 2 else -1, curl=0.2, thick=0.6, seg=6, rings=6)
        select_only(f)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        f.rotation_mode = "QUATERNION"
        f.rotation_quaternion = up.to_track_quat("Z", "Y")
        f.location = tip - up * 0.04 + UP * 0.01 * layer
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        add("Tail2_" + mat, lp_shade_flat(f))
rig["Flame"] = tip

parts = build_parts()
for o in parts:
    print(f"[dragon]   {o.name}: {lp_tris(o)} triangles")
export("Emberwing", parts, out, rig)

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.radians(-16))
views = [
    ("preview", (2.6, 3.6, 1.9)),
    ("side", (4.8, -0.2, 1.3)),
    ("back", (-2.6, -3.6, 2.4)),
]
# vues de contrôle facultatives (face, dessus) dans un autre dossier : EMBERWING_DEBUG=<dossier>
dbg = os.environ.get("EMBERWING_DEBUG")
if dbg:
    os.makedirs(dbg, exist_ok=True)
    views = [("front", (0.25, 4.6, 1.35)), ("top", (0.02, -0.25, 5.2)), ("low", (-2.8, 2.6, 0.6))]
render_previews("Emberwing", dbg or out, (0.1, -0.2, 0.95), views)
print("[dragon] Emberwing ok")
