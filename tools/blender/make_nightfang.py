# Dragon Haven : Nightfang, dragon d'ombre rare (design original, même finition que l'Emberwing).
# Bébé de la nuit, souple comme un chat : peau noir violacé (coque de l'Umbral Egg), ventre et gorge
# en bandes violet crépuscule. Grande tête ronde, très grands yeux néon lilas à pupille ovale, deux
# reflets, taches d'étoiles lumineuses sous les yeux, croissant de lune lumineux sur le front.
# Deux petits crocs blancs dépassent de la lèvre (mignons, pas menaçants). Grandes oreilles pointues
# de chauve-souris (intérieur crépuscule), deux petites cornes d'obsidienne en croissant.
# Collerette de mèches d'ombre recourbées sur la nuque. Rayures d'énergie violette ondulées sur les
# flancs (comme les fentes lumineuses entre les côtes de l'œuf), pointes d'obsidienne recourbées
# le long de l'échine (comme les pointes de l'œuf), croissant de lune sur chaque cuisse.
# Ailes de chauve-souris au bord de fuite déchiré (lambeaux irréguliers, une déchirure profonde),
# nervures lumineuses et petites étoiles sur la membrane.
# La queue se termine par une lame en croissant de lune dressée, bordée d'énergie violette.
# Rare : plus de détails que les Common (oreilles doubles, collerette, étoiles, lame de queue).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Plates, Glow, Horn
#   Head  : Skin, Plates, Glow, Horn, Eye, Pupil, Shine, Fang
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Glow, Horn
#   WingL / WingR : Skin, Membrane, Glow, Horn
#   Tail1 : Skin, Plates, Glow, Horn         Tail2 : Skin, Plates, Glow, Horn (lame en croissant)
# Total : 44 pièces, environ 25 000 triangles (plus grosse pièce : Body_Plates, ~3 800).
# Matières : Skin noir violacé, Plates violet crépuscule, Glow violet ombre (Neon), Horn obsidienne
#   (Glass sombre comme les pointes de l'œuf), Membrane violet nuit, Eye lilas néon (Neon),
#   Pupil noir, Shine blanc, Fang blanc os.
# Articulations (Nightfang_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Usage : blender --background --factory-startup --python make_nightfang.py -- <dossier_sortie>
#   (variable NIGHT_DEBUG=<dossier> : gros plans de contrôle de la tête et de la queue, hors livrables)
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(13)

