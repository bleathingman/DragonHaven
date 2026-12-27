# Dragon Haven : planches de validation S8, relues depuis les FBX et les _rig.json (même lumière, mêmes caméras).
# Les ailes sont posées comme en jeu (pose_s8 : open, puis close et fold). Cadrage serré : le dragon remplit la case.
# - <Espece>_S8_views.png (les cinq S8) : vues du bébé, ailes ouvertes et repliées, puis l'adulte.
# - DragonStyles_S8_sheet.png : ancien modèle / nouveau (trois quarts, face, dessus, ombre chinoise) et Stonehorn S7.
# Usage : blender -b --factory-startup -P sheet_dragons_s8.py -- <dossier_modeles> [dossier_sortie]
#         S8_SHEET = views | compare pour n'en faire qu'une partie ; S8_SPECIES=Nom,Nom
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s8 import *
import pose_s8 as p3

args = sys.argv[sys.argv.index("--") + 1:]
folder = os.path.abspath(args[0])
dest = os.path.abspath(args[1]) if len(args) > 1 else folder
SPECIES = ("Thornback", "Voltwing", "Frostbite", "Emberwing", "Solarius")
ANCIEN = {"Emberwing": "Emberwing_S7", "Solarius": "Solarius_S7"}      # les autres : <Espece>.fbx
DIR = {"menu": (.75, 1, .40), "face": (0, 1, .16), "trois": (.75, 1, .42), "profil": (1, 0, .10),
       "arriere34": (.80, -.55, .45), "dos": (-.55, -1, .50), "dessus": (0, -.06, 1)}


def load(stem):
    """Scène vide, studio commun, modèle relu depuis son FBX."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, stem + ".fbx"))
    parts = [o for o in bpy.data.objects if o.type == "MESH"]
    if all(o.data.color_attributes for o in parts):
        paint_materials(True)
    data = json.load(open(os.path.join(folder, stem + "_rig.json"), encoding="utf-8"))
    base = {o.name: (o.matrix_world.copy(), o.data.copy()) for o in parts}
    return parts, base, data


def poser(parts, base, data, stage="Bebe", f=0, wing=0.0, w=0.0):
    """Met le modèle dans la pose du jeu et renvoie tous ses points. w : mise à plat en vol."""
    if "hinges" not in data or ("open" not in data and stage == "Bebe" and not f and not wing):  # ancien modèle au repos
        return [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    neuf = "open" in data
    hinges, fold_ = dict(data["hinges"]), data.get("fold")
    if fold_ is None:                                            # aile rigide (S7) : pas de repli
        fold_ = {"arm": (0, 0, 0), "hand": (0, 0, 0)}
        hinges["WingR2"], hinges["WingL2"] = hinges.get("WingR"), hinges.get("WingL")
    H = p3.charnieres_ouvertes(data) if neuf else hinges
    M = pose(H, fold_, stage, f, wing)
    for o in parts:
        mw, mesh = base[o.name]
        g = o.name.split("_")[0]
        if neuf and g.startswith("Wing"):
            P = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]], float)
            Q = p3.appliquer(data, o.name, P, stage, f, wing, H, w)
            T = Matrix.Identity(4)
            for i in range(3):
                for j in range(3):
                    T[i][j] = float(Q[j + 1][i] - Q[0][i])
                T[i][3] = float(Q[0][i])
            o.data = mesh.copy()
            o.data.transform(mw.inverted() @ T @ mw)
            o.matrix_world = mw
        else:
            o.matrix_world = M.get(g, Matrix.Identity(4)) @ mw
    bpy.context.view_layer.update()
    return [o.matrix_world @ v.co for o in parts for v in o.data.vertices]


def make_camera(size):
    cam = studio(size, 32)
    bpy.ops.object.text_add()
    t = bpy.context.active_object
    t.data.size, t.parent = .040, cam
    m = bpy.data.materials.new("T")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    e, o = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = (0, 0, 0, 1)
    nt.links.new(e.outputs[0], o.inputs[0])
    t.data.materials.append(m)
    return cam, t


def cadre(pts, direction):
    """Demi-côté et point visé pour que les points remplissent l'image vue depuis direction (légende épargnée)."""
    d = Vector(direction).normalized()
    q = (-d).to_track_quat("-Z", "Y")
    L = np.array([tuple(q.inverted() @ p) for p in pts])
    lo, hi = L.min(0), L.max(0)
    half = max(hi[0] - lo[0], hi[1] - lo[1]) / 2 * 1.09
    return float(half), q @ Vector((float(lo[0] + hi[0]) / 2, float((lo[1] + hi[1]) / 2 + .04 * half), float(lo[2] + hi[2]) / 2))


def view(cam, label, direction, half, size, tgt, dark=False):
    """direction : d'où l'on regarde ; half : demi-côté (unités) couvert par l'image ; légende en haut à gauche."""
    cam_, text = cam
    d = Vector(direction).normalized()
    dist = 16.0
    cam_.data.lens = 18 * dist / half
    f = cam_.data.lens / 36
    text.data.body = label
    text.location, text.scale = (-.47 / f, .44 / f, -1), (1 / f,) * 3
    shadow(dark)
    img = grab(cam_, Vector(tgt) + d * dist, Vector(tgt), size)
    if dark:                      # la légende est ajoutée en clair sur la même case
        shadow(False)
    return img


def species_views(sp):
    stem = sp + "_S8"
    parts, base, data = load(stem)
    cam = make_camera(720)
    cells = []
    shots = (("face", "face", "Bebe", 0), ("trois quarts", "trois", "Bebe", 0), ("profil", "profil", "Bebe", 0),
             ("dos", "dos", "Bebe", 0), ("dessus", "dessus", "Bebe", 0), ("repliées", "arriere34", "Bebe", 1),
             ("adulte, menu", "menu", "Adulte", 0), ("adulte, face", "face", "Adulte", 0),
             ("adulte, dessus", "dessus", "Adulte", 0), ("adulte replié, menu", "menu", "Adulte", 1),
             ("adulte replié, profil", "profil", "Adulte", 1), ("adulte replié, dessus", "dessus", "Adulte", 1))
    for label, d, st, f in shots:
        half, tgt = cadre(poser(parts, base, data, st, f), DIR[d])
        cells.append(view(cam, f"{sp} : {label}", DIR[d], half, 720, tgt))
    montage(cells, 6, os.path.join(dest, stem + "_views.png"), 3)
    print("[planche]", stem, "ok", flush=True)


def compare():
    cells = []
    rows = []
    for sp in SPECIES:
        rows += [(ANCIEN.get(sp, sp), f"{sp}, avant"), (sp + "_S8", f"{sp}, après")]
    rows.append(("Stonehorn_S7", "Stonehorn S7, repère"))
    for stem, name in rows:
        parts, base, data = load(stem)
        cam = make_camera(480)
        pts = poser(parts, base, data)
        for label, d, dark in ((name, "trois", False), ("face", "face", False), ("dessus", "dessus", False), ("ombre", "trois", True)):
            half, tgt = cadre(pts, DIR[d])
            cells.append(view(cam, label, DIR[d], half, 480, tgt, dark))
    montage(cells, 8, os.path.join(dest, "DragonStyles_S8_sheet.png"), 2)
    print("[planche] comparaison ok")


if __name__ == "__main__":
    only = os.environ.get("S8_SHEET")
    if only != "compare":
        for sp in os.environ.get("S8_SPECIES", ",".join(SPECIES)).split(","):
            species_views(sp)
    if only != "views":
        compare()
