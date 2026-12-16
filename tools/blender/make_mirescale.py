# Dragon Haven : Mirescale, dragon hybride Eau + Terre (Rare), design original.
# « Lives in muddy marshes and loves to roll in the warm clay. »
# Croisement de l'Aquafin (Eau) et du Stonehorn (Terre), même finition que les dragons de base.
#
# Design : bébé salamandre des marais, trapu et bas sur pattes (pattes écartées comme un triton).
#   - Peau vert-olive brun, ventre sable verdâtre en bandes (héritage des deux parents).
#   - Dos couvert de galettes d'argile cuite (terre cuite) arrondies, fendillées, de part et d'autre
#     d'une crête-nageoire translucide vert d'étang (crête de l'Aquafin + carapace du Stonehorn).
#   - Éclaboussures de boue sombre sur les flancs, la tête et la queue, avec des coulures
#     terminées par une goutte ; « chaussettes » de boue aux pattes (il se roule dans l'argile).
#   - Ligne latérale de pores lumineux (feux follets des marais) sur chaque flanc.
#   - Grosse tête large et plate, gros yeux dorés posés sur des bosses (comme une grenouille),
#     petite corne d'ardoise ARRONDIE sur le museau (clin d'œil au Stonehorn), deux bosses
#     d'ardoise sur le front, galette d'argile sur le crâne qui coule vers la nuque, joues
#     d'argile, frisures branchiales palmées derrière les joues (veines lumineuses),
#     barbillons de poisson-chat terminés par un bulbe lumineux, large sourire de triton.
#   - Pattes palmées : 4 doigts à coussinets ronds reliés par une palmure translucide.
#   - Petites nageoires-pagaies aux épaules (WingL / WingR, rayons d'argile).
#   - Queue aplatie de triton (Tail1) terminée par une pagaie plate de castor (Tail2) couverte
#     d'écailles d'argile en quadrillage, crête-nageoire sur le dessus, points lumineux au bord.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Clay, Mud, Fin, Glow
#   Head  : Skin, Belly, Clay, Mud, Horn, Fin, Glow, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Mud, Fin, Horn
#   WingL / WingR (nageoires-pagaies) : Skin, Fin, Clay
#   Tail1 : Skin, Clay, Mud, Fin          Tail2 : Skin, Clay, Fin, Glow
# Articulations (Mirescale_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Usage : blender --background --factory-startup --python make_mirescale.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(23)

