# Dragon Haven : Arcanis, dragon arcane épique (design original, même finition que l'Emberwing).
# Bébé mystique : peau violette, ventre lavande, « cape » indigo nuit sur le dos et la nuque au bord
# festonné, semée de petites étoiles dorées. Runes cyan lumineuses gravées sur les flancs, les cuisses,
# le front et la queue (mêmes glyphes que les tablettes de l'Astral Egg : triangle, cercle barré,
# losange…). Collier indigo serti de points de rune et d'une gemme rose en pendentif.
# Grosse tête ronde, grands yeux roses, gemme rose au front, deux cornes indigo recourbées cerclées
# d'anneaux de rune, oreilles en nageoires, deux antennes-vrilles lumineuses terminées par une perle.
# Crête de petites plaques indigo en losange de la nuque à la queue. Ailes rondes translucides violettes
# portant chacune une constellation (étoiles dorées reliées par des traits de lumière cyan).
# Queue terminée par un croissant de lune doré qui berce un cristal rose flottant.
# Signature : des runes (cercles magiques) et des cristaux roses flottent autour du corps, sans le
# toucher, sur une même orbite inclinée (comme l'anneau de l'Astral Egg).
# Palette reprise de l'Astral Egg : coque indigo, runes cyan, cristaux roses, étoiles or pâle.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Mantle, Belly, Glow, Crystal, Star, Rune (cercles flottants), Orbit (cristaux flottants)
#   Head  : Skin, Mantle, Belly, Glow, Crystal, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Mantle, Glow
#   WingL / WingR : Skin, Membrane, Glow, Star
#   Tail1 : Skin, Mantle, Glow            Tail2 : Skin, Mantle, Glow, Star, Crystal
# Articulations (Arcanis_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2,
#   TailTip (cristal du croissant), Orbit (centre de l'orbite des éléments flottants ; axe de l'orbite =
#   ORBIT_N ci-dessous, écrit aussi dans le rig sous "orbit_axis").
# Body_Rune et Body_Orbit ne touchent pas le corps : elles suivent Body et pourront tourner en code
# autour de l'articulation Orbit.
# Usage : blender --background --factory-startup --python make_arcanis.py -- <dossier_sortie>
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from dragon_common import *
from egg_common import blade

out = out_dir()
reset()

# couleurs d'aperçu (Roblox recolore) : reprises de l'Astral Egg (indigo, runes cyan, cristaux roses, étoiles)
set_palette({
    "Skin": (0.1, 0.036, 0.4, 0),         # violet profond (un ton plus clair que la coque indigo)
    "Mantle": (0.012, 0.008, 0.075, 0),   # indigo nuit (coque de l'Astral Egg) : cape, crête, cornes, griffes
    "Belly": (0.5, 0.4, 0.92, 0),         # lavande (ventre, museau)
    "Glow": (0.15, 0.85, 1.0, 1.8),       # runes cyan
    "Crystal": (1.0, 0.16, 0.68, 0.45),   # cristal rose (Arcanite de l'œuf)
    "Star": (1.0, 0.68, 0.16, 0.6),       # or des étoiles
    "Rune": (0.3, 0.9, 1.0, 1.8),         # cercles de rune flottants
    "Orbit": (1.0, 0.2, 0.72, 0.6),       # cristaux flottants
    "Membrane": (0.36, 0.14, 0.82, 0.1),  # aile violette translucide
    "Eye": (1.0, 0.25, 0.7, 0.5),         # rose
    "Pupil": (0.012, 0.006, 0.05, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Membrane", 0.72)
set_alpha("Crystal", 0.85)
set_alpha("Orbit", 0.85)
for k in ("Crystal", "Orbit"):
    PALETTE[k].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.08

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


def basis(n):
    """Deux tangentes (u, v) perpendiculaires à n : u penche vers le haut quand c'est possible."""
    n = Vector(n).normalized()
    ref = UP if abs(n.z) < 0.9 else FWD
    u = (ref - n * ref.dot(n)).normalized()
    return u, n.cross(u)


def mesh_obj(name, bm, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


# ---------------------------------------------------------------- outils propres à l'Arcanis
def gem(name, c, zdir, ydir, profile, sides=6, sx=1.0, sy=1.0, spin=0.0):
    """Cristal à facettes (ombrage plat) : profile = liste (hauteur, rayon) le long de l'axe zdir,
    rayon 0 = pointe. sx / sy aplatissent la section (losanges, gemmes plates)."""
    q = frame(zdir, ydir)
    c = Vector(c)
    bm = bmesh.new()
    rows = []
    for h, r in profile:
        if r <= 0:
            rows.append([bm.verts.new(c + q @ Vector((0, 0, h)))])
        else:
            rows.append([bm.verts.new(c + q @ Vector((r * sx * math.cos(spin + 2 * math.pi * k / sides),
                                                       r * sy * math.sin(spin + 2 * math.pi * k / sides), h)))
                         for k in range(sides)])
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], a[j], b[0]))
            else:
                bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm)


