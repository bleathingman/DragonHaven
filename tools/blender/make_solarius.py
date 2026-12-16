# Dragon Haven : Solarius, dragon de lumière rare (design original, même finition que l'Emberwing).
# Bébé lumineux et noble : peau crème ivoire, écailles or pâle sur le ventre et le dos (la lumière
# dorée brille dans les joints, comme sur le Solstice Egg), grosse tête ronde, grands yeux azur.
# Signature : un halo solaire flottant derrière la tête (anneau de lumière + couronne de rayons),
# une crête de plumes dorées sur le crâne, des houppes de plumes en guise d'oreilles, un diadème
# d'or serti d'une topaze sur le front. Ailes emplumées (rémiges dorées aux tiges lumineuses,
# couvertures blanc nacré, bord d'attaque en petites écailles d'or). Collerette de plumes autour
# du cou, torque d'or et pendentif-soleil lumineux sur le poitrail, soleils lumineux sur les flancs,
# anneaux d'or et manchettes de plumes aux chevilles, griffes d'or. La queue se termine par un
# éventail de plumes en soleil levant autour d'un orbe de lumière.
# Cohérent avec le Solstice Egg (coque ivoire, lumière dorée, rayons d'or, halo, topazes).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Scale, Gold, Glow, Feather, Plume
#   Head  : Skin, Gold, Feather, Plume, Halo, Gem, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Gold, Plume
#   WingL / WingR : Skin, Gold, Feather, Plume, Glow
#   Tail1 : Skin, Scale, Feather, Gold          Tail2 : Skin, Feather, Glow
# Total : 44 pièces, environ 25 000 triangles (plus grosse pièce : Body_Scale, ~2 250).
# Articulations (Solarius_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Le halo est dans le groupe Head : il suit la tête.
# Usage : blender --background --factory-startup --python make_solarius.py -- <dossier_sortie>
# Gros plans de contrôle facultatifs : variable d'environnement SOL_DEBUG=<dossier>.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()

# couleurs d'aperçu (Roblox recolore) : reprises du Solstice Egg (ivoire, lumière dorée, or, topaze)
set_palette({
    "Skin": (0.8, 0.62, 0.36, 0),         # crème ivoire chaud
    "Scale": (0.95, 0.64, 0.2, 0),        # écailles or pâle
    "Gold": (0.85, 0.42, 0.04, 0),        # or (Foil dans Roblox)
    "Feather": (1.0, 0.46, 0.03, 0),      # plumes dorées
    "Plume": (1.0, 0.94, 0.82, 0),        # plumes blanc nacré
    "Glow": (1.0, 0.55, 0.08, 1.2),       # lumière dorée (Neon)
    "Halo": (1.0, 0.68, 0.18, 1.1),       # halo (Neon)
    "Gem": (1.0, 0.6, 0.1, 0.5),          # topaze
    "Eye": (0.15, 0.6, 1.0, 0.6),         # azur
    "Pupil": (0.01, 0.01, 0.03, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
# un peu de reflet métallique sur l'or (aperçu seulement)
PALETTE["Gold"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.55
PALETTE["Gold"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.28

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Solarius
class Feather:
    """Plume posée à base, qui pousse vers axis. Le plat de la plume est perpendiculaire à normal ;
    les bords se relèvent vers normal (fold) et la pointe s'enroule vers lui (curl, négatif = vers
    le bas). Profil : tige fine à la base, bout arrondi (shape = exposants base / pointe).
    point(t, s, lift) : point de la plume (t = 0 base -> 1 bout, s = -1..1 d'un bord à l'autre)."""

    def __init__(self, name, base, axis, normal, L, W, fold=0.15, curl=-0.06, thick=0.022,
                 nl=8, nw=1, shape=(0.55, 0.32)):
        self.base, self.L, self.W, self.fold, self.curl, self.shape = Vector(base), L, W, fold, curl, shape
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        a, b = shape
        tm = a / (a + b)
        self.norm = tm ** a * (1 - tm) ** b
        # rangées plus serrées vers le bout pour bien l'arrondir
        ts = [1 - (1 - i / nl) ** 1.35 for i in range(nl + 1)]
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(t, j / nw)) for j in range(-nw, nw + 1)] for t in ts]
        for i in range(len(ts) - 1):
            for j in range(2 * nw):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=60)

    def width(self, t):
        a, b = self.shape
        return max(self.W * (t ** a * (1 - t) ** b) / self.norm, 0.005)

    def point(self, t, s, lift=0.0):
        w = self.width(t)
        return (self.base + self.axis * (t * self.L) + self.n * (self.curl * self.L * t * t)
                + self.side * (s * w) + self.n * (self.fold * abs(s) ** 1.5 * w + lift))


def feather(part, glow, *args, rib=0.012, **kw):
    """Plume ajoutée à part ; si glow est donné, tige (rachis) lumineuse qui dépasse des deux faces."""
    f = Feather(*args, **kw)
    add(part, f.obj)
    if glow:
        ts = (0.0, 0.3, 0.6, 0.86)
        add(glow, tube("Rachis", [f.point(t, 0) for t in ts], [rib, rib * 0.85, rib * 0.65, rib * 0.35],
                       bevel_res=0, res_u=2))
    return f


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def ring(name, c, axis, R, r, seg=32, minor=8):
    """Anneau (tore) centré en c, autour de l'axe axis (bracelets, torque, halo)."""
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=seg, minor_segments=minor)
    o = bpy.context.active_object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(axis).normalized().to_track_quat("Z", "Y")
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    return o


