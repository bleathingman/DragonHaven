# Dragon Haven : Verdant Egg (Nature), V2 au niveau de l'Ember. Design original :
# coque en écailles losanges bombées (comme une cosse de graine), sève vert-doré lumineuse entre les écailles,
# deux bouquets de feuilles près du sommet, petites fleurs en disposition régulière.
# Pièces : Shell, Glow (Neon), Leaves, Flowers.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.03, 0.015, 0.5)

N = 8
D = 2 * math.pi / N
ALPHA = 1.0     # pente des diagonales : u = th + ALPHA*z, v = th - ALPHA*z
G = 0.05


def cell(i, j):
    def fn(a, b):
        u = i * D + G + (D - 2 * G) * a
        v = (i + j) * D + G + (D - 2 * G) * b
        return (u + v) / 2, (u - v) / (2 * ALPHA)
    return fn, False


cells = []
for i in range(N):
    for j in range(-4, 5):
        zc = -(j + 0.0) * D / (2 * ALPHA)
        if abs(zc) < 1.15:
            cells.append(cell(i, j))
shell = patch_shell("Shell", cells, na=4, nb=4, thick=0.09, dome=0.05, deform=bumps)
shell.data.materials.append(material("Moss", (0.12, 0.35, 0.08), rough=0.6))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Sap", (0.75, 1.0, 0.25), emit=1.6))

leaves = join("Leaves", emblem_pair(
    lambda side: fan(lambda k, s: tongue(0.42 * s, 0.14 * s, side=side, curl=0.06, thick=0.25),
                     tilts=(0, 0.7, -0.7)),
    deform=bumps))
leaves.data.materials.append(material("Leaf", (0.2, 0.6, 0.12), rough=0.5))


def flower(k):
    parts = []
    for p in range(5):
        a = p * 2 * math.pi / 5
        bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=5, radius=1)
        o = bpy.context.active_object
        o.scale = (0.08, 0.046, 0.022)
        o.location = (0.065 * math.cos(a), 0.065 * math.sin(a), 0)
        o.rotation_euler = (0, 0, a)
        parts.append(o)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.036, location=(0, 0, 0.016))
    parts.append(bpy.context.active_object)
    f = join("Flower", parts)
    bpy.ops.object.shade_smooth()
    return f


flowers = join("Flowers", studs(flower, bumps, lift=0.1))
flowers.data.materials.append(material("Bloom", (1.0, 0.5, 0.75), rough=0.5))

finish("VerdantEgg", [shell, glow, leaves, flowers], out)
