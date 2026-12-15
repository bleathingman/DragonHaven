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
        ws = [o.matrix_world @ v.co for v in o.data.vertices]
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