# couleurs d'aperçu (Roblox recolore) : vase des marais, argile chaude, eau d'étang
set_palette({
    "Skin": (0.105, 0.135, 0.038, 0),     # vert-olive brun (peau de salamandre)
    "Belly": (0.62, 0.55, 0.27, 0),       # sable verdâtre
    "Clay": (0.46, 0.16, 0.065, 0),       # argile cuite (terre cuite)
    "Mud": (0.06, 0.03, 0.013, 0),        # boue sombre
    "Fin": (0.08, 0.5, 0.36, 0.1),        # vert d'étang translucide
    "Horn": (0.2, 0.18, 0.155, 0),        # ardoise (corne arrondie, ongles)
    "Glow": (0.7, 1.0, 0.2, 1.8),         # feu follet jaune-vert
    "Eye": (0.95, 0.62, 0.05, 0.5),       # or ambré
    "Pupil": (0.008, 0.006, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Fin", 0.62)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- surfaces de référence
class Hull:
    """Union de plusieurs ellipsoïdes vue depuis un centre commun (corps + poitrail) :
    plaques, bandes et éclaboussures la suivent sans couture (repris du Stonehorn)."""

    def __init__(self, ells, c):
        self.ells, self.c = ells, Vector(c)

    def point(self, d, lift=0.0):
        d = Vector(d).normalized()
        best = None
        for e in self.ells:
            q = self.c - e.c
            q = Vector((q.x / e.r.x, q.y / e.r.y, q.z / e.r.z))
            v = Vector((d.x / e.r.x, d.y / e.r.y, d.z / e.r.z))
            a, b, cc = v.dot(v), 2 * q.dot(v), q.dot(q) - 1
            disc = b * b - 4 * a * cc
            if disc < 0:
                continue
            t = (-b + math.sqrt(disc)) / (2 * a)
            if best is None or t > best[0]:
                best = (t, e)
        p = self.c + d * best[0]
        n = best[1].normal(p)
        return p + n * lift, n


class Local:
    """Ellipsoïde dans un repère tourné (queue, pagaie) : +Y local = vers le corps, +Z local = dessus."""

    def __init__(self, c, r, rot):
        self.c, self.e, self.rot = Vector(c), Ell((0, 0, 0), r), rot

    def point(self, d, lift=0.0):
        p, n = self.e.point(d, lift)
        return self.c + self.rot @ p, self.rot @ n


def face_out(bm, c):
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - c) < 0:
            f.normal_flip()


# ---------------------------------------------------------------- argile et boue
def clay_cake(name, surf, dirfn, a, b, ra, rb, sides=8, lift=-0.004, thick=0.05, dome=0.035, bevel=0.018):
    """Galette d'argile cuite : plaque ronde et bombée, bord un peu irrégulier, bien adoucie
    (plus molle que les dalles de grès du Stonehorn)."""
    bm = bmesh.new()
    phase = rnd.uniform(0, 2 * math.pi)
    rk = [1 + 0.1 * rnd.uniform(-1, 1) for _ in range(sides)]

    def vert(f, k):
        th = phase + 2 * math.pi * k / sides
        d = dirfn(a + ra * f * rk[k] * math.cos(th), b + rb * f * rk[k] * math.sin(th))
        return bm.verts.new(surf.point(d, lift + dome * (1 - f * f))[0])

    c = bm.verts.new(surf.point(dirfn(a, b), lift + dome)[0])
    r0 = [vert(0.5, k) for k in range(sides)]
    r1 = [vert(1.0, k) for k in range(sides)]
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((c, r0[k], r0[k2]))
        bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    face_out(bm, surf.c)
    return solid_mesh(name, bm, thick, bevel, offset=1.0, smooth_deg=55)


def clay_crack(part, surf, dirfn, a, b, ra, rb, top):
    """Fente sombre (boue) en Y sur une galette d'argile séchée : top = hauteur du dessus de la galette."""
    th = rnd.uniform(0, 2 * math.pi)
    for k in range(3):
        t = th + 2 * math.pi * k / 3 + rnd.uniform(-0.3, 0.3)
        pts = []
        for f in (0.0, 0.35, 0.7):
            w = 0.12 * (1 if k % 2 else -1) * f
            d = dirfn(a + ra * f * math.cos(t + w), b + rb * f * math.sin(t + w))
            pts.append(surf.point(d, top * (1 - 0.6 * f * f))[0])
        add(part, tube("Crack", pts, [0.011, 0.009, 0.005], bevel_res=1, poly=True))


def splat(name, surf, dirfn, a, b, ra, rb, lobes=7, n=18, lift=0.0, thick=0.018, dome=0.01):
    """Éclaboussure de boue : disque à petits lobes irréguliers plaqué sur la surface."""
    bm = bmesh.new()
    phase = rnd.uniform(0, 2 * math.pi)
    amp = rnd.uniform(0.1, 0.15)

    def rad(th):
        return (1 + amp * math.sin(lobes * th + phase) + 0.1 * math.sin(3 * th + 2 * phase)
                + 0.06 * math.sin(2 * th - phase))

    def vert(f, k):
        th = 2 * math.pi * k / n
        d = dirfn(a + ra * f * rad(th) * math.cos(th), b + rb * f * rad(th) * math.sin(th))
        return bm.verts.new(surf.point(d, lift + dome * (1 - f * f))[0])

    c = bm.verts.new(surf.point(dirfn(a, b), lift + dome)[0])
    r0 = [vert(0.55, k) for k in range(n)]
    r1 = [vert(1.0, k) for k in range(n)]
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((c, r0[k], r0[k2]))
        bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    face_out(bm, surf.c)
    return solid_mesh(name, bm, thick, 0.0, offset=1.0, smooth_deg=60)


def mud(part, surf, dirfn, a, b, ra, rb, drips=(), dots=3, lift=0.0, down=-1):
    """Éclaboussure + gouttelettes autour + coulures (drips : liste de (décalage a, longueur en degrés))
    qui descendent dans le sens « down » du second paramètre de dirfn."""
    add(part, splat("Splat", surf, dirfn, a, b, ra, rb, lift=lift))
    for _ in range(dots):
        th = rnd.uniform(0, 2 * math.pi)
        f = rnd.uniform(1.35, 1.7)
        p, nr = surf.point(dirfn(a + ra * f * math.cos(th), b + rb * f * math.sin(th)), lift + 0.002)
        s = rnd.uniform(0.018, 0.026)
        add(part, ellipsoid("Drop", p, (s, s, s * 0.45), 8, 4, nr.to_track_quat("Z", "Y")))
    for da, L in drips:
        # coulure collée à la peau (à moitié enfoncée), plus large en bas où la goutte s'accumule
        pts = [surf.point(dirfn(a + da, b + down * (rb * 0.5 + L * k / 3)), lift)[0] for k in range(4)]
        add(part, tube("Drip", pts, [0.032, 0.027, 0.026, 0.028], bevel_res=1, res_u=1))
        p, nr = surf.point(dirfn(a + da, b + down * (rb * 0.5 + L)), lift)
        add(part, ellipsoid("DripDrop", p, (0.038, 0.038, 0.03), 8, 5, nr.to_track_quat("Z", "Y")))


def mud_sock(name, K, A, rK, rA, s_top, s_bot=1.0, seg=28, rows=4, finger=0.4, flare=0.05):
    """Boue qui couvre le bas de la jambe (de K vers A) : bord supérieur en langues arrondies
    d'éclaboussure qui remontent vers le genou, bas évasé qui s'étale sur le pied."""
    d = (A - K).normalized()
    u = d.cross(UP if abs(d.z) < 0.95 else FWD).normalized()
    v = d.cross(u)
    bm = bmesh.new()
    phase = rnd.uniform(0, 2 * math.pi)
    tongues = [(phase + 2 * math.pi * i / 4 + rnd.uniform(-0.4, 0.4), finger * rnd.uniform(0.45, 1.0))
               for i in range(4)]

    def bump(th):
        tot = 0.0
        for c, L in tongues:
            dd = (th - c + math.pi) % (2 * math.pi) - math.pi
            tot += L * math.exp(-(dd / 0.32) ** 2)
        return tot

    grid = []
    for j in range(rows + 1):
        row = []
        for k in range(seg):
            th = 2 * math.pi * k / seg
            top = s_top - bump(th) + 0.04 * math.sin(3 * th + phase)
            s = top + (s_bot - top) * j / rows
            r = rK + (rA - rK) * min(1.0, s) + 0.014 + flare * (j / rows) ** 2
            p = K + (A - K) * s + (u * math.cos(th) + v * math.sin(th)) * r
            row.append(bm.verts.new(p))
        grid.append(row)
    for j in range(rows):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((grid[j][k], grid[j][k2], grid[j + 1][k2], grid[j + 1][k]))
    bm.normal_update()
    for f in bm.faces:
        c = f.calc_center_median()
        axis = K + d * (c - K).dot(d)
        if f.normal.dot(c - axis) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, 0.018, 0.0, offset=1.0, smooth_deg=60)


def rays(part, root, tips, r0=0.014, r1=0.004, start=0.06, end=0.9):
    """Rayons d'une nageoire : tubes fins de la racine vers chaque bout, noyés dans la membrane."""
    for t in tips:
        d = t - root
        add(part, tube("Ray", [root + d * start, root + d * ((start + end) / 2), root + d * end],
                       [r0, (r0 + r1) / 2, r1], bevel_res=1, res_u=2))


def flatten(o, axis_pts, fz=0.7, fx=1.1):
    """Aplatit un tube (queue) autour de son axe : hauteur * fz, largeur * fx."""
    for v in o.data.vertices:
        a = min(axis_pts, key=lambda p: (p.x - v.co.x) ** 2 + (p.y - v.co.y) ** 2)
        v.co.z = a.z + (v.co.z - a.z) * fz
        v.co.x = a.x + (v.co.x - a.x) * fx
    return o


# ---------------------------------------------------------------- corps (trapu, bas, large)
body = Ell((0, -0.12, 0.5), (0.56, 0.66, 0.36))
chest = Ell((0, 0.3, 0.6), (0.47, 0.4, 0.38))
add("Body_Skin", body.mesh("Body", 24, 12))
add("Body_Skin", chest.mesh("Chest", 22, 12))
hull = Hull([body, chest], (0, 0.03, 0.55))

# ventre et poitrail : bandes sable
bands = [(-160, -140), (-135, -115), (-110, -90), (-85, -65), (-60, -40), (-35, -15), (-10, 10)]
for k, (t0, t1) in enumerate(bands):
    w = 36 if t0 < -20 else 38 - 0.25 * (t0 + 20)
    add("Body_Belly", ell_patch(f"Belly{k}", hull, sphx, -w, w, t0, t1, na=5, nb=2,
                                lift=0.006, thick=0.03, dome=0.014, bevel=0.0))

# crête-nageoire dorsale (héritage Aquafin) : bord festonné, de la nuque jusqu'à la croupe
LEAN = Vector((0, -0.5, 1)).normalized()
n = 29
base, top, peaks = [], [], []
for k in range(n):
    s = k / (n - 1)
    b, _ = hull.point(sphx(0, 52 + 112 * s), -0.03)
    h = (0.05 + 0.15 * math.sin(math.pi * (0.08 + 0.86 * s)) ** 1.1) * (0.75 + 0.25 * math.cos(2 * math.pi * 5 * s))
    base.append(b)
    top.append(b + LEAN * (h + 0.035))
    if k % 4 == 2:
        peaks.append((b, top[-1]))
add("Body_Fin", strip_fin("Dorsal", base, top, 0.022))
for b, t in peaks:
    add("Body_Clay", tube("DorsalRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.9)], [0.016, 0.012, 0.006],
                          bevel_res=1, res_u=2))

# galettes d'argile cuite de chaque côté de la crête (héritage Stonehorn), en quinconce
for side in (-1, 1):
    for t in (72, 102, 132):
        add("Body_Clay", clay_cake("Cake", hull, sphx, side * 21, t, 14.5, 13, sides=8, thick=0.04, dome=0.016))
        if t == (102 if side < 0 else 132):
            clay_crack("Body_Mud", hull, sphx, side * 21, t, 14.5, 13, 0.052)
    for t in (87, 117):
        add("Body_Clay", clay_cake("Cake", hull, sphx, side * 46, t, 12, 12, sides=7, thick=0.036, dome=0.014))
    add("Body_Clay", clay_cake("Cake", hull, sphx, side * 15, 156, 10, 9, sides=7, thick=0.032, dome=0.012))

# éclaboussures de boue sur les flancs, avec coulures vers le ventre
mud("Body_Mud", hull, sph, 84, 8, 15, 12, drips=((-5, 10), (6, 7)), dots=2)
mud("Body_Mud", hull, sph, 140, 16, 11, 9, drips=((1, 8),), dots=1)
mud("Body_Mud", hull, sph, -100, 12, 16, 12, drips=((4, 10), (-7, 6)), dots=2)
mud("Body_Mud", hull, sph, -152, 6, 10, 8, drips=((0, 7),), dots=1)

# ligne latérale de pores lumineux (feux follets des marais)
for side in (-1, 1):
    for k, az in enumerate(range(52, 165, 14)):
        if (side == 1 and 76 < az < 92) or (side == -1 and 88 < az < 108):
            continue   # laisse la place à l'éclaboussure
        p, nr = hull.point(sph(side * az, -8 + 6 * math.sin(k * 1.3)), 0.002)
        s = 0.032 - 0.0015 * k
        add("Body_Glow", ellipsoid("Pore", p, (s, s, s * 0.5), 8, 4, nr.to_track_quat("Z", "Y")))

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.42, 0.7)), Vector((0, 0.53, 0.8)), Vector((0, 0.63, 0.9))]
add("Body_Skin", tube("Neck", neck_pts, [0.3, 0.28, 0.25], bevel_res=3, res_u=6))
neck = Ell((0, 0.54, 0.8), (0.29, 0.26, 0.28))
for k, t in enumerate((-40, -14)):   # gorge sable
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=8, nb=3,
                                lift=0.008, thick=0.025))

