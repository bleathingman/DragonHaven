# Dragon Haven : outils communs aux scripts d'œufs Blender (designs originaux).
# Importé par make_<nom>_egg.py. Toutes les pièces sont des objets séparés, exportés ensemble en FBX
# (une pièce = une MeshPart dans Roblox, colorée là-bas avec Color et Material).
import bpy, bmesh, math, os, sys
from mathutils import Vector

SX = 0.78  # largeur de l'œuf par rapport à sa hauteur


def out_dir():
    d = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(d, exist_ok=True)
    return d


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, emit=0.0, rough=0.6, metal=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def taper(z):
    return 1 - 0.22 * max(z, 0) + 0.05 * min(z, 0)


def egg_radius(z):
    """Rayon horizontal de l'œuf (hauteur -1..1) à la hauteur z."""
    return math.sqrt(max(0.0, 1 - z * z)) * SX * taper(z)


def egg_point(theta, z, lift=0.0):
    r = egg_radius(z) + lift
    return Vector((r * math.cos(theta), r * math.sin(theta), z + (lift * z if abs(z) > 0.9 else 0)))


def egg_normal(theta, z):
    e = 0.01
    p = egg_point(theta, z)
    a = egg_point(theta + e, z) - p
    b = egg_point(theta, min(z + e, 0.999)) - p
    n = a.cross(b).normalized()
    return n if n.dot(Vector((p.x, p.y, 0))) >= 0 else -n


def egg_shape(obj):
    for v in obj.data.vertices:
        t = taper(v.co.z)
        v.co.x *= SX * t
        v.co.y *= SX * t


def smooth_egg(name, radius=1.0, seg=40, rings=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=radius)
    o = bpy.context.active_object
    o.name = name
    egg_shape(o)
    bpy.ops.object.shade_smooth()
    return o


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


FRONT = -math.pi / 4   # côté tourné vers la caméra des aperçus


def make_bumps(a1=0.03, a2=0.018, ph=1.0):
    """Facteur radial doux : silhouette arrondie mais pas parfaite (référence : Ember Egg V2)."""
    def f(co):
        th = math.atan2(co.y, co.x)
        return 1 + a1 * math.sin(3 * th + ph) * math.cos(2.2 * co.z) + a2 * math.sin(5 * th + 2.5 * co.z + ph)
    return f


def surf(th, z, lift=0.0, deform=None):
    p = egg_point(th, z)
    if deform:
        p = p * deform(p)
    return p + egg_normal(th, z) * lift


def smooth_angle(o, deg=40):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(deg))


def glow_core(name, deform=None, radius=0.97):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=18, radius=radius)
    o = bpy.context.active_object
    o.name = name
    egg_shape(o)
    bpy.ops.object.shade_smooth()
    if deform:
        for v in o.data.vertices:
            v.co *= deform(v.co)
    return o


def _unused_glow_core(name, deform=None, radius=0.97):
    o = smooth_egg(name, radius=radius)
    if deform:
        for v in o.data.vertices:
            v.co *= deform(v.co)
    return o


def patch_shell(name, cells, na, nb, thick=0.08, bevel=0.02, dome=0.03, deform=None):
    """Coque faite de morceaux posés sur l'œuf, aux bords nets.
    cells : liste de (fn, wrap). fn(a, b) -> (theta, z) pour a, b dans [0, 1] ; wrap=True si le
    morceau fait le tour complet (pas de bombé le long de a). Les espaces entre morceaux laissent
    voir le cœur lumineux."""
    bm = bmesh.new()
    for cell in cells:   # (fn, wrap) ou (fn, wrap, na, nb) pour une résolution propre au morceau
        fn, wrap = cell[0], cell[1]
        cna, cnb = (cell[2], cell[3]) if len(cell) > 2 else (na, nb)
        grid = []
        for i in range(cna + 1):
            row = []
            for j in range(cnb + 1):
                a, b = i / cna, j / cnb
                th, z = fn(a, b)
                z = max(-0.999, min(0.999, z))
                bulge = dome * math.sin(math.pi * b) * (1 if wrap else math.sin(math.pi * a))
                row.append(bm.verts.new(surf(th, z, bulge, deform)))
            grid.append(row)
        for i in range(cna):
            for j in range(cnb):
                try:
                    bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
                except ValueError:
                    pass
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)   # soude la couture des anneaux
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=1e-6)
    for f in bm.faces:   # toutes les faces vers l'extérieur
        if f.normal.dot(f.calc_center_median()) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thick
    s.offset = 1.0
    b = o.modifiers.new("Bevel", "BEVEL")
    b.width = bevel
    b.segments = 1
    b.limit_method = "ANGLE"
    apply_modifiers(o)
    smooth_angle(o)
    return o


