# Dragon Haven : Stonehorn, dragon de terre commun (design original, même finition que l'Emberwing).
# Bébé massif, sans ailes : peau brun terre, carapace de grosses dalles de grès irrégulières sur le
# dos (les joints laissent voir la terre sombre, comme sur le Terra Egg), bosse d'épaules, ventre
# sable en bandes, grappes de cristaux ambre qui sortent entre les dalles des épaules.
# Grosse tête ronde, grands yeux ambre à pupille ronde, grande corne frontale d'ardoise sur le museau
# (et une petite derrière), arcades et joues en dalles de grès, deux petites défenses sous les joues.
# Pattes en piliers, orteils ronds et ongles d'ardoise, plaque de grès sur chaque épaule et cuisse.
# Queue courte et épaisse terminée par une massue de grès hérissée de bosses d'ardoise et de cristaux.
# Cohérent avec le Terra Egg (grès, terre sombre, cristaux ambre, galets d'ardoise).
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Plates, Horn (galets), Crystal
#   Head  : Skin, Belly, Plates, Horn, Crystal, Eye, Pupil, Shine
#   LegFL / LegFR : Skin, Plates, Horn, Crystal      LegBL / LegBR : Skin, Plates, Horn
#   Tail1 : Skin, Belly, Plates, Horn                Tail2 : Skin, Belly, Plates, Horn, Crystal
# Articulations (Stonehorn_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, Tail1, Tail2.
# Pas de WingL / WingR : cette espèce n'a pas d'ailes.
# Usage : blender --background --factory-startup --python make_stonehorn.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Quaternion
from dragon_common import *
from egg_common import crystal

out = out_dir()
reset()
rnd = random.Random(11)

# couleurs d'aperçu (Roblox recolore) : reprises du Terra Egg (grès, terre, ambre, ardoise)
set_palette({
    "Skin": (0.095, 0.048, 0.024, 0),     # brun terre
    "Plates": (0.52, 0.29, 0.105, 0),     # grès (coque du Terra Egg)
    "Belly": (0.78, 0.57, 0.3, 0),        # sable clair
    "Horn": (0.2, 0.18, 0.155, 0),        # ardoise (galets de l'œuf)
    "Crystal": (1.0, 0.3, 0.012, 0.7),    # ambre lumineux
    "Eye": (1.0, 0.5, 0.04, 0.5),         # ambre doré
    "Pupil": (0.012, 0.006, 0.004, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils propres au Stonehorn
class Hull:
    """Surface d'union de plusieurs ellipsoïdes vue depuis un centre commun (corps + bosse d'épaules) :
    les dalles et les bandes du ventre la suivent sans couture."""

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


def slab(name, surf, dirfn, a, b, ra, rb, sides=6, lift=-0.004, thick=0.06, dome=0.03, bevel=0.016,
         jitter=0.16, smooth=32):
    """Dalle de pierre irrégulière (5 à 7 coins) posée sur une surface, centrée sur dirfn(a, b),
    demi-largeurs ra / rb (degrés). Bombée, chanfreinée : même style que les plaques du Terra Egg."""
    bm = bmesh.new()
    phase = rnd.uniform(0, 2 * math.pi)
    rk = [1 + jitter * rnd.uniform(-1, 1) for _ in range(sides)]

    def vert(f, k):
        th = phase + 2 * math.pi * k / sides
        d = dirfn(a + ra * f * rk[k] * math.cos(th), b + rb * f * rk[k] * math.sin(th))
        return bm.verts.new(surf.point(d, lift + dome * (1 - f * f))[0])

    c = bm.verts.new(surf.point(dirfn(a, b), lift + dome)[0])
    r0 = [vert(0.55, k) for k in range(sides)]
    r1 = [vert(1.0, k) for k in range(sides)]
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((c, r0[k], r0[k2]))
        bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - surf.c) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, thick, bevel, offset=1.0, smooth_deg=smooth)


def orient(o, base, d, spin=0.0):
    """Pose un objet construit autour de +Z (depuis l'origine) sur base, son axe suivant d."""
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(d).normalized().to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), spin)
    o.location = base
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def rock(name, c, r, sub=2, amp=0.12, quat=None):
    """Rocher facetté : icosphère aux sommets déplacés au hasard (massue, galets, bosses)."""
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