# ---------------------------------------------------------------- tête (grosse, large et plate : bébé triton)
skull = Ell((0, 0.84, 1.1), (0.42, 0.36, 0.29))
snout = Ell((0, 1.1, 0.99), (0.33, 0.26, 0.15))
jaw = Ell((0, 1.02, 0.9), (0.3, 0.22, 0.1))
add("Head_Skin", skull.mesh("Skull", 22, 12))
add("Head_Skin", snout.mesh("Snout", 20, 10))
add("Head_Belly", jaw.mesh("Jaw", 20, 9))        # menton sable
rig["Head"] = Vector((0, 0.62, 0.88))

# corne d'ardoise courte et ARRONDIE sur le museau (Stonehorn en version douce), collier d'argile
b, nr = snout.point(sph(0, 36), -0.035)
horn = [b, b + Vector((0, 0.045, 0.07)), b + Vector((0, 0.04, 0.13)), b + Vector((0, 0.0, 0.18))]
add("Head_Horn", tube("NoseHorn", horn, [0.095, 0.078, 0.06, 0.046], bevel_res=2, res_u=4))
add("Head_Horn", ellipsoid("NoseHornTip", horn[-1], (0.048, 0.048, 0.048), 12, 8))
add("Head_Clay", clay_cake("HornCollar", snout, sph, 0, 38, 22, 19, sides=8, lift=-0.002, thick=0.035,
                           dome=0.016, bevel=0.012))

