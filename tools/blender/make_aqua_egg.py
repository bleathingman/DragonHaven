# Dragon Haven : Aqua Egg (Eau), V2 au niveau de l'Ember. Design original :
# coque bleu océan en bandes ondulées (comme des vagues superposées), cœur aqua lumineux entre les bandes,
# deux crêtes de vague qui s'enroulent près du sommet, perles en disposition régulière.
# Pièces : Shell, Glow (Neon), Crests (écume), Pearls.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.025, 0.015, 2.0)

B = [-1.05, -0.56, -0.14, 0.26, 0.62, 1.05]
G = 0.05


def bound(k, th):
    return B[k] + (0.075 * math.sin(3 * th + k * 1.4) if 0 < k < len(B) - 1 else 0)


def band(k):
    def fn(a, b):
        th = a * 2 * math.pi
        lo = bound(k, th) + (G if k > 0 else 0)
        hi = bound(k + 1, th) - (G if k < len(B) - 2 else 0)
        return th, lo + (hi - lo) * b
    return fn, True


shell = patch_shell("Shell", [band(k) for k in range(len(B) - 1)], na=48, nb=3, thick=0.09, dome=0.035, deform=bumps)
shell.data.materials.append(material("Ocean", (0.02, 0.12, 0.45), rough=0.3))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Aqua", (0.3, 0.95, 1.0), emit=1.8))

def tilt_y(o, a):
    o.rotation_euler = (0, a, 0)
    return o


crests = join("Crests", emblem_pair(
    lambda side: tilt_y(fan(lambda k, s: tongue(0.4 * s, 0.13 * s, side=side if k == 0 else -side, curl=0.45)), -side * 0.9),
    deform=bumps))
crests.data.materials.append(material("Foam", (0.75, 0.95, 1.0), emit=0.3, rough=0.3))


def pearl(k):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.06)
    bpy.ops.object.shade_smooth()
    return bpy.context.active_object


pearls = join("Pearls", studs(pearl, bumps, lift=0.1))
pearls.data.materials.append(material("Pearl", (0.95, 0.95, 1.0), rough=0.15, metal=0.3))

finish("AquaEgg", [shell, glow, crests, pearls], out)
