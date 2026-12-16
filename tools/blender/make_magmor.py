# Dragon Haven : Magmor, dragon hybride Feu + Terre, rare (design original, même finition que l'Emberwing).
# « Its rocky hide is cracked with glowing magma. Slow, but almost impossible to knock over. »
# Né du croisement Emberwing x Stonehorn : la carrure massive du Stonehorn, le magma de l'Emberwing.
# Bébé très large et très bas (pattes écartées, centre de gravité au ras du sol : on ne le renverse pas).
# Peau brun rouille brûlée. Sa signature : une carapace de dalles HEXAGONALES de basalte (orgues
# basaltiques) posée sur une nappe de magma, qui brille dans tous les joints. Au milieu du dos, un petit
# volcan de basalte dont le cratère contient une mare de lave jaune, des coulées descendent sur ses flancs,
# suivi d'une rangée de colonnes de basalte jusqu'à la queue.
# Ventre en bandes de lave refroidie (ocre) séparées par du magma. Fissures de magma sur la peau
# (poitrail, flancs, cuisses, front), sourire de braise (héritage Emberwing).
# Grosse tête ronde, grands yeux or à pupille ronde, corne frontale en colonne hexagonale de basalte
# parcourue d'une veine de magma (héritage Stonehorn), deux petites cornes d'obsidienne recourbées
# (héritage Emberwing), joues et arcades en dalles de basalte cerclées de magma.
# Petites ailes trapues (moignons) : bras de basalte, membrane rouge sombre à veines de magma.
# Pattes en piliers, larges pieds aux griffes d'obsidienne, plaques hexagonales cerclées de magma.
# Queue courte et épaisse terminée par une massue : un rocher de dalles de basalte fendu sur un cœur de
# lave jaune, hérissé de pointes d'obsidienne.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Plates, Glow, Horn, Core
#   Head  : Skin, Belly, Plates, Glow, Horn, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Glow, Horn
#   WingL / WingR : Plates, Membrane, Glow
#   Tail1 : Skin, Belly, Plates, Glow          Tail2 : Skin, Plates, Glow, Horn, Core
# Articulations (Magmor_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Total : 45 pièces, environ 24 800 triangles (plus grosse pièce : Body_Glow, ~3 000). Longueur 3,5 unités.
# Aperçus : gros plans de contrôle facultatifs avec la variable MAGMOR_DEBUG=<dossier>.
# Matières lumineuses (Neon dans Roblox) : Glow (magma orange), Core (lave jaune), Shine.
# Usage : blender --background --factory-startup --python make_magmor.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(23)

