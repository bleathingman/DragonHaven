# Dragon Haven : Ember Egg (Feu), version 2. Design original d'après la fiche de l'utilisateur :
# coque volcanique cramoisi sombre, fissures de magma irrégulières orange et dorées, petites pointes
# d'obsidienne, deux ornements en flamme près du sommet, silhouette arrondie un peu irrégulière, sans socle.
# Pièces : Shell (plaques de roche), Glow (magma sous la coque, Neon), Spikes (obsidienne),
#          Flames (ornements, doré).
# Usage : blender --background --factory-startup --python make_ember_egg.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from egg_common import *

out = out_dir()
reset()
rnd = random.Random(21)


def bumps(co):
    """Facteur radial doux : silhouette arrondie mais pas parfaite."""
    th = math.atan2(co.y, co.x)
    return 1 + 0.03 * math.sin(3 * th + 1.0) * math.cos(2.2 * co.z) + 0.018 * math.sin(5 * th + 2.5 * co.z)


def surf(th, z, lift):
    p = egg_point(th, z)
    return p * bumps(p) + egg_normal(th, z) * lift


shell = plate_shell("Shell", subdiv=2, gap=0.03, thick=0.1, bevel=0.025, jitter=0.025, seed=8,
                    irregular=0.13, merge=True, deform=bumps)
bpy.context.view_layer.objects.active = shell
shell.select_set(True)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))   # plaques arrondies, arêtes nettes
shell.data.materials.append(material("Crimson", (0.085, 0.01, 0.012), rough=0.75))

# Bord de lave : mêmes cellules (même graine), plus fines et un peu plus bas que la coque.
# Dans chaque fissure on voit : roche | bord orange | cœur doré | bord orange | roche.
edge = plate_shell("LavaEdge", subdiv=2, gap=0.006, thick=0.03, bevel=0.008, seed=8,
                   irregular=0.13, merge=True, deform=bumps)
edge.scale = (0.988, 0.988, 0.988)
edge.data.materials.append(material("LavaEdge", (1.0, 0.22, 0.02), emit=1.3, rough=0.4))

glow = smooth_egg("Glow", radius=0.97)
for v in glow.data.vertices:
    v.co *= bumps(v.co)
glow.data.materials.append(material("Magma", (1.0, 0.72, 0.12), emit=2.0, rough=0.4))

# Pointes d'obsidienne, disposition régulière : 6 en couronne basse, 3 plus haut, décalées
FRONT = -math.pi / 4
spike_spots = [(FRONT + math.pi / 6 + k * math.pi / 3, -0.42, 0.17) for k in range(6)]
spike_spots += [(FRONT + math.pi + k * 2 * math.pi / 3, 0.1, 0.15) for k in range(3)]
spikes = []
for th, z, h in spike_spots:
    bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.075, radius2=0, depth=h * 1.6, location=(0, 0, h / 2))
    sp = bpy.context.active_object
    for v in sp.data.vertices:  # légère courbure vers le haut
        t = v.co.z / (h * 1.6)
        v.co.y += 0.25 * h * t * t
    n = egg_normal(th, z)
    sp.location = surf(th, z, 0.085)
    from mathutils import Quaternion
    sp.rotation_mode = "QUATERNION"
    sp.rotation_quaternion = n.to_track_quat("Z", "Y")   # toutes courbées vers le haut
    spikes.append(sp)
spikes_obj = join("Spikes", spikes)
spikes_obj.data.materials.append(material("Obsidian", (0.03, 0.02, 0.03), rough=0.15))

# Deux ornements en flamme près du sommet : emblèmes à 3 langues, posés à plat contre la coque
from mathutils import Matrix


def tongue(h, w, tilt, dx, side):
    """Langue de flamme : base ronde et renflée, corps qui s'affine, pointe qui s'enroule en S."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=14, radius=1)
    f = bpy.context.active_object
    for v in f.data.vertices:
        t = (v.co.z + 1) / 2
        r = math.sin(min(1.0, t / 0.3) * math.pi / 2) if t < 0.3 else ((1 - t) / 0.7) ** 1.3
        v.co.x *= w * r
        v.co.y *= 0.5 * w * r + 0.005
        v.co.z = t * h
        v.co.x += side * h * 0.16 * math.sin(math.pi * t * 1.7) * t
    bpy.ops.object.shade_smooth()
    f.rotation_euler = (0, tilt, 0)
    f.location = (dx, 0, 0)
    return f


flames = []
for side in (-1, 1):
    th, z = -math.pi / 4 + side * 0.62, 0.5
    em = join("Emblem", [tongue(0.4, 0.12, 0, 0, side), tongue(0.25, 0.085, 0.55, 0.07, -side),
                         tongue(0.25, 0.085, -0.55, -0.07, side)])
    n = egg_normal(th, z)
    t_up = (Vector((0, 0, 1)) - n * n.z).normalized()          # vers le haut, le long de la coque
    zax = (t_up * 0.9 + n * 0.3).normalized()                    # légèrement décollé de la coque
    yax = -(n - zax * n.dot(zax)).normalized()                   # face plate tournée vers l'extérieur
    xax = yax.cross(zax)
    em.matrix_world = Matrix.Translation(surf(th, z, 0.07)) @ Matrix((
        (xax.x, yax.x, zax.x, 0), (xax.y, yax.y, zax.y, 0), (xax.z, yax.z, zax.z, 0), (0, 0, 0, 1)))
    flames.append(em)
flames_obj = join("Flames", flames)
flames_obj.data.materials.append(material("FlameGold", (1.0, 0.62, 0.12), emit=0.6, rough=0.3, metal=0.5))

finish("EmberEgg", [shell, edge, glow, spikes_obj, flames_obj], out)