def gem(name, c, nrm, r, flat=0.55):
    """Gemme taillée (icosphère aplatie, facettes nettes) posée sur nrm."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
    o = bpy.context.active_object
    o.name = name
    o.scale = (r, r * 1.25, r * flat)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(nrm).normalized().to_track_quat("Z", "Y")
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def ray(name, c, out_dir_, nrm, L, W, thick=0.03, bevel=0.0):
    """Rayon de soleil plat en losange allongé (couronne du halo)."""
    o_ = Vector(out_dir_).normalized()
    sd = o_.cross(Vector(nrm)).normalized()
    bm = bmesh.new()
    pts = [c - o_ * 0.02, c + o_ * (L * 0.22) - sd * W / 2, c + o_ * L, c + o_ * (L * 0.22) + sd * W / 2]
    vs = [bm.verts.new(p) for p in pts]
    bm.faces.new(vs)
    return solid_mesh(name, bm, thick, bevel=bevel, offset=0.0, smooth_deg=30)


def sun_mark(part, ell, d0, r=0.07, n_rays=8, spin=0.0):
    """Soleil lumineux sur la peau : disque aplati + rayons tracés à la surface."""
    p, nrm = ell.point(d0, 0.003)
    add(part, ellipsoid("SunDisk", p, (r * 0.55, r * 0.55, 0.014), 12, 6, frame(nrm, (0, 0, 1))))
    ref = Vector((0, 0, 1)) if abs(nrm.z) < 0.9 else Vector((0, 1, 0))
    u = (ref - nrm * ref.dot(nrm)).normalized()
    v = nrm.cross(u)
    d0 = Vector(d0).normalized()
    for k in range(n_rays):
        a = spin + 2 * math.pi * k / n_rays
        t = u * math.cos(a) + v * math.sin(a)
        L = r * (1.45 if k % 2 == 0 else 1.1)
        q0 = p + t * r * 0.72
        q1 = p + t * L
        # projette les deux points sur l'ellipsoïde (directions depuis le centre)
        a0 = (q0 - ell.c).normalized()
        a1 = (q1 - ell.c).normalized()
        add(part, crack("SunRay", ell, [a0, a1], radius=0.011 if k % 2 == 0 else 0.009))


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s ** 0.9


def tail_frame(T, s):
    """Point de l'axe, direction (vers le bout) et côté (+X local) de la queue."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, d.cross(UP).normalized()


# ---------------------------------------------------------------- corps (bébé, un peu plus haut sur pattes)
body = Ell((0, -0.02, 0.64), (0.4, 0.58, 0.39))
chest = Ell((0, 0.3, 0.72), (0.37, 0.36, 0.4))
add("Body_Skin", body.mesh("Body", 22, 12))
add("Body_Skin", chest.mesh("Chest", 20, 12))