# couleurs d'aperçu (Roblox recolore) : reprises de l'Umbral Egg (coque nuit, énergie violette, croissants)
set_palette({
    "Skin": (0.03, 0.014, 0.07, 0),       # noir violacé (coque de l'œuf, un ton plus clair)
    "Plates": (0.12, 0.035, 0.3, 0),      # violet crépuscule (croissants de l'œuf)
    "Glow": (0.5, 0.12, 1.0, 1.0),        # énergie d'ombre violette
    "Horn": (0.02, 0.01, 0.03, 0),        # obsidienne (réglée plus bas : brillante)
    "Membrane": (0.07, 0.02, 0.16, 0),    # violet nuit
    "Eye": (0.62, 0.22, 1.0, 0.6),        # lilas néon
    "Pupil": (0.006, 0.003, 0.012, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
    "Fang": (0.9, 0.86, 0.94, 0),         # blanc os légèrement lilas
})
PALETTE["Horn"] = material("Horn", (0.02, 0.01, 0.03), rough=0.12)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Nightfang
class Petal:
    """Forme pointue creusée (oreille de chauve-souris) posée à base, qui pousse vers axis.
    normal = côté creux (les bords se relèvent vers lui : fold ; la pointe s'y enroule : curl).
    shape = (a, b) : largeur ~ t^a (1-t)^b ; a petit = base large."""

    def __init__(self, name, base, axis, normal, L, W, fold=0.3, curl=0.1, thick=0.025, nl=10, nw=2,
                 shape=(0.4, 1.0)):
        self.base, self.L, self.W, self.fold, self.curl, self.shape = Vector(base), L, W, fold, curl, shape
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        a, b = shape
        tm = a / (a + b)
        self.norm = tm ** a * (1 - tm) ** b
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(i / nl, j / nw)) for j in range(-nw, nw + 1)] for i in range(nl + 1)]
        for i in range(nl):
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


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def flat_poly(name, pts, thick=0.04, bevel=0.008):
    """Forme plate (points coplanaires) triangulée puis épaissie (lame en croissant)."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP")
    return solid_mesh(name, bm, thick, bevel, offset=0.0, smooth_deg=30)


def moon_on(part, ell, dirfn, n=9, r=0.026, lift=0.004):
    """Croissant de lune en relief sur un ellipsoïde : tube épais au milieu, effilé aux deux cornes.
    dirfn(s) donne la direction pour s de -1 à 1."""
    ss = [-1 + 2 * k / (n - 1) for k in range(n)]
    pts = [ell.point(dirfn(s), lift)[0] for s in ss]
    add(part, tube("Moon", pts, [0.004 + r * (1 - s * s) ** 0.8 for s in ss], bevel_res=2, res_u=3))


def wave_stripe(part, ell, side, az0, el0, el1, amp=7.0, r=0.014, n=9, phase=0.0, slant=18.0):
    """Rayure d'énergie ondulée qui descend en biais vers l'arrière sur un flanc
    (fentes lumineuses de l'Umbral Egg), effilée aux deux bouts."""
    pts = []
    for k in range(n):
        s = k / (n - 1)
        el = el0 + (el1 - el0) * s
        az = az0 + amp * math.sin(s * math.pi * 1.6 + phase) + slant * s
        pts.append(ell.point(sph(side * az, el), 0.003)[0])
    add(part, tube("Stripe", pts, [r * (0.55 + 0.45 * math.sin(math.pi * (0.1 + 0.85 * k / (n - 1))))
                                   for k in range(n)], bevel_res=1, res_u=3))


def star(part, p, r):
    """Petite étoile lumineuse (taches d'étoiles sur les joues, la membrane, la queue)."""
    add(part, ellipsoid("Star", p, (r, r, r), 8, 5))


def hook(part, base, d1, d2, L, r0):
    """Pointe d'obsidienne recourbée (comme les pointes de l'œuf) : part selon d1, se courbe vers d2."""
    d1, d2 = Vector(d1).normalized(), Vector(d2).normalized()
    pts = [base, base + d1 * L * 0.4, base + (d1 * 0.6 + d2 * 0.5).normalized() * L * 0.75,
           base + (d1 * 0.45 + d2 * 0.8).normalized() * L]
    add(part, curved_cone("Hook", pts, r0, sides_res=1))


# ---------------------------------------------------------------- corps (souple, un peu félin)
body = Ell((0, -0.04, 0.63), (0.38, 0.58, 0.36))
chest = Ell((0, 0.28, 0.72), (0.36, 0.36, 0.39))
add("Body_Skin", body.mesh("Body", 24, 12))
add("Body_Skin", chest.mesh("Chest", 22, 12))

# ventre et poitrail : bandes violet crépuscule
bands = [(-150, -125), (-120, -95), (-90, -65), (-60, -35), (-30, -6)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Plates", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=8, nb=3,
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


# pointes d'obsidienne recourbées vers l'arrière le long de l'échine, une ligne lumineuse entre elles
ys = (0.3, 0.15, 0.0, -0.15, -0.3, -0.45)
for k, y in enumerate(ys):
    p, n = spine(y)
    hook("Body_Horn", p - n * 0.03, n, BACK + n * 0.25, 0.2 - 0.016 * k, 0.05 - 0.003 * k)
add("Body_Glow", tube("SpineGlow", [spine(y)[0] + spine(y)[1] * 0.004 for y in (0.4, 0.2, 0.0, -0.2, -0.4, -0.56)],
                      [0.012, 0.015, 0.015, 0.014, 0.012, 0.009], bevel_res=1, res_u=3))

# rayures d'énergie ondulées sur les flancs, croissant de lune sur l'épaule
for side in (-1, 1):
    for k, (az0, el0, el1) in enumerate(((80, 60, 0), (106, 62, 4), (132, 58, 10))):
        wave_stripe("Body_Glow", body, side, az0, el0, el1, amp=7, r=0.013, phase=1.2 + k * 0.7, slant=20)
    moon_on("Body_Plates", chest, lambda s, side=side: sph(side * (62 + 16 * s), 22 + 14 * (1 - s * s) - 6 * s),
            r=0.03)

# ---------------------------------------------------------------- cou (court) et collerette d'ombre
neck_pts = [Vector((0, 0.42, 0.85)), Vector((0, 0.55, 1.02)), Vector((0, 0.64, 1.16))]
add("Body_Skin", tube("Neck", neck_pts, [0.24, 0.215, 0.19], bevel_res=3, res_u=5))
neck = Ell((0, 0.56, 1.0), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10, 15)):   # gorge crépuscule
    add("Body_Plates", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=6, nb=2,
                                 lift=0.008, thick=0.025))
