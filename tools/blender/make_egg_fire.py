# Dragon Haven : œuf Feu (Commun), design original.
# blender --background --factory-startup --python make_egg_fire.py -- <dossier_sortie>
import bpy, math, random, sys, os
from mathutils import Vector

out_dir = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out_dir, exist_ok=True)
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def material(name, rgb, emit=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = 0.5
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m

# --- Coquille en forme d'œuf
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=1)
shell = bpy.context.active_object
shell.name = "EggShell"
for v in shell.data.vertices:
    taper = 1 - 0.22 * max(v.co.z, 0) + 0.05 * min(v.co.z, 0)
    v.co.x *= 0.78 * taper
    v.co.y *= 0.78 * taper
bpy.ops.object.shade_smooth()
shell.data.materials.append(material("Shell", (0.30, 0.07, 0.05)))  # rouge braise sombre

bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
def on_surface(theta, z):
    d = Vector((math.cos(theta), math.sin(theta), z)).normalized()
    hit, loc, normal, _ = shell.ray_cast(d * 3, -d, depsgraph=deps)
    return loc - normal * 0.005 if hit else None

# --- Fissures : zigzags qui descendent du sommet, avec quelques branches
def crack_points(theta0, z_start, z_end, steps, wiggle):
    pts, theta = [], theta0
    for i in range(steps + 1):
        z = z_start + (z_end - z_start) * i / steps
        theta += random.uniform(-wiggle, wiggle)
        p = on_surface(theta, z)
        if p:
            pts.append(p)
    return pts, theta

paths = []
for k in range(5):
    theta0 = k * 2 * math.pi / 5 + random.uniform(-0.2, 0.2)
    main, _ = crack_points(theta0, 0.92, random.uniform(-0.35, 0.1), 9, 0.28)
    paths.append(main)
    # branche partant du milieu de la fissure
    mid = len(main) // 2
    if mid > 1:
        bz = main[mid].z
        branch, _ = crack_points(theta0 + random.choice((-0.25, 0.25)), bz, bz - 0.35, 4, 0.3)
        paths.append(branch)

curve = bpy.data.curves.new("Cracks", "CURVE")
curve.dimensions = "3D"
curve.bevel_depth = 0.035
curve.bevel_resolution = 2
curve.fill_mode = "FULL"
curve.twist_mode = "MINIMUM"
for pts in paths:
    if len(pts) < 2:
        continue
    sp = curve.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (p.x, p.y, p.z, 1)
    # fissure plus fine vers le bas
    for i, pt in enumerate(sp.points):
        pt.radius = 1.3 - 0.9 * i / max(1, len(pts) - 1)
cracks = bpy.data.objects.new("EggCracks", curve)
scene.collection.objects.link(cracks)
bpy.context.view_layer.objects.active = cracks
cracks.select_set(True)
bpy.ops.object.convert(target="MESH")
cracks = bpy.context.active_object
cracks.name = "EggCracks"
cracks.data.materials.append(material("Cracks", (1.0, 0.45, 0.08), emit=1.5))  # lave

# Base de l'œuf à z = 0
min_z = min((shell.matrix_world @ v.co).z for v in shell.data.vertices)
for o in (shell, cracks):
    o.location.z -= min_z
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

tris = sum(len(p.vertices) - 2 for o in (shell, cracks) for p in o.data.polygons)
print(f"[egg] triangles ~ {tris}")

bpy.ops.export_scene.fbx(
    filepath=os.path.join(out_dir, "DragonEgg_Feu.fbx"),
    use_selection=True, apply_unit_scale=True, axis_forward="-Z", axis_up="Y",
    mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
)

# --- Aperçu (EEVEE pour voir la lueur)
bpy.ops.object.camera_add(location=(3.4, -3.4, 2.5))
cam = bpy.context.active_object
cam.rotation_euler = (Vector((0, 0, 1.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
bpy.ops.object.light_add(type="AREA", location=(2, -3, 4))
bpy.context.active_object.data.energy = 400
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.06, 0.08, 1)
scene.world = world
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x = scene.render.resolution_y = 560
scene.render.filepath = os.path.join(out_dir, "DragonEgg_Feu_preview.png")
bpy.ops.render.render(write_still=True)
print("[egg] ok")
