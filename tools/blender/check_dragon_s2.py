# Dragon Haven : contrôle des FBX S2 à S7 après réimport dans Blender (à lancer après make_*_sN.py).
# Vérifie : noms de pièces (déjà connus de la version actuelle), triangles, faces dégénérées, sol,
# articulations présentes et proches de leur membre, orientation (tête vers +Y), envergure adulte, et
# faces vues de dos (Roblox ne les affiche pas : une face retournée ferait un trou).
# Usage : blender --background --factory-startup --python check_dragon_s2.py -- <dossier> <Espece> [...]
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s2 import *

folder, *species = sys.argv[sys.argv.index("--") + 1:]


def load(stem):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, stem + ".fbx"))
    rig = json.load(open(os.path.join(folder, stem + "_rig.json"), encoding="utf-8"))
    return [o for o in bpy.data.objects if o.type == "MESH"], rig


def backfaces(objs):
    """Part des rayons (12 directions) qui touchent d'abord une face retournée, et pièces en cause."""
    bm, owner = bmesh.new(), []
    for o in objs:
        me = o.data.copy()
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        owner += [o.name] * len(me.polygons)
    bvh = BVHTree.FromBMesh(bm)
    hit, bad, who = 0, 0, {}
    for az in range(0, 360, 45):
        for el in ((-25, 20) if az % 90 else (0, 50)):
            d = -sph(az, el)
            ex, ey = d.orthogonal().normalized(), d.cross(d.orthogonal().normalized())
            for i in range(-90, 91):
                for j in range(-90, 91):
                    p = Vector((0, -.4, .9)) - d * 8 + ex * i * .025 + ey * j * .025
                    loc, n, k, _ = bvh.ray_cast(p, d)
                    if loc is None:
                        continue
                    hit += 1
                    if n.dot(d) > 1e-4:
                        bad += 1
                        who[owner[k]] = who.get(owner[k], 0) + 1
    return 100 * bad / hit, sorted(who.items(), key=lambda x: -x[1])[:6]


for sp in species:
    old_names = None
    for stem in (s for s in (sp, *(sp + f"_S{i}" for i in range(2, 8))) if os.path.exists(os.path.join(folder, s + ".fbx"))):
        objs, rig = load(stem)
        H, names = rig["hinges"], {o.name for o in objs}
        pts = {o.name: [o.matrix_world @ v.co for v in o.data.vertices] for o in objs}
        allp = [p for l in pts.values() for p in l]
        tris = sum(lp_tris(o) for o in objs)
        size = [round(max(p[k] for p in allp) - min(p[k] for p in allp), 2) for k in range(3)]
        print(f"[check] {stem}: {len(objs)} pieces, {tris} triangles, max par piece {max(lp_tris(o) for o in objs)}, "
              f"taille {size}, sol {min(p.z for p in allp):.3f}, "
              f"degenerees {sum(1 for o in objs for f in o.data.polygons if f.area < 1e-9)}")
        head_y = sum(p.y for p in pts["Head_Skin"]) / len(pts["Head_Skin"])
        tail_y = sum(p.y for p in pts["Tail2_Skin"]) / len(pts["Tail2_Skin"])
        print(f"[check]   avant = +Y : {head_y > tail_y} ; Body_Skin : {'Body_Skin' in names} ; "
              f"boites du json identiques : {set(rig['bounds']) == names}")
        for g in sorted({n.split('_')[0] for n in names} - {"Body"}):
            d = min((p - Vector(H[g])).length for n, l in pts.items() if n.startswith(g + "_") for p in l) if g in H else None
            if d is None or d > .16:
                print(f"[check]   ATTENTION {g} : articulation {'absente' if d is None else f'a {d:.2f} du membre'}")
        if "WingR" in H:
            hx, tip = H["WingR"][0], max(p.x for n, l in pts.items() if n.startswith("WingR_") for p in l)
            print(f"[check]   envergure adulte niveau 10 : {2 * (hx + (tip - hx) * 1.85) * 3 * 1.05 * 1.27:.1f} studs")
        b, who = backfaces(objs)
        print(f"[check]   faces vues de dos : {b:.2f} % {who}")
        table = os.path.join(folder, stem + "_colors.json")
        if os.path.exists(table):
            t = json.load(open(table, encoding="utf-8"))
            gap = max(abs(t["pieces"][o.name]["size"][a] - 3 * (max(p[b] for p in pts[o.name]) - min(p[b] for p in pts[o.name])))
                      for o in objs for a, b in ((0, 0), (1, 2), (2, 1)))
            print(f"[check]   table de couleurs : {len(t['pieces'])} pieces, noms identiques : {set(t['pieces']) == names}, "
                  f"ecart de taille max {gap:.4f} stud")
        if old_names is None:
            old_names = names
        else:
            print(f"[check]   noms nouveaux : {sorted(names - old_names)} ; non repris : {sorted(old_names - names)}")
