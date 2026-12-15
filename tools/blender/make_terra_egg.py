# Dragon Haven : Terra Egg (Terre), V2 au niveau de l'Ember. Design original :
# grosses plaques de pierre bombées sur un cœur de terre sombre, deux grappes de cristaux ambre
# près du sommet, galets en disposition régulière.
# Pièces : Shell (pierre), Core (terre), Crystals (ambre, Glass/Neon), Pebbles.
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from egg_common import *

out = out_dir()
reset()
rnd = random.Random(7)
bumps = make_bumps(0.035, 0.02, 1.7)

shell = plate_shell("Shell", subdiv=1, gap=0.045, thick=0.13, bevel=0.035, jitter=0.05, seed=3,
                    irregular=0.08, deform=bumps)
smooth_angle(shell)
shell.data.materials.append(material("Sandstone", (0.42, 0.27, 0.13), rough=0.9))
core = glow_core("Core", bumps, radius=0.95)
core.data.materials.append(material("Soil", (0.1, 0.05, 0.03), rough=0.9))

crystals = join("Crystals", emblem_pair(
    lambda side: fan(lambda k, s: crystal(0.07 * s, 0.3 * s), tilts=(0, 0.45, -0.45), dxs=(0, 0.08, -0.08)),
    lift=0.1, lean=0.45, deform=bumps))
crystals.data.materials.append(material("Amber", (1.0, 0.6, 0.1), emit=0.8, rough=0.1))


def pebble(k):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
    o = bpy.context.active_object
    s = rnd.uniform(0.9, 1.1)
    o.scale = (0.12 * s, 0.1 * s, 0.07)
    o.rotation_euler = (0, 0, rnd.uniform(0, 3))
    return o


pebbles = join("Pebbles", studs(pebble, bumps, lift=0.14))
pebbles.data.materials.append(material("Stone", (0.4, 0.37, 0.34), rough=0.95))

finish("TerraEgg", [shell, core, crystals, pebbles], out)
