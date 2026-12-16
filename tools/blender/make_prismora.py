# Dragon Haven : Prismora, hybride Feu + Eau + Terre + Nature, légendaire (design original, même
# finition que l'Emberwing). « Its crystal scales split light into rainbows. Said to appear only to the
# most patient keepers. »
# Bébé joyau : peau lavande nacrée, ventre perle, ornements d'or. Ses écailles de cristal taillées
# décomposent la lumière : sur chaque flanc, deux rangées de grandes écailles-gemmes en losange passent
# du rubis (devant) à l'ambre, à l'émeraude puis au saphir (derrière) ; la crête de cristaux du dos suit
# le même arc-en-ciel de la nuque à la queue et finit en violet prismatique.
# Grosse tête ronde, grands yeux turquoise, diadème d'or et couronne de cinq cristaux en arc-en-ciel
# (au centre, le grand cristal prismatique).
# Touches des quatre éléments, discrètes :
#   - Feu    : une flamme de rubis taillée sertie au centre du diadème ;
#   - Eau    : des oreilles-nageoires en saphir taillé ;
#   - Terre  : une topaze taillée en pendentif sur le torque d'or du poitrail ;
#   - Nature : deux feuilles d'émeraude de part et d'autre de la topaze, et une petite fleur de cristal
#              (pétales rubis, cœur ambre, feuilles émeraude) derrière l'oreille droite.
# Ailes de vitrail en cristal : bras et doigts d'or, quatre panneaux taillés à facettes, rubis,
# ambre, émeraude et saphir de l'avant vers l'arrière (l'arc-en-ciel déployé).
# La queue se termine par un grand prisme de cristal à section triangulaire, serti dans une coupe d'or à
# griffes, d'où jaillit une gerbe de quatre éclats rubis, ambre, émeraude et saphir (la lumière décomposée).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Gold, Prism, Ruby, Topaz, Emerald, Sapphire
#   Head  : Skin, Belly, Gold, Prism, Ruby, Topaz, Emerald, Sapphire, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Gold
#   WingL / WingR : Gold (bras, doigts, griffes), Ruby, Topaz, Emerald, Sapphire (panneaux)
#   Tail1 : Skin, Prism            Tail2 : Skin, Gold, Prism, Ruby, Topaz, Emerald, Sapphire
# Total : 45 pièces, environ 20 800 triangles (plus grosse pièce : Head_Skin, ~2 600). Matières de cristal : Ruby, Topaz, Emerald, Sapphire, Prism (une couleur unie
# chacune dans Roblox : l'arc-en-ciel vient de leur alternance). Shine : Neon.
# Articulations (Prismora_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2,
#   TailTip (centre du grand prisme).
# Usage : blender --background --factory-startup --python make_prismora.py -- <dossier_sortie>
# Gros plans de contrôle facultatifs : variable d'environnement PRISMORA_DEBUG=<dossier>.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()


def lin(r, g, b):
    """Couleur Roblox (0-255, sRGB) vers couleur linéaire Blender, pour que l'aperçu ressemble au jeu."""
    def f(c):
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return f(r), f(g), f(b)


# couleurs d'aperçu (Roblox recolore) : lavande et or de Config, cristaux de l'arc-en-ciel
COLORS = {
    "Skin": ((175, 140, 255), 0),      # lavande (couleur principale de Config)
    "Belly": ((242, 232, 255), 0),     # perle lilas
    "Gold": ((255, 225, 110), 0),      # or (seconde couleur de Config)
    "Prism": ((214, 190, 255), 0.35),  # cristal prismatique violet pâle
    "Ruby": ((255, 70, 105), 0.35),    # rubis (Feu)
    "Topaz": ((255, 178, 60), 0.35),   # ambre-topaze (Terre)
    "Emerald": ((70, 225, 140), 0.35), # émeraude (Nature)
    "Sapphire": ((70, 160, 255), 0.35),  # saphir (Eau)
    "Eye": ((60, 225, 215), 0.4),      # turquoise
    "Pupil": ((34, 18, 64), 0),
    "Shine": ((255, 255, 255), 1.5),
}
set_palette({k: (*lin(*c), e) for k, (c, e) in COLORS.items()})
CRYSTALS = ("Prism", "Ruby", "Topaz", "Emerald", "Sapphire")
for k in CRYSTALS:
    PALETTE[k].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.06
    set_alpha(k, 0.9)
