# Dragon Haven : Frost Egg (Glace), V2 au niveau de l'Ember. Design original :
# coque en facettes de glace plates (taille cristal), lumière froide entre les facettes,
# deux flocons près du sommet, éclats de glace en disposition régulière.
# Pièces : Shell (glace), Glow (Neon), Snowflakes, Shards.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.03, 0.015, 4.0)

shell = plate_shell("Shell", subdiv=2, gap=0.028, thick=0.09, bevel=0.015, seed=4, irregular=0.1,
                    merge=True, deform=bumps, dome=False)
smooth_angle(shell, 15)
shell.data.materials.append(material("Glacier", (0.45, 0.72, 0.9), rough=0.15))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Frostlight", (0.8, 0.97, 1.0), emit=1.8))


def snowflake(side):
    r, c = 0.17, Vector((0, 0, 0.19))
    parts = []
    for k in range(6):
        a = k * math.pi / 3
        d = Vector((math.cos(a), 0, math.sin(a)))
        perp = Vector((-d.z, 0, d.x))
        parts.append(tube("Arm", [c, c + d * r], [0.016, 0.012], bevel_res=1, poly=True))
        for t, l in ((0.45, 0.06), (0.72, 0.04)):
            base = c + d * r * t
            for s in (-1, 1):
                tip = base + (d * 0.7 + perp * s * 0.7).normalized() * l
                parts.append(tube("Twig", [base, tip], [0.011, 0.008], bevel_res=1, poly=True))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.03, location=c)
    parts.append(bpy.context.active_object)
    return join("Snowflake", parts)


flakes = join("Snowflakes", emblem_pair(snowflake, lift=0.08, lean=0.2, deform=bumps))
flakes.data.materials.append(material("Snow", (0.95, 0.98, 1.0), emit=0.4, rough=0.3))

shards = join("Shards", studs(lambda k: crystal(0.035, 0.13), bumps, lift=0.06))
shards.data.materials.append(material("Ice", (0.65, 0.92, 1.0), emit=0.3, rough=0.05))

finish("FrostEgg", [shell, glow, flakes, shards], out)