def glyph2d(kind):
    """Glyphes de rune (lignes brisées dans le carré -1..1), dans l'esprit des tablettes de l'Astral Egg."""
    def circ(r, a0=0, a1=360, n=12, cx=0.0, cy=0.0):
        return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)),
                 cy + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]
    if kind == 0:   # triangle pointe en haut, trait au centre
        return [[(0, 1), (-0.87, -0.5), (0.87, -0.5), (0, 1)], [(0, 0.25), (0, -0.2)]]
    if kind == 1:   # cercle barré (comme sur l'œuf)
        return [circ(0.62), [(0, -1), (0, 1)]]
    if kind == 2:   # losange traversé
        return [[(0, 1), (0.62, 0), (0, -1), (-0.62, 0), (0, 1)], [(-0.95, 0), (0.95, 0)]]
    if kind == 3:   # flèche à barre
        return [[(0, -1), (0, 1)], [(-0.5, 0.45), (0, 1), (0.5, 0.45)], [(-0.45, -0.35), (0.45, -0.35)]]
    if kind == 4:   # sablier
        return [[(-0.6, 0.85), (0.6, 0.85), (-0.6, -0.85), (0.6, -0.85), (-0.6, 0.85)]]
    # 5 : croissant ouvert et point
    return [circ(0.75, 40, 320, 10), [(0.15, 0.0), (0.45, 0.0)]]


def densify(line, step=0.3):
    """Ajoute des points sur chaque segment pour que la rune épouse la courbure."""
    pts = [Vector((line[0][0], line[0][1]))]
    for a, b in zip(line, line[1:]):
        a, b = Vector(a), Vector(b)
        n = max(1, int((b - a).length / step))
        pts += [a.lerp(b, k / n) for k in range(1, n + 1)]
    return pts


def rune_on(part, ell, d, size, kind, spin=0.0, r=0.0105, lift=0.006):
    """Rune lumineuse gravée sur un ellipsoïde (traits projetés sur la surface)."""
    p, n = ell.point(d, 0.0)
    u, v = basis(n)
    cs, sn = math.cos(spin), math.sin(spin)
    for line in glyph2d(kind):
        pts = []
        for q in densify(line):
            x, y = q.x * cs - q.y * sn, q.x * sn + q.y * cs
            w = p + v * (x * size) + u * (y * size)
            pts.append(ell.point(w - ell.c, lift)[0])
        add(part, tube("Rune", pts, [r] * len(pts), bevel_res=0, poly=True))


def ring_tube(part, c, axis, R, r, n=18, res=0):
    """Anneau (tube fermé) de rayon R autour de axis."""
    u, v = basis(axis)
    pts = [Vector(c) + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * R
           for k in range(n + 1)]
    add(part, tube("Ring", pts, [r] * (n + 1), bevel_res=res, poly=True))


def sigil(part, c, n, R, kind, spin=0.0, r=0.011):
    """Cercle magique flottant : anneau double, glyphe au centre, quatre petites encoches."""
    n = Vector(n).normalized()
    u, v = basis(n)
    cs, sn = math.cos(spin), math.sin(spin)
    ring_tube(part, c, n, R, r * 1.25, n=24)
    ring_tube(part, c, n, R * 0.8, r * 0.7, n=20)
    for line in glyph2d(kind):
        pts = []
        for q in line:
            x, y = q[0] * cs - q[1] * sn, q[0] * sn + q[1] * cs
            pts.append(Vector(c) + (v * x + u * y) * R * 0.6)
        add(part, tube("Glyph", pts, [r] * len(pts), bevel_res=0, poly=True))
    for k in range(4):   # encoches en losange sur le bord
        a = spin + math.pi / 4 + k * math.pi / 2
        d = u * math.cos(a) + v * math.sin(a)
        add(part, gem("Notch", Vector(c) + d * R * 1.12, d, n, [(-0.04 * R * 2, 0), (0, 0.022), (0.05 * R * 2, 0)],
                      sides=4, sy=0.6))


