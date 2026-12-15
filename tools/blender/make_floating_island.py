# Dragon Haven : dessous d'île flottante (design original), commun aux 6 îles et au hub.
# Rayon 1 au sommet (z = 0), pointe rocheuse vers le bas. Pièces séparées, recolorées dans Roblox :
#   Rock     : masse de roche à facettes, en strates, avec plusieurs pointes pendantes ;
#   Soil     : bande de terre sous l'herbe, au bord dentelé ;
#   Crystals : cristaux qui sortent de la roche (lumineux en jeu) ;
#   Roots    : racines qui pendent du bord.
# Usage : blender --background --factory-startup --python make_floating_island.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, noise
from egg_common import material, join, tube, smooth_angle, reset, out_dir, crystal

out = out_dir()
reset()
rnd = random.Random(3)
M = 30   # sommets par anneau


def n3(v, s=1.0):
    return noise.noise(Vector(v) * s)


def spire(name, cx, cy, top_z, r0, depth, rings, seed, terraces=()):
    """Cône renversé irrégulier : anneaux bruités qui se resserrent jusqu'à une pointe."""
    bm = bmesh.new()
    loops = []
    for k in range(rings + 1):
        t = k / rings
        z = top_z - depth * t
        r = r0 * (1 - t) ** 0.75
        for step in ((1.0, 0.0), (0.9, -0.025)) if k in terraces else ((1.0, 0.0),):
            ring = []
            for i in range(M):
                a = 2 * math.pi * i / M + 0.07 * k
                d = Vector((math.cos(a), math.sin(a), 0))
                rr = r * step[0] * (1 + 0.13 * n3((d.x * 2 + seed, d.y * 2, k * 0.6)) + 0.05 * rnd.uniform(-1, 1))
                zz = z + step[1] + 0.025 * n3((d.x * 3, d.y * 3 + seed, k))
                ring.append(bm.verts.new((cx + d.x * rr, cy + d.y * rr, zz)))
            loops.append(ring)
    tip = bm.verts.new((cx + rnd.uniform(-0.04, 0.04) * r0, cy + rnd.uniform(-0.04, 0.04) * r0, top_z - depth * 1.08))
    top = bm.verts.new((cx, cy, top_z))
    for i in range(M):
        j = (i + 1) % M
        bm.faces.new((top, loops[0][j], loops[0][i]))
        for a, b in zip(loops, loops[1:]):
            bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new((loops[-1][i], loops[-1][j], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    smooth_angle(o, 28)
    return o


# ---------------------------------------------------------------- roche
rock = [spire("Main", 0, 0, -0.04, 1.0, 1.25, 13, 0.0, terraces=(2, 5, 8, 11))]
for k in range(5):
    a = 2 * math.pi * k / 5 + rnd.uniform(-0.3, 0.3)
    d = rnd.uniform(0.42, 0.62)
    rock.append(spire(f"Lobe{k}", d * math.cos(a), d * math.sin(a), -0.18, rnd.uniform(0.3, 0.42),
                      rnd.uniform(0.6, 0.95), 7, k * 3.1, terraces=(3,)))
for k in range(7):   # petites pointes isolées sous le bord
    a = 2 * math.pi * k / 7 + rnd.uniform(-0.2, 0.2)
    d = rnd.uniform(0.72, 0.86)
    rock.append(spire(f"Drip{k}", d * math.cos(a), d * math.sin(a), -0.12, rnd.uniform(0.1, 0.16),
                      rnd.uniform(0.22, 0.38), 4, 10 + k))
rock = join("Rock", rock)

# ---------------------------------------------------------------- terre sous l'herbe (bord dentelé)
bm = bmesh.new()
upper, lower = [], []
N = 72
for i in range(N):
    a = 2 * math.pi * i / N
    d = Vector((math.cos(a), math.sin(a), 0))
    r = 1.015 + 0.01 * n3((d.x * 4, d.y * 4, 0))
    drop = 0.07 + 0.035 * max(0, n3((d.x * 6, d.y * 6, 2))) + (0.05 if i % 9 == 0 else 0)
    upper.append(bm.verts.new((d.x * r, d.y * r, 0.0)))
    lower.append(bm.verts.new((d.x * (r - 0.02), d.y * (r - 0.02), -drop)))
inner_u = [bm.verts.new((v.co.x * 0.9, v.co.y * 0.9, 0.0)) for v in upper]
inner_l = [bm.verts.new((v.co.x * 0.9, v.co.y * 0.9, -0.1)) for v in upper]
for i in range(N):
    j = (i + 1) % N
    bm.faces.new((upper[i], upper[j], lower[j], lower[i]))          # côté extérieur
    bm.faces.new((upper[j], upper[i], inner_u[i], inner_u[j]))      # dessus
    bm.faces.new((lower[i], lower[j], inner_l[j], inner_l[i]))      # dessous
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("Soil")
bm.to_mesh(me)
bm.free()
soil = bpy.data.objects.new("Soil", me)
bpy.context.collection.objects.link(soil)
smooth_angle(soil, 35)


def on_rock(a, frac):
    """Point approximatif sur la roche principale : angle a, frac = 0 (bord) à 1 (pointe)."""
    r = (1 - frac) ** 0.75
    return Vector((math.cos(a) * r, math.sin(a) * r, -0.04 - 1.25 * frac)), Vector((math.cos(a), math.sin(a), -0.6)).normalized()


# ---------------------------------------------------------------- cristaux
crystals = []
for k in range(9):
    a = rnd.uniform(0, 2 * math.pi)
    p, n = on_rock(a, rnd.uniform(0.15, 0.6))
    for c in range(rnd.randint(2, 3)):
        h = rnd.uniform(0.08, 0.16)
        o = crystal(rnd.uniform(0.018, 0.03), h)
        o.rotation_mode = "QUATERNION"
        jitter = Vector((rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.2)))
        o.rotation_quaternion = (n + jitter).normalized().to_track_quat("Z", "Y")
        o.location = p - n * 0.05 + jitter * 0.05
        crystals.append(o)
crystals = join("Crystals", crystals)

# ---------------------------------------------------------------- racines pendantes
roots = []
for k in range(14):
    a = 2 * math.pi * k / 14 + rnd.uniform(-0.15, 0.15)
    pts = []
    for s in range(6):
        frac = 0.02 + s * rnd.uniform(0.04, 0.07)
        p, n = on_rock(a + 0.05 * math.sin(s * 1.7), frac)
        pts.append(p + n * 0.02)
    pts.append(pts[-1] + Vector((0, 0, -rnd.uniform(0.05, 0.15))))   # le bout pend dans le vide
    roots.append(tube("Root", pts, [0.016 * (1 - s / 7) + 0.003 for s in range(7)], bevel_res=1, res_u=3))
roots = join("Roots", roots)

parts = [rock, soil, crystals, roots]
for o, (name, rgb, emit) in zip(parts, (("Rock", (0.32, 0.27, 0.24), 0), ("Soil", (0.36, 0.22, 0.12), 0),
                                         ("Crystals", (0.45, 0.85, 1.0), 0.8), ("Roots", (0.26, 0.17, 0.1), 0))):
    o.name = name
    o.data.name = name
    o.data.materials.clear()
    o.data.materials.append(material(name, rgb, emit=emit, rough=0.85 if emit == 0 else 0.3))

bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
tris = sum(len(p.vertices) - 2 for o in parts for p in o.data.polygons)
print(f"[island] triangles ~ {tris}")
bpy.ops.export_scene.fbx(filepath=os.path.join(out, "FloatingIsland.fbx"), use_selection=True,
                         apply_unit_scale=True, axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE",
                         add_leaf_bones=False, bake_anim=False)

# aperçu seulement : disque d'herbe posé dessus (dans le jeu, c'est le cylindre « Island » existant)
bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.93, depth=0.04, location=(0, 0, 0.02))
bpy.context.active_object.data.materials.append(material("Grass", (0.25, 0.6, 0.2)))
scene = bpy.context.scene
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.75, 0.95, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
scene.world = world
bpy.ops.object.light_add(type="SUN", location=(0, 0, 5))
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(40), 0, math.radians(30))
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = 720, 540
bpy.ops.object.camera_add(location=(3.2, -3.2, 0.6))
cam = bpy.context.active_object
cam.rotation_euler = (Vector((0, 0, -0.35)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
scene.render.filepath = os.path.join(out, "FloatingIsland_preview.png")
bpy.ops.render.render(write_still=True)
print("[island] ok")