# mèches d'ombre recourbées autour de la nuque (collerette), crépuscule
for u, t, L in ((0, 126, 0.27), (-24, 120, 0.25), (24, 120, 0.25), (-48, 108, 0.22), (48, 108, 0.22),
                (-66, 90, 0.18), (66, 90, 0.18), (-12, 100, 0.2), (12, 100, 0.2)):
    p, n = neck.point(sphx(u, t), -0.02)
    out_d = (n + BACK * 0.9).normalized()
    hook("Body_Plates", p, out_d, (BACK + UP * 0.9 + Vector((math.copysign(0.3, u) if u else 0, 0, 0))), L, 0.05)

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.8, 1.42), (0.36, 0.33, 0.3))
snout = Ell((0, 1.07, 1.31), (0.23, 0.22, 0.15))
jaw = Ell((0, 0.99, 1.21), (0.2, 0.2, 0.1))
add("Head_Skin", skull.mesh("Skull", 24, 14))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Plates", jaw.mesh("Jaw", 18, 10))        # menton crépuscule
rig["Head"] = Vector((0, 0.62, 1.18))

# croissant de lune lumineux sur le front (cornes vers le haut), petit point d'étoile au-dessus
moon_on("Head_Glow", skull, lambda s: sph(19 * s, 45 + 17 * s * s), n=11, r=0.03)

for side in (-1, 1):
    # arcades crépuscule au-dessus des yeux
    add("Head_Plates", ell_patch("BrowRidge", skull, sph, side * 20, side * 56, 30, 41, na=6, nb=2,
                                 lift=0.01, thick=0.04, dome=0.016))
    # très grands yeux néon lilas, pupille ovale, deux reflets
    p, nrm = skull.point(sph(side * 36, 11))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.122, 0.138, 0.078), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.04, (0.052, 0.09, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.06 + Vector((side * 0.014, 0.0, 0.045)), (0.027,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.062 + Vector((-side * 0.022, 0.0, -0.03)), (0.012,) * 3, 8, 5))
    # taches d'étoiles lumineuses sous l'œil
    for az, el, r in ((50, -14, 0.014), (60, -8, 0.011), (57, -20, 0.009)):
        star("Head_Glow", skull.point(sph(side * az, el), 0.0)[0], r)
    # petites cornes d'obsidienne en croissant : vers l'arrière puis relevées
    b, _ = skull.point(sph(side * 24, 54), -0.03)
    add("Head_Horn", curved_cone("Horn", [b, b + X(side, (0.02, -0.06, 0.1)), b + X(side, (0.04, -0.17, 0.12)),
                                          b + X(side, (0.05, -0.24, 0.2))], 0.058, sides_res=2))
    # grandes oreilles de chauve-souris, creux tourné vers l'avant, intérieur crépuscule
    root, _ = skull.point(sph(side * 66, 36), -0.05)
    ax = X(side, (0.8, -0.3, 0.75))
    nr = X(side, (0.25, 1.0, 0.0))
    ear = Petal("Ear", root, ax, nr, 0.42, 0.15, fold=0.32, curl=-0.05, thick=0.026, nl=10, nw=2)
    add("Head_Skin", ear.obj)
    inner = Petal("EarIn", ear.point(0.08, 0, 0.0) + ear.n * 0.016, ax, nr, 0.33, 0.1, fold=0.32, curl=-0.05,
                  thick=0.014, nl=8, nw=1)
    add("Head_Plates", inner.obj)
    # narines
    p, nrm = snout.point(sph(side * 24, 34))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.022, 0.016, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
    # petits crocs blancs qui dépassent de la lèvre
    b, nrm = snout.point(sph(side * 17, -30), -0.012)
    add("Head_Fang", curved_cone("Fang", [b, b + Vector((0, 0.008, -0.04)), b + Vector((0, 0.0, -0.08))], 0.024,
                                 sides_res=2))
# trois petites pointes recourbées sur l'arrière du crâne (l'échine continue jusqu'à la tête)
for k in range(3):
    p, nrm = skull.point(sphx(0, 128 + 20 * k), -0.02)
    hook("Head_Horn", p, nrm, BACK + UP * 0.3, 0.13 - 0.025 * k, 0.04)
# petit sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -30 + 10 * (abs(a) / 48) ** 2), 0.002)[0]
                                 for a in range(-48, 49, 8)], [0.009] * 13, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes (souples, pieds ronds)