# couleurs d'aperçu (Roblox recolore) : basalte, rouille brûlée, magma, lave jaune, obsidienne
set_palette({
    "Skin": (0.16, 0.05, 0.028, 0),       # rouille brûlée
    "Plates": (0.085, 0.08, 0.085, 0),    # basalte gris sombre
    "Belly": (0.62, 0.25, 0.07, 0),       # lave refroidie ocre
    "Glow": (1.0, 0.22, 0.01, 1.1),      # magma orange
    "Core": (1.0, 0.62, 0.08, 1.8),       # lave jaune (cratère, cœur de la massue)
    "Horn": (0.018, 0.014, 0.022, 0),     # obsidienne
    "Membrane": (0.26, 0.035, 0.02, 0),   # rouge sombre
    "Eye": (1.0, 0.68, 0.06, 0.6),        # or
    "Pupil": (0.012, 0.006, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Magmor
class Hull:
    """Surface d'union de plusieurs ellipsoïdes vue depuis un centre commun (corps + poitrail) :
    dalles, nappe de magma et bandes du ventre la suivent sans couture (même principe que le Stonehorn)."""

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
    """Ellipsoïde dans un repère tourné (segment de queue) : +Y local = vers le corps, +Z local = dessus."""

    def __init__(self, c, r, rot):
        self.c, self.e, self.rot = Vector(c), Ell((0, 0, 0), r), rot

    def point(self, d, lift=0.0):
        p, n = self.e.point(d, lift)
        return self.c + self.rot @ p, self.rot @ n


def hexslab(name, surf, dirfn, a, b, ra, rb, lift=-0.004, thick=0.06, dome=0.018, bevel=0.014,
            jitter=0.05, phase=0.0, sides=6, smooth=28, inner=True):
    """Dalle de basalte hexagonale posée sur une surface, centrée sur dirfn(a, b), demi-largeurs ra / rb
    (degrés). Presque régulière (orgue basaltique), dessus à peine bombé, arêtes chanfreinées.
    inner=False : sans anneau intérieur (dalle plus légère, dessus plat)."""
    bm = bmesh.new()
    rk = [1 + jitter * rnd.uniform(-1, 1) for _ in range(sides)]

    def vert(f, k):
        th = phase + 2 * math.pi * k / sides
        d = dirfn(a + ra * f * rk[k] * math.cos(th), b + rb * f * rk[k] * math.sin(th))
        return bm.verts.new(surf.point(d, lift + dome * (1 - f * f))[0])

    if inner:
        c = bm.verts.new(surf.point(dirfn(a, b), lift + dome)[0])
        r0 = [vert(0.6, k) for k in range(sides)]
        r1 = [vert(1.0, k) for k in range(sides)]
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((c, r0[k], r0[k2]))
            bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    else:
        bm.faces.new([vert(1.0, k) for k in range(sides)])
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - surf.c) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, thick, bevel, offset=1.0, smooth_deg=smooth)


def hot_slab(group, surf, dirfn, a, b, ra, rb, halo=1.22, thick=0.05, **kw):
    """Dalle de basalte cerclée de magma : une dalle lumineuse fine et plus large dessous."""
    kw.setdefault("inner", False)   # dessus plat : plus léger, suffisant pour ces petites dalles
    add(group + "_Plates", hexslab("Slab", surf, dirfn, a, b, ra, rb, thick=thick, **kw))
    kw2 = {k: v for k, v in kw.items() if k in ("phase", "sides")}
    add(group + "_Glow", hexslab("Halo", surf, dirfn, a, b, ra * halo, rb * halo, lift=-0.002, thick=0.02,
                                 dome=0.0, bevel=0.0, jitter=0.0, inner=False, **kw2))


def orient(o, base, d, spin=0.0):
    """Pose un objet construit autour de +Z (depuis l'origine) sur base, son axe suivant d."""
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(d).normalized().to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), spin)
    o.location = base
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def column(name, base, d, r, h, slant=0.25, spin=0.0):
    """Colonne de basalte hexagonale, sommet coupé en biais (orgue basaltique), axe d."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=r, depth=h, location=(0, 0, h / 2))
    o = bpy.context.active_object
    o.name = name
    # la base doit être à l'origine du maillage (sinon orient() la recentre et la colonne s'enterre)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    for v in o.data.vertices:
        if v.co.z > h * 0.9:
            v.co.z += slant * v.co.y
    b = o.modifiers.new("Bevel", "BEVEL")
    b.width = min(0.014, r * 0.25)
    b.segments = 1
    b.limit_method = "ANGLE"
    apply_modifiers(o)
    smooth_angle(o, 30)
    return orient(o, base, d, spin)


def hex_horn(name, pts, r0, ring_twist=0.0):
    """Corne en colonne hexagonale qui s'affine jusqu'à une pointe, le long de pts (corne de basalte)."""
    bm = bmesh.new()
    rings = []
    n = len(pts)
    for k in range(n - 1):
        p = Vector(pts[k])
        t = (Vector(pts[k + 1]) - Vector(pts[max(0, k - 1)])).normalized()
        q = t.to_track_quat("Z", "Y")
        r = r0 * (1 - k / (n - 1)) ** 0.8
        rings.append([bm.verts.new(p + q @ Vector((r * math.cos(a), r * math.sin(a), 0)))
                      for a in (ring_twist + math.pi / 3 * i for i in range(6))])
    tip = bm.verts.new(Vector(pts[-1]))
    bm.faces.new(list(reversed(rings[0])))
    for r_a, r_b in zip(rings, rings[1:]):
        for i in range(6):
            bm.faces.new((r_a[i], r_a[(i + 1) % 6], r_b[(i + 1) % 6], r_b[i]))
    for i in range(6):
        bm.faces.new((rings[-1][i], rings[-1][(i + 1) % 6], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    smooth_angle(o, 35)
    return o


def rock(name, c, r, sub=2, amp=0.12, quat=None):
    """Rocher facetté : icosphère aux sommets déplacés au hasard."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:
        v.co *= 1 + amp * rnd.uniform(-1, 1)
    o.scale = r
    if quat is not None:
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = quat
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    smooth_angle(o, 34)
    return o