PALETTE["Gold"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.55
PALETTE["Gold"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.3
RAINBOW = ("Ruby", "Topaz", "Emerald", "Sapphire")   # de l'avant vers l'arrière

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


# ---------------------------------------------------------------- outils propres au Prismora
def gem(name, c, zdir, ydir, profile, sides=6, sx=1.0, sy=1.0, spin=0.0):
    """Cristal à facettes (ombrage plat) : profile = liste (hauteur, rayon) le long de l'axe zdir,
    rayon 0 = pointe. sx / sy aplatissent la section."""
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


def shard(part, base, d, h, r, sides=6, ydir=None, spin=0.0, sy=1.0):
    """Éclat de cristal : prisme à pointe taillée, enfoncé de sa base dans la surface."""
    ydir = ydir if ydir is not None else (FWD if abs(Vector(d).normalized().y) < 0.9 else UP)
    return add(part, gem("Shard", base, d, ydir, [(-0.08 * h, 0), (0.0, r), (0.62 * h, r * 0.92), (h, 0)],
                         sides=sides, spin=spin, sy=sy))


def facet_plate(part, outline, n, t=0.01, lr=0.018, lc=0.03, ring=0.55, center=None, shrink=1.0):
    """Plaque de cristal taillée « en brillant » des deux côtés : contour fermé (points 3D à peu près dans
    un plan de normale n), anneau intermédiaire et pointe centrale soulevés. Ombrage plat : chaque
    triangle est une facette nette. shrink < 1 resserre le contour vers le centre (joints visibles)."""
    n = Vector(n).normalized()
    O = [Vector(p) for p in outline]
    c = Vector(center) if center is not None else sum(O, Vector()) / len(O)
    O = [c + (p - c) * shrink for p in O]
    N = len(O)
    R = [c + ((O[k] + O[(k + 1) % N]) / 2 - c) * ring for k in range(N)]   # anneau décalé d'un demi-pas
    bm = bmesh.new()
    lay = {}
    for s in (1, -1):
        lay[s] = (bm.verts.new(c + n * (t + lc) * s),
                  [bm.verts.new(r + n * (t + lr) * s) for r in R],
                  [bm.verts.new(o + n * t * s) for o in O])
    for s in (1, -1):
        ct, rr, oo = lay[s]
        for k in range(N):
            j = (k + 1) % N
            tris = [(oo[k], oo[j], rr[k]), (rr[k], oo[j], rr[j]), (ct, rr[k], rr[j])]
            for f in tris:
                bm.faces.new(f if s > 0 else f[::-1])
    ot, ob = lay[1][2], lay[-1][2]
    for k in range(N):
        j = (k + 1) % N
        bm.faces.new((ot[k], ob[k], ob[j], ot[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add(part, mesh_obj("Facet", bm))


def polygon(c, n, rx, ry, sides, spin=0.0, up=None):
    """Contour régulier (ellipse polygonale) centré sur c, dans le plan de normale n."""
    n = Vector(n).normalized()
    if up is None:
        u, v = basis(n)
    else:
        u = (Vector(up) - n * Vector(up).dot(n)).normalized()
        v = n.cross(u)
    return [Vector(c) + u * (ry * math.cos(spin + 2 * math.pi * k / sides)) +
            v * (rx * math.sin(spin + 2 * math.pi * k / sides)) for k in range(sides)]


def scale_tile(part, ell, d, size, lift=0.006, sides=6, spin=0.0, up=None):
    """Écaille-gemme hexagonale posée à plat sur un ellipsoïde (taillée, un peu bombée)."""
    p, n = ell.point(d, lift)
    facet_plate(part, polygon(p, n, size, size * 1.12, sides, spin, up), n, t=0.01, lr=0.018, lc=0.03)


def leaf_outline(base, tipdir, side, L, W, n=7):
    """Contour de feuille en amande (pointue au bout), dans le plan (tipdir, side)."""
    tipdir, side = Vector(tipdir).normalized(), Vector(side).normalized()
    pts = []
    for k in range(n + 1):                            # bord droit, de la base à la pointe
        t = k / n
        pts.append(Vector(base) + tipdir * L * t + side * W * math.sin(math.pi * t) ** 0.8 * (1 - 0.3 * t))
    for k in range(n - 1, 0, -1):                     # bord gauche, retour
        t = k / n
        pts.append(Vector(base) + tipdir * L * t - side * W * math.sin(math.pi * t) ** 0.8 * (1 - 0.3 * t))
    return pts


def flame_outline(base, up, side, H, W):
    """Contour de flamme (dessin 2D, base ronde en bas) : pointe principale un peu penchée et deux
    langues de feu sur les côtés, séparées par des creux."""
    up, side = Vector(up).normalized(), Vector(side).normalized()
    prof = [(0.0, 0.0), (0.3, 0.04), (0.48, 0.18), (0.52, 0.36), (0.44, 0.52), (0.6, 0.74), (0.3, 0.6),
            (0.26, 0.8), (0.22, 1.0), (-0.06, 0.76), (-0.2, 0.62), (-0.5, 0.8), (-0.44, 0.5), (-0.52, 0.3),
            (-0.46, 0.14), (-0.28, 0.03)]
    return [Vector(base) + up * (h * H) + side * (w * 2 * W) for w, h in prof]


def ring_tube(part, c, axis, R, r, n=18, res=0):
    """Anneau (tube fermé) de rayon R autour de axis."""
    u, v = basis(axis)
    pts = [Vector(c) + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * R
           for k in range(n + 1)]
    add(part, tube("Ring", pts, [r] * (n + 1), bevel_res=res, poly=True))


def surface_band(part, ell, dirs, r, lift=0.0, closed=False):
    """Bande d'or (tube) qui épouse un ellipsoïde le long d'une liste de directions."""
    pts = [ell.point(d, lift)[0] for d in dirs]
    if closed:
        pts.append(pts[0])
    return add(part, tube("Band", pts, [r] * len(pts), bevel_res=1, res_u=3))


# ---------------------------------------------------------------- corps (rond, bébé)
body = Ell((0, -0.02, 0.6), (0.43, 0.6, 0.41))
chest = Ell((0, 0.3, 0.68), (0.4, 0.38, 0.41))
add("Body_Skin", body.mesh("Body", 30, 16))
add("Body_Skin", chest.mesh("Chest", 26, 14))

# ventre et poitrail : bandes perle qui se chevauchent
bands = [(-150, -122), (-118, -92), (-88, -62), (-58, -32), (-28, -4)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=6, nb=3,
                                lift=0.012, thick=0.03, dome=0.012))

# grandes écailles-gemmes en losange sur chaque flanc, qui se chevauchent comme des écailles :
# une rangée haute de quatre (rubis, ambre, émeraude, saphir de l'avant vers l'arrière) et une rangée
# basse de trois plus petites, décalée d'un demi-pas. Elles décomposent la lumière en arc-en-ciel.
FLANK = [(56, 30, "Ruby", 0.95), (80, 33, "Topaz", 1.05), (104, 33, "Emerald", 1.05), (128, 29, "Sapphire", 0.92),
         (68, 7, "Topaz", 0.78), (92, 10, "Emerald", 0.84), (116, 8, "Sapphire", 0.78)]
for side in (-1, 1):
    for az, el, mat, k in FLANK:
        e = chest if az < 55 else body
        p, n = e.point(sph(side * az, el), 0.01)
        back = (BACK - n * BACK.dot(n)).normalized()      # pointe du losange vers l'arrière
        down = n.cross(back) * side                          # (orientation sans importance : losange symétrique)
        L, Wd = 0.14 * k, 0.088 * k
        outline = [p + back * L, p + down * Wd + back * 0.1 * L, p - back * L * 0.8, p - down * Wd + back * 0.1 * L]
        # contour densifié (8 points) pour que la taille en brillant ait plus de facettes
        dense = []
        for a, b in zip(outline, outline[1:] + outline[:1]):
            dense += [a, a.lerp(b, 0.5)]
        facet_plate("Body_" + mat, dense, n, t=0.012, lr=0.026, lc=0.04, ring=0.55, center=p + back * 0.05 * L)

# crête de cristaux sur l'échine : arc-en-ciel de la nuque (rubis) au bas du dos (saphir)
SPINE = [(50, "Topaz", 0.24), (72, "Topaz", 0.27), (95, "Emerald", 0.28), (118, "Emerald", 0.25),
         (140, "Sapphire", 0.21), (160, "Sapphire", 0.16)]
for k, (t, mat, h) in enumerate(SPINE):
    p, n = body.point(sphx(0, t), 0.0)
    d = (n + BACK * 0.55).normalized()
    shard("Body_" + mat, p - n * 0.04, d, h, 0.055, sides=6, ydir=BACK)
    for side in (-1, 1):   # deux éclats plus petits de part et d'autre
        shard("Body_" + mat, p - n * 0.03 + X(side, (0.055, -0.03, 0)), (d + X(side, (0.6, 0, -0.1))).normalized(),
              h * 0.55, 0.034, sides=6, ydir=BACK, spin=0.5)

# ---------------------------------------------------------------- cou (court), torque d'or et pendentif
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.55, 0.98)), Vector((0, 0.64, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.23, 0.21, 0.19], bevel_res=3, res_u=5))
neck = Ell((0, 0.56, 0.97), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10)):   # gorge perle
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=6, nb=2,
                                lift=0.008, thick=0.025))