# paquet d'argile chaude sur le crâne (il s'y roule) : éclaboussure qui coule un peu vers la nuque
mud("Head_Clay", skull, sphx, 0, 96, 30, 24, drips=((12, 20),), dots=2, lift=0.0, down=1)

for side in (-1, 1):
    # deux petites cornes arrondies vers l'arrière du crâne
    b, nr = skull.point(sph(side * 72, 46), -0.04)
    hp = [b, b + X(side, (0.04, -0.05, 0.08)), b + X(side, (0.07, -0.14, 0.12))]
    add("Head_Horn", tube("BackHorn", hp, [0.06, 0.048, 0.034], bevel_res=2, res_u=4))
    add("Head_Horn", ellipsoid("BackHornTip", hp[-1], (0.036,) * 3, 10, 6))
    # bosses d'yeux (comme une grenouille) et grands yeux dorés, pupille ronde, deux reflets
    tc, _ = skull.point(sph(side * 34, 30), -0.07)
    turret = Ell(tc, (0.15, 0.15, 0.14))
    add("Head_Skin", turret.mesh("EyeBump", 14, 8))
    p, nrm = turret.point(sph(side * 30, 18))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.115, 0.13, 0.075), 18, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.07, 0.083, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # paupière d'argile au-dessus de l'œil
    add("Head_Clay", ell_patch("Lid", turret, sph, side * 0, side * 62, 46, 58, na=5, nb=2,
                               lift=0.006, thick=0.035, dome=0.012))
    # joues d'argile (rougeur)
    add("Head_Clay", clay_cake("Cheek", skull, sph, side * 76, -12, 11, 10, sides=8, thick=0.022, dome=0.01,
                               bevel=0.008))
    # frisures branchiales palmées (Aquafin) derrière les joues : deux lobes, veines lumineuses
    for el, sc in ((20, 1.0), (-8, 0.78)):
        root, _ = skull.point(sph(side * 108, el), -0.03)
        chain, tips = fan_fin(root, X(side, (0.8, -0.25, 0.55 if el > 0 else -0.05)),
                              X(side, (0.3, -1, 0.1 if el > 0 else -0.35)), (0, 30, 60, 90),
                              tuple(L * sc for L in (0.22, 0.27, 0.25, 0.18)), dip=0.3)
        add("Head_Fin", fan_membrane("Frill", root, chain, 0.02))
        add("Head_Skin", tube("FrillSpine", [root, root.lerp(tips[0], 0.5), tips[0]], [0.022, 0.016, 0.008],
                              bevel_res=1, res_u=2))
        rays("Head_Glow", root, tips[1:], 0.012, 0.004)
    # barbillons de poisson-chat terminés par un bulbe lumineux
    b, _ = snout.point(sph(side * 62, -4), -0.012)
    bar = [b, b + X(side, (0.08, 0.02, -0.02)), b + X(side, (0.15, -0.02, -0.08)), b + X(side, (0.17, -0.03, -0.16))]
    add("Head_Skin", tube("Barbel", bar, [0.024, 0.018, 0.014, 0.012], bevel_res=1, res_u=3))
    add("Head_Glow", ellipsoid("BarbelBulb", bar[-1], (0.032,) * 3, 10, 6))
    # narines
    p, nrm = snout.point(sph(side * 22, 22))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.026, 0.018, 0.011), 8, 5, nrm.to_track_quat("Z", "Y")))