def cracks(part, ell, specs, step=0.12, radius=0.011, branches=1):
    """Plusieurs fissures de magma : specs = liste de (direction de départ, direction visée)."""
    for d0, d1 in specs:
        for o in magma("Crack", ell, d0, Vector(d1) - Vector(d0), 5, rnd, step=step, radius=radius,
                       branches=branches):
            add(part, o)


# ---------------------------------------------------------------- corps (très large et bas)
body = Ell((0, -0.1, 0.6), (0.57, 0.68, 0.43))
chest = Ell((0, 0.32, 0.7), (0.52, 0.42, 0.45))
add("Body_Skin", body.mesh("Body", 24, 13))
add("Body_Skin", chest.mesh("Chest", 24, 13))
hull = Hull([body, chest], (0, 0.05, 0.66))

# ventre : bandes de lave refroidie, le magma brille dans les joints (nappe lumineuse dessous)
bands = [(-162, -142), (-138, -118), (-114, -94), (-90, -70), (-66, -46), (-42, -22), (-18, 2)]
for k, (t0, t1) in enumerate(bands):
    w = 34 if t0 < -20 else 36 - 0.25 * (t0 + 20)
    add("Body_Belly", ell_patch(f"Belly{k}", hull, sphx, -w, w, t0, t1, na=6, nb=2,
                                lift=0.012, thick=0.03, dome=0.014))
add("Body_Glow", ell_patch("BellyGlow", hull, sphx, -32, 32, -163, 3, na=6, nb=12,
                           lift=0.004, thick=0.012, dome=0.0))

# carapace : dalles hexagonales de basalte sur une nappe de magma (le magma brille dans les joints)
VOLCANO_T = 100                    # position du volcan sur le dos (t de sphx)
add("Body_Glow", ell_patch("BackGlow", hull, sphx, -60, 60, 34, 176, na=8, nb=12,
                           lift=0.002, thick=0.012, dome=0.0))
# pavage : hexagones de rayon R (degrés), colonnes espacées de 1,5 R en u, rangées de 1,73 R en t,
# colonnes impaires décalées d'une demi-rangée ; t est étiré de 1 / cos(u) pour rester régulier sur les flancs.
# Les dalles font 86 % du pavé : le magma de la nappe brille dans des joints réguliers.
R = 11.0
for ci in range(-3, 4):
    u = 1.5 * R * ci
    cu = math.cos(math.radians(u))
    step = math.sqrt(3) * R / cu
    t = 38 + (step / 2 if ci % 2 else 0)
    while t < 174:
        near_v = abs(u) < 20 and abs(t - VOLCANO_T) < 17     # place du volcan
        spine = ci == 0 and t > VOLCANO_T                     # place des colonnes de l'échine
        if not near_v and not spine:
            add("Body_Plates", hexslab("Hex", hull, sphx, u, t, R * 0.86, R * 0.86 / cu,
                                       thick=0.055 + 0.015 * rnd.random(), dome=0.012, jitter=0.03,
                                       inner=False))
        t += step

# volcan au milieu du dos : cône de basalte, mare de lave jaune dans le cratère, coulées de magma
vb, vn = hull.point(sphx(0, VOLCANO_T), -0.02)
vn = (vn + UP).normalized()
bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=0.25, radius2=0.12, depth=0.31, location=(0, 0, 0.155))
vol = bpy.context.active_object
select_only(vol)
bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)   # base du cône à l'origine
for v in vol.data.vertices:
    if v.co.z > 0.2:
        v.co.z += 0.025 * math.sin(3 * math.atan2(v.co.y, v.co.x))   # bord de cratère irrégulier
    else:
        v.co.x *= 1 + 0.08 * rnd.uniform(-1, 1)
        v.co.y *= 1 + 0.08 * rnd.uniform(-1, 1)