for k, (t, h) in enumerate(((110, 0.16), (138, 0.2))):   # crête rubis sur la nuque
    p, n = neck.point(sphx(0, t), 0.0)
    d = (n + BACK * 0.5).normalized()
    shard("Body_Ruby", p - n * 0.03, d, h, 0.048, sides=6, ydir=BACK)
# torque d'or à la base du cou
ncol = (neck_pts[1] - neck_pts[0]).normalized()
cc = neck_pts[0].lerp(neck_pts[1], 0.55)
ring_tube("Body_Gold", cc, ncol, 0.235, 0.032, n=24, res=1)
u_, v_ = basis(ncol)
front = (FWD - ncol * FWD.dot(ncol)).normalized()
for k in range(10):   # perles d'or autour du torque
    a = 2 * math.pi * (k + 0.5) / 10
    dd = (u_ * math.cos(a) + v_ * math.sin(a))
    if dd.dot(front) > 0.6:
        continue
    add("Body_Gold", ellipsoid("Bead", cc + dd * 0.262, (0.02,) * 3, 8, 5))
# Terre : topaze taillée en pendentif, dans un chaton d'or
pc = cc + front * 0.27 + Vector((0, 0.03, -0.1))
gn = (front + Vector((0, 0, -0.15))).normalized()
add("Body_Gold", tube("Bail", [cc + front * 0.25, pc + UP * 0.07], [0.022, 0.02], bevel_res=1))
facet_plate("Body_Gold", polygon(pc - gn * 0.006, gn, 0.072, 0.088, 8, spin=math.pi / 8, up=UP), gn,
            t=0.012, lr=0.004, lc=0.006)
