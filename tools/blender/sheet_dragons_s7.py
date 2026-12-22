# Dragon Haven : planche avant / après, relue depuis les FBX (même lumière et mêmes caméras pour tous).
# Deux lignes par dragon, l'ancien puis le nouveau : livre du jeu, visage, profil, dos, adulte en vol (proportions de
# RIG_STAGE dans DragonBuilder.luau), puis vignettes de 64 pixels (taille réelle et agrandies) et ombre chinoise.
# Les couleurs de sommets sont affichées quand le modèle en a (S7), multipliées par la couleur de la pièce.
# Usage : blender --background --factory-startup --python sheet_dragons_s7.py -- <dossier> <image.png> <Avant,Apres> [...]
import sys, os, json, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s7 import *
from dragon_s2 import game_matrices

folder, target, *pairs = sys.argv[sys.argv.index("--") + 1:]
stems = [s for p in pairs for s in p.split(",")]
CELL, tmp, cells = 448, tempfile.mkdtemp(), {}


def tiny(a, k=CELL // 64):
    return a.reshape(64, k, 64, k, 4).mean((1, 3))


for r, stem in enumerate(stems):
    rig = json.load(open(os.path.join(folder, stem + "_rig.json"), encoding="utf-8"))["hinges"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, stem + ".fbx"))
    pieces = [o for o in bpy.data.objects if o.type == "MESH"]
    if all(o.data.color_attributes for o in pieces):
        paint_materials(True)
    allp = [o.matrix_world @ v.co for o in pieces for v in o.data.vertices]
    e = [p for o in pieces if o.name == "Head_Eye" for p in (o.matrix_world @ v.co for v in o.data.vertices)]
    eye = sum(e, Vector()) / len(e)
    cam = studio(CELL, 32)
    bpy.ops.object.text_add()
    t = bpy.context.active_object
    t.data.size, t.parent = .045, cam
    t.data.materials.append(material("T", (0, 0, 0), rough=1))
    B = book(allp)[0]
    name = stem.replace("_", " ") + (", avant" if r % 2 == 0 else ", après")
    views = ((B, name, False), (None, "", False), (V(6.4, -.2, 1.35), "profil", False), (V(-3.5, -4.9, 3), "dos", False),
             (B, "", True), ("adulte", "adulte", False))
    for col, (loc, label, dark) in enumerate(views):
        if loc == "adulte":
            M = game_matrices(rig, "Adult", .6, "fly")
            for o in pieces:
                o.matrix_world = M[o.name.split("_")[0]] @ o.matrix_world
            bpy.context.view_layer.update()
            allp = [o.matrix_world @ v.co for o in pieces for v in o.data.vertices]
            loc = book(allp)[0]
        tgt, lens = fit(loc, allp, .86) if loc else (eye + V(0, .05, -.05), 58)
        loc = loc or eye + V(1.55, 2.07, .60)
        shadow(dark)
        cam.data.lens = lens
        f = lens / 36
        t.data.body = label
        t.location, t.scale = (-.47 / f, .44 / f, -1), (1 / f,) * 3
        path = os.path.join(tmp, f"{stem}_{col}.png")
        shoot(cam, loc, tgt, path)
        im = bpy.data.images.load(path)
        cells[r, col] = np.array(im.pixels[:], np.float32).reshape(CELL, CELL, 4)
    # case des vignettes : 64 px agrandies trois fois, puis taille réelle ; ombre chinoise à côté
    c = np.ones((CELL, CELL, 4), np.float32)
    v, s = tiny(cells[r, 0]), tiny(cells[r, 4])
    for x, im_ in ((20, v), (232, s)):
        c[200:392, x:x + 192] = im_.repeat(3, 0).repeat(3, 1)
        c[90:154, x + 64:x + 128] = im_
    cells[r, 4], cells[r, 5] = cells[r, 5], c
R = len(stems)
S_ = np.ones((R * CELL, 6 * CELL, 4), np.float32)
for (r, c), p in cells.items():
    y = (R - 1 - r) * CELL
    S_[y + 2:y + CELL - 2 - 6 * (r % 2 == 0 and r > 0), c * CELL + 2:(c + 1) * CELL - 2] = p[2:CELL - 2 - 6 * (r % 2 == 0 and r > 0), 2:-2]
o = bpy.data.images.new("Planche", 6 * CELL, R * CELL)
o.pixels = S_.ravel()
o.filepath_raw = os.path.abspath(target)
o.file_format = "PNG"
o.save()
print("[sheet] ok")