def flat_star(part, c, n, size, points=4, thick=0.018, spin=0.0, inner=0.38):
    """Étoile plate (comme sur l'Astral Egg), posée face à n."""
    n = Vector(n).normalized()
    u, v = basis(n)
    bm = bmesh.new()
    vs = []
    for k in range(points * 2):
        a = spin + k * math.pi / points
        rr = size if k % 2 == 0 else size * inner
        vs.append(bm.verts.new(Vector(c) + (u * math.cos(a) + v * math.sin(a)) * rr))
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP")
    for f in bm.faces:
        if f.normal.dot(n) < 0:
            f.normal_flip()
    o = mesh_obj("Star", bm)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thick
    s.offset = 0.0
    apply_modifiers(o)
    add(part, o)
    return o


def crescent(part, c, n, up, R, inner=0.95, shift=0.3, thick=0.045, seg=20):
    """Croissant de lune plat, pointes vers up : disque de rayon R creusé par un disque de rayon
    inner * R décalé de shift * R vers le haut. Les pointes sont les intersections des deux cercles."""
    n = Vector(n).normalized()
    up = (Vector(up) - n * Vector(up).dot(n)).normalized()
    side = up.cross(n)
    s, ri = shift, inner
    yt = (s * s + 1 - ri * ri) / (2 * s)          # hauteur des pointes (rayon extérieur = 1)
    xt = math.sqrt(max(0.0, 1 - yt * yt))
    a_out = math.atan2(yt, xt)                    # angle de la pointe droite sur le cercle extérieur
    a_in = math.atan2(yt - s, xt)                 # ... et sur le cercle intérieur
    bm = bmesh.new()
    outer, inner_v = [], []
    for k in range(seg + 1):                      # de la pointe droite à la pointe gauche, par le bas
        t = k / seg
        ao = a_out - (math.pi + 2 * a_out) * t
        ai = a_in - (math.pi + 2 * a_in) * t
        q_o = Vector((math.cos(ao), math.sin(ao))) * R
        q_i = Vector((math.cos(ai) * ri, math.sin(ai) * ri + s)) * R
        outer.append(bm.verts.new(Vector(c) + side * q_o.x + up * q_o.y))
        inner_v.append(outer[-1] if k in (0, seg) else bm.verts.new(Vector(c) + side * q_i.x + up * q_i.y))
    for k in range(seg):
        if k == 0:
            bm.faces.new((outer[0], outer[1], inner_v[1]))
        elif k == seg - 1:
            bm.faces.new((outer[k], outer[k + 1], inner_v[k]))
        else:
            bm.faces.new((outer[k], outer[k + 1], inner_v[k + 1], inner_v[k]))
    for f in bm.faces:
        if f.normal.dot(n) < 0:
            f.normal_flip()
    o = mesh_obj("Crescent", bm)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thick
    s.offset = 0.0
    b = o.modifiers.new("Bevel", "BEVEL")
    b.width = thick * 0.3
    b.segments = 1
    b.limit_method = "ANGLE"
    apply_modifiers(o)
    smooth_angle(o, 35)
    add(part, o)
    return o


def plate(part, base, up, back, h, w, t):
    """Plaque dorsale en losange, dressée (octaèdre aplati, facettes nettes)."""
    add(part, gem("Plate", base, up, back, [(-0.3 * h, 0), (0.3 * h, w), (h, 0)], sides=4, sx=t / w, sy=1.0))


# ---------------------------------------------------------------- corps (rond, bébé)
body = Ell((0, -0.02, 0.6), (0.43, 0.6, 0.41))
chest = Ell((0, 0.3, 0.68), (0.4, 0.38, 0.41))
add("Body_Skin", body.mesh("Body", 24, 14))
add("Body_Skin", chest.mesh("Chest", 22, 12))

