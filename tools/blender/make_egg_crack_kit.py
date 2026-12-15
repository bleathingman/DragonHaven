# Dragon Haven : kit d'éclosion commun aux 10 œufs (design original).
# Cracks : réseau de fissures (anneau en zigzag + branches), posé juste au-dessus de la coque des œufs,
#          coloré en jeu avec la couleur lumineuse de l'œuf (Neon).
# TopShell / BottomShell : coquille lisse coupée en deux le long du même zigzag ; en jeu elles prennent
#          la couleur et le matériau de la coque de l'œuf et s'ouvrent à l'éclosion.
# Le centre de l'œuf reste à l'origine (ground=False) pour se caler sur les modèles d'œufs.
# Usage : blender --background --factory-startup --python make_egg_crack_kit.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from egg_common import *

out = out_dir()
reset()
rnd = random.Random(12)

TEETH = 8


def tri(x):
    return 2 * abs(2 * (x - math.floor(x + 0.5))) - 1


def jag(th):
    """Ligne de rupture en zigzag autour de l'œuf, un peu au-dessus du milieu."""
    return 0.18 + 0.11 * tri(th * TEETH / (2 * math.pi))


G = 0.012
top = (lambda a, b: (a * 2 * math.pi, jag(a * 2 * math.pi) + G + (1.05 - jag(a * 2 * math.pi) - G) * b), True)
bottom = (lambda a, b: (a * 2 * math.pi, -1.05 + (jag(a * 2 * math.pi) - G + 1.05) * b), True)
scale_out = lambda co: 1.04
top_shell = patch_shell("TopShell", [top], na=64, nb=10, thick=0.08, bevel=0.012, dome=0.0, deform=scale_out)
bottom_shell = patch_shell("BottomShell", [bottom], na=64, nb=14, thick=0.08, bevel=0.012, dome=0.0, deform=scale_out)
top_shell.data.materials.append(material("ShellTop", (0.85, 0.8, 0.7), rough=0.5))
bottom_shell.data.materials.append(material("ShellBottom", (0.85, 0.8, 0.7), rough=0.5))

LIFT = 0.15   # au-dessus des plaques les plus épaisses des œufs


def p(th, z):
    return egg_point(th, z) + egg_normal(th, z) * LIFT


cracks = []
# anneau : passe par tous les coins du zigzag
ring = [p(k * math.pi / TEETH, jag(k * math.pi / TEETH)) for k in range(2 * TEETH + 1)]
cracks.append(tube("Ring", ring, [0.03] * len(ring), bevel_res=1, poly=True))
# branches qui partent des coins vers le haut et vers le bas
for k in range(2 * TEETH):
    if k % 2:
        continue
    th = k * math.pi / TEETH + rnd.uniform(-0.05, 0.05)
    z = jag(th)
    up = (k // 2) % 2 == 0
    pts, radii = [p(th, z)], [0.028]
    for s in range(3):
        z += (0.17 if up else -0.17) * rnd.uniform(0.8, 1.1)
        th += rnd.choice((-1, 1)) * rnd.uniform(0.12, 0.22)
        pts.append(p(th, max(-0.92, min(0.9, z))))
        radii.append(0.024 - 0.006 * s)
    cracks.append(tube("Branch", pts, radii, bevel_res=1, poly=True))
crack_obj = join("Cracks", cracks)
crack_obj.data.materials.append(material("CrackGlow", (1.0, 0.85, 0.4), emit=2.0))

finish("EggCrackKit", [top_shell, bottom_shell, crack_obj], out, cam_target_z=0.0, ground=False)