def cluster(part, base, n, size, count=3):
    """Grappe de cristaux ambre qui sort de la peau (même cristal hexagonal que le Terra Egg)."""
    n = Vector(n).normalized()
    t1 = n.cross(FWD if abs(n.dot(FWD)) < 0.9 else UP).normalized()
    t2 = n.cross(t1)
    spec = [(0.0, 0.0, 1.0), (0.5, 0.25, 0.68), (-0.5, 0.15, 0.6), (0.1, -0.55, 0.5)][:count]
    for k, (u, v, s) in enumerate(spec):
        d = (n + t1 * u + t2 * v).normalized()
        c = crystal(0.05 * size * (0.8 + 0.2 * s), 0.22 * size * s)
        add(part, orient(c, base - n * 0.03 + (t1 * u + t2 * v) * 0.025 * size, d, rnd.uniform(0, 1)))


def pebble(part, surf, d, size):
    p, n = surf.point(d, -0.004)
    add(part, rock("Pebble", p, (size, size * 0.85, size * 0.55), sub=1, amp=0.1,
                   quat=n.to_track_quat("Z", "Y")))


# ---------------------------------------------------------------- corps (massif, bosse d'épaules)
body = Ell((0, -0.08, 0.64), (0.5, 0.66, 0.44))
chest = Ell((0, 0.33, 0.74), (0.46, 0.4, 0.45))
add("Body_Skin", body.mesh("Body", 26, 14))
add("Body_Skin", chest.mesh("Chest", 26, 14))
hull = Hull([body, chest], (0, 0.05, 0.7))

# ventre et poitrail : bandes de sable
bands = [(-160, -140), (-135, -115), (-110, -90), (-85, -65), (-60, -40), (-35, -15), (-10, 10)]
for k, (t0, t1) in enumerate(bands):
    w = 32 if t0 < -20 else 34 - 0.25 * (t0 + 20)     # se resserre en remontant vers la gorge
    add("Body_Belly", ell_patch(f"Belly{k}", hull, sphx, -w, w, t0, t1, na=8, nb=3,
                                lift=0.006, thick=0.03, dome=0.014))

# carapace : trois rangées de dalles de grès en quinconce, de la bosse d'épaules jusqu'à la croupe
for t in (56, 82, 108, 134, 160):
    add("Body_Plates", slab("Spine", hull, sphx, 0, t, 15, 11.5, sides=6, thick=0.07, dome=0.04))
for side in (-1, 1):
    for t in (69, 95, 121, 147):
        add("Body_Plates", slab("Side", hull, sphx, side * 30, t, 13, 11.5, sides=6, thick=0.065, dome=0.035))
    for t in (84, 110, 136):
        add("Body_Plates", slab("Flank", hull, sphx, side * 55, t, 11, 11, sides=5, thick=0.055, dome=0.03))
    # cristaux ambre qui jaillissent entre les dalles des épaules (rappel des grappes du Terra Egg)
    p, n = hull.point(sphx(side * 40, 56), -0.01)
    cluster("Body_Crystal", p, (n + UP * 0.6 + X(side, (0.3, 0, 0))).normalized(), 1.25, 4)
    p, n = hull.point(sphx(side * 44, 158), -0.01)
    cluster("Body_Crystal", p, (n + UP * 0.5).normalized(), 0.8, 2)
    # galets d'ardoise sur les flancs, entre la carapace et le ventre
    for u, t, s in ((76, 97, 0.055), (73, 126, 0.05), (70, 154, 0.04)):
        pebble("Body_Horn", hull, sphx(side * u, t), s)

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.46, 0.86)), Vector((0, 0.58, 1.0)), Vector((0, 0.67, 1.12))]
add("Body_Skin", tube("Neck", neck_pts, [0.28, 0.26, 0.23], bevel_res=3, res_u=6))
neck = Ell((0, 0.57, 0.99), (0.27, 0.26, 0.27))
for k, t in enumerate((-40, -14, 12)):   # gorge sable
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=8, nb=3,
                                lift=0.008, thick=0.025))