# large sourire de triton, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -24 + 12 * (abs(a) / 62) ** 2), 0.0)[0]
                                 for a in range(-62, 63, 8)], [0.01] * 16, bevel_res=1, res_u=2))

# ---------------------------------------------------------------- pattes écartées de triton, pieds palmés
LEGS = {"FL": (-1, 0.32), "FR": (1, 0.32), "BL": (-1, -0.42), "BR": (1, -0.42)}
for tag, (side, y) in LEGS.items():
    backleg = y < 0
    g = "Leg" + tag
    sz = 1.08 if backleg else 1.0
    hip = X(side, (0.34, y, 0.44))
    rig[g] = hip
    K = X(side, (0.55, y + (-0.02 if backleg else 0.02), 0.3))
    A = X(side, (0.6, y + 0.05, 0.1))
    thigh = Ell((hip + K) / 2 + Vector((0, 0, 0.02)), (0.19 * sz, 0.17 * sz, 0.17 * sz))
    add(g + "_Skin", thigh.mesh("Thigh", 14, 8))
    add(g + "_Skin", ellipsoid("Knee", K, (0.12 * sz,) * 3, 10, 6))
    rK, rA = 0.115 * sz, 0.095 * sz
    add(g + "_Skin", tube("Shin", [K, K.lerp(A, 0.5), A], [rK, (rK + rA) / 2, rA], bevel_res=2, res_u=4))
    foot = Ell(X(side, (0.62, y + 0.13, 0.05)), (0.15 * sz, 0.16 * sz, 0.055))
    add(g + "_Skin", foot.mesh("Foot", 14, 6))
    # boue éclaboussée sur le bas de la jambe, étalée sur le dessus du pied
    add(g + "_Mud", mud_sock("Sock", K, A, rK, rA, 0.62, finger=0.5))
    # quatre doigts écartés à coussinet rond, ongles d'ardoise, palmure translucide (Aquafin)
    tips = []
    for a in (-30, 4, 38, 72):
        a2 = side * a
        b, _ = foot.point(sph(a2, 4), -0.03)
        d = sph(a2, -6)
        tip = b + d * 0.1 * sz
        tips.append(tip)
        add(g + "_Skin", tube("Toe", [b, b.lerp(tip, 0.5), tip], [0.036, 0.032, 0.03], bevel_res=1, res_u=1))
        add(g + "_Skin", ellipsoid("Pad", tip, (0.045, 0.045, 0.034), 8, 5))
        add(g + "_Horn", ellipsoid("Nail", tip + d * 0.04, (0.024, 0.032, 0.018), 6, 4, d.to_track_quat("Y", "Z")))
    chain = [tips[0]]
    for p, q in zip(tips, tips[1:]):
        m = (p + q) / 2
        chain += bezier_pts(p, m + (foot.c - m) * 0.38, q, 3)[1:]
    add(g + "_Fin", fan_membrane("Web", foot.c + Vector((0, 0, -0.005)), chain, 0.014))