bv = vol.modifiers.new("Bevel", "BEVEL")
bv.width = 0.018
bv.segments = 1
bv.limit_method = "ANGLE"
apply_modifiers(vol)
smooth_angle(vol, 30)
add("Body_Plates", orient(vol, vb, vn))
top = vb + vn * 0.3
add("Body_Core", ellipsoid("LavaPool", top, (0.1, 0.1, 0.03), 16, 6, vn.to_track_quat("Z", "Y")))
for k in range(3):   # bulles de lave
    off = Quaternion(vn, 2.1 * k + 0.4) @ (vn.cross(FWD).normalized() * 0.04)
    add("Body_Core", ellipsoid("Bubble", top + off + vn * 0.022, (0.022 - 0.004 * k,) * 3, 8, 5))
side_v = vn.cross(FWD).normalized()
fwd_v = side_v.cross(vn).normalized()
for k, a in enumerate((25, 145, 265)):   # coulées de magma qui descendent sur les flancs du volcan
    h = Quaternion(vn, math.radians(a)) @ fwd_v
    pts = []
    for s in range(6):
        f = s / 5
        r = 0.12 + 0.13 * f
        wob = Quaternion(vn, math.radians(14 * math.sin(3 * f + k))) @ h
        pts.append(vb + vn * (0.325 - 0.31 * f) + wob * (r + 0.008))
    add("Body_Glow", tube("LavaFlow", pts, [0.026 - 0.01 * (s / 5) for s in range(6)], bevel_res=1, res_u=3))

# colonnes de basalte le long de l'échine, du volcan jusqu'à la queue
for k, t in enumerate((122, 140, 158, 174)):
    p, n = hull.point(sphx(0, t), -0.03)
    add("Body_Plates", column("Spine", p, (n + BACK * 0.35).normalized(), 0.07 - 0.007 * k, 0.26 - 0.04 * k,
                              slant=-0.5, spin=math.pi / 6))
    add("Body_Glow", column("SpineGlow", p - n * 0.01, (n + BACK * 0.35).normalized(), 0.078 - 0.006 * k, 0.045,
                            slant=0.0, spin=math.pi / 6))

# magma sur la peau des flancs et du poitrail ; pointes d'obsidienne en bas des flancs
for side in (-1, 1):
    cracks("Body_Glow", hull, [
        (sphx(side * 66, 40), sphx(side * 80, 0)),
        (sphx(side * 70, 130), sphx(side * 82, 100)),
        (sphx(side * 40, 12), sphx(side * 62, -25)),
    ], step=0.12, radius=0.012)
    for t, s in ((95, 0.07), (125, 0.065), (152, 0.06)):
        p, n = hull.point(sphx(side * 66, t), -0.01)
        add("Body_Horn", cone("FlankSpike", p, (n + UP * 0.4).normalized(), s * 1.6, s * 0.7, verts=6))

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.46, 0.84)), Vector((0, 0.58, 0.98)), Vector((0, 0.67, 1.1))]
add("Body_Skin", tube("Neck", neck_pts, [0.3, 0.27, 0.24], bevel_res=3, res_u=6))
neck = Ell((0, 0.57, 0.97), (0.28, 0.27, 0.28))
for k, t in enumerate((-40, -14, 12)):   # gorge en lave refroidie, magma entre les bandes
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=8, nb=3,
                                lift=0.012, thick=0.025))
add("Body_Glow", ell_patch("ThroatGlow", neck, sphx, -40, 40, -52, 24, na=8, nb=6, lift=0.004, thick=0.01, dome=0))
for k, t in enumerate((72, 100)):   # dalles hexagonales sur la nuque
    hot_slab("Body", neck, sphx, 0, t, 17, 14, thick=0.05, phase=math.pi / 6)

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.84, 1.34), (0.38, 0.35, 0.31))
snout = Ell((0, 1.13, 1.22), (0.28, 0.25, 0.17))
jaw = Ell((0, 1.05, 1.1), (0.25, 0.22, 0.11))
add("Head_Skin", skull.mesh("Skull", 28, 16))
add("Head_Skin", snout.mesh("Snout", 22, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))       # menton en lave refroidie
rig["Head"] = Vector((0, 0.64, 1.1))