facet_plate("Body_Topaz", polygon(pc + gn * 0.012, gn, 0.056, 0.07, 8, spin=math.pi / 8, up=UP), gn,
            t=0.01, lr=0.022, lc=0.035, ring=0.6)
# Nature : deux feuilles d'émeraude de part et d'autre de la topaze
for side in (-1, 1):
    b = pc + X(side, (0.06, 0.0, 0.035))
    tipd = X(side, (1.0, 0.25, 0.55))
    sd = tipd.cross(gn).normalized()
    facet_plate("Body_Emerald", leaf_outline(b, tipd, sd, 0.13, 0.042), gn, t=0.008, lr=0.012, lc=0.018,
                ring=0.5)

# ---------------------------------------------------------------- tête (grosse : bébé)
skull = Ell((0, 0.8, 1.36), (0.37, 0.35, 0.32))
snout = Ell((0, 1.08, 1.24), (0.24, 0.24, 0.15))
jaw = Ell((0, 1.0, 1.13), (0.205, 0.22, 0.1))
add("Head_Skin", skull.mesh("Skull", 30, 18))
add("Head_Skin", snout.mesh("Snout", 24, 14))
add("Head_Belly", jaw.mesh("Jaw", 18, 10))
rig["Head"] = Vector((0, 0.62, 1.12))