# ---------------------------------------------------------------- nageoires-pagaies aux épaules (WingL / WingR)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.33, 0.24, 0.8)), X(side, (0.47, 0.18, 0.86))
    rig[g] = S
    add(g + "_Skin", tube("Shoulder", [S, (S + W) / 2 + Vector((0, 0, 0.02)), W], [0.08, 0.07, 0.055],
                          bevel_res=2))
    chain, tips = fan_fin(W, X(side, (1, 0.1, 0.5)), X(side, (0.15, -1, -0.1)), (0, 25, 50, 75, 100),
                          (0.42, 0.48, 0.46, 0.4, 0.3), dip=0.28, bend=Vector((0, -0.06, -0.06)))
    chain.append(W + X(side, (-0.03, -0.14, -0.04)))
    add(g + "_Fin", fan_membrane("Paddle", W, chain, 0.022))
    add(g + "_Skin", tube("LeadEdge", [W, W.lerp(tips[0], 0.5) + Vector((0, 0, 0.012)), tips[0]],
                          [0.036, 0.026, 0.012], bevel_res=1, res_u=3))
    rays(g + "_Clay", W, tips[1:], 0.015, 0.005)
    for t in tips[1:]:   # petites perles d'argile au bout des rayons
        add(g + "_Clay", ellipsoid("RayTip", W.lerp(t, 0.93), (0.017,) * 3, 8, 5))

