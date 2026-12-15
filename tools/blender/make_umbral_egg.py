# Dragon Haven : Umbral Egg (Ombre), V2 au niveau de l'Ember. Design original :
# coque noire violacée en côtes ondulées et bombées, énergie violette entre les côtes,
# deux croissants d'ombre près du sommet, pointes sombres en disposition régulière.
# Pièces : Shell, Glow (Neon), Crescents, Spikes.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.03, 0.02, 2.4)

N = 9
D = 2 * math.pi / N
G = 0.04


def edge_th(k, z):
    return k * D + 0.13 * math.sin(z * 3.2 + k * 1.9)


def rib(k):
    def fn(a, b):
        z = -1 + 2 * a
        g = G / max(egg_radius(z), 0.2)
        lo, hi = edge_th(k, z) + g, edge_th(k + 1, z) - g
        return lo + (hi - lo) * b, z
    return fn, False


shell = patch_shell("Shell", [rib(k) for k in range(N)], na=36, nb=4, thick=0.09, dome=0.07, deform=bumps)
shell.data.materials.append(material("Void", (0.05, 0.025, 0.08), rough=0.25))
glow = glow_core("Glow", bumps)
glow.data.materials.append(material("Shadowfire", (0.55, 0.15, 1.0), emit=2.0))

crescents = join("Crescents", emblem_pair(
    lambda side: fan(lambda k, s: tongue(0.46 * s, 0.11 * s, side=-side, curl=0.55, thick=0.35),
                     tilts=(0, 0.6 * side), dxs=(0, 0.07 * side), scales=(1, 0.6)),
    deform=bumps))
crescents.data.materials.append(material("Dusk", (0.25, 0.1, 0.4), emit=0.2, rough=0.2))


def spike(k):
    h = 0.3
    bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.065, radius2=0, depth=h)
    sp = bpy.context.active_object
    for v in sp.data.vertices:   # courbée vers le haut
        t = v.co.z / h + 0.5
        v.co.y += 0.08 * t * t
    return sp


spikes = join("Spikes", studs(spike, bumps, lift=0.1))
spikes.data.materials.append(material("Obsidian", (0.08, 0.04, 0.1), rough=0.15))

finish("UmbralEgg", [shell, glow, crescents, spikes], out)
