# Dragon Haven : outils communs aux scripts de dragons Blender (designs originaux).
# Repère Blender : le dragon regarde vers +Y, Z vers le haut, pattes au sol (z = 0).
# Chaque pièce est un objet séparé nommé <Groupe>_<Matière> (ex. WingL_Membrane) :
#   - le groupe dit quelle partie bouge ensemble en jeu (Body, Head, WingL, LegFL, Tail1…) ;
#   - la matière dit quelle couleur / quel matériau Roblox lui donner (Skin, Plates, Glow, Horn…).
# Les points d'articulation sont écrits dans <nom>_rig.json pour les animations procédurales.
import bpy, bmesh, math, json, os
from mathutils import Vector, Quaternion
from egg_common import material, join, tube, apply_modifiers, smooth_angle, reset, out_dir, tongue

PALETTE = {}   # matière -> matériau Blender (aperçu uniquement : Roblox recolore)
PARTS = {}     # nom de pièce -> liste d'objets à fusionner


def set_palette(colors):
    """colors : matière -> (r, g, b, emission)."""
    for k, (r, g, b, e) in colors.items():
        PALETTE[k] = material(k, (r, g, b), emit=e, rough=0.45 if e == 0 else 0.3)


def add(part, obj):
    PARTS.setdefault(part, []).append(obj)
    return obj


def select_only(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def sph(az, el):
    """Direction : az autour de Z depuis l'avant (+Y) vers +X, el = élévation (degrés)."""
    a, e = math.radians(az), math.radians(el)
    return Vector((math.cos(e) * math.sin(a), math.cos(e) * math.cos(a), math.sin(e)))


def sphx(u, t):
    """Direction à pôle sur l'axe X : t tourne dans le plan YZ (0 = avant, 90 = dessus, -90 = dessous),
    u penche vers +X. Pratique pour les bandes qui passent sous le ventre et sur le dos."""
    u, t = math.radians(u), math.radians(t)
    return Vector((math.sin(u), math.cos(u) * math.cos(t), math.cos(u) * math.sin(t)))


class Ell:
    """Ellipsoïde de référence (corps, crâne…) pour poser plaques, fissures et pointes à sa surface."""

    def __init__(self, c, r):
        self.c, self.r = Vector(c), Vector(r)

    def point(self, d, lift=0.0):
        d = Vector(d).normalized()
        k = 1 / math.sqrt((d.x / self.r.x) ** 2 + (d.y / self.r.y) ** 2 + (d.z / self.r.z) ** 2)
        p = self.c + d * k
        n = self.normal(p)
        return p + n * lift, n

    def normal(self, p):
        q = p - self.c
        return Vector((q.x / self.r.x ** 2, q.y / self.r.y ** 2, q.z / self.r.z ** 2)).normalized()

    def mesh(self, name, seg=24, rings=14):
        return ellipsoid(name, self.c, self.r, seg, rings)


def ellipsoid(name, c, r, seg=20, rings=12, quat=None, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1)
    o = bpy.context.active_object
    o.name = name
    o.scale = r
    if quat is not None:
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = quat
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    return o


def cone(name, base, direction, length, radius, verts=6, smooth=False):
    """Cône droit posé sur base, pointe vers direction (pointes, griffes, cornes courtes)."""
    d = Vector(direction).normalized()
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=0, depth=length,
                                    location=(0, 0, length / 2))
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat("Z", "Y")
    o.location = base
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    return o


def curved_cone(name, pts, r0, sides_res=1):
    """Corne / pointe courbée : tube qui s'affine jusqu'à une pointe."""
    n = len(pts)
    radii = [r0 * (1 - k / (n - 1)) ** 0.9 + 0.002 for k in range(n)]
    return tube(name, [Vector(p) for p in pts], radii, bevel_res=sides_res, res_u=4)


def solid_mesh(name, bm, thick, bevel=0.0, offset=0.0, smooth_deg=40):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thick
    s.offset = offset
    if bevel > 0:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 1
        b.limit_method = "ANGLE"
    apply_modifiers(o)
    smooth_angle(o, smooth_deg)
    return o