for k, t in enumerate((70, 98)):   # petites dalles sur la nuque, qui rejoignent la carapace
    add("Body_Plates", slab("NeckPlate", neck, sphx, 0, t, 24, 13, sides=5, thick=0.055, dome=0.025))

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.84, 1.34), (0.37, 0.35, 0.31))
snout = Ell((0, 1.12, 1.22), (0.27, 0.25, 0.17))
jaw = Ell((0, 1.04, 1.1), (0.24, 0.22, 0.11))
add("Head_Skin", skull.mesh("Skull", 28, 16))
add("Head_Skin", snout.mesh("Snout", 22, 12))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))        # menton sable
rig["Head"] = Vector((0, 0.64, 1.1))

# corne frontale : grande corne d'ardoise sur le museau, recourbée vers le haut, avec un collier de grès
b, n = snout.point(sph(0, 28), -0.03)
horn = [b, b + Vector((0, 0.07, 0.12)), b + Vector((0, 0.07, 0.25)), b + Vector((0, 0.0, 0.37))]
add("Head_Horn", curved_cone("FrontHorn", horn, 0.105, sides_res=2))
add("Head_Plates", slab("HornCollar", snout, sph, 0, 30, 24, 18, sides=6, lift=-0.002, thick=0.04, dome=0.02,
                        jitter=0.08))
# petite corne derrière, sur le front, et petit cristal ambre entre les deux
b, n = skull.point(sph(0, 47), -0.02)
add("Head_Horn", curved_cone("SmallHorn", [b, b + Vector((0, 0.03, 0.08)), b + Vector((0, 0.0, 0.15))], 0.06))
p, n = skull.point(sph(0, 70), -0.01)
cluster("Head_Crystal", p, (n + BACK * 0.3).normalized(), 0.6, 3)
# couronne de dalles à l'arrière du crâne
for a, t, ra in ((0, 112, 20), (-28, 128, 15), (28, 128, 15), (0, 145, 17)):
    add("Head_Plates", slab("Crown", skull, sphx, a, t, ra, 11, sides=5, thick=0.045, dome=0.02))

for side in (-1, 1):
    # arcades sourcilières en grès, bien marquées
    add("Head_Plates", ell_patch("Brow", skull, sph, side * 20, side * 54, 30, 44, na=6, nb=2,
                                 lift=0.008, thick=0.05, dome=0.02))
    # grands yeux ambre, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 37, 13))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.115, 0.13, 0.075), 20, 12, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.07, 0.083, 0.03), 14, 8, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.026,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # joues en dalles de grès et bosses d'ardoise vers l'arrière (à la place des oreilles)
    add("Head_Plates", slab("Cheek", skull, sph, side * 92, 4, 22, 20, sides=6, thick=0.05, dome=0.025))
    for k, (el, L) in enumerate(((22, 0.17), (-2, 0.13))):
        b, nr = skull.point(sph(side * 118, el), -0.03)
        add("Head_Horn", cone("CheekSpike", b, (nr + BACK * 0.9).normalized(), L, 0.055, verts=7))
    # petites défenses sable qui pointent vers le haut au coin de la gueule
    b, nr = jaw.point(sph(side * 58, 0), -0.012)
    add("Head_Belly", curved_cone("Tusk", [b, b + X(side, (0.05, 0.025, 0.06)), b + X(side, (0.08, 0.05, 0.14))],
                                  0.036))
    # narines
    p, nrm = snout.point(sph(side * 30, 18))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.026, 0.018, 0.011), 8, 5, nrm.to_track_quat("Z", "Y")))
# sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -17 + 9 * (abs(a) / 40) ** 2), 0.0)[0]
                                 for a in range(-40, 41, 8)], [0.009] * 11, bevel_res=1, res_u=3))

