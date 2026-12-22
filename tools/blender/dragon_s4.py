# Dragon Haven : compléments pour les dragons « S4 » (même style que S3, silhouettes plus personnelles).
# Ajoute à dragon_s3.py : une membrane d'aile gonflée à deux tons (web), l'appareil photo exact du livre
# du jeu (book) et le rendu en ombre chinoise (shadow), pour juger la ressemblance avant tout détail.
from dragon_s3 import *


def web(fingers, start, tones=.66, scallop=.17, billow=.07, thick=.034, nu=5, nv=9, n=(0, 1, 0)):
    """Membrane tendue entre des doigts. fingers : pointes, de l'avant de l'aile vers le corps ; start(u) :
    point d'attache pour u de 0 à 1. Renvoie [intérieur, bord], deux coques fermées au raccord net."""
    F, n = [Vector(p) for p in fingers], Vector(n).normalized()
    K = len(F) - 1

    def P(u, v):
        k = min(K - 1, int(u * K))
        f = u * K - k
        a, b, s = F[k], F[k + 1], Vector(start(u))
        e = a.lerp(b, f)
        L = (a - s).length * (1 - f) + (b - s).length * f
        e = s + (e - s).normalized() * L * (1 - scallop * math.sin(math.pi * f) ** .8)
        return s.lerp(e, v) + n * billow * math.sin(math.pi * f) * math.sin(math.pi * min(1, v * .9))
    out = []
    for v0, v1 in ((.0, tones), (tones, 1.0)):
        bm = bmesh.new()
        m = max(3, round(nv * (v1 - v0)))
        U, W = K * nu, m
        g = {}
        for s in (1, -1):
            for i in range(U + 1):
                for j in range(W + 1):
                    v = v0 + (v1 - v0) * j / W
                    h = thick / 2 * (1 - .65 * v ** 3)
                    g[s, i, j] = bm.verts.new(P(i / U, v) + n * s * h)
            for i in range(U):
                for j in range(W):
                    q = [g[s, i, j], g[s, i + 1, j], g[s, i + 1, j + 1], g[s, i, j + 1]]
                    bm.faces.new(q if s == 1 else q[::-1])
        rim = [(i, 0) for i in range(U)] + [(U, j) for j in range(W)] + [(i, W) for i in range(U, 0, -1)] + [(0, j) for j in range(W, 0, -1)]
        for a, b in zip(rim, rim[1:] + rim[:1]):
            bm.faces.new((g[(1, *a)], g[(-1, *a)], g[(-1, *b)], g[(1, *b)]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        out.append(obj_from_bm("Web", bm, False, 60))
    return out


def rock(balls, tris=500, voxel=.022, smooth=10):
    """Rocher usé : quelques boules fondues, sans arête."""
    return blob([ball(*b) for b in balls], tris, voxel, smooth, symmetric=False)


def book(pts, unit=1 / 3):
    """Appareil photo de UI.viewport (livre et boutique) : renvoie position, cible et focale (image carrée)."""
    lo, hi = (V(*(f(p[k] for p in pts) for k in range(3))) for f in (min, max))
    c, size = (lo + hi) / 2, max(hi - lo)
    d = size * 1.05 + unit
    return c + V(.75, 1, .4).normalized() * d, c, 18 / math.tan(math.radians(20))


def shadow(on=True):
    """Ombre chinoise : tout en noir sur fond blanc."""
    if on:
        m = bpy.data.materials.new("Noir")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        e, o = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
        e.inputs[0].default_value = (0, 0, 0, 1)
        nt.links.new(e.outputs[0], o.inputs[0])
        bpy.context.view_layer.material_override = m
        bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
        bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 1
    else:
        bpy.context.view_layer.material_override = None
        bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.62, .66, .72, 1)
        bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = .75


def clean(parts):
    """Retire les faces écrasées laissées par la décimation."""
    for o in parts:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=2e-4)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context="FACES_ONLY")
        bm.to_mesh(o.data)
        bm.free()
    return parts


def finish_s4(stem, species, parts, out, rig, mats):
    """Contrôle, export, palette, table de couleurs, puis aperçus : vue du livre, héros, profil, arrière."""
    for m in PALETTE.values():
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .65
    check(parts, rig, stem)
    export(stem, parts, out, rig)
    write_palette(stem, out, mats)
    save_colors(stem, out, species, mats)
    if os.environ.get("S4_NORENDER"):
        return
    pts = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    cam = studio(800, 32)
    for name, loc in (("preview", book(pts)[0]), ("hero", V(*HERO[0])), ("side", V(6.4, -.2, 1.35)), ("back", V(-3.5, -4.9, 3.0))):
        tgt, cam.data.lens = fit(loc, pts)
        shoot(cam, loc, tgt, os.path.join(out, f"{stem}_{name}.png"))