# ventre et poitrail : bandes d'écailles or pâle ; la lumière dorée brille dans les joints
bands = [(-150, -124), (-120, -95), (-91, -66), (-62, -37), (-33, -8)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Scale", ell_patch(f"Belly{k}", e, sphx, -36, 36, t0, t1, na=5, nb=3,
                                lift=0.014, thick=0.03, dome=0.014))
add("Body_Glow", ell_patch("BellyGlow", body, sphx, -33, 33, -152, -60, na=4, nb=6, bevel=0.0,
                           lift=0.004, thick=0.012, dome=0.0))
add("Body_Glow", ell_patch("ChestGlow", chest, sphx, -33, 33, -64, -5, na=4, nb=4, bevel=0.0,
                           lift=0.004, thick=0.012, dome=0.0))

# dos : rangée d'écailles or pâle, de la nuque à la queue
for k, t in enumerate(range(32, 166, 22)):
    add("Body_Scale", ell_patch(f"Back{k}", body, sphx, -24, 24, t, t + 23, na=4, nb=2,
                                lift=0.01 + 0.002 * k, thick=0.032, dome=0.02))

# soleils lumineux sur les flancs et petites pastilles dorées
for side in (-1, 1):
    sun_mark("Body_Glow", body, sph(side * 108, 14), r=0.085, spin=0.2)
    for az, el, r in ((132, 36, 0.026), (140, 16, 0.02), (82, 34, 0.02)):
        p, nrm = body.point(sph(side * az, el), 0.003)
        add("Body_Glow", ellipsoid("Dot", p, (r, r, 0.012), 8, 4, frame(nrm, (0, 0, 1))))

# épaulières d'or d'où sortent les ailes
for side in (-1, 1):
    add("Body_Gold", ell_patch("Pauldron", chest, sph, side * 38, side * 78, 34, 62, na=5, nb=4,
                               lift=0.01, thick=0.03, dome=0.02))

# crête dorsale : plumes dorées couchées vers l'arrière, en quinconce
for k, y in enumerate((0.12, -0.06, -0.24, -0.42)):
    side = 1 if k % 2 else -1
    p, nrm = body.point(sphx(0, 90 - math.degrees(math.asin(max(-1, min(1, (y - body.c.y) / body.r.y))))), -0.03)
    L = 0.26 - 0.03 * k
    feather("Body_Feather", None, "Crest", p, UP * 0.75 + BACK + Vector((side * 0.08, 0, 0)), (side, 0, 0),
            L, 0.075, fold=0.12, curl=-0.04, thick=0.024, nl=6, nw=1)

# ---------------------------------------------------------------- cou (un peu plus long : port noble)
neck_pts = [Vector((0, 0.42, 0.86)), Vector((0, 0.55, 1.06)), Vector((0, 0.63, 1.24))]
add("Body_Skin", tube("Neck", neck_pts, [0.23, 0.2, 0.18], bevel_res=3, res_u=5))
neck = Ell((0, 0.54, 1.05), (0.2, 0.2, 0.25))
for k, t in enumerate((-35, -10, 15)):   # gorge en écailles or pâle
    add("Body_Scale", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=5, nb=2,
                                lift=0.008, thick=0.026))

# torque d'or à la base du cou et pendentif-soleil lumineux sur le poitrail
ncol = neck_pts[0].lerp(neck_pts[1], 0.35)
add("Body_Gold", ring("Torc", ncol + Vector((0, -0.01, -0.02)), (neck_pts[1] - neck_pts[0]), 0.225, 0.03, 24, 6))
pp, pn = chest.point(sphx(0, 22), 0.02)
add("Body_Gold", ellipsoid("PendantSetting", pp, (0.075, 0.09, 0.025), 14, 6, frame(pn, (0, 0, 1))))
add("Body_Glow", gem("PendantSun", pp + pn * 0.025, pn, 0.05, 0.5))
for k in range(8):   # petits rayons d'or autour du pendentif
    a = 2 * math.pi * k / 8
    ref = Vector((1, 0, 0))
    u = (ref - pn * ref.dot(pn)).normalized()
    v = pn.cross(u)
    t = u * math.cos(a) + v * math.sin(a)
    add("Body_Gold", cone("PendantRay", pp + t * 0.07, t, 0.05 if k % 2 == 0 else 0.035, 0.018, verts=4))