# corne frontale : colonne hexagonale de basalte sur le museau, veine de magma sur le devant
b, n = snout.point(sph(0, 32), -0.04)
horn = [b, b + Vector((0, 0.05, 0.12)), b + Vector((0, 0.05, 0.25)), b + Vector((0, 0.0, 0.37)), b + Vector((0, -0.07, 0.46))]
add("Head_Plates", hex_horn("FrontHorn", horn, 0.11, ring_twist=math.pi / 6))
vein = [horn[0] + Vector((0, 0.085, 0.02)), horn[1] + Vector((0, 0.07, 0.0)), horn[2] + Vector((0, 0.045, 0.0)),
        horn[3] + Vector((0, 0.022, 0.0))]
add("Head_Glow", tube("HornVein", vein, [0.016, 0.013, 0.009, 0.005], bevel_res=1, res_u=3))
hot_slab("Head", snout, sph, 0, 34, 22, 20, thick=0.035, phase=math.pi / 6, lift=-0.006)

# front : petite dalle cerclée de magma et fissures qui partent vers l'arrière du crâne
hot_slab("Head", skull, sphx, 0, 66, 14, 14, thick=0.04, phase=math.pi / 6)
for a, t, ra in ((0, 100, 15), (-30, 118, 13), (30, 118, 13), (0, 136, 14)):   # couronne de basalte
    hot_slab("Head", skull, sphx, a, t, ra, ra, thick=0.045, phase=math.pi / 6)

for side in (-1, 1):
    # arcades sourcilières de basalte
    add("Head_Plates", ell_patch("Brow", skull, sph, side * 20, side * 54, 30, 44, na=6, nb=2,
                                 lift=0.008, thick=0.05, dome=0.02))
    # grands yeux or, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 37, 13))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.115, 0.13, 0.075), 18, 11, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.07, 0.083, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # petites cornes d'obsidienne recourbées vers l'arrière (héritage Emberwing)
    b, _ = skull.point(sph(side * 42, 50), -0.03)
    add("Head_Horn", curved_cone("Horn", [b, b + X(side, (0.04, -0.06, 0.11)), b + X(side, (0.08, -0.17, 0.16)),
                                          b + X(side, (0.09, -0.28, 0.13))], 0.065, sides_res=2))
    # joues : dalles hexagonales cerclées de magma, pointes d'obsidienne vers l'arrière
    hot_slab("Head", skull, sph, side * 92, 2, 20, 20, thick=0.05, phase=math.pi / 6)
    for k, (el, L) in enumerate(((24, 0.15), (0, 0.12))):
        b, nr = skull.point(sph(side * 120, el), -0.03)
        add("Head_Horn", cone("CheekSpike", b, (nr + BACK * 0.9).normalized(), L, 0.05, verts=6))
    # fissures de magma sur les tempes
    cracks("Head_Glow", skull, [(sph(side * 62, 46), sph(side * 100, 30))], step=0.14, radius=0.01, branches=1)
    # petites défenses ocre au coin de la gueule
    b, nr = jaw.point(sph(side * 58, 0), -0.012)
    add("Head_Belly", curved_cone("Tusk", [b, b + X(side, (0.05, 0.025, 0.06)), b + X(side, (0.08, 0.05, 0.13))],
                                  0.034))
    # narines qui rougeoient
    p, nrm = snout.point(sph(side * 30, 18))
    add("Head_Glow", ellipsoid("Nostril", p - nrm * 0.004, (0.026, 0.018, 0.011), 8, 5, nrm.to_track_quat("Z", "Y")))
