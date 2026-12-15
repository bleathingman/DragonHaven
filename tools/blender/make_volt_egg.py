# Dragon Haven : Volt Egg (Électrique), V2 au niveau de l'Ember. Design original :
# coque bleu nuit en segments verticaux aux bords en zigzag, énergie jaune entre les segments,
# deux éclairs près du sommet, rivets de cuivre en disposition régulière.
# Pièces : Shell, Glow (Neon), Bolts, Rivets.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.025, 0.02, 3.0)

N = 6
D = 2 * math.pi / N
G = 0.055


def tri(x):
    return 2 * abs(2 * (x - math.floor(x + 0.5))) - 1


def edge_th(k, z):
    return k * D + 0.17 * tri(z * 1.4 + k * 0.37)


def seg(k):
    def fn(a, b):
        z = -1 + 2 * a
        g = G / max(egg_radius(z), 0.18)
        lo, hi = edge_th(k, z) + g, edge_th(k + 1, z) - g
        return lo + (hi - lo) * b, z
    return fn, False


shell = patch_shell("Shell", [seg(k) for k in range(N)], na=44, nb=4, thick=0.09, dome=0.04, deform=bumps)
shell.data.materials.append(material("Night", (0.03, 0.03, 0.14), rough=0.35))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Volt", (1.0, 0.88, 0.1), emit=2.0))


def bolt(side):
    """Éclair plat : contour en zigzag extrudé (plan XZ, épaisseur en Y)."""
    pts = [(-0.04, 0.42), (0.1, 0.42), (0.03, 0.25), (0.11, 0.25), (-0.06, 0.0), (0.0, 0.18), (-0.08, 0.18)]
    me = bpy.data.meshes.new("Bolt")
    bm = bmesh.new()
    vs = [bm.verts.new((side * x, 0, z)) for x, z in pts]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("Bolt", me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = 0.04
    s.offset = 0
    b = o.modifiers.new("Bevel", "BEVEL")
    b.width = 0.008
    apply_modifiers(o)
    return o


bolts = join("Bolts", emblem_pair(bolt, deform=bumps, lift=0.08))
bolts.data.materials.append(material("Spark", (1.0, 0.92, 0.2), emit=1.0, rough=0.3))


def rivet(k):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.07, depth=0.07, location=(0, 0, 0.0))
    base = bpy.context.active_object
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.06, location=(0, 0, 0.045))
    cap = bpy.context.active_object
    r = join("Rivet", [base, cap])
    bpy.ops.object.shade_smooth()
    return r


rivets = join("Rivets", studs(rivet, bumps, lift=0.09))
rivets.data.materials.append(material("Copper", (0.85, 0.45, 0.2), rough=0.3, metal=0.9))

finish("VoltEgg", [shell, glow, bolts, rivets], out)