# ---------------------------------------------------------------- pattes (piliers massifs)
LEGS = {"FL": (-1, 0.34), "FR": (1, 0.34), "BL": (-1, -0.4), "BR": (1, -0.4)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = X(side, (0.32, y, 0.54))
    rig[g] = hip
    thigh = Ell(hip + X(side, (0.08, -0.02 if back else 0.02, -0.06)),
                (0.2, 0.27, 0.27) if back else (0.19, 0.22, 0.25))
    add(g + "_Skin", thigh.mesh("Thigh", 18, 10))
    ankle = X(side, (0.41, y + 0.03, 0.13))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.02 if back else -0.02, 0)), ankle],
                          [0.17, 0.155, 0.145], bevel_res=2, res_u=4))
    foot = Ell(X(side, (0.41, y + 0.08, 0.08)), (0.18, 0.2, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 18, 8))
    for a in (-36, 0, 36):   # orteils ronds et ongles d'ardoise
        b, _ = foot.point(sph(a, 8), -0.015)
        add(g + "_Skin", ellipsoid("Toe", b, (0.055, 0.055, 0.048), 8, 5))
        d = sph(a * 0.8, -10)
        add(g + "_Horn", ellipsoid("Nail", b + d * 0.05, (0.038, 0.045, 0.03), 10, 6, d.to_track_quat("Y", "Z")))
    # plaque de grès sur l'épaule / la cuisse, et une plus petite sur le devant de la jambe
    add(g + "_Plates", slab("ShoulderPlate", thigh, sph, side * 88, 22, 42, 34, sides=6, thick=0.05, dome=0.03))
    mid = Ell(thigh.c.lerp(ankle, 0.62), (0.155, 0.155, 0.16))
    add(g + "_Plates", slab("ShinPlate", mid, sph, side * 30, 0, 34, 30, sides=5, thick=0.04, dome=0.02))
    if not back:   # petit cristal sur l'épaule avant
        p, n = thigh.point(sph(side * 70, 62), -0.01)
        cluster(g + "_Crystal", p, n, 0.6, 2)

# ---------------------------------------------------------------- queue courte et épaisse, massue de pierre
T1 = [(0, -0.62, 0.62), (0, -0.92, 0.52), (0, -1.16, 0.42), (0.02, -1.34, 0.38)]
T2 = [(0.01, -1.28, 0.39), (0.05, -1.46, 0.34), (0.15, -1.61, 0.32), (0.28, -1.71, 0.33)]
R1, R2 = (0.3, 0.19), (0.19, 0.13)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s


def tail_frame(T, s):
    """Point de l'axe et rotation locale -> monde (+Y local vers le corps, +Z local vers le haut)."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, Vector((0, 1, 0)).rotation_difference(-d)


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    for k, s in enumerate((0.22, 0.62) if g == "Tail1" else (0.25, 0.65)):
        p, d, rot = tail_frame(T, s)
        r = tail_r(R, s)
        seg = Local(p, (r, r * 1.6, r), rot)
        # dalle de grès sur le dessus, bande sable dessous, galet d'ardoise sur chaque flanc
        add(g + "_Plates", slab("TailPlate", seg, sphx, 0, 90, 34, 30, sides=6, thick=0.055 * (r / 0.25),
                                dome=0.025))
        add(g + "_Belly", slab("TailBelly", seg, sphx, 0, -90, 36, 26, sides=4, lift=0.0, thick=0.025, dome=0.008,
                               jitter=0.05, smooth=50))
        for side in (-1, 1):
            pebble(g + "_Horn", seg, (side * 1, 0.0, 0.25), 0.035 * (r / 0.25) + 0.01)

# massue au bout de la queue : rocher de grès, bosses d'ardoise et grappe de cristaux ambre
p, d, rot = tail_frame(T2, 1.0)
club_c = p + d * 0.14 + UP * 0.03
add("Tail2_Plates", rock("Club", club_c, (0.24, 0.27, 0.2), sub=2, amp=0.1,
                         quat=Vector((0, 1, 0)).rotation_difference(d)))
side_v = d.cross(UP).normalized()
for k, (v, L) in enumerate(((side_v, 0.13), (-side_v, 0.13), (d, 0.11),
                            ((side_v - UP * 0.4 + d * 0.5), 0.1), ((-side_v - UP * 0.4 + d * 0.5), 0.1))):
    v = Vector(v).normalized()
    base = club_c + Vector((v.x * 0.22, v.y * 0.25, v.z * 0.18))
    add("Tail2_Horn", cone("ClubKnob", base - v * 0.05, v, L * 1.2, 0.07, verts=7))
cluster("Tail2_Crystal", club_c + UP * 0.16, (UP + d * 0.25).normalized(), 1.15, 4)

parts = build_parts()
export("Stonehorn", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        # les pièces fusionnées sur un ellipsoïde orienté (Eye, Pupil) restent en mode quaternion :
        # sans ce retour en XYZ, elles ignoreraient la rotation et resteraient en place
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Stonehorn", out, (0.05, 0.0, 0.7), [
    ("preview", (2.8, 3.4, 1.9)),
    ("side", (4.2, 0.0, 1.2)),
    ("back", (-2.6, -3.4, 2.4)),
])
print("[dragon] Stonehorn ok")