# sourire de braise, coins relevés (héritage Emberwing)
add("Head_Glow", tube("Mouth", [snout.point(sph(a, -17 + 9 * (abs(a) / 40) ** 2), 0.002)[0]
                                for a in range(-40, 41, 8)], [0.01] * 11, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes (piliers écartés : il ne tombe jamais)
LEGS = {"FL": (-1, 0.34), "FR": (1, 0.34), "BL": (-1, -0.42), "BR": (1, -0.42)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = X(side, (0.36, y, 0.52))
    rig[g] = hip
    thigh = Ell(hip + X(side, (0.08, -0.02 if back else 0.02, -0.06)),
                (0.21, 0.27, 0.27) if back else (0.2, 0.22, 0.25))
    add(g + "_Skin", thigh.mesh("Thigh", 16, 9))
    ankle = X(side, (0.48, y + 0.03, 0.13))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.02 if back else -0.02, 0)), ankle],
                          [0.18, 0.165, 0.155], bevel_res=2, res_u=4))
    foot = Ell(X(side, (0.49, y + 0.08, 0.08)), (0.2, 0.21, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 16, 7))
    for a in (-40, -13, 13, 40):   # quatre gros orteils, griffes d'obsidienne courtes et épaisses
        b, _ = foot.point(sph(a, 8), -0.015)
        add(g + "_Skin", ellipsoid("Toe", b, (0.05, 0.055, 0.046), 8, 5))
        add(g + "_Horn", cone("Claw", b + sph(a * 0.8, 0) * 0.03, sph(a * 0.7, -30), 0.085, 0.034, verts=6))
    # plaque hexagonale cerclée de magma sur l'épaule / la cuisse, plus petite sur le devant de la jambe
    hot_slab(g, thigh, sph, side * 88, 24, 34, 30, thick=0.05, phase=math.pi / 6)
    mid = Ell(thigh.c.lerp(ankle, 0.62), (0.165, 0.165, 0.17))
    hot_slab(g, mid, sph, side * 28, 2, 28, 26, thick=0.04, phase=math.pi / 6)
    # fissure de magma sur l'arrière de la cuisse
    cracks(g + "_Glow", thigh, [(sph(side * 140, 50), sph(side * 150, -30))], step=0.22, radius=0.012)

# ---------------------------------------------------------------- ailes trapues (moignons)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, _ = hull.point(sphx(side * 46, 74), -0.04)
    rig[g] = S
    W = S + X(side, (0.26, -0.02, 0.27))
    F = [W + X(side, (0.27, -0.12, 0.14)), W + X(side, (0.26, -0.34, -0.03)), W + X(side, (0.1, -0.4, -0.14))]
    Rr = S + X(side, (0.02, -0.34, 0.0))
    add(g + "_Plates", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.02, 0.03)), W], [0.075, 0.065, 0.055], bevel_res=2))
    for f in F:
        add(g + "_Plates", tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.02)), f], [0.042, 0.03, 0.014],
                                bevel_res=1))
    # poing de basalte au poignet : courte colonne hexagonale (pièce de roche, avec les Plates)
    add(g + "_Plates", column("Wrist", W - X(side, (0.02, 0, 0.02)), X(side, (0.4, 0.3, 1.0)), 0.06, 0.1,
                              slant=0.4, spin=math.pi / 6))

    def dip(a, b, k=0.3):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k
    outline = [S, W, F[0]]
    outline += bezier_pts(F[0], dip(F[0], F[1]), F[1], 4)[1:]
    outline += bezier_pts(F[1], dip(F[1], F[2]), F[2], 4)[1:]
    outline += bezier_pts(F[2], dip(F[2], Rr, 0.2), Rr, 4)[1:]
    outline += [S]
    add(g + "_Membrane", membrane("Membrane", outline, 0.028))
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], Rr)):   # veines de magma sur le dessus
        tip = W + (dip(a, b, 0.0) - W) * 0.8
        add(g + "_Glow", tube("Vein", [W + n * 0.018, (W + tip) / 2 + n * 0.018, tip + n * 0.018],
                              [0.012, 0.009, 0.005], bevel_res=1))

# ---------------------------------------------------------------- queue courte et épaisse, massue de magma
T1 = [(0, -0.64, 0.6), (0, -0.92, 0.5), (0.0, -1.14, 0.42), (0.03, -1.3, 0.38)]
T2 = [(0.02, -1.24, 0.39), (0.07, -1.4, 0.34), (0.16, -1.53, 0.32), (0.28, -1.62, 0.34)]
R1, R2 = (0.31, 0.2), (0.2, 0.14)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s