# collerette de plumes autour du cou : blanc nacré dessous, dorées par-dessus (côtés et nuque)
for row, (mat, el, L, W, n_f) in enumerate((("Plume", -12, 0.3, 0.085, 9), ("Feather", 8, 0.22, 0.075, 8))):
    for k in range(n_f):
        az = 62 + (360 - 124) * (k + 0.5 * row) / (n_f - 1 + 0.5 * row)
        rad = Vector((math.sin(math.radians(az)), math.cos(math.radians(az)), 0))
        p, nrm = neck.point(sph(az, el), -0.04)
        ax = rad * 0.75 + BACK * 0.55 - UP * 0.35
        feather("Body_" + mat, None, "Ruff", p, ax, -rad + UP * 0.4, L, W, fold=0.18, curl=0.1,
                thick=0.022, nl=6, nw=1)

# ---------------------------------------------------------------- tête (grosse, ronde)
skull = Ell((0, 0.78, 1.46), (0.34, 0.32, 0.3))
snout = Ell((0, 1.05, 1.37), (0.22, 0.24, 0.15))
jaw = Ell((0, 0.98, 1.27), (0.19, 0.21, 0.1))
add("Head_Skin", skull.mesh("Skull", 22, 12))
add("Head_Skin", snout.mesh("Snout", 20, 10))
add("Head_Skin", jaw.mesh("Jaw", 16, 8))
rig["Head"] = Vector((0, 0.62, 1.24))

# diadème d'or sur le front, topaze au centre
add("Head_Gold", ell_patch("Diadem", skull, sph, -46, 46, 40, 47, na=12, nb=1, lift=0.006, thick=0.026, dome=0.006))
gp, gn = skull.point(sph(0, 38), 0.006)
add("Head_Gold", ellipsoid("GemSetting", gp + gn * 0.006, (0.065, 0.08, 0.022), 14, 6, frame(gn, (0, 0, 1))))
add("Head_Gem", gem("Topaz", gp + gn * 0.028, gn, 0.045, 0.6))
for side in (-1, 1):   # deux pointes d'or de part et d'autre de la gemme
    b, n = skull.point(sph(side * 16, 46), 0.0)
    add("Head_Gold", cone("DiademSpike", b, (n + UP * 0.6 + X(side, (0.3, 0, 0))), 0.09, 0.03, verts=4))

# crête de plumes dorées sur le crâne (au milieu), plumes blanches de chaque côté
for k, (el, ax, L) in enumerate(((62, (0, -0.35, 1), 0.34), (78, (0, -0.75, 0.75), 0.38), (96, (0, -1, 0.45), 0.3))):
    p, _ = skull.point(sphx(0, el), -0.03)
    feather("Head_Feather", None, "CrestFeather", p, ax, (1, 0, 0), L, 0.08, fold=0.1, curl=-0.06,
            thick=0.026, nl=8, nw=1)
for side in (-1, 1):
    p, _ = skull.point(sph(side * 18, 72), -0.03)
    feather("Head_Plume", None, "CrestPlume", p, X(side, (0.35, -0.6, 0.8)), X(side, (1, 0, 0.2)), 0.26, 0.065,
            fold=0.12, curl=-0.06, thick=0.022, nl=7, nw=1)