# diadème d'or : bandeau sur le front, d'une tempe à l'autre
def band_el(a):
    """Hauteur du diadème : pointe vers le bas au milieu du front (V), remonte puis redescend aux tempes."""
    return 33 + 9 * min(1.0, abs(a) / 22) - 17 * (abs(a) / 70) ** 2


band_dirs = [sph(a, band_el(a)) for a in range(-70, 71, 7)]
surface_band("Head_Gold", skull, band_dirs, 0.022, lift=0.006)
for a in (-50, -25, 25, 50):   # petites perles d'or sur le bandeau
    p, n = skull.point(sph(a, band_el(a)), 0.024)
    add("Head_Gold", ellipsoid("Stud", p, (0.018,) * 3, 8, 5))
# Feu : flamme de rubis taillée, sertie au centre du diadème
p, n = skull.point(sph(0, 31), 0.02)
fup = (UP - n * UP.dot(n)).normalized()
fside = n.cross(fup)
add("Head_Gold", ellipsoid("FlameSeat", p - fup * 0.03, (0.03,) * 3, 10, 6))   # perle d'or au pied de la flamme
facet_plate("Head_Ruby", flame_outline(p - fup * 0.02 + n * 0.01, fup, fside, 0.32, 0.062), n, t=0.012,
            lr=0.012, lc=0.022, ring=0.6, center=p + fup * 0.07 + n * 0.01)

# couronne de cinq cristaux en arc-en-ciel derrière le diadème (prisme au centre, le plus grand)
CROWN = [(-44, 56, "Ruby", 0.16), (-22, 63, "Topaz", 0.22), (0, 67, "Prism", 0.33),
         (22, 63, "Emerald", 0.22), (44, 56, "Sapphire", 0.16)]
for a, el, mat, h in CROWN:
    p, n = skull.point(sph(a, el), 0.0)
    d = (n + BACK * 0.25 + Vector((math.sin(math.radians(a)) * 0.25, 0, 0.35))).normalized()
    shard("Head_" + mat, p - n * 0.04, d, h, 0.05 if mat != "Prism" else 0.062, sides=6, ydir=FWD,
          spin=math.pi / 6)
    if mat != "Prism":   # un petit éclat jumeau à la base, pour un vrai bouquet de cristaux
        shard("Head_" + mat, p - n * 0.03 + BACK * 0.04, (d + BACK * 0.6).normalized(), h * 0.5, 0.03,
              sides=5, ydir=FWD)
# deux éclats prismatiques jumeaux de part et d'autre du grand cristal central
for side in (-1, 1):
    p, n = skull.point(sph(side * 9, 70), 0.0)
    shard("Head_Prism", p - n * 0.03, (n + BACK * 0.35 + X(side, (0.3, 0, 0.3))).normalized(), 0.15, 0.036,
          sides=6, ydir=FWD)

