# Dragon Haven : Astral Egg (Arcane), V2 au niveau de l'Ember. Design original :
# coque indigo en trois bandes, la bande du milieu découpée en tablettes gravées de runes lumineuses,
# anneau en orbite, deux éventails de cristaux près du sommet, étoiles en disposition régulière.
# Pièces : Shell, Glow (cœur + runes, Neon), Ring (Neon), Crystals, Stars.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
from egg_common import *

out = out_dir()
reset()
bumps = make_bumps(0.025, 0.015, 3.3)

G = 0.04
Z0, Z1 = -0.2, 0.34
NT = 8


def ring_band(lo, hi):
    def fn(a, b):
        return a * 2 * math.pi, lo + (hi - lo) * b
    return fn, True, 48, 4


def tablet(i):
    def fn(a, b):
        z = Z0 + G + (Z1 - Z0 - 2 * G) * b
        g = 0.05 / egg_radius(z)
        t0, t1 = i * 2 * math.pi / NT + g, (i + 1) * 2 * math.pi / NT - g
        return t0 + (t1 - t0) * a, z
    return fn, False, 5, 3


cells = [ring_band(-1.05, Z0 - G), ring_band(Z1 + G, 1.05)] + [tablet(i) for i in range(NT)]
shell = patch_shell("Shell", cells, na=6, nb=4, thick=0.09, dome=0.035, deform=bumps)
shell.data.materials.append(material("Indigo", (0.07, 0.05, 0.25), rough=0.35))


def glyph(kind, s=0.075):
    if kind == 0:
        pts = [Vector((s * math.cos(a), s * math.sin(a), 0)) for a in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6, math.pi / 2)]
        return [tube("R", pts, [0.013] * 4, bevel_res=1, poly=True)]
    if kind == 1:
        pts = [Vector((s * 0.8 * math.cos(a), s * 0.8 * math.sin(a), 0)) for a in [k * math.pi / 5 for k in range(11)]]
        return [tube("R", pts, [0.012] * 11, bevel_res=1, poly=True),
                tube("R", [Vector((0, -s, 0)), Vector((0, s, 0))], [0.012] * 2, bevel_res=1, poly=True)]
    pts = [Vector(p) for p in [(0, s, 0), (s * 0.6, 0, 0), (0, -s, 0), (-s * 0.6, 0, 0), (0, s, 0)]]
    return [tube("R", pts, [0.013] * 5, bevel_res=1, poly=True)]


core = glow_core("Core", bumps)
runes = [core]
zc = (Z0 + Z1) / 2
for i in range(NT):
    th = (i + 0.5) * 2 * math.pi / NT
    g = join("Glyph", glyph(i % 3))
    n = egg_normal(th, zc)
    g.location = surf(th, zc, 0.125, bumps)
    g.rotation_mode = "QUATERNION"
    g.rotation_quaternion = n.to_track_quat("Z", "Y")
    runes.append(g)
glow = join("Glow", runes)
glow.data.materials.append(material("Rune", (0.35, 0.95, 1.0), emit=1.8))

ring = torus(1.1, 0.026, location=(0, 0, 0.08), rotation=(0.42, 0.18, 0), seg=64, minor_seg=8)
ring.name = "Ring"
ring.data.materials.append(material("Orbit", (0.6, 0.9, 1.0), emit=1.2))

crystals = join("Crystals", emblem_pair(
    lambda side: fan(lambda k, s: crystal(0.05 * s, 0.26 * s), tilts=(0, 0.5, -0.5), dxs=(0, 0.06, -0.06)),
    lift=0.1, lean=0.4, deform=bumps))
crystals.data.materials.append(material("Arcanite", (1.0, 0.4, 0.85), emit=0.6, rough=0.1))


def star(k):
    me = bpy.data.meshes.new("Star")
    bm = bmesh.new()
    vs = []
    for p in range(8):
        a = p * math.pi / 4
        r = 0.065 if p % 2 == 0 else 0.025
        vs.append(bm.verts.new((r * math.cos(a), r * math.sin(a), 0)))
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("Star", me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = 0.025
    apply_modifiers(o)
    return o


stars = join("Stars", studs(star, bumps, lift=0.115))
stars.data.materials.append(material("Starlight", (1.0, 0.95, 0.7), emit=0.8, rough=0.2))

finish("AstralEgg", [shell, glow, ring, crystals, stars], out)