for side in (-1, 1):
    # arcades sourcilières d'or (petit trait noble au-dessus des yeux)
    add("Head_Gold", ell_patch("Brow", skull, sph, side * 18, side * 52, 30, 36, na=8, nb=1,
                               lift=0.008, thick=0.03, dome=0.01))
    # grands yeux azur, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 36, 12))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.11, 0.125, 0.072), 14, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.062, 0.074, 0.03), 12, 6, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.025,) * 3, 8, 5))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # houppes de plumes en guise d'oreilles, déployées vers l'arrière
    root, _ = skull.point(sph(side * 102, 22), -0.05)
    for k, (ax, L, mat) in enumerate(((X(side, (0.55, -0.7, 0.5)), 0.32, "Feather"),
                                      (X(side, (0.7, -0.75, 0.12)), 0.3, "Plume"),
                                      (X(side, (0.55, -0.8, -0.25)), 0.22, "Feather"))):
        feather("Head_" + mat, None, "EarTuft", root + X(side, (0.006 * k, 0, 0)), ax, X(side, (1, 0.2, 0)), L, 0.07,
                fold=0.18, curl=0.05, thick=0.022, nl=7, nw=1)
    # joues rebondies
    p, nrm = skull.point(sph(side * 58, -22), -0.06)
    add("Head_Skin", ellipsoid("Cheek", p, (0.11, 0.11, 0.09), 10, 6))
    # narines
    p, nrm = snout.point(sph(side * 24, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.022, 0.016, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# petit sourire
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -22 + 9 * (abs(a) / 32) ** 2), 0.002)[0]
                                 for a in range(-32, 33, 8)], [0.009] * 9, bevel_res=1, res_u=1))

# halo solaire flottant derrière la tête : anneau de lumière + couronne de rayons (haut penché en arrière)
alpha = math.radians(110)
e1 = Vector((1, 0, 0))
e2 = Vector((0, math.cos(alpha), math.sin(alpha)))     # direction « haut » du halo
hn = e1.cross(e2)                                      # normale du halo
HC, HR = Vector((0, 0.44, 1.7)), 0.42
add("Head_Halo", ring("HaloRing", HC, hn, HR, 0.032, 36, 6))
add("Head_Halo", ring("HaloInner", HC, hn, HR * 0.8, 0.012, 32, 4))
for k in range(17):
    ph = math.radians(-30 + 15 * k)
    o_ = e1 * math.cos(ph) + e2 * math.sin(ph)
    long_ = k % 2 == 0
    add("Head_Halo", ray("HaloRay", HC + o_ * (HR + 0.03), o_, hn, 0.17 if long_ else 0.1, 0.07 if long_ else 0.05,
                         thick=0.026))

# ---------------------------------------------------------------- pattes (bébé, griffes d'or)
LEGS = {"FL": (-1, 0.28), "FR": (1, 0.28), "BL": (-1, -0.32), "BR": (1, -0.32)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.27, y, 0.56))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.06, -0.02 if back else 0.02, -0.07)),
                (0.16, 0.24, 0.24) if back else (0.14, 0.18, 0.2))
    add(g + "_Skin", thigh.mesh("Thigh", 14, 8))
    ankle = Vector((side * 0.34, y + 0.03, 0.12))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.13, 0.115, 0.1], bevel_res=2, res_u=4))
    foot = Ell((side * 0.34, y + 0.09, 0.075), (0.13, 0.17, 0.08))
    add(g + "_Skin", foot.mesh("Foot", 12, 6))
    for a in (-34, 0, 34):
        b, _ = foot.point(sph(a, 6), -0.014)
        add(g + "_Skin", ellipsoid("Toe", b, (0.045, 0.05, 0.042), 8, 4))
        d = sph(a * 0.8, -16)
        add(g + "_Gold", cone("Claw", b + d * 0.03, d, 0.08, 0.028, verts=8, smooth=True))
    # anneau d'or à la cheville et manchette de plumes blanches en dessous
    sdir = (thigh.c - ankle).normalized()
    ac = ankle + sdir * 0.13
    add(g + "_Gold", ring("Anklet", ac, sdir, 0.112, 0.026, 20, 6))
    for k in range(6):
        az = math.radians(360 * k / 6 + (25 if side > 0 else -25))
        rad = Vector((math.sin(az), math.cos(az), 0))
        base = ac - sdir * 0.01 + rad * 0.085
        front = rad.y > 0.6
        feather(g + "_Plume", None, "Cuff", base, rad * 0.7 - UP * 0.75, -rad, 0.12 if front else 0.15, 0.05,
                fold=0.2, curl=0.12, thick=0.02, nl=4, nw=1)