# ventre et poitrail : bandes lavande qui se chevauchent
bands = [(-150, -122), (-118, -92), (-88, -62), (-58, -32), (-28, -4)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=6, nb=3,
                                lift=0.012, thick=0.03, dome=0.012))


# cape indigo nuit : couvre le dos, bord festonné qui descend sur les flancs (quatre lobes)
def cape_umax(a):
    lobe = abs(math.cos(math.pi * 4 * a)) ** 0.6          # festons arrondis
    return (44 + 18 * lobe) * (0.55 + 0.45 * math.sin(math.pi * min(1.0, 0.1 + a * 1.05)))


def cape_fn(a, b):
    return sphx(b * cape_umax(a), 30 + 140 * a)


add("Body_Mantle", ell_patch("Cape", body, cape_fn, 0.0, 1.0, -1, 1, na=44, nb=8, lift=0.008, thick=0.03,
                             dome=0.012, bevel=0.008))
# étoiles dorées semées sur la cape (une petite constellation à chaque flanc)
for f, a, s in ((-0.5, 0.2, 0.055), (0.45, 0.3, 0.04), (-0.12, 0.45, 0.032), (0.55, 0.55, 0.05),
                (-0.6, 0.66, 0.045), (0.2, 0.8, 0.036), (-0.3, 0.92, 0.04), (0.82, 0.38, 0.034),
                (-0.84, 0.4, 0.036), (0.8, 0.75, 0.03), (-0.85, 0.52, 0.028)):
    p, n = body.point(cape_fn(a, f), 0.052)
    u = f * 50
    flat_star("Body_Star", p, n, s, points=4 if s < 0.045 else 5, thick=0.016, spin=0.3 * u)

# runes cyan sur les flancs, sous le bord de la cape, et sur les épaules
for side in (-1, 1):
    rune_on("Body_Glow", body, sphx(side * 74, 120), 0.085, 0 if side > 0 else 2, spin=0.2 * side)
    rune_on("Body_Glow", body, sphx(side * 76, 160), 0.065, 1)
    rune_on("Body_Glow", chest, sphx(side * 70, 28), 0.07, 3 if side > 0 else 4, spin=-0.25 * side)
    # petits points de rune entre les glyphes
    for t in (100, 141):
        p, n = body.point(sphx(side * 78, t), 0.0)
        add("Body_Glow", ellipsoid("RuneDot", p, (0.016,) * 3, 8, 4))

# crête de petites plaques indigo en losange le long de l'échine
for k, t in enumerate(range(58, 166, 18)):
    p, n = body.point(sphx(0, t), 0.0)
    plate("Body_Mantle", p - n * 0.02, (n + BACK * 0.45).normalized(), BACK, 0.15 - 0.012 * k, 0.07 - 0.005 * k, 0.025)

# ---------------------------------------------------------------- cou (court) et collier
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.55, 0.98)), Vector((0, 0.64, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.23, 0.21, 0.19], bevel_res=3, res_u=5))
neck = Ell((0, 0.56, 0.97), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10)):   # gorge lavande
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=6, nb=2,
                                lift=0.008, thick=0.025))
add("Body_Mantle", ell_patch("NeckCape", neck, sphx, -34, 34, 70, 165, na=8, nb=4, lift=0.008, thick=0.026,
                             dome=0.01))
for k in range(2):
    p, n = neck.point(sphx(0, 108 + 26 * k), 0.0)
    plate("Body_Mantle", p - n * 0.02, (n + BACK * 0.45).normalized(), BACK, 0.13, 0.06, 0.024)
# collier indigo à la base du cou, serti de points de rune, gemme rose en pendentif
ncol = (neck_pts[1] - neck_pts[0]).normalized()
cc = neck_pts[0].lerp(neck_pts[1], 0.55)
ring_tube("Body_Mantle", cc, ncol, 0.235, 0.034, n=24, res=1)
u_, v_ = basis(ncol)
for k in range(8):
    a = 2 * math.pi * (k + 0.5) / 8
    d = (u_ * math.cos(a) + v_ * math.sin(a))
    if d.y > 0.5:     # pas de point juste derrière le pendentif
        continue
    add("Body_Glow", ellipsoid("CollarDot", cc + d * 0.262, (0.016,) * 3, 8, 4))