def ell_patch(name, ell, dirfn, a0, a1, b0, b1, na=8, nb=6, lift=0.0, thick=0.035, dome=0.015, bevel=0.008):
    """Plaque posée sur un ellipsoïde : grille de directions dirfn(a, b), a dans [a0, a1], b dans [b0, b1]."""
    bm = bmesh.new()
    grid = []
    for i in range(na + 1):
        row = []
        for j in range(nb + 1):
            a = a0 + (a1 - a0) * i / na
            b = b0 + (b1 - b0) * j / nb
            bulge = dome * math.sin(math.pi * i / na) * math.sin(math.pi * j / nb)
            p, _ = ell.point(dirfn(a, b), lift + bulge)
            row.append(bm.verts.new(p))
        grid.append(row)
    for i in range(na):
        for j in range(nb):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - ell.c) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, thick, bevel, offset=1.0)


def crack(name, ell, path, radius=0.016, lift=0.004):
    """Fissure lumineuse en zigzag : path = liste de directions sur l'ellipsoïde."""
    pts = [ell.point(d, lift)[0] for d in path]
    return tube(name, pts, [radius * (1 - 0.45 * k / max(1, len(pts) - 1)) for k in range(len(pts))],
                bevel_res=1, poly=True)


def zigzag(d0, d1, steps, amp, rnd):
    """Directions en zigzag entre deux directions (fissures)."""
    out = []
    side = Vector(d0).cross(Vector(d1)).normalized()
    for k in range(steps + 1):
        t = k / steps
        d = Vector(d0).lerp(Vector(d1), t)
        if 0 < k < steps:
            d += side * amp * (1 if k % 2 else -1) * rnd.uniform(0.6, 1.2)
        out.append(d.normalized())
    return out


def magma_path(d0, h0, steps, step, rnd, turn=32):
    """Marche aléatoire sur la surface (en directions) : trait organique, pas un éclair régulier."""
    d, h = Vector(d0).normalized(), Vector(h0)
    pts = [d]
    for _ in range(steps):
        h = (h - d * h.dot(d)).normalized()
        h = Quaternion(d, math.radians(rnd.uniform(-turn, turn))) @ h
        d = (d + h * step * rnd.uniform(0.7, 1.2)).normalized()
        pts.append(d)
    return pts