# ---------------------------------------------------------------- queue aplatie de triton + pagaie de castor
T1 = [(0, -0.58, 0.44), (0, -0.84, 0.33), (0.02, -1.04, 0.24), (0.05, -1.21, 0.2)]
T2 = [(0.04, -1.15, 0.205), (0.07, -1.3, 0.17), (0.1, -1.42, 0.155), (0.12, -1.5, 0.15)]
R1, R2 = (0.27, 0.17), (0.17, 0.12)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s


def tail_frame(T, s):
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, Vector((0, 1, 0)).rotation_difference(-d)


FZ = 0.72   # aplatissement de la queue
for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    o = tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3)
    add(g + "_Skin", flatten(o, [bez3(*T, k / 40) for k in range(41)], FZ, 1.12))

# Tail1 : galettes d'argile de chaque côté de la crête, éclaboussure de boue
for k, s in enumerate((0.25, 0.68)):
    p, d, rot = tail_frame(T1, s)
    r = tail_r(R1, s)
    seg = Local(p, (r * 1.12, r * 1.6, r * FZ), rot)
    for side in (-1, 1):
        add("Tail1_Clay", clay_cake("TailCake", seg, sphx, side * 30, 80, 20, 22, sides=7,
                                    thick=0.04 * (r / 0.25) + 0.008, dome=0.02))
    if k == 0:
        mud("Tail1_Mud", seg, sph, 95, 5, 22, 26, drips=((0, 16),), dots=1)
    else:
        mud("Tail1_Mud", seg, sph, -92, 10, 20, 24, drips=(), dots=1)

