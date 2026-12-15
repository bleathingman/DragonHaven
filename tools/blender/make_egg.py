# Dragon Haven : œuf de dragon original, généré par script (blender --background --python make_egg.py -- <dossier_sortie>)
import bpy, bmesh, math, random, sys, os
from mathutils import Vector

out_dir = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out_dir, exist_ok=True)
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def material(name, rgb):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.45
    return m

# --- Coquille : sphère lisse déformée en œuf (haut plus étroit), 2 unités de haut
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=1)
shell = bpy.context.active_object
shell.name = "EggShell"
for v in shell.data.vertices:
    z = v.co.z
    taper = 1 - 0.22 * max(z, 0) + 0.05 * min(z, 0)   # pointe en haut, base un peu plus large
    v.co.x *= 0.78 * taper
    v.co.y *= 0.78 * taper
    v.co.z *= 1.0
bpy.ops.object.shade_smooth()
shell.data.materials.append(material("Shell", (0.92, 0.45, 0.18)))

# Point sur la surface de la coquille dans une direction donnée (via lancer de rayon)
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
def surface_point(direction):
    hit, loc, normal, _ = shell.ray_cast(direction * 3, -direction, depsgraph=deps)
    return (loc, normal) if hit else (None, None)

# --- Taches : petites calottes aplaties collées à la coquille (un seul objet)
spots = []
for i in range(14):
    theta = random.uniform(0, 2 * math.pi)
    zdir = random.uniform(-0.55, 0.75)
    d = Vector((math.cos(theta), math.sin(theta), zdir)).normalized()
    loc, normal = surface_point(d)
    if loc is None:
        continue
    r = random.uniform(0.12, 0.24)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=r, location=loc)
    s = bpy.context.active_object
    s.scale = (1, 1, 0.35)
    s.rotation_mode = "QUATERNION"
    s.rotation_quaternion = normal.to_track_quat("Z", "Y")
    bpy.ops.object.shade_smooth()
    spots.append(s)

bpy.ops.object.select_all(action="DESELECT")
for s in spots:
    s.select_set(True)
bpy.context.view_layer.objects.active = spots[0]
bpy.ops.object.join()
spot_obj = bpy.context.active_object
spot_obj.name = "EggSpots"
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
spot_obj.data.materials.clear()
spot_obj.data.materials.append(material("Spots", (1.0, 0.82, 0.25)))

# Pivot de l'ensemble au bas de l'œuf : on remonte tout pour que la base touche z = 0
min_z = min((shell.matrix_world @ v.co).z for v in shell.data.vertices)
for o in (shell, spot_obj):
    o.location.z -= min_z
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

tris = sum(len(p.vertices) - 2 for o in (shell, spot_obj) for p in o.data.polygons)
print(f"[egg] triangles ~ {tris}")

# --- Export FBX pour Roblox (Y en haut, -Z vers l'avant)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(
    filepath=os.path.join(out_dir, "DragonEgg.fbx"),
    use_selection=True, apply_unit_scale=True, axis_forward="-Z", axis_up="Y",
    mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
)

# --- Aperçu rapide (Workbench)
bpy.ops.object.camera_add(location=(3.6, -3.6, 2.6))
cam = bpy.context.active_object
direction = Vector((0, 0, 1.0)) - cam.location
cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_cavity = True
scene.render.resolution_x = 640
scene.render.resolution_y = 640
scene.render.film_transparent = True
scene.render.filepath = os.path.join(out_dir, "DragonEgg_preview.png")
bpy.ops.render.render(write_still=True)
print("[egg] ok")