front = (FWD - ncol * FWD.dot(ncol)).normalized()
pend = cc + front * 0.27 + Vector((0, 0.015, -0.07))
add("Body_Mantle", ellipsoid("Bail", cc + front * 0.262, (0.03,) * 3, 8, 6))
add("Body_Crystal", gem("Pendant", pend, (0, 0.25, -1), FWD,
                        [(-0.065, 0), (0.0, 0.045), (0.03, 0.045), (0.06, 0)], sides=6, sy=0.55))

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.8, 1.36), (0.37, 0.35, 0.32))
snout = Ell((0, 1.08, 1.24), (0.24, 0.24, 0.15))
jaw = Ell((0, 1.0, 1.13), (0.205, 0.22, 0.1))
add("Head_Skin", skull.mesh("Skull", 24, 14))
add("Head_Skin", snout.mesh("Snout", 20, 12))
add("Head_Belly", jaw.mesh("Jaw", 18, 10))
rig["Head"] = Vector((0, 0.62, 1.12))

# bonnet indigo du front à la nuque, arcades
def cap_fn(a, b):   # bonnet en pointe vers le front, plus large sur la nuque
    return sphx(b * (5 + 19 * min(1.0, a * 1.7)), 64 + 98 * a)


add("Head_Mantle", ell_patch("Cap", skull, cap_fn, 0.0, 1.0, -1, 1, na=10, nb=4, lift=0.006, thick=0.026,
                             dome=0.014))
# gemme rose au front (losange taillé) dans un chaton doré, trois points de rune au-dessus
p, n = skull.point(sph(0, 42), 0.0)
add("Head_Crystal", gem("BrowGem", p + n * 0.012, n, UP, [(-0.01, 0.0), (0.014, 0.075), (0.05, 0)], sides=4,
                        sx=0.72, sy=1.0, spin=math.pi / 4))
gu, gv = basis(n)
add("Head_Star", tube("GemBezel", [skull.point((p + (gu * math.cos(math.radians(a)) * 0.078 +
                                                     gv * math.sin(math.radians(a)) * 0.058)) - skull.c, 0.008)[0]
                                   for a in range(0, 361, 30)], [0.011] * 13, bevel_res=1, poly=True))
for k, el in enumerate((58, 66, 73)):
    q, _ = skull.point(sph(0, el), 0.004)
    add("Head_Glow", ellipsoid("BrowDot", q, (0.017 - 0.003 * k,) * 3, 8, 4))
rune_on("Head_Glow", skull, sph(180, 40), 0.06, 1)   # rune sur la nuque

for side in (-1, 1):
    add("Head_Mantle", ell_patch("BrowRidge", skull, sph, side * 22, side * 52, 31, 41, na=6, nb=2,
                                 lift=0.01, thick=0.036, dome=0.016))
    # grands yeux roses, grosse pupille ronde, deux reflets
    p, n = skull.point(sph(side * 35, 11))
    q = n.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - n * 0.02, (0.115, 0.135, 0.075), 18, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + n * 0.036, (0.065, 0.082, 0.03), 12, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + n * 0.058 + Vector((side * 0.012, 0.0, 0.042)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + n * 0.06 + Vector((-side * 0.022, 0.0, -0.03)), (0.012,) * 3, 8, 5))
    # cornes indigo recourbées vers l'arrière, cerclées de deux anneaux de rune
    b, _ = skull.point(sph(side * 34, 52), -0.03)
    hp = [b, b + X(side, (0.04, -0.05, 0.14)), b + X(side, (0.08, -0.19, 0.23)), b + X(side, (0.07, -0.34, 0.22))]
    add("Head_Mantle", curved_cone("Horn", hp, 0.07, sides_res=2))
    for k, (s, rr) in enumerate(((0.3, 0.052), (0.58, 0.036))):
        c = bez3(*hp, s)
        dn = bez3(*hp, s + 0.04) - c
        ring_tube("Head_Glow", c, dn, rr, 0.011, n=14)
    # oreilles en nageoires, indigo, qui pointent sur les côtés et vers l'arrière
    root, nr = skull.point(sph(side * 98, 14), -0.05)
    ear = blade(0.3, 0.13, 0.035, bend=0.05, seg=10, rings=8)
    select_only(ear)
    ear.rotation_mode = "QUATERNION"
    ear.rotation_quaternion = frame(X(side, (1, -0.55, 0.28)), X(side, (0.1, 0.35, 1)))
    ear.location = root
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    add("Head_Mantle", ear)
    # joues rebondies, une petite étoile dorée sur chacune
    p, n = skull.point(sph(side * 56, -22), -0.06)
    cheek = Ell(p, (0.115, 0.115, 0.095))
    add("Head_Skin", cheek.mesh("Cheek", 12, 8))
    q, nq = cheek.point(sph(side * 62, 18), 0.004)
    flat_star("Head_Star", q, nq, 0.034, points=4, thick=0.012, spin=0.3)
    # narines
    p, n = snout.point(sph(side * 24, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - n * 0.004, (0.022, 0.016, 0.01), 8, 5, n.to_track_quat("Z", "Y")))