def tail_frame(T, s):
    """Point de l'axe et rotation locale -> monde (+Y local vers le corps, +Z local vers le haut)."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, Vector((0, 1, 0)).rotation_difference(-d)


for g, T, Rg in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(Rg, s) for s in ss], bevel_res=3, res_u=3))
    for k, s in enumerate((0.22, 0.64) if g == "Tail1" else (0.3,)):
        p, d, rot = tail_frame(T, s)
        r = tail_r(Rg, s)
        seg = Local(p, (r, r * 1.6, r), rot)
        # dalle hexagonale cerclée de magma sur le dessus, petites dalles sur les flancs
        hot_slab(g, seg, sphx, 0, 90, 30, 26, thick=0.05 * (r / 0.25), phase=math.pi / 6)
        for side in (-1, 1):
            hot_slab(g, seg, sphx, side * 62, 70, 20, 20, thick=0.04 * (r / 0.25), phase=math.pi / 6)
        if g == "Tail1":
            add("Tail1_Belly", hexslab("TailBelly", seg, sphx, 0, -90, 34, 26, sides=4, lift=0.0, thick=0.025,
                                       dome=0.008, jitter=0.03, smooth=50))

# fissures de magma sur les flancs de la queue (sous les dalles)
for side in (-1, 1):
    p, d, rot = tail_frame(T1, 0.45)
    seg = Local(p, (0.27, 0.5, 0.27), rot)
    for o in magma("TailCrack", seg, (side * 1, 0.6, -0.2), (0, -1.4, 0.3), 5, rnd, step=0.16, radius=0.012):
        add("Tail1_Glow", o)

# massue : cœur de lave jaune enfermé dans des dalles de basalte, pointes d'obsidienne
p, d, rot = tail_frame(T2, 1.0)
club_c = p + d * 0.15 + UP * 0.04
club = Ell(club_c, (0.25, 0.27, 0.22))
add("Tail2_Core", club.mesh("ClubCore", 20, 12))
for el, step, rr in ((58, 120, 40), (18, 60, 35), (-24, 60, 35), (-62, 120, 40)):
    for az in range(0, 360, step):
        a = az + (30 if el in (22, -60) else 0)
        add("Tail2_Plates", hexslab("ClubSlab", club, sph, a, el, rr, rr * 0.85, lift=-0.01, thick=0.07,
                                    dome=0.03, jitter=0.1, phase=rnd.uniform(0, 1), bevel=0.012, inner=False))
add("Tail2_Plates", hexslab("ClubTop", club, sphx, 0, 90, 30, 30, lift=-0.01, thick=0.07, dome=0.03,
                            bevel=0.012, inner=False))
for v, L in (((1, -0.3, 0.55), 0.15), ((-1, -0.3, 0.55), 0.15), ((0, -1, 0.4), 0.15), ((0, -0.2, 1), 0.17),
             ((0.8, -0.6, -0.3), 0.12), ((-0.8, -0.6, -0.3), 0.12)):
    b, n = club.point(Vector(v), 0.02)
    add("Tail2_Horn", cone("ClubSpike", b - n * 0.03, n, L, 0.06, verts=6))

parts = build_parts()
export("Magmor", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"   # les pièces nées d'un ellipsoïde orienté restent sinon en QUATERNION
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Magmor", out, (0.05, -0.32, 0.7), [
    ("preview", (2.9, 3.15, 1.95)),
    ("side", (5.4, -0.32, 1.3)),
    ("back", (-3.0, -4.1, 2.6)),
])
dbg = os.environ.get("MAGMOR_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.9, 1.25), [("head", (0.9, 2.6, 1.6))], size=480)
    render_previews("dbg", dbg, (0.2, -1.8, 0.45), [("tail", (1.6, -2.4, 1.3))], size=480)
    render_previews("dbg", dbg, (0.0, 0.0, 1.0), [("top", (0.6, -1.2, 3.2))], size=480)
print("[dragon] Magmor ok")
