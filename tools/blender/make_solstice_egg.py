# Dragon Haven : Solstice Egg (Lumière), V2 au niveau de l'Ember. Design original :
# coque ivoire en appareillage décalé (comme les pierres d'un temple), lumière dorée dans les joints,
# deux gerbes de rayons près du sommet, halo flottant, gemmes en disposition régulière.
# Pièces : Shell, Glow (Neon), Rays (or), Halo (Neon), Gems.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.02, 0.012, 0.3)

G = 0.055
ROWS = [(-1.05, -0.3, 10, 0.0), (-0.3, 0.33, 10, 0.5), (0.33, 1.05, 6, 0.25)]


def brick(z0, z1, n, off, i):
    def fn(a, b):
        lo = z0 if z0 < -1 else z0 + G
        hi = z1 if z1 > 1 else z1 - G
        z = lo + (hi - lo) * b
        g = G / max(egg_radius(max(-0.98, min(0.98, z))), 0.25)
        t0 = (i + off) * 2 * math.pi / n + g
        t1 = (i + 1 + off) * 2 * math.pi / n - g
        return t0 + (t1 - t0) * a, z
    return fn, False, 6, 6


cells = [brick(z0, z1, n, off, i) for z0, z1, n, off in ROWS for i in range(n)]
shell = patch_shell("Shell", cells, na=6, nb=6, thick=0.09, dome=0.035, deform=bumps)
shell.data.materials.append(material("Ivory", (0.95, 0.9, 0.78), rough=0.35))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Sunlight", (1.0, 0.8, 0.3), emit=2.0))

rays = join("Rays", emblem_pair(
    lambda side: fan(lambda k, s: tongue(0.42 * s, 0.07 * s, curl=0.0, thick=0.4), tilts=(0, 0.5, -0.5)),
    deform=bumps))
rays.data.materials.append(material("Gold", (1.0, 0.75, 0.25), rough=0.25, metal=1.0))

halo = torus(0.34, 0.035, location=(0, 0, 1.33), rotation=(0.12, 0, 0))
halo.name = "Halo"
halo.data.materials.append(material("HaloLight", (1.0, 0.88, 0.45), emit=1.5))


def gem(k):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.06)
    o = bpy.context.active_object
    o.scale = (1, 1, 0.55)
    return o


gems = join("Gems", studs(gem, bumps, lift=0.1))
gems.data.materials.append(material("Topaz", (1.0, 0.85, 0.4), emit=0.3, rough=0.1))

finish("SolsticeEgg", [shell, glow, rays, halo, gems], out, cam_target_z=1.15)