def tongue(h, w, tilt=0.0, dx=0.0, side=1, curl=0.16, thick=0.5, seg=12, rings=10):
    """Langue (flamme, feuille, rayon…) : base ronde, corps qui s'affine, pointe qui s'enroule."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1)
    f = bpy.context.active_object
    for v in f.data.vertices:
        t = (v.co.z + 1) / 2
        r = math.sin(min(1.0, t / 0.3) * math.pi / 2) if t < 0.3 else ((1 - t) / 0.7) ** 1.3
        v.co.x *= w * r
        v.co.y *= thick * w * r + 0.005
        v.co.z = t * h
        v.co.x += side * h * curl * math.sin(math.pi * t * 1.7) * t
    bpy.ops.object.shade_smooth()
    f.rotation_euler = (0, tilt, 0)
    f.location = (dx, 0, 0)
    return f


def fan(make, tilts=(0, 0.55, -0.55), dxs=(0, 0.07, -0.07), scales=(1, 0.65, 0.65)):
    """Éventail de 3 éléments dans le plan XZ (comme les flammes de l'Ember)."""
    objs = []
    for k, (t, dx, s) in enumerate(zip(tilts, dxs, scales)):
        o = make(k, s)
        o.rotation_euler = (0, t, 0)
        o.location = (dx, 0, 0)
        objs.append(o)
    return join("Fan", objs)


def emblem_pair(build, z=0.5, spread=0.62, lift=0.07, lean=0.3, deform=None):
    """Deux ornements près du sommet, à plat contre la coque, de part et d'autre de l'avant.
    build(side) renvoie un objet construit dans le plan XZ (face plate vers Y), qui pousse vers +Z."""
    from mathutils import Matrix
    objs = []
    for side in (-1, 1):
        th = FRONT + side * spread
        em = build(side)
        bpy.ops.object.select_all(action="DESELECT")
        em.select_set(True)
        bpy.context.view_layer.objects.active = em
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        n = egg_normal(th, z)
        t_up = (Vector((0, 0, 1)) - n * n.z).normalized()
        zax = (t_up * (1 - lean) + n * lean).normalized()
        yax = -(n - zax * n.dot(zax)).normalized()
        xax = yax.cross(zax)
        em.matrix_world = Matrix.Translation(surf(th, z, lift, deform)) @ Matrix((
            (xax.x, yax.x, zax.x, 0), (xax.y, yax.y, zax.y, 0), (xax.z, yax.z, zax.z, 0), (0, 0, 0, 1)))
        objs.append(em)
    return objs


def studs(build, deform=None, rings=((6, -0.42, math.pi / 6), (3, 0.1, math.pi)), lift=0.06):
    """Détails à disposition régulière (comme les pointes de l'Ember) : build(k) pousse vers +Z."""
    objs = []
    for count, z, off in rings:
        for k in range(count):
            th = FRONT + off + k * 2 * math.pi / count
            o = build(k)
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            o.location = surf(th, z, lift, deform)
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = egg_normal(th, z).to_track_quat("Z", "Y")
            objs.append(o)
    return objs


def plate_shell(name, subdiv=2, gap=0.032, thick=0.11, bevel=0.03, jitter=0.0, seed=1,
                irregular=0.0, merge=False, deform=None, dome=True):
    """Coquille en plaques : icosphère -> maillage dual -> plaques séparées, épaissies, biseautées.
    irregular : décale les sommets de l'icosphère pour des plaques de formes variées.
    merge : fusionne des paires de cellules voisines (plaques plus grandes, fissures moins régulières).
    deform : fonction Vector -> facteur, appliquée à la fin (silhouette légèrement irrégulière)."""
    import random
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1)
    o = bpy.context.active_object
    o.name = name
    if irregular > 0:
        for v in o.data.vertices:
            d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * irregular
            v.co = (v.co + d).normalized()
    ng = bpy.data.node_groups.new("Dual", "GeometryNodeTree")
    ng.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
    ng.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
    gi, go = ng.nodes.new("NodeGroupInput"), ng.nodes.new("NodeGroupOutput")
    dual = ng.nodes.new("GeometryNodeDualMesh")
    ng.links.new(gi.outputs[0], dual.inputs[0])
    ng.links.new(dual.outputs[0], go.inputs[0])
    o.modifiers.new("Dual", "NODES").node_group = ng
    apply_modifiers(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    if merge:  # chaque cellule fusionne au plus avec une voisine
        used, chosen = set(), []
        edges = list(bm.edges)
        rnd.shuffle(edges)
        for e in edges:
            fs = e.link_faces
            if len(fs) == 2 and fs[0] not in used and fs[1] not in used and rnd.random() < 0.7:
                used.update(fs)
                chosen.append(e)
        bmesh.ops.dissolve_edges(bm, edges=chosen, use_verts=True)
    plates = list(bm.faces)
    res = bmesh.ops.inset_individual(bm, faces=plates, thickness=gap, use_even_offset=True)
    bmesh.ops.delete(bm, geom=res["faces"], context="FACES")
    # plaques bombées : un sommet au centre de chaque plaque, puis tout est ramené sur la sphère
    if dome:
        bmesh.ops.poke(bm, faces=list(bm.faces))
    for v in bm.verts:
        v.co = v.co.normalized()
    for v in bm.verts:
        t = taper(v.co.z)
        v.co.x *= SX * t
        v.co.y *= SX * t
        if deform:
            v.co *= deform(v.co)
    bm.normal_update()
    if jitter > 0:  # chaque plaque ressort plus ou moins (aspect pierre irrégulier)
        bm.faces.index_update()
        bm.faces.ensure_lookup_table()
        seen = set()
        for f in bm.faces:
            if f.index in seen:
                continue
            island, stack = set(), [f]
            while stack:          # toutes les faces de la même plaque
                g = stack.pop()
                if g.index in island:
                    continue
                island.add(g.index)
                for e in g.edges:
                    stack.extend(e.link_faces)
            seen |= island
            verts = {v for i in island for v in bm.faces[i].verts}
            centre = sum((v.co for v in verts), Vector()) / len(verts)
            push = centre.normalized() * rnd.uniform(0, jitter)
            for v in verts:
                v.co += push
    bm.to_mesh(o.data)
    bm.free()
    s = o.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thick
    s.offset = 1.0
    b = o.modifiers.new("Bevel", "BEVEL")
    b.width = bevel
    b.segments = 1
    b.limit_method = "ANGLE"
    apply_modifiers(o)
    return o


def tube(name, points, radii, bevel_res=2, res_u=3, poly=False):
    """Tube le long de points (liste de Vector), rayon par point. poly=True : angles vifs (éclairs, runes)."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 1.0
    cu.bevel_resolution = bevel_res
    cu.resolution_u = res_u
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY" if poly else "NURBS")
    sp.points.add(len(points) - 1)
    for p, co, r in zip(sp.points, points, radii):
        p.co = (co.x, co.y, co.z, 1)
        p.radius = r
    if not poly:
        sp.use_endpoint_u = True
        sp.order_u = 3
    o = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    return o


def blade(height, width, thick, bend=0.12, seg=16, rings=12):
    """Forme de pétale / feuille / flamme : large en bas, pointue en haut, légèrement courbée."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1)
    p = bpy.context.active_object
    for v in p.data.vertices:
        t = (v.co.z + 1) / 2
        w = math.sin(math.pi * min(1, t * 1.15)) ** 0.8 * (1 - 0.85 * t)
        v.co.x *= width * w + 0.02
        v.co.y *= thick * w + 0.01
        v.co.z = t * height
        v.co.y -= bend * math.sin(t * math.pi * 0.5) * t   # courbe vers l'extérieur
    bpy.ops.object.shade_smooth()
    return p


def ring_of(make, count, radius, z, lean, phase=0.0):
    """Place count objets en couronne ; make(i) renvoie l'objet construit à l'origine (axe +Z, face -Y)."""
    objs = []
    for i in range(count):
        a = phase + i * 2 * math.pi / count
        o = make(i)
        o.location = (radius * math.cos(a), radius * math.sin(a), z)
        o.rotation_euler = (lean, 0, a + math.pi / 2)
        objs.append(o)
    return objs


def place_on_egg(obj, theta, z, lift=0.0, spin=0.0):
    """Pose obj (construit autour de +Z) sur la surface, son axe Z suivant la normale."""
    n = egg_normal(theta, z)
    obj.location = egg_point(theta, z) + n * lift
    q = n.to_track_quat("Z", "Y")
    obj.rotation_mode = "QUATERNION"
    from mathutils import Quaternion
    obj.rotation_quaternion = q @ Quaternion((0, 0, 1), spin)


def crystal(r, h):
    """Cristal hexagonal pointu, debout sur +Z depuis l'origine."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=r, depth=h, location=(0, 0, h / 2))
    body = bpy.context.active_object
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r, radius2=0, depth=r * 2.2, location=(0, 0, h + r * 1.1))
    tip = bpy.context.active_object
    return join("Crystal", [body, tip])


def torus(major, minor, location=(0, 0, 0), rotation=(0, 0, 0), seg=48, minor_seg=10):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=seg,
                                     minor_segments=minor_seg, location=location, rotation=rotation)
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    return o


def surface_path(fn, n):
    """Points sur la coque : fn(t) -> (theta, z, lift) pour t de 0 à 1."""
    pts = []
    for k in range(n):
        th, z, lift = fn(k / (n - 1))
        pts.append(egg_point(th, z) + egg_normal(th, z) * lift)
    return pts


def join(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def finish(file_stem, parts, out, cam_target_z=1.0, ground=True):
    """Pose la base à z=0 (sauf ground=False : centre gardé), exporte le FBX et rend un aperçu PNG."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    min_z = min((o.matrix_world @ v.co).z for o in parts for v in o.data.vertices) if ground else 0.0
    for o in parts:
        o.location.z -= min_z
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    tris = sum(len(p.vertices) - 2 for o in parts for p in o.data.polygons)
    print(f"[egg] {file_stem} triangles ~ {tris}")
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(out, file_stem + ".fbx"),
        use_selection=True, apply_unit_scale=True, axis_forward="-Z", axis_up="Y",
        mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
    )
    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=(3.3, -3.3, 2.4))
    cam = bpy.context.active_object
    cam.rotation_euler = (Vector((0, 0, cam_target_z)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    bpy.ops.object.light_add(type="AREA", location=(2, -3, 4))
    bpy.context.active_object.data.energy = 350
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.7, 0.9, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    scene.world = world
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = 560
    scene.render.filepath = os.path.join(out, file_stem + "_preview.png")
    bpy.ops.render.render(write_still=True)
    print(f"[egg] {file_stem} ok")