for side in (-1, 1):
    add("Head_Skin", ell_patch("BrowRidge", skull, sph, side * 22, side * 52, 30, 39, na=6, nb=2,
                               lift=0.008, thick=0.032, dome=0.014))
    # grands yeux turquoise, grosse pupille ronde, deux reflets
    p, n = skull.point(sph(side * 35, 11))
    q = n.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - n * 0.02, (0.115, 0.135, 0.075), 18, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + n * 0.036, (0.066, 0.084, 0.03), 12, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + n * 0.058 + Vector((side * 0.012, 0.0, 0.042)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + n * 0.06 + Vector((-side * 0.022, 0.0, -0.03)), (0.012,) * 3, 8, 5))
    # Eau : oreilles-nageoires en saphir taillé (éventail à trois rayons, bord creusé)
    root, nr = skull.point(sph(side * 100, 16), -0.03)
    lead = X(side, (0.45, -0.25, 0.85))
    back_ = X(side, (0.55, -0.85, 0.1))
    chain, tips = fan_fin(root, lead, back_, (0, 45, 90), (0.25, 0.3, 0.22), dip=0.3, n=3)
    fn = (Vector(lead).cross(Vector(back_))).normalized()
    facet_plate("Head_Sapphire", [root] + chain, fn, t=0.01, lr=0.014, lc=0.02, ring=0.5,
                center=root + (sum(tips, Vector()) / 3 - root) * 0.45)
    for tp in tips:   # rayons d'or de la nageoire
        add("Head_Gold", tube("FinRay", [root, root.lerp(tp, 0.92)], [0.014, 0.007], bevel_res=0, poly=True))
    # joues rebondies, une petite écaille-gemme sur chacune
    p, n = skull.point(sph(side * 56, -22), -0.06)
    cheek = Ell(p, (0.115, 0.115, 0.095))
    add("Head_Skin", cheek.mesh("Cheek", 12, 8))
    scale_tile("Head_Prism", cheek, sph(side * 64, 16), 0.03, lift=0.004)
    # narines
    p, n = snout.point(sph(side * 24, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - n * 0.004, (0.022, 0.016, 0.01), 8, 5, n.to_track_quat("Z", "Y")))
# petit sourire
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -24 + 9 * (abs(a) / 32) ** 2), 0.002)[0]
                                 for a in range(-32, 33, 8)], [0.009] * 9, bevel_res=1, res_u=1))

# Nature : petite fleur de cristal derrière l'oreille droite (pétales rubis, cœur ambre, feuilles émeraude)
fc, fnrm = skull.point(sph(72, 40), 0.01)
fnrm = (fnrm + Vector((0.2, 0.25, 0.2))).normalized()
fu, fv = basis(fnrm)
for k in range(5):
    a = 2 * math.pi * k / 5 + 0.3
    dd = fu * math.cos(a) + fv * math.sin(a)
    sd = fnrm.cross(dd)
    facet_plate("Head_Ruby", leaf_outline(fc + dd * 0.012, dd + fnrm * 0.18, sd, 0.085, 0.036, n=5), fnrm,
                t=0.007, lr=0.008, lc=0.012, ring=0.5)
add("Head_Topaz", gem("FlowerHeart", fc + fnrm * 0.012, fnrm, fu, [(-0.01, 0), (0.0, 0.026), (0.024, 0)],
                      sides=6))
for a in (2.3, 3.9):
    dd = fu * math.cos(a) + fv * math.sin(a)
    sd = fnrm.cross(dd)
    facet_plate("Head_Emerald", leaf_outline(fc + dd * 0.02 - fnrm * 0.01, dd, sd, 0.13, 0.04), fnrm,
                t=0.007, lr=0.01, lc=0.015, ring=0.5)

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
        add(g + "_Gold", cone("Claw", b + d * 0.03, d, 0.075, 0.028, verts=8, smooth=True))
    # bracelet d'or à la cheville, serti d'un petit losange d'or
    ac = Vector((side * 0.38, y + 0.04, 0.2))
    ring_tube(g + "_Gold", ac, Vector((0, 0.15, 1)), 0.122, 0.022, n=18, res=1)
    gp = ac + X(side, (0.0, 0.12, 0.0)) + Vector((0, 0.008, 0))
    add(g + "_Gold", gem("AnkleGem", gp, FWD, UP, [(-0.01, 0), (0.0, 0.03), (0.025, 0)], sides=4))

