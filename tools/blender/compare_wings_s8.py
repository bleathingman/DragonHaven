# Dragon Haven : preuve que seules les ailes ont changé entre <Espece>_S7.fbx et <Espece>_S8.fbx.
# Pour chaque pièce hors ailes : sommets, triangles, positions, boîte englobante, couleurs de sommets, normales ;
# puis articulations et couleurs de matières des fichiers json.
# Usage : blender -b --factory-startup -P compare_wings_s8.py -- <dossier_modeles>
import bpy, sys, os, json
import numpy as np
from mathutils.kdtree import KDTree

folder = os.path.abspath(sys.argv[sys.argv.index("--") + 1])


def lire(stem):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, stem + ".fbx"))
    out = {}
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        me = o.data
        me.calc_loop_triangles()
        M = np.array(o.matrix_world)
        v = np.array([tuple(p.co) for p in me.vertices]) @ M[:3, :3].T + M[:3, 3]
        col = me.color_attributes[0]
        c = np.array([tuple(d.color) for d in col.data])[:, :3]
        lv = np.array([l.vertex_index for l in me.loops])
        P = v[lv]                                                    # un coin = position + couleur + normale
        n = np.array([tuple(x.vector) for x in me.corner_normals])
        out[o.name] = {"sommets": len(v), "triangles": len(me.loop_triangles), "min": v.min(0), "max": v.max(0),
                       "P": P, "C": c, "N": n, "mat": me.materials[0].name.split(".")[0] if me.materials else ""}
    return out


def ecarts(x, y):
    """Chaque coin de S7 est apparié au coin de S8 le plus proche (position, couleur, normale) : pire écart."""
    t = KDTree(len(y["P"]))
    for i, p in enumerate(y["P"]):
        t.insert(p, i)
    t.balance()
    dp = dc = dn = 0.0
    for i, p in enumerate(x["P"]):
        near = t.find_range(p, t.find(p)[2] + 1e-4)
        j = min((k for _, k, _ in near), key=lambda k: np.abs(x["C"][i] - y["C"][k]).sum() + np.abs(x["N"][i] - y["N"][k]).sum())
        dp = max(dp, float(np.linalg.norm(p - y["P"][j])))
        dc = max(dc, float(np.abs(x["C"][i] - y["C"][j]).max()))
        dn = max(dn, float(np.abs(x["N"][i] - y["N"][j]).max()))
    box = max(np.abs(x["min"] - y["min"]).max(), np.abs(x["max"] - y["max"]).max())
    return dp, box, dc, dn


for sp in ("Emberwing", "Solarius"):
    a, b = lire(sp + "_S7"), lire(sp + "_S8")
    na, nb = sorted(n for n in a if not n.startswith("Wing")), sorted(n for n in b if not n.startswith("Wing"))
    print(f"[compare] ==== {sp} : {len(na)} pièces hors ailes en S7, {len(nb)} en S8, mêmes noms : {na == nb}")
    print("[compare] pièce | sommets S7/S8 | triangles S7/S8 | écart position | écart boîte | écart couleur | écart normale")
    worst = np.zeros(4)
    same = na == nb
    for n in na:
        x, y = a[n], b[n]
        ok = x["sommets"] == y["sommets"] and x["triangles"] == y["triangles"] and len(x["P"]) == len(y["P"]) and x["mat"] == y["mat"]
        same &= ok
        d = ecarts(x, y) if len(x["P"]) == len(y["P"]) else (9, 9, 9, 9)
        worst = np.maximum(worst, d)
        print(f"[compare] {n:16s} {x['sommets']:5d}/{y['sommets']:<5d} {x['triangles']:5d}/{y['triangles']:<5d} {d[0]:.6f} {d[1]:.6f} {d[2]:.4f} {d[3]:.4f} {'' if ok else 'DIFFERENT'}")
    print(f"[compare] {sp} comptes identiques : {same} ; pire écart position {worst[0]:.6f}, boîte {worst[1]:.6f}, couleur {worst[2]:.4f}, normale {worst[3]:.4f}")
    j = lambda s, f: json.load(open(os.path.join(folder, s + f), encoding="utf-8"))
    h7, h8 = j(sp + "_S7", "_rig.json")["hinges"], j(sp + "_S8", "_rig.json")["hinges"]
    print("[compare] articulations hors ailes identiques :", all(np.allclose(h7[k], h8[k], atol=1e-6) for k in h7 if not k.startswith("Wing")))
    for k in sorted(h8):
        if k.startswith("WingR"):
            print(f"[compare]   {k} : S7 {[round(v, 3) for v in h7[k]] if k in h7 else '-'} -> S8 {[round(v, 3) for v in h8[k]]}")
    c7, c8 = j(sp + "_S7", "_colors.json"), j(sp + "_S8", "_colors.json")
    print("[compare] matières identiques :", c7["materials"] == c8["materials"],
          "; couleur et taille des pièces hors ailes identiques :", all(c7["pieces"][n] == c8["pieces"].get(n) for n in c7["pieces"] if not n.startswith("Wing")))
    for n in c7["pieces"]:
        if not n.startswith("Wing") and c7["pieces"][n] != c8["pieces"].get(n):
            print("[compare]   écart colors.json", n, c7["pieces"][n], "->", c8["pieces"].get(n))