def magma(name, ell, d0, h0, steps, rnd, step=0.12, radius=0.012, branches=1):
    """Fissure de magma avec une ou deux ramifications plus fines."""
    path = magma_path(d0, h0, steps, step, rnd)
    objs = [crack(name, ell, path, radius)]
    for _ in range(branches):
        i = rnd.randint(1, steps - 1)
        hb = Quaternion(path[i], math.radians(rnd.choice((-1, 1)) * rnd.uniform(45, 75))) @ Vector(h0)
        objs.append(crack(name, ell, magma_path(path[i], hb, max(2, steps // 2), step * 0.8, rnd), radius * 0.7))
    return objs


def membrane(name, outline, thick=0.025):
    """Membrane d'aile : polygone (liste de points) rempli en éventail depuis son centre."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in outline]
    c = bm.verts.new(sum((Vector(p) for p in outline), Vector()) / len(outline))
    for k in range(len(vs) - 1):
        bm.faces.new((c, vs[k], vs[k + 1]))
    return solid_mesh(name, bm, thick, offset=0.0, smooth_deg=30)


def bezier_pts(p0, p1, p2, n):
    """Courbe quadratique de p0 à p2 tirée vers p1 (bords festonnés des ailes)."""
    p0, p1, p2 = Vector(p0), Vector(p1), Vector(p2)
    return [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in (k / n for k in range(n + 1))]


def build_parts():
    """Fusionne chaque pièce et lui donne le matériau de sa matière."""
    objs = []
    for name, lst in PARTS.items():
        o = join(name, lst) if len(lst) > 1 else lst[0]
        o.name = name
        o.data.name = name
        o.data.materials.clear()
        o.data.materials.append(PALETTE[name.split("_", 1)[1]])
        objs.append(o)
    return objs


def export(file_stem, parts, out, rig):
    """Exporte le FBX (toutes les pièces) et le fichier d'articulations."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    tris = sum(len(p.vertices) - 2 for o in parts for p in o.data.polygons)
    print(f"[dragon] {file_stem} pièces={len(parts)} triangles~{tris}")
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(out, file_stem + ".fbx"),
        use_selection=True, apply_unit_scale=True, axis_forward="-Z", axis_up="Y",
        mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
    )
    # boîte englobante de chaque pièce (unités Blender) : sert à retrouver l'échelle après import
    bounds = {}
    for o in parts:
        # sans les points isolés (aucune face) : Roblox les ignore dans la taille des MeshParts
        used = {i for p in o.data.polygons for i in p.vertices}
        ws = [o.matrix_world @ o.data.vertices[i].co for i in used]
        lo = Vector((min(w.x for w in ws), min(w.y for w in ws), min(w.z for w in ws)))
        hi = Vector((max(w.x for w in ws), max(w.y for w in ws), max(w.z for w in ws)))
        bounds[o.name] = {"min": list(lo), "max": list(hi)}
    rig = {"hinges": {k: list(v) for k, v in rig.items()}, "bounds": bounds,
           "note": "Blender : +Y avant, Z haut. Roblox après import : (x, z, -y)."}
    with open(os.path.join(out, file_stem + "_rig.json"), "w", encoding="utf-8") as f:
        json.dump(rig, f, indent=1)


def render_previews(file_stem, out, target, views, size=640):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.64, 0.68, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    scene.world = world
    bpy.ops.object.light_add(type="AREA", location=(2.5, 2.5, 4))
    key = bpy.context.active_object
    key.data.energy = 420
    key.data.size = 3
    key.rotation_euler = (Vector((0, 0, 0.8)) - key.location).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.light_add(type="AREA", location=(-3, -2, 2.5))
    rim = bpy.context.active_object
    rim.data.energy = 220
    rim.rotation_euler = (Vector((0, 0, 0.8)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = size
    try:
        scene.eevee.use_bloom = True
    except AttributeError:
        pass
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.lens = 50
    scene.camera = cam
    for suffix, loc in views:
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        # chemin absolu : un chemin relatif serait résolu par Blender depuis la racine du disque
        scene.render.filepath = os.path.join(os.path.abspath(out), f"{file_stem}_{suffix}.png")
        bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- nageoires (ajout pour l'Aquafin)
def fan_membrane(name, center, chain, thick=0.022, closed=False):
    """Membrane en éventail depuis un point choisi (racine d'une nageoire) vers une chaîne de points
    du bord. closed=True referme la chaîne (nageoire caudale, centre à l'intérieur)."""
    bm = bmesh.new()
    c = bm.verts.new(Vector(center))
    vs = [bm.verts.new(Vector(p)) for p in chain]
    if closed:
        vs.append(vs[0])
    for k in range(len(vs) - 1):
        bm.faces.new((c, vs[k], vs[k + 1]))
    return solid_mesh(name, bm, thick, offset=0.0, smooth_deg=30)


def fan_fin(root, lead, back, angles, lengths, dip=0.25, bend=None, n=3):
    """Contour d'une nageoire en éventail : rayons partant de root dans le plan (lead, back),
    angles en degrés depuis lead vers back. Le bord se creuse entre deux rayons (dip).
    bend : décalage ajouté au bout de chaque rayon, proportionnel à sa longueur (courbure).
    Renvoie (chaîne du bord, bouts des rayons)."""
    a = Vector(lead).normalized()
    b = Vector(back)
    b = (b - a * b.dot(a)).normalized()
    tips = []
    for th, L in zip(angles, lengths):
        t = math.radians(th)
        tip = Vector(root) + (a * math.cos(t) + b * math.sin(t)) * L
        if bend is not None:
            tip += Vector(bend) * L
        tips.append(tip)
    chain = [tips[0]]
    for p, q in zip(tips, tips[1:]):
        m = (p + q) / 2
        chain += bezier_pts(p, m + (Vector(root) - m) * dip, q, n)[1:]
    return chain, tips


def strip_fin(name, base, top, thick=0.022):
    """Nageoire en bande (crête dorsale) : quads entre la ligne de base et la ligne du bord."""
    bm = bmesh.new()
    vb = [bm.verts.new(Vector(p)) for p in base]
    vt = [bm.verts.new(Vector(p)) for p in top]
    for k in range(len(vb) - 1):
        bm.faces.new((vb[k], vb[k + 1], vt[k + 1], vt[k]))
    return solid_mesh(name, bm, thick, offset=0.0, smooth_deg=30)


def set_alpha(mat_name, alpha):
    """Matière translucide dans les aperçus (dans Roblox : Transparency sur la MeshPart)."""
    m = PALETTE[mat_name]
    m.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = alpha
    m.diffuse_color[3] = alpha


def bez3(p0, p1, p2, p3, s):
    """Point d'une courbe de Bézier cubique (axe de queue)."""
    p0, p1, p2, p3 = (Vector(p) for p in (p0, p1, p2, p3))
    u = 1 - s
    return u ** 3 * p0 + 3 * u * u * s * p1 + 3 * u * s * s * p2 + s ** 3 * p3


# ---------------------------------------------------------------- style low-poly facetté (ajout pour l'Emberwing V2)
# Fonctions optionnelles, préfixées lp_ : les autres espèces ne les utilisent pas et ne changent pas.
# Principe : on modèle en volumes simples (ellipsoïdes, tubes), on les fusionne en une seule surface
# (remaillage voxel), puis on la réduit à quelques centaines de triangles : facettes planes et
# irrégulières, ombrage plat. Les fissures, plaques et pointes sont ensuite posées sur cette surface.
from mathutils.bvhtree import BVHTree
from mathutils import noise as _lp_noise


def lp_shade_flat(o):
    """Ombrage plat : chaque facette garde sa normale (le FBX est exporté avec mesh_smooth_type=FACE)."""
    select_only(o)
    bpy.ops.object.shade_flat()
    return o


def lp_tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def lp_fuse(name, objs, voxel=0.03, tris=600, jitter=0.0, seed=0):
    """Fusionne des volumes fermés en une surface (remaillage voxel), réduite à ~tris triangles.
    jitter : petit déplacement aléatoire des sommets (facettes moins régulières)."""
    o = join(name, objs) if len(objs) > 1 else objs[0]
    o.name = name
    m = o.modifiers.new("Remesh", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = voxel
    apply_modifiers(o)
    d = o.modifiers.new("Decimate", "DECIMATE")
    d.decimate_type = "COLLAPSE"
    d.use_collapse_triangulate = True
    d.ratio = min(1.0, tris / max(1, lp_tris(o)))
    apply_modifiers(o)
    if jitter > 0:
        import random
        r = random.Random(seed)
        for v in o.data.vertices:
            v.co += Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))) * jitter
    return lp_shade_flat(o)


def lp_split(o, pick, name):
    """Sépare les facettes choisies dans un nouvel objet : pick(centre, normale) -> bool.
    Même surface, deux matières : la teinte change par facettes, sans couture visible."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    flags = [bool(pick(f.calc_center_median(), f.normal.copy())) for f in bm.faces]
    bm.free()
    o2 = o.copy()
    o2.data = o.data.copy()
    o2.name = name
    bpy.context.collection.objects.link(o2)
    for ob, keep in ((o, False), (o2, True)):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.faces.ensure_lookup_table()
        dead = [f for f, fl in zip(bm.faces, flags) if fl != keep]
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
    return o2 if any(flags) else None


def lp_noise(p, freq=3.0, seed=0.0):
    """Bruit 3D lisse dans [-1, 1] (taches de facettes sombres)."""
    return _lp_noise.noise(Vector(p) * freq + Vector((seed, seed * 1.7, seed * 0.3)))


class LpSurface:
    """Surface réelle d'un objet facetté : pour poser fissures et plaques exactement dessus."""

    def __init__(self, o):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.transform(o.matrix_world)
        self.bvh = BVHTree.FromBMesh(bm)
        bm.free()

    def snap(self, p, lift=0.0):
        loc, n, _, _ = self.bvh.find_nearest(Vector(p))
        return loc + n * lift, n


def lp_ribbon(name, surf, pts, widths, lift=0.007, thick=0.01, sub=2):
    """Ruban plaqué sur la surface (fissure de lave, liseré) : largeur par point, bouts effilés."""
    P, W = [], []
    for k in range(len(pts) - 1):
        for s in range(sub):
            P.append(Vector(pts[k]).lerp(Vector(pts[k + 1]), s / sub))
            W.append(widths[k] + (widths[k + 1] - widths[k]) * s / sub)
    P.append(Vector(pts[-1]))
    W.append(widths[-1])
    snapped = [surf.snap(p) for p in P]
    bm = bmesh.new()
    L, R, N = [], [], []
    last = len(snapped) - 1
    for i, (p, n) in enumerate(snapped):
        t = snapped[min(i + 1, last)][0] - snapped[max(i - 1, 0)][0]
        s = n.cross(t).normalized()
        c = p + n * lift
        L.append(bm.verts.new(c - s * W[i] / 2))
        R.append(bm.verts.new(c + s * W[i] / 2))
        N.append(n)
    for i in range(last):
        f = bm.faces.new((L[i], L[i + 1], R[i + 1], R[i]))
        f.normal_update()
        if f.normal.dot(N[i]) < 0:
            f.normal_flip()
    o = solid_mesh(name, bm, thick, offset=0.0)
    return lp_shade_flat(o)


def lp_crack(name, surf, ell, d0, h0, steps, rnd, step=0.12, width=0.03, branches=1, turn=34, lift=0.007):
    """Fissure de lave ramifiée : trajet aléatoire (magma_path) sur l'ellipsoïde de référence,
    plaqué sur la surface facettée. Plus large au milieu, effilée aux deux bouts."""
    def one(path, w):
        n = len(path) - 1
        ws = [w * (0.35 + 0.65 * math.sin(math.pi * k / n)) for k in range(n + 1)]
        ws[-1] = w * 0.12
        return lp_ribbon(name, surf, [ell.point(d)[0] for d in path], ws, lift=lift)
    path = magma_path(d0, h0, steps, step, rnd, turn)
    objs = [one(path, width)]
    for _ in range(branches):
        i = rnd.randint(1, max(1, steps - 2))
        hb = Quaternion(path[i], math.radians(rnd.choice((-1, 1)) * rnd.uniform(40, 70))) @ Vector(h0)
        objs.append(one(magma_path(path[i], hb, max(2, steps // 2), step * 0.85, rnd, turn), width * 0.65))
    return objs


def lp_patch(name, surf, ell, dirfn, a0, a1, b0, b1, na=4, nb=2, lift=0.01, thick=0.03, dome=0.012):
    """Plaque facettée posée sur la surface réelle (plaques du ventre) : comme ell_patch, peu de faces."""
    bm = bmesh.new()
    grid = []
    for i in range(na + 1):
        row = []
        for j in range(nb + 1):
            a = a0 + (a1 - a0) * i / na
            b = b0 + (b1 - b0) * j / nb
            bulge = dome * math.sin(math.pi * i / na) * math.sin(math.pi * j / nb)
            p, _ = surf.snap(ell.point(dirfn(a, b))[0], lift + bulge)
            row.append(bm.verts.new(p))
        grid.append(row)
    for i in range(na):
        for j in range(nb):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - ell.c) < 0:
            f.normal_flip()
    return lp_shade_flat(solid_mesh(name, bm, thick, offset=-1.0))


def _lp_curve(pts, s):
    if len(pts) == 4:
        return bez3(*pts, s)
    p0, p1, p2 = (Vector(p) for p in pts)
    return (1 - s) ** 2 * p0 + 2 * (1 - s) * s * p1 + s * s * p2


def lp_horn(name, pts, r0, sides=5, segs=5, flat=1.0, roll=0.0, up=(0, 0, 1), power=0.85):
    """Corne low-poly : anneaux de `sides` sommets le long d'une courbe (3 ou 4 points de contrôle),
    rayon qui s'affine jusqu'à une pointe. flat < 1 aplatit la section (lame).
    Renvoie (objet, liste de (centre, rayon, normale de référence)) pour y poser un liseré."""
    C = [_lp_curve(pts, k / segs) for k in range(segs + 1)]
    bm = bmesh.new()
    rings, frames = [], []
    N = None
    for k, c in enumerate(C):
        T = (C[min(k + 1, segs)] - C[max(k - 1, 0)]).normalized()
        if N is None:
            N = Vector(up) - T * Vector(up).dot(T)
            if N.length < 1e-4:
                N = Vector((1, 0, 0)) - T * T.x
        N = (N - T * N.dot(T)).normalized()
        B = T.cross(N)
        r = r0 * (1 - k / segs) ** power
        frames.append((c, r, N.copy()))
        if k == segs:
            rings.append([bm.verts.new(c)])
            break
        ring = []
        for j in range(sides):
            a = roll + 2 * math.pi * j / sides
            ring.append(bm.verts.new(c + (N * math.cos(a) * flat + B * math.sin(a)) * r))
        rings.append(ring)
    for k in range(segs - 1):
        for j in range(sides):
            j2 = (j + 1) % sides
            bm.faces.new((rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]))
    tip = rings[-1][0]
    for j in range(sides):
        bm.faces.new((rings[-2][j], rings[-2][(j + 1) % sides], tip))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return lp_shade_flat(o), frames


def lp_spike(name, base, direction, length, width, along=(0, 1, 0), thin=0.45, bend=0.25):
    """Pointe aplatie low-poly (crête du dos, épines des joues, griffes) : section en losange large
    dans le sens `along`, qui s'affine et se courbe vers -along (bend)."""
    d = Vector(direction).normalized()
    a = Vector(along) - d * Vector(along).dot(d)
    a = a.normalized() if a.length > 1e-4 else d.orthogonal().normalized()
    mid = Vector(base) + d * length * 0.5 - a * length * bend * 0.3
    tip = Vector(base) + d * length - a * length * bend
    return _lp_spike_mesh(name, Vector(base), mid, tip, a, d, width, thin)


def _lp_spike_mesh(name, base, mid, tip, a, d, width, thin):
    b = d.cross(a).normalized()
    bm = bmesh.new()
    r0 = [bm.verts.new(base + a * width), bm.verts.new(base + b * width * thin),
          bm.verts.new(base - a * width), bm.verts.new(base - b * width * thin)]
    w1 = width * 0.55
    r1 = [bm.verts.new(mid + a * w1), bm.verts.new(mid + b * w1 * thin),
          bm.verts.new(mid - a * w1), bm.verts.new(mid - b * w1 * thin)]
    t = bm.verts.new(tip)
    for j in range(4):
        j2 = (j + 1) % 4
        bm.faces.new((r0[j], r0[j2], r1[j2], r1[j]))
        bm.faces.new((r1[j], r1[j2], t))
    bm.faces.new(list(reversed(r0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return lp_shade_flat(o)


def lp_ring(name, c, quat, rx, ry, minor, seg=14, minor_seg=4):
    """Anneau elliptique low-poly (contour des yeux), orienté par quat (axe Z = normale)."""
    bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=minor, major_segments=seg,
                                     minor_segments=minor_seg)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:   # ellipse : on étire le grand cercle sans épaissir le petit
        q = Vector((v.co.x, v.co.y, 0))
        ql = q.length
        if ql > 1e-6:
            core = q / ql
            off = v.co - core
            v.co = Vector((core.x * rx, core.y * ry, 0)) + off
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = quat
    o.location = c
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return lp_shade_flat(o)


def lp_decal(name, surf, center, ex, ey, rx, ry, seg=14, lift=0.003, thick=0.004):
    """Disque elliptique plaqué sur une surface courbe (pupille) : contour dans le plan (ex, ey)
    autour de center, chaque point ramené sur la surface. Reste visible sur toute sa largeur."""
    bm = bmesh.new()
    c, n0 = surf.snap(center, lift)
    vc = bm.verts.new(c)
    ring = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        p, _ = surf.snap(Vector(center) + Vector(ex) * rx * math.cos(a) + Vector(ey) * ry * math.sin(a), lift)
        ring.append(bm.verts.new(p))
    for k in range(seg):
        f = bm.faces.new((vc, ring[k], ring[(k + 1) % seg]))
        f.normal_update()
        if f.normal.dot(n0) < 0:
            f.normal_flip()
    return lp_shade_flat(solid_mesh(name, bm, thick, offset=0.0))


# ---------------------------------------------------------------- armure volcanique (ajout pour l'Emberwing V3)
# Fonctions optionnelles : plaques de roche en relief, veines de magma économes en triangles, fissures
# qui marchent librement sur la surface facettée. Les autres espèces ne les utilisent pas.
def lp_vein(name, surf, pts, widths, lift=0.009, sink=0.006, sub=2):
    """Veine de magma en « toit » : une arête centrale soulevée et deux bords enfoncés dans la peau.
    Pas de face cachée (2 fois moins de triangles qu'un ruban épaissi), aucun jour visible sous les bords."""
    P, W = [], []
    for k in range(len(pts) - 1):
        for s in range(sub):
            P.append(Vector(pts[k]).lerp(Vector(pts[k + 1]), s / sub))
            W.append(widths[k] + (widths[k + 1] - widths[k]) * s / sub)
    P.append(Vector(pts[-1]))
    W.append(widths[-1])
    snapped = [surf.snap(p) for p in P]
    bm = bmesh.new()
    L, C, R, N = [], [], [], []
    last = len(snapped) - 1
    for i, (p, n) in enumerate(snapped):
        t = snapped[min(i + 1, last)][0] - snapped[max(i - 1, 0)][0]
        s = n.cross(t)
        s = s.normalized() if s.length > 1e-6 else n.orthogonal().normalized()
        L.append(bm.verts.new(p - s * W[i] / 2 - n * sink))
        C.append(bm.verts.new(p + n * lift))
        R.append(bm.verts.new(p + s * W[i] / 2 - n * sink))
        N.append(n)
    for i in range(last):
        for f in (bm.faces.new((L[i], L[i + 1], C[i + 1], C[i])), bm.faces.new((C[i], C[i + 1], R[i + 1], R[i]))):
            f.normal_update()
            if f.normal.dot(N[i]) < 0:
                f.normal_flip()
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return lp_shade_flat(o)


def lp_surface_walk(surf, start, heading, steps, step, rnd, turn=30):
    """Marche aléatoire directement sur la surface facettée : liste de points (trajet d'une fissure)."""
    p, n = surf.snap(start)
    h = Vector(heading)
    pts = [p]
    for _ in range(steps):
        h = h - n * h.dot(n)
        h = h.normalized() if h.length > 1e-6 else n.orthogonal().normalized()
        h = Quaternion(n, math.radians(rnd.uniform(-turn, turn))) @ h
        p, n = surf.snap(p + h * step * rnd.uniform(0.75, 1.2))
        pts.append(p)
    return pts


def lp_crack_walk(name, surf, start, heading, steps, rnd, step=0.07, width=0.035, branches=1, turn=30,
                  lead=None):
    """Fissure de lave qui marche sur la surface facettée (cuisses, queue, tête), en veines lp_vein.
    lead : points du début imposés (ex. le bord d'une plaque que la lave longe avant de s'en échapper) ;
    la veine y est plus fine, s'élargit là où elle quitte la plaque, puis s'effile."""
    lead = list(lead or [])
    walk = lp_surface_walk(surf, start, heading, steps, step, rnd, turn)
    pts = lead + walk[1:] if lead else walk
    nl, n = len(lead), len(pts) - 1
    ws = []
    for k in range(n + 1):
        if lead and k < nl:
            ws.append(width * (0.25 + 0.45 * k / max(1, nl - 1)))
        else:
            j = (k - max(0, nl - 1)) / max(1, n - max(0, nl - 1))
            ws.append(width * ((1 - 0.85 * j) if lead else (0.35 + 0.65 * math.sin(math.pi * j))))
    ws[-1] = width * 0.1
    objs = [lp_vein(name, surf, pts, ws)]
    for _ in range(branches):
        i = rnd.randint(1, max(1, len(walk) - 3))
        p, nn = surf.snap(walk[i])
        hb = Quaternion(nn, math.radians(rnd.choice((-1, 1)) * rnd.uniform(40, 70))) @ (walk[i + 1] - walk[i])
        bw = lp_surface_walk(surf, walk[i], hb, max(2, steps // 2), step * 0.85, rnd, turn)
        k_n = len(bw) - 1
        objs.append(lp_vein(name, surf, bw, [width * 0.6 * (1 - 0.85 * k / k_n) for k in range(k_n + 1)]))
    return objs


def lp_shard(name, surf, at, radius, rnd, sides=6, height=0.035, aspect=1.0, along=None, sink=0.014,
             peak=0.35, inset=0.3, wobble=0.22):
    """Plaque de roche ou d'obsidienne posée sur la surface : contour polygonal irrégulier, bord en biseau,
    dessus à facettes avec un sommet décentré (éclat de roche, pas un disque régulier).
    aspect > 1 allonge la plaque dans la direction `along`. Renvoie (objet, centre, normale, contour)."""
    p, n = surf.snap(at)
    a0 = Vector(along) if along is not None else n.orthogonal()
    t1 = a0 - n * a0.dot(n)
    t1 = t1.normalized() if t1.length > 1e-5 else n.orthogonal().normalized()
    t2 = n.cross(t1)
    bm = bmesh.new()
    base, top, outline = [], [], []
    off = rnd.uniform(0, 2 * math.pi / sides)
    for k in range(sides):
        a = off + 2 * math.pi * (k + rnd.uniform(-wobble, wobble)) / sides
        r = radius * rnd.uniform(0.72, 1.12)
        s, sn = surf.snap(p + (t1 * math.cos(a) * aspect + t2 * math.sin(a)) * r)
        outline.append(s)
        base.append(bm.verts.new(s - sn * sink))
        top.append(bm.verts.new(s + (p - s) * inset * rnd.uniform(0.7, 1.3) + sn * height * rnd.uniform(0.7, 1.2)))
    apex = bm.verts.new(p + n * height * (1 + peak) + (t1 * rnd.uniform(-1, 1) + t2 * rnd.uniform(-1, 1))
                        * radius * 0.2)
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((base[k], base[k2], top[k2], top[k]))
        bm.faces.new((top[k], top[k2], apex))
    bm.faces.new(list(reversed(base)))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return lp_shade_flat(o), p, n, outline


def lp_rim_arc(surf, center, outline, i_end, count, grow=0.012, sub=2):
    """Points d'un arc du contour d'une plaque (count arêtes, qui finit au sommet i_end), poussés de `grow`
    vers l'extérieur et plaqués sur la surface : trajet d'une coulure de lave qui longe le bord."""
    m = len(outline)
    c, n0 = surf.snap(center)
    pts = []
    for e in range(count, 0, -1):
        a, b = Vector(outline[(i_end - e) % m]), Vector(outline[(i_end - e + 1) % m])
        for s in range(sub):
            q = a.lerp(b, s / sub)
            d = q - c
            d = d - n0 * d.dot(n0)
            pts.append(surf.snap(q + d.normalized() * grow)[0])
    q = Vector(outline[i_end % m])
    d = q - c
    d = d - n0 * d.dot(n0)
    pts.append(surf.snap(q + d.normalized() * grow)[0])
    return pts


# ---------------------------------------------------------------- tête de reptile (ajout pour l'Emberwing V3, passe tête)
def lp_box(name, c, size, rot=(0, 0, 0)):
    """Volume en boîte (dimensions complètes `size`, rotation d'Euler en degrés) à fusionner avec lp_fuse :
    garde des plans nets après la fusion voxel (front anguleux, arête du museau, arcades)."""
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    o.rotation_euler = tuple(math.radians(a) for a in rot)
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def lp_almond_eye(name, surf, center, fwd, a, b_up, b_dn, depth=0.045, tilt=0.0, sink=0.012, seg=8):
    """Œil en amande posé dans la surface : contour à coins pointus (arc haut b_up, arc bas b_dn, demi-largeur
    a, le long de `fwd` = direction du museau), légèrement bombé. tilt (radians) relève le coin arrière.
    Renvoie (objet, arc du haut, arc du bas, centre, normale, fwd, haut) ; les arcs vont de l'arrière à l'avant."""
    c, n = surf.snap(center)
    f = Vector(fwd) - n * Vector(fwd).dot(n)
    f.normalize()
    u_ax = n.cross(f) if n.cross(f).dot(Vector((0, 0, 1))) > 0 else f.cross(n)
    u_ax.normalize()

    def at(u, v):
        uu, vv = u * math.cos(tilt) + v * math.sin(tilt), -u * math.sin(tilt) + v * math.cos(tilt)
        return c + f * uu + u_ax * vv

    def prof(x):   # 1 au milieu, 0 aux coins, pente finie : coins pointus mais œil bien plein
        return 1 - abs(x) ** 2.4
    up_arc = [at(a * (-1 + 2 * k / seg), b_up * prof(-1 + 2 * k / seg)) for k in range(seg + 1)]
    dn_arc = [at(a * (-1 + 2 * k / seg), -b_dn * prof(-1 + 2 * k / seg)) for k in range(seg + 1)]
    outline = up_arc + list(reversed(dn_arc[1:-1]))
    bm = bmesh.new()
    rings = []
    for s in (1.0, 0.68, 0.34):
        ring = []
        for q in outline:
            p, pn = surf.snap(c + (q - c) * s)
            ring.append(bm.verts.new(p + n * (depth * (1 - s * s) - sink)))
        rings.append(ring)
    apex = bm.verts.new(c + n * (depth - sink))
    m = len(outline)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(m):
            bm.faces.new((r0[k], r0[(k + 1) % m], r1[(k + 1) % m], r1[k]))
    for k in range(m):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % m], apex))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return lp_shade_flat(o), up_arc, dn_arc, c, n, f, u_ax