# ---------------------------------------------------------------- ailes de vitrail en cristal
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.24, 0.16, 0.94)), X(side, (0.62, 0.1, 1.34))
    F = [X(side, (0.98, 0.1, 1.72)), X(side, (1.24, -0.24, 1.48)), X(side, (1.2, -0.56, 1.14)),
         X(side, (0.92, -0.72, 0.92))]
    R = X(side, (0.3, -0.36, 0.92))
    rig[g] = S
    # bras d'or (cadre du vitrail), bague perlée à l'épaule
    add(g + "_Gold", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.04, 0.05)), W], [0.064, 0.054, 0.044], bevel_res=2))
    ring_tube(g + "_Gold", S.lerp(W, 0.22), W - S, 0.07, 0.016, n=16, res=1)
    add(g + "_Gold", ellipsoid("Wrist", W, (0.06,) * 3, 12, 8))
    n = (F[0] - W).cross(F[3] - W).normalized()
    if n.z < 0:
        n = -n
    for f in F:   # doigts d'or (rayons du vitrail) et griffes
        add(g + "_Gold", tube("Finger", [W, (W + f) / 2 + n * 0.02, f], [0.032, 0.024, 0.013], bevel_res=1))
        d = (f - W).normalized()
        add(g + "_Gold", cone("FingerClaw", f - d * 0.01, d, 0.08, 0.02, verts=8, smooth=True))
    add(g + "_Gold", cone("Thumb", W, X(side, (0.2, 0.7, 0.6)), 0.11, 0.03, verts=8, smooth=True))

    def edge(a, b, k):
        """Bord taillé entre deux bouts de doigts : deux pans droits qui se rejoignent en une pointe
        bombée vers l'extérieur (k > 0), comme la tranche d'une gemme ; k < 0 creuse le bord."""
        m = (a + b) / 2 + ((a + b) / 2 - W) * k
        return [a.lerp(m, 0.5), m, m.lerp(b, 0.5)]

    # quatre panneaux : rubis, ambre, émeraude, saphir de l'avant vers l'arrière
    tips = F + [R]
    SPLIT = 0.5
    for k, mat in enumerate(RAINBOW):
        a, b = tips[k], tips[k + 1]
        dip = (0.1, 0.1, 0.08, -0.06)[k]
        outline = [W, W.lerp(a, 0.5), a] + edge(a, b, dip) + [b, W.lerp(b, 0.5)]
        if k == 3:   # le dernier panneau rejoint l'épaule le long du flanc
            outline = [W, W.lerp(a, 0.5), a] + edge(a, b, dip) + [b, S.lerp(b, 0.3), S]
        # baguette d'or en travers du panneau, à SPLIT de la longueur des doigts
        ia, ib = W.lerp(a, SPLIT), W.lerp(b, SPLIT)
        if k == 3:
            ib = S.lerp(b, SPLIT)
        im = (ia + ib) / 2 + ((ia + ib) / 2 - W) * 0.06
        add(g + "_Gold", tube("Lead", [ia, im, ib], [0.017] * 3, bevel_res=1, poly=True))
        inner = [W, ia, im, ib] + ([S] if k == 3 else [])
        outer_ = [ia, W.lerp(a, (1 + SPLIT) / 2), a] + edge(a, b, dip) + [b, (b + ib) / 2, ib, im]
        facet_plate(g + "_" + mat, inner, n, t=0.01, lr=0.022, lc=0.036, ring=0.5, shrink=0.95)
        facet_plate(g + "_" + mat, outer_, n, t=0.011, lr=0.028, lc=0.04, ring=0.5, shrink=0.96)

# ---------------------------------------------------------------- queue (deux segments) et grand prisme
T1 = [(0, -0.48, 0.62), (0, -0.76, 0.52), (0, -0.98, 0.43), (0.03, -1.2, 0.4)]
T2 = [(0.02, -1.14, 0.41), (0.1, -1.46, 0.36), (0.2, -1.7, 0.44), (0.24, -1.8, 0.62)]
R1, R2 = (0.25, 0.165), (0.165, 0.075)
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