# petit sourire
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -24 + 9 * (abs(a) / 32) ** 2), 0.002)[0]
                                 for a in range(-32, 33, 8)], [0.009] * 9, bevel_res=1, res_u=1))

# ---------------------------------------------------------------- pattes (courtes et rondes)
LEGS = {"FL": (-1, 0.28), "FR": (1, 0.28), "BL": (-1, -0.34), "BR": (1, -0.34)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.29, y, 0.5))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.17, 0.26, 0.25) if back else (0.155, 0.19, 0.21))
    add(g + "_Skin", thigh.mesh("Thigh", 16, 10))
    ankle = Vector((side * 0.38, y + 0.03, 0.11))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.14, 0.125, 0.115], bevel_res=2, res_u=4))
    foot = Ell((side * 0.38, y + 0.09, 0.075), (0.145, 0.18, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 14, 8))
    for a in (-32, 0, 32):
        b, _ = foot.point(sph(a, 6), -0.014)
        add(g + "_Skin", ellipsoid("Toe", b, (0.046, 0.05, 0.042), 8, 5))
        d = sph(a * 0.8, -16)
        add(g + "_Mantle", cone("Claw", b + d * 0.03, d, 0.075, 0.028, verts=8, smooth=True))
    # rune sur la cuisse
    rune_on(g + "_Glow", thigh, sph(side * 96, 30), 0.07 if back else 0.06, (1, 5, 2, 0)[list(LEGS).index(tag)],
            spin=0.15 * side)