# ---------------------------------------------------------------- ailes emplumées (entrouvertes)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S = X(side, (0.24, 0.16, 0.98))
    rig[g] = S
    U = X(side, (0.74, -0.4, 0.54)).normalized()        # le long du bras (dehors, arrière et haut)
    V0 = Vector((0, -0.8, -0.6))                         # vers le bord de fuite : arrière et bas
    V = (V0 - U * V0.dot(U)).normalized()                # vers le bord de fuite (arrière)
    N = U.cross(V)
    if N.z < 0:
        N = -N
    B0, B1, B2 = S, S + U * 0.3 + N * 0.06, S + U * 0.6 - V * 0.02

    def bone(u):
        return (1 - u) ** 2 * B0 + 2 * (1 - u) * u * B1 + u * u * B2

    def fdir(th):
        t = math.radians(th)
        return U * math.cos(t) + V * math.sin(t)

    add(g + "_Skin", tube("Arm", bezier_pts(B0, B1, B2, 6), [0.065, 0.062, 0.058, 0.055, 0.05, 0.046, 0.044],
                          bevel_res=2, res_u=2))
    add(g + "_Gold", ellipsoid("WristCap", B2, (0.05,) * 3, 10, 6))
    add(g + "_Gold", ring("Bracer", bone(0.3), bone(0.35) - bone(0.25), 0.07, 0.02, 16, 4))
    add(g + "_Gold", cone("Alula", B2 + U * 0.03, U + N * 0.5 - V * 0.3, 0.12, 0.03, verts=8, smooth=True))
    # rémiges : primaires (bout de l'aile, tiges lumineuses) puis secondaires
    # longues primaires vers le bout (aile effilée), secondaires plus courtes vers l'arrière
    flight = [(1.0, 2, 0.6, 0.075), (0.96, 13, 0.64, 0.078), (0.9, 25, 0.62, 0.08), (0.82, 37, 0.56, 0.08),
              (0.72, 50, 0.5, 0.082), (0.6, 64, 0.43, 0.085), (0.47, 78, 0.39, 0.085), (0.34, 92, 0.35, 0.085),
              (0.21, 106, 0.31, 0.08), (0.09, 120, 0.26, 0.075)]
    for k, (u, th, L, W) in enumerate(flight):
        root = bone(u) + V * 0.02 + N * (0.005 * k - 0.01)
        feather(g + "_Feather", g + "_Glow" if k < 5 else None, "Remex", root, fdir(th) - N * 0.06, N, L, W,
                fold=0.1, curl=-0.05, thick=0.022, nl=7, nw=1, rib=0.0125, shape=(0.55, 0.42))
    # couvertures blanc nacré, plus courtes et plus rondes, par-dessus
    for k in range(7):
        s = k / 6
        u = 0.96 - 0.88 * s
        th = 30 + 88 * s
        feather(g + "_Plume", None, "Covert", bone(u) + V * 0.03 + N * 0.06, fdir(th) - N * 0.05, N,
                0.3 - 0.08 * s, 0.085, fold=0.12, curl=-0.06, thick=0.022, nl=5, nw=1, shape=(0.45, 0.45))
    # bord d'attaque : petites écailles d'or qui se chevauchent le long du bras et le recouvrent
    for k in range(7):
        u = 0.12 + 0.8 * k / 6
        feather(g + "_Gold", None, "Marginal", bone(u) + N * 0.04 - V * 0.03, fdir(38) + N * 0.15, N, 0.14, 0.06,
                fold=0.3, curl=-0.12, thick=0.018, nl=4, nw=1, shape=(0.45, 0.45))

# ---------------------------------------------------------------- queue (deux segments) et éventail solaire
T1 = [(0, -0.5, 0.62), (0, -0.82, 0.5), (0.0, -1.08, 0.42), (0.03, -1.26, 0.4)]
T2 = [(0.03, -1.2, 0.41), (0.08, -1.46, 0.38), (0.22, -1.66, 0.43), (0.32, -1.8, 0.58)]
R1, R2 = (0.25, 0.15), (0.15, 0.075)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])