# la crête continue en violet prismatique sur la queue
for k, s in enumerate((0.12, 0.45, 0.8)):
    p, d, sd = tail_frame(T1, s)
    r = tail_r(R1, s)
    h = 0.19 - 0.035 * k
    shard("Tail1_Prism", p + UP * (r - 0.035), (UP - d * 0.55).normalized(), h, 0.045 - 0.005 * k, ydir=-d)
    for side in (-1, 1):
        shard("Tail1_Prism", p + UP * (r - 0.04) + sd * side * 0.04, (UP - d * 0.5 + sd * side * 0.6).normalized(),
              h * 0.5, 0.026, ydir=-d)
for s in (0.25,):
    p, d, sd = tail_frame(T2, s)
    shard("Tail2_Prism", p + UP * (tail_r(R2, s) - 0.03), (UP - d * 0.55).normalized(), 0.1, 0.03, ydir=-d)

# bout de queue : coupe d'or à griffes, grand prisme triangulaire (double pointe) qui « décompose la
# lumière » : quatre éclats rubis, ambre, émeraude et saphir jaillissent en gerbe à son pied
tip, tdir, tside = tail_frame(T2, 1.0)
pax = (tdir * 0.3 + UP).normalized()           # axe du prisme : dressé, penché vers l'arrière
add("Tail2_Gold", gem("Cup", tip - pax * 0.03, pax, tside,
                      [(-0.04, 0.0), (-0.03, 0.08), (0.05, 0.12), (0.08, 0.105)], sides=9))
pu, pv = basis(pax)
for k in range(3):   # trois griffes d'or qui tiennent les arêtes du prisme
    a = 2 * math.pi * k / 3 + math.pi / 2
    dd = pu * math.cos(a) + pv * math.sin(a)
    b = tip + pax * 0.06 + dd * 0.1
    add("Tail2_Gold", tube("Prong", [b, b + pax * 0.09 + dd * 0.025, b + pax * 0.17 + dd * 0.004],
                           [0.02, 0.015, 0.008], bevel_res=1))
pc_ = tip + pax * 0.26
add("Tail2_Prism", gem("Prism", pc_, pax, pu,
                       [(-0.22, 0), (-0.12, 0.1), (0.2, 0.115), (0.4, 0)], sides=3, spin=math.pi / 2))
rig["TailTip"] = pc_ + pax * 0.06
# gerbe arc-en-ciel : un éclat de chaque couleur, entre les griffes et vers l'arrière
for k, mat in enumerate(RAINBOW):
    a = math.radians(-115 + 77 * k)
    dd = (pu * math.cos(a) + pv * math.sin(a))
    dd = (dd - pax * dd.dot(pax)).normalized()
    shard("Tail2_" + mat, tip + pax * 0.06 + dd * 0.09, (pax * 0.6 + dd).normalized(), 0.25 - 0.03 * (k % 2),
          0.04, sides=6)

parts = build_parts()
export("Prismora", parts, out, rig)
tot = 0
for o in sorted(parts, key=lambda o: o.name):
    t = sum(len(p.vertices) - 2 for p in o.data.polygons)
    tot += t
    print(f"[dragon]   {o.name:16s} {t}")
print(f"[dragon]   total {tot} triangles, {len(parts)} pièces")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"     # sinon les pièces en mode QUATERNION ne suivent pas rotation_euler
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Prismora", out, (0.05, -0.2, 0.85), [
    ("preview", (3.1, 3.5, 2.2)),
    ("side", (5.4, -0.2, 1.4)),
    ("back", (-3.1, -4.1, 2.8)),
])
dbg = os.environ.get("PRISMORA_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("pris", dbg, (0.0, 0.9, 1.4), [("head", (0.9, 2.7, 1.8))], size=480)
    render_previews("pris", dbg, (0.0, 0.9, 1.45), [("face", (0.0, 2.6, 1.7))], size=480)
    render_previews("pris", dbg, (0.0, 0.0, 1.0), [("top", (0.4, 0.6, 3.8))], size=480)
    render_previews("pris", dbg, (0.2, -1.75, 0.75), [("tail", (1.6, -2.4, 1.3))], size=480)
print("[dragon] Prismora ok")