# ---------------------------------------------------------------- ailes rondes translucides, constellations
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.24, 0.16, 0.94)), X(side, (0.66, 0.08, 1.3))
    F = [X(side, (1.14, -0.2, 1.36)), X(side, (1.12, -0.52, 1.02)), X(side, (0.76, -0.62, 0.84))]
    R = X(side, (0.22, -0.32, 0.9))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.066, 0.056, 0.044], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.055,) * 3, 12, 8))
    for f in F:
        add(g + "_Skin", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f], [0.036, 0.026, 0.013],
                              bevel_res=1))
        d = (f - W).normalized()
        add(g + "_Star", cone("FingerClaw", f - d * 0.01, d, 0.07, 0.02, verts=8, smooth=True))
    add(g + "_Star", cone("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.11, 0.032, verts=8, smooth=True))

    def dip(a, b, k=0.2):   # bord arrondi, à peine creusé entre les doigts
        m = (a + b) / 2
        return m + (W - m) * k
    # bord bombé vers l'extérieur entre les doigts (aile ronde de bébé)
    def bulge(a, b, k=0.12):
        m = (a + b) / 2
        return m + (m - W) * k
    chain = [F[0]] + bezier_pts(F[0], bulge(F[0], F[1]), F[1], 5)[1:] + bezier_pts(F[1], dip(F[1], F[2], 0.05), F[2], 5)[1:]
    chain += bezier_pts(F[2], dip(F[2], R, 0.18), R, 5)[1:] + [S]
    add(g + "_Membrane", fan_membrane("Membrane", W, chain, 0.026))
    # constellation sur le dessus de la membrane : étoiles dorées reliées par des traits cyan
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n

    def mp(a, b, c):   # point de la membrane : combinaison du poignet et de deux bouts de doigts
        return W + (F[0] - W) * a + (F[1] - W) * b + (F[2] - W) * c + n * 0.02
    stars = [mp(0.55, 0.15, 0.0), mp(0.2, 0.55, 0.05), mp(0.05, 0.4, 0.42), mp(0.0, 0.1, 0.7), mp(0.3, 0.25, 0.3)]
    for k, p in enumerate(stars):
        flat_star(g + "_Star", p + n * 0.004, n, (0.045, 0.034, 0.04, 0.03, 0.028)[k], points=4, thick=0.014,
                  spin=0.4 * k)
    for a, b in ((0, 1), (1, 2), (2, 3), (1, 4), (4, 0)):
        add(g + "_Glow", tube("Constellation", [stars[a], stars[b]], [0.0065, 0.0065], bevel_res=0, poly=True))

# ---------------------------------------------------------------- queue (deux segments) et croissant de lune
T1 = [(0, -0.48, 0.62), (0, -0.76, 0.52), (0, -0.98, 0.43), (0.04, -1.2, 0.4)]
T2 = [(0.03, -1.14, 0.41), (0.18, -1.48, 0.36), (0.4, -1.7, 0.42), (0.52, -1.78, 0.58)]
R1, R2 = (0.25, 0.165), (0.165, 0.07)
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
    # anneau de rune autour de la queue
    for s in ((0.55,) if g == "Tail1" else (0.42,)):
        p, d, _ = tail_frame(T, s)
        ring_tube(g + "_Glow", p, d, tail_r(R, s) + 0.006, 0.013, n=20)
    # la crête de losanges continue sur la queue
    for k, s in enumerate((0.1, 0.35, 0.8) if g == "Tail1" else (0.12, 0.62)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        h = (0.12 - 0.015 * k) if g == "Tail1" else (0.075 - 0.01 * k)
        plate(g + "_Mantle", p + UP * (r - 0.02), (UP - d * 0.5).normalized(), -d,
              h, h * 0.46, 0.022)
    # une rune de chaque côté de la première partie
    if g == "Tail1":
        p, d, sd = tail_frame(T, 0.3)
        r = tail_r(R, 0.3)
        e = Ell(p, (r, r, r))
        for side in (-1, 1):
            rune_on(g + "_Glow", e, sd * side + UP * 0.25, 0.06, 2 if side > 0 else 0, spin=math.pi / 2)

# bout de queue : boule indigo, croissant de lune doré dressé qui berce un cristal rose flottant
tip, tdir, tside = tail_frame(T2, 1.0)
add("Tail2_Mantle", ellipsoid("TailBulb", tip, (0.062,) * 3, 14, 8))
up = Vector((0, -0.2, 1)).normalized()
moon_n = Vector((1, 0.3, 0)).normalized()       # croissant face au côté droit : lisible de profil et de 3/4
mc = tip + up * 0.24
crescent("Tail2_Star", mc, moon_n, up, 0.23, inner=0.92, shift=0.34, thick=0.05)
add("Tail2_Star", tube("MoonStem", [tip, tip + up * 0.04], [0.035, 0.03], bevel_res=1))
cr = mc + up * 0.06
add("Tail2_Crystal", gem("TailCrystal", cr, up, moon_n,
                         [(-0.11, 0), (-0.03, 0.055), (0.035, 0.055), (0.14, 0)], sides=6))
add("Tail2_Glow", ellipsoid("TailSpark", cr, (0.022,) * 3, 8, 5))
rig["TailTip"] = cr

# ---------------------------------------------------------------- éléments flottants (orbite inclinée)
# Orbite : cercle de rayon ORBIT_R autour de ORBIT_C, dans le plan de normale ORBIT_N : basse devant
# (sous la tête), haute derrière (au-dessus de la queue), sous les ailes sur les côtés. Un tour complet
# autour de cet axe ne traverse ni la tête, ni la queue, ni les ailes au repos.
ORBIT_C = Vector((0.0, -0.1, 0.72))
ORBIT_N = Vector((0.0, 0.26, 1.0)).normalized()
ORBIT_R = 1.02
rig["Orbit"] = ORBIT_C
o_u = (FWD - ORBIT_N * FWD.dot(ORBIT_N)).normalized()      # angle 0 = devant
o_v = ORBIT_N.cross(o_u)                                    # sens : vers -X (gauche) ... on corrige ci-dessous
if o_v.x < 0:
    o_v = -o_v                                              # angle 90 = côté droit (+X)


def orbit_pt(deg, r=ORBIT_R):
    a = math.radians(deg)
    return ORBIT_C + (o_u * math.cos(a) + o_v * math.sin(a)) * r


# cristaux roses (Body_Orbit), dressés le long de l'axe de l'orbite
for deg, L, spin in ((62, 0.34, 0.2), (165, 0.38, 0.7), (285, 0.3, 0.4)):
    c = orbit_pt(deg)
    add("Body_Orbit", gem("OrbitCrystal", c, ORBIT_N, o_u, [(-0.45 * L, 0), (-0.08 * L, 0.2 * L),
                                                             (0.12 * L, 0.2 * L), (0.55 * L, 0)], sides=6, spin=spin))
    # traînée de lumière derrière chaque cristal, le long de l'orbite (sens de rotation : angles croissants)
    pts = [orbit_pt(deg - 44 + 4 * k) for k in range(10)]
    add("Body_Rune", tube("Trail", pts, [0.002 + 0.0012 * k for k in range(10)], bevel_res=0, poly=False, res_u=2))
# cercles de rune flottants (Body_Rune), tournés vers l'extérieur de l'orbite et un peu vers le haut
for k, (deg, R, kind) in enumerate(((98, 0.15, 1), (222, 0.14, 0), (340, 0.13, 2))):
    c = orbit_pt(deg)
    rad = (c - ORBIT_C)
    rad = (rad - ORBIT_N * rad.dot(ORBIT_N)).normalized()
    sigil("Body_Rune", c, (rad + ORBIT_N * 0.35).normalized(), R, kind, spin=0.0)
# poussière d'étoiles qui marque l'orbite (petits losanges, dans Body_Rune)
for deg in (75, 135, 195, 255, 315):
    c = orbit_pt(deg)
    add("Body_Rune", gem("Mote", c, ORBIT_N, o_u, [(-0.032, 0), (0, 0.02), (0.032, 0)], sides=4))

parts = build_parts()

# contrôle : distance minimale entre les éléments flottants et le reste du dragon
solid = [o for o in parts if o.name not in ("Body_Rune", "Body_Orbit")]
trees = []
dg = bpy.context.evaluated_depsgraph_get()
for o in solid:
    trees.append((o.name, BVHTree.FromObject(o, dg)))
for o in parts:
    if o.name in ("Body_Rune", "Body_Orbit"):
        best = (9.0, "")
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for nm, t in trees:
                hit = t.find_nearest(w)
                if hit[0] is not None and hit[3] < best[0]:
                    best = (hit[3], nm)
        print(f"[dragon]   {o.name} distance minimale au corps : {best[0]:.3f} ({best[1]})")


def extent(objs):
    ws = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    return [(min(w[i] for w in ws), max(w[i] for w in ws)) for i in range(3)]


e0, e1 = extent(solid), extent(parts)
print("[dragon]   emprise sans / avec éléments flottants : " +
      " ".join(f"{'xyz'[i]} {e0[i][1] - e0[i][0]:.2f}/{e1[i][1] - e1[i][0]:.2f}" for i in range(3)))

export("Arcanis", parts, out, rig)
# axe de l'orbite ajouté au rig (pour faire tourner Body_Rune / Body_Orbit en code)
rp = os.path.join(out, "Arcanis_rig.json")
with open(rp, encoding="utf-8") as f:
    data = json.load(f)
data["orbit_axis"] = list(ORBIT_N)
data["note_orbit"] = "Body_Rune et Body_Orbit : rotation possible autour de hinges.Orbit, axe orbit_axis (Blender)."
with open(rp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1)

for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"     # sinon les pièces en mode QUATERNION ne suivent pas rotation_euler
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Arcanis", out, (0.05, -0.2, 0.8), [
    ("preview", (3.1, 3.5, 2.1)),
    ("side", (5.4, -0.2, 1.3)),
    ("back", (-3.1, -4.1, 2.7)),
])
dbg = os.environ.get("ARCANIS_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.9, 1.3), [("head", (0.9, 2.7, 1.6))], size=480)
    render_previews("dbg", dbg, (0.4, -1.7, 0.7), [("tail", (1.8, -1.9, 1.2))], size=480)
print("[dragon] Arcanis ok")