for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    # crête de plumes dorées qui continue sur la queue
    for k, s in enumerate((0.2, 0.65) if g == "Tail1" else (0.3,)):
        p, d, _ = tail_frame(T, s)
        r = tail_r(R, s)
        side = 1 if (k + (g == "Tail2")) % 2 else -1
        L = (0.24 - 0.04 * k) if g == "Tail1" else 0.15
        feather(g + "_Feather", None, "TailCrest", p + UP * (r - 0.04), UP * 0.75 + d + Vector((side * 0.08, 0, 0)),
                (side, 0, 0), L, 0.07 if g == "Tail1" else 0.055, fold=0.12, curl=-0.04, thick=0.022, nl=7, nw=1)

# écailles or pâle sous la première partie de la queue, bague d'or près de la jonction
for s in (0.15, 0.45, 0.75):
    p, d, _ = tail_frame(T1, s)
    r = tail_r(R1, s)
    w = math.degrees(0.05 / r)
    o = ell_patch("TailScale", Ell(p, (r, r, r)), sphx, -50, 50, -90 - w, -90 + w, na=6, nb=1,
                  lift=0.008, thick=0.024, dome=0.008, bevel=0.006)
    rot = Vector((0, 1, 0)).rotation_difference(-d)
    for v in o.data.vertices:
        v.co = p + rot @ (v.co - p)
    add("Tail1_Scale", o)
p, d, _ = tail_frame(T1, 0.9)
add("Tail1_Gold", ring("TailBand", p, d, tail_r(R1, 0.9) + 0.01, 0.024, 16, 6))
p, d, _ = tail_frame(T1, 0.8)
add("Tail1_Gold", ring("TailBand2", p, d, tail_r(R1, 0.8) + 0.008, 0.014, 16, 4))

# éventail solaire au bout de la queue : plumes dorées en rayons, plumes blanches entre elles,
# orbe de lumière au centre
tip, d, sd = tail_frame(T2, 1.0)
e_up = (UP - d * UP.dot(d)).normalized()
fn_ = d.cross(e_up).normalized()                       # normale de l'éventail (côté)
for k, (ang, L) in enumerate(((-48, 0.34), (-20, 0.42), (8, 0.48), (36, 0.5), (64, 0.48), (92, 0.42), (120, 0.34))):
    a = math.radians(ang)
    ax = d * math.cos(a) + e_up * math.sin(a)
    feather("Tail2_Feather", "Tail2_Glow", "SunFan", tip + ax * 0.06, ax, fn_, L, 0.08, fold=0.08, curl=0.0,
            thick=0.022, nl=7, nw=1, rib=0.0125, shape=(0.5, 0.6))
# rayons de lumière fins entre les plumes (soleil levant)
for ang in (-34, -6, 22, 50, 78, 106):
    a = math.radians(ang)
    ax = d * math.cos(a) + e_up * math.sin(a)
    add("Tail2_Glow", ray("SunFanRay", tip + ax * 0.08, ax, fn_, 0.27, 0.05, thick=0.03))
add("Tail2_Skin", ellipsoid("TailKnob", tip, (0.075,) * 3, 10, 6))
add("Tail2_Glow", ellipsoid("SunOrb", tip + e_up * 0.02, (0.1, 0.1, 0.1), 14, 8))
add("Tail2_Feather", ring("SunOrbRing", tip + e_up * 0.02, fn_, 0.115, 0.018, 20, 4))

parts = build_parts()
export("Solarius", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"   # les pièces nées d'un objet orienté peuvent être en QUATERNION
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Solarius", out, (0.05, -0.25, 0.85), [
    ("preview", (3.1, 3.4, 2.1)),
    ("side", (5.6, -0.25, 1.4)),
    ("back", (-3.2, -4.3, 2.8)),
])
dbg = os.environ.get("SOL_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.8, 1.45), [("head", (1.1, 2.7, 1.8))], size=480)
    render_previews("dbg", dbg, (0.5, 0.0, 1.1), [("wing", (1.0, 1.8, 2.6))], size=480)
    render_previews("dbg", dbg, (0.3, -1.85, 0.7), [("tail", (1.8, -2.4, 1.3))], size=480)
print("[dragon] Solarius ok")