# pagaie plate de castor (Tail2), quadrillage d'écailles d'argile en quinconce
pE, dE, _ = tail_frame(T2, 1.0)
dh = Vector((dE.x, dE.y, 0)).normalized()
PR = (0.3, 0.34, 0.065)
PC = pE + dh * 0.28 + UP * 0.01
prot = Vector((0, 1, 0)).rotation_difference(-dh)
paddle = Local(PC, PR, prot)
add("Tail2_Skin", ellipsoid("Paddle", PC, PR, 22, 10, prot))


def pad_dir(a, b):
    """Direction (repère de la pagaie) qui touche le dessus de la pagaie au point plan (a, b) :
    évite que les écailles se tassent au sommet d'un ellipsoïde très plat."""
    return Vector((a, b, PR[2] * math.sqrt(max(0.03, 1 - (a / PR[0]) ** 2 - (b / PR[1]) ** 2))))


for a, b in ((-0.09, 0.17), (0.09, 0.17), (-0.16, 0.05), (0.0, 0.03), (0.16, 0.05),
             (-0.08, -0.08), (0.08, -0.08), (0.0, -0.2)):
    add("Tail2_Clay", clay_cake("Scale", paddle, pad_dir, a, b, 0.062, 0.058, sides=6, thick=0.02, dome=0.008,
                                bevel=0.008))
# points lumineux sur le bord de la pagaie
for k, az in enumerate((-60, -100, -140, 180, 140, 100, 60)):
    p, nr = paddle.point(sph(az, 0), 0.0)
    add("Tail2_Glow", ellipsoid("RimDot", p, (0.032, 0.032, 0.024), 8, 5, nr.to_track_quat("Z", "Y")))

# crête-nageoire sur la queue, qui se termine sur la pagaie
for g, T, R, s0, s1, h0, h1 in (("Tail1", T1, R1, 0.02, 0.98, 0.12, 0.09), ("Tail2", T2, R2, 0.0, 1.0, 0.09, 0.07)):
    base, top, peaks = [], [], []
    n = 13 if g == "Tail1" else 9
    for k in range(n):
        s = s0 + (s1 - s0) * k / (n - 1)
        p, d, _ = tail_frame(T, s)
        b = p + UP * (tail_r(R, s) * FZ - 0.035)
        h = (h0 + (h1 - h0) * s) * (0.75 + 0.25 * math.cos(2 * math.pi * 2 * k / (n - 1)))
        base.append(b)
        top.append(b + (UP - d * 0.45).normalized() * (h + 0.035))
        if k in ((4, 8) if g == "Tail1" else (4,)):
            peaks.append((b, top[-1]))
    if g == "Tail2":   # la crête descend en pente douce sur la pagaie
        for k in range(1, 4):
            p, _ = paddle.point(pad_dir(0, 0.3 - 0.06 * k), -0.008)
            base.append(p)
            top.append(p + (UP - dh * 0.45).normalized() * (0.085 - 0.02 * k))
    add(g + "_Fin", strip_fin("TailCrest", base, top, 0.02))
    for b, t in peaks:
        add(g + "_Clay", tube("CrestRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.9)], [0.014, 0.011, 0.005],
                              bevel_res=1, res_u=2))

parts = build_parts()
export("Mirescale", parts, out, rig)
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
render_previews("Mirescale", out, (0.05, -0.2, 0.6), [
    ("preview", (2.8, 3.4, 1.8)),
    ("side", (4.9, -0.2, 1.15)),
    ("back", (-2.6, -3.6, 2.3)),
])
print("[dragon] Mirescale ok")