LEGS = {"FL": (-1, 0.28), "FR": (1, 0.28), "BL": (-1, -0.34), "BR": (1, -0.34)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.27, y, 0.52))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.07)),
                (0.16, 0.25, 0.24) if back else (0.14, 0.18, 0.2))
    add(g + "_Skin", thigh.mesh("Thigh", 16, 10))
    ankle = Vector((side * 0.35, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.13, 0.115, 0.1], bevel_res=2, res_u=4))
    foot = Ell((side * 0.35, y + 0.08, 0.07), (0.13, 0.17, 0.078))
    add(g + "_Skin", foot.mesh("Foot", 14, 8))
    for a in (-32, 0, 32):
        b, _ = foot.point(sph(a, 8), -0.012)
        add(g + "_Skin", ellipsoid("Toe", b, (0.044, 0.048, 0.04), 8, 5))
        d = sph(a * 0.8, -20)
        add(g + "_Horn", cone("Claw", b + d * 0.03, d, 0.075, 0.026, verts=8, smooth=True))
    # plaque de genou crépuscule et croissant lumineux sur la cuisse
    add(g + "_Plates", ell_patch("Knee", thigh, sph, -36, 36, -12, 30, na=6, nb=3, lift=0.008, thick=0.03,
                                 dome=0.015))
    moon_on(g + "_Glow", thigh, lambda s, side=side, back=back: sph(side * (96 + (14 if back else 10) * s),
                                                                    16 + 18 * (1 - s * s) - 4 * s),
            r=0.024 if back else 0.02)

# ---------------------------------------------------------------- ailes de chauve-souris déchirées
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.22, 0.2, 0.96)), X(side, (0.64, 0.1, 1.32))
    F = [X(side, (1.2, -0.14, 1.42)), X(side, (1.2, -0.5, 1.04)), X(side, (0.78, -0.62, 0.86))]
    R = X(side, (0.2, -0.3, 0.92))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.062, 0.052, 0.04], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.05,) * 3, 12, 8))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f], [0.036, 0.026, 0.011],
                              bevel_res=1))
        add(g + "_Horn", cone("FingerClaw", f, (f - W).normalized(), 0.07, 0.016, verts=6))
    add(g + "_Horn", cone("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.12, 0.034))

    def torn(a, b, k=0.26, cuts=3, rip=None):
        """Bord de fuite en lambeaux entre deux bouts de doigts : base creusée vers le poignet,
        encoches irrégulières pointées vers l'arrière ; rip = indice d'une déchirure profonde."""
        m = (a + b) / 2
        base = bezier_pts(a, m + (W - m) * k, b, 2 * cuts)
        pts = []
        for i in range(1, 2 * cuts):
            p = base[i]
            inward = (W - p).normalized()
            if i % 2:   # creux de l'encoche
                deep = 0.06 * rnd.uniform(0.8, 1.3)
                if rip is not None and i == rip:
                    deep = 0.2
                pts.append(p + inward * deep)
            else:       # lambeau qui dépasse un peu
                pts.append(p - inward * 0.025 * rnd.uniform(0.6, 1.2))
        return pts

    edge = [F[0]] + torn(F[0], F[1], rip=3) + [F[1]] + torn(F[1], F[2], 0.24) + [F[2]] + torn(F[2], R, 0.18, 2)
    outline = [S, W] + edge + [R]
    C = W.lerp((F[1] + F[2]) / 2, 0.3)
    add(g + "_Membrane", fan_membrane("Membrane", C, outline, 0.026, closed=True))
    # nervures lumineuses (le long des doigts) et petites étoiles, sur le dessus de la membrane
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2])):
        tip = W + ((a + b) / 2 - W) * 0.62
        add(g + "_Glow", tube("Vein", [W + n * 0.016, (W + tip) / 2 + n * 0.018, tip + n * 0.016],
                              [0.011, 0.008, 0.004], bevel_res=1))
    for u, v, r in ((0.45, 0.3, 0.016), (0.7, 0.55, 0.012), (0.35, 0.7, 0.013), (0.6, 0.2, 0.01)):
        p = W + (F[0] - W) * u * (1 - v) + (F[2] - W) * u * v + (F[1] - W) * 0.15 * u
        star(g + "_Glow", p + n * 0.012, r)

