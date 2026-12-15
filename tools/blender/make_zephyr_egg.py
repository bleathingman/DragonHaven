# Dragon Haven : Zephyr Egg (Vent), V2 au niveau de l'Ember. Design original :
# coque menthe en bandes qui s'enroulent en spirale, souffle lumineux entre les bandes,
# deux tourbillons près du sommet, petites plumes en disposition régulière.
# Pièces : Shell, Glow (Neon), Wisps (tourbillons), Feathers.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.025, 0.015, 5.0)

N = 5
D = 2 * math.pi / N
TW = 2.3     # torsion de la spirale
G = 0.045


def band(k):
    def fn(a, b):
        z = -1 + 2 * a
        g = G / max(egg_radius(z), 0.2)
        u = k * D + g + (D - 2 * g) * b
        return u - TW * z, z
    return fn, False


shell = patch_shell("Shell", [band(k) for k in range(N)], na=40, nb=4, thick=0.09, dome=0.04, deform=bumps)
shell.data.materials.append(material("Mint", (0.3, 0.75, 0.6), rough=0.4))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Breeze", (0.85, 1.0, 0.97), emit=1.8))


def swirl(side):
    pts, radii = [Vector((0, 0, 0)), Vector((side * 0.03, 0, 0.06))], [0.02, 0.026]
    n = 20
    for k in range(n):
        u = k / (n - 1)
        ang = -math.pi / 2 + side * u * 2 * math.pi * 1.2
        r = 0.13 * (1 - 0.75 * u)
        pts.append(Vector((side * 0.0 + r * math.cos(ang), 0, 0.2 + r * math.sin(ang))))
        radii.append(0.026 * (1 - 0.55 * u) + 0.006)
    return tube("Wisp", pts, radii)


wisps = join("Wisps", emblem_pair(swirl, lift=0.08, lean=0.2, deform=bumps))
wisps.data.materials.append(material("Air", (0.92, 1.0, 1.0), emit=0.6, rough=0.3))


def feather(k):
    f = tongue(0.2, 0.065, curl=0.12, thick=0.25)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    f.rotation_euler = (math.radians(65), 0, 0)   # couchée contre la coque, pointe vers le haut
    return f


feathers = join("Feathers", studs(feather, bumps, lift=0.07))
feathers.data.materials.append(material("Feather", (0.97, 0.98, 1.0), rough=0.6))

finish("ZephyrEgg", [shell, glow, wisps, feathers], out)