# ---------------------------------------------------------------- queue (deux segments) et lame en croissant
T1 = [(0, -0.52, 0.62), (0, -0.84, 0.5), (0, -1.08, 0.4), (0.02, -1.28, 0.36)]
T2 = [(0.015, -1.22, 0.37), (0.07, -1.52, 0.3), (0.26, -1.76, 0.34), (0.4, -1.88, 0.52)]
R1, R2 = (0.24, 0.14), (0.14, 0.07)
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
    # bandes crépuscule sous la queue (le ventre continue)
    for s in ((0.15, 0.45, 0.75) if g == "Tail1" else (0.15, 0.5)):
        p, d, up = tail_frame(T, s)
        r = tail_r(R, s)
        w = math.degrees(0.045 / r)
        o = ell_patch("TailBand", Ell(p, (r, r, r)), sphx, -50, 50, -90 - w, -90 + w, na=6, nb=1,
                      lift=0.007, thick=0.022, dome=0.006, bevel=0.0)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Plates", o)
    # pointes d'obsidienne recourbées qui continuent sur la queue, ligne lumineuse sur le dessus
    spk = (0.12, 0.42, 0.72) if g == "Tail1" else (0.2, 0.55)
    for k, s in enumerate(spk):
        p, d, up = tail_frame(T, s)
        L = (0.14 - 0.02 * k) if g == "Tail1" else (0.08 - 0.012 * k)
        hook(g + "_Horn", p + up * (tail_r(R, s) - 0.03), up, d + up * 0.2, L, 0.04 if g == "Tail1" else 0.028)
    ss2 = [k / 5 for k in range(6)]
    add(g + "_Glow", tube("TailGlow", [bez3(*T, s) + tail_frame(T, s)[2] * (tail_r(R, s) + 0.002) for s in ss2],
                          [0.012 if g == "Tail1" else 0.009] * 6, bevel_res=1, res_u=2))
    # étoiles sur les côtés
    for s in ((0.3, 0.62) if g == "Tail1" else (0.4,)):
        p, d, up = tail_frame(T, s)
        sd = d.cross(up).normalized()
        r = tail_r(R, s)
        for side in (-1, 1):
            nr = (sd * side + up * 0.35).normalized()
            star(g + "_Glow", p + nr * r * 0.98, 0.017 if g == "Tail1" else 0.013)

# lame en croissant de lune dressée au bout de la queue, bord intérieur lumineux
tip = bez3(*T2, 1.0)
d = (tip - bez3(*T2, 0.92)).normalized()
add("Tail2_Skin", ellipsoid("TailKnob", tip, (0.08,) * 3, 14, 8))
sd = d.cross(UP).normalized()             # normale du plan de la lame (plan vertical de la queue)
u_ax = UP - d * 0.55                      # ouverture du croissant : vers le haut et vers le corps
u_ax = (u_ax - sd * u_ax.dot(sd)).normalized()
v_ax = sd.cross(u_ax).normalized()
RO, CI, RI = 0.25, 0.12, 0.215            # cercle extérieur, décalage et rayon du cercle intérieur
c0 = tip + u_ax * 0.2 + d * 0.06          # le dos du croissant repose sur le bout de la queue


def P2(x, y):
    return c0 + u_ax * x + v_ax * y


# intersections des deux cercles (x = cos, côté +u)
xi = (RO * RO - RI * RI + CI * CI) / (2 * CI)
yi = math.sqrt(max(RO * RO - xi * xi, 0))
a0 = math.atan2(yi, xi)
b0 = math.atan2(yi, xi - CI)
outer = [P2(RO * math.cos(a), RO * math.sin(a)) for a in (a0 + (2 * math.pi - 2 * a0) * k / 16 for k in range(17))]
inner = [P2(CI + RI * math.cos(b), RI * math.sin(b)) for b in
         ((2 * math.pi - b0) - (2 * math.pi - 2 * b0) * k / 12 for k in range(1, 12))]
add("Tail2_Plates", flat_poly("MoonBlade", outer + inner, 0.05, 0.012))
rim = [P2(CI + (RI + 0.006) * math.cos(b), (RI + 0.006) * math.sin(b)) for b in
       ((2 * math.pi - b0 - 0.12) - (2 * math.pi - 2 * b0 - 0.24) * k / 12 for k in range(13))]
add("Tail2_Glow", tube("MoonRim", rim, [0.006 + 0.026 * math.sin(math.pi * k / 12) ** 0.7 for k in range(13)],
                       bevel_res=1, res_u=2))

parts = build_parts()
export("Nightfang", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"   # sinon les pièces en mode QUATERNION (yeux) ne suivraient pas
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Nightfang", out, (0.05, -0.3, 0.75), [
    ("preview", (2.9, 3.3, 1.95)),
    ("side", (5.4, -0.35, 1.3)),
    ("back", (-2.9, -4.0, 2.6)),
])
dbg = os.environ.get("NIGHT_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.9, 1.3), [("head", (0.9, 2.6, 1.6))], size=480)
    render_previews("dbg", dbg, (0.3, -1.85, 0.5), [("tail", (1.7, -2.2, 1.3))], size=480)
print("[dragon] Nightfang ok")
