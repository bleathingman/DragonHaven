# Dragon Haven : contre-contrôle des cinq S8 version 3 sur les fichiers LIVRÉS, comparés à la livraison précédente.
# Usage : blender -b --factory-startup -P check_v3_s8.py -- <dossier_modeles> <dossier_precedent>
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dragon_s8 import *
from mathutils.bvhtree import BVHTree

folder = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
GROUPS = {"Body", "Head", "Tail1", "Tail2", "LegFL", "LegFR", "LegBL", "LegBR", "WingL", "WingR", "WingL2", "WingR2"}


def mesh_data(o, M):
    me = o.data
    me.calc_loop_triangles()
    W = M @ o.matrix_world
    return [W @ v.co for v in me.vertices], [tuple(t.vertices) for t in me.loop_triangles]


def joined(objs, Ms):
    V_, T = [], []
    for o in objs:
        v, t = mesh_data(o, Ms[o.name.split("_")[0]])
        T += [tuple(i + len(V_) for i in f) for f in t]
        V_ += v
    return V_, T


def topologie(parts):
    """Sur le FBX relu, sommets soudés par position : faces dégénérées, arêtes à sens incohérent, normales d'ombrage
    opposées à leur face."""
    degen, flipped, shading = 0, 0, 0
    for o in parts:
        me = o.data
        me.calc_loop_triangles()
        W = np.array(o.matrix_world)
        v = np.array([tuple(p.co) for p in me.vertices]) @ W[:3, :3].T + W[:3, 3]
        T = np.array([tuple(t.vertices) for t in me.loop_triangles])
        _, inv = np.unique(np.round(v / 1e-5).astype(np.int64), axis=0, return_inverse=True)
        inv = inv.ravel()
        U = np.zeros((inv.max() + 1, 3))
        U[inv] = v
        T2 = inv[T]
        degen += int((np.linalg.norm(np.cross(U[T2[:, 1]] - U[T2[:, 0]], U[T2[:, 2]] - U[T2[:, 0]]), axis=1) / 2 < 1e-9).sum())
        G = T2[(T2[:, 0] != T2[:, 1]) & (T2[:, 1] != T2[:, 2]) & (T2[:, 0] != T2[:, 2])]
        E = np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]])
        u, ui, cnt = np.unique(np.sort(E, 1), axis=0, return_inverse=True, return_counts=True)
        sens = np.zeros(len(u))
        np.add.at(sens, ui.ravel(), np.where(E[:, 0] < E[:, 1], 1, -1))
        flipped += int(((cnt == 2) & (sens != 0)).sum())
        cn = np.array([tuple(n.vector) for n in me.corner_normals])
        lt = np.array([tuple(t.loops) for t in me.loop_triangles])
        fn = np.array([tuple(t.normal) for t in me.loop_triangles])
        shading += int(((cn[lt].mean(1) * fn).sum(1) < -.2).sum())
    return degen, flipped, shading


def trous(parts, pas=.007):
    """Lancers de rayons depuis dessous, avant, arrière et côtés (modèle au repos) : un rayon dont le premier impact
    est une face vue de dos traverse le corps (Roblox ne dessine pas cette face)."""
    Ms = {o.name.split("_")[0]: Matrix.Identity(4) for o in parts}
    V_, T = joined(parts, Ms)
    bvh = BVHTree.FromPolygons(V_, T)
    P = np.array([tuple(p) for p in V_])
    lo, hi = P.min(0), P.max(0)
    vues = {"dessous": (0, 0, 1), "dessous arrière": (0, .57, .82), "dessous avant": (0, -.57, .82), "avant": (0, -1, 0),
            "arrière": (0, 1, 0), "droite": (-1, 0, 0), "gauche": (1, 0, 0)}
    out = {}
    for nom, d in vues.items():
        d = np.array(d, float) / np.linalg.norm(d)
        a = np.cross(d, (1, 0, 0) if abs(d[0]) < .9 else (0, 1, 0))
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        C = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
        ua, ub = C @ a, C @ b
        n, ou = 0, []
        base = (lo + hi) / 2 - d * 8
        for x in np.arange(ua.min() + .0017, ua.max(), pas) - base @ a:
            for y in np.arange(ub.min() + .0013, ub.max(), pas) - base @ b:
                h = bvh.ray_cast(Vector(base + a * x + b * y), Vector(d))
                if h[0] is None:
                    continue
                f = T[h[2]]
                fn = (V_[f[1]] - V_[f[0]]).cross(V_[f[2]] - V_[f[0]]).normalized()
                if fn.dot(Vector(d)) > .08:
                    n += 1
                    ou.append(tuple(h[0]))
        out[nom] = n
        if n:
            m = np.median(np.array(ou), 0)
            out[nom] = (n, [round(float(v), 2) for v in m], parts_at(parts, m))
    return out


def parts_at(parts, m):
    best = min(((min((o.matrix_world @ v.co - Vector(m)).length for v in o.data.vertices), o.name) for o in parts))
    return best[1]


import pose_s8 as p3

ref = os.path.abspath(sys.argv[sys.argv.index("--") + 2])          # dossier de la livraison précédente


def relu(dossier, stem):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(dossier, stem + ".fbx"))
    out = {}
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        o.data.calc_loop_triangles()
        used = sorted({i for p in o.data.polygons for i in p.vertices})
        col = o.data.color_attributes
        out[o.name] = (np.array([tuple(o.matrix_world @ o.data.vertices[i].co) for i in used]), len(o.data.loop_triangles),
                       np.round(np.array([tuple(d.color) for d in col[0].data]).mean(0), 3) if col else None)
    return out


for sp in os.environ.get("S8_SPECIES", "Emberwing,Solarius,Voltwing,Frostbite,Thornback").split(","):
    stem = sp + "_S8"
    avant = relu(ref, stem)
    apres = relu(folder, stem)
    # corps, tête, pattes, queue : mêmes points, mêmes triangles, mêmes couleurs
    corps, coul = 0.0, 0.0
    for n, (v, t, c) in apres.items():
        if not n.startswith("Wing") and n in avant:
            v0, t0, c0 = avant[n]
            corps = max(corps, max(float(np.sqrt(((v0 - p) ** 2).sum(1)).min()) for p in v))
            if t != t0:
                print("[check]", stem, n, "triangles", t0, "->", t)
            if c is not None:
                coul = max(coul, float(np.abs(c - c0).max()))
    print(f"[check] {stem} pieces={len(apres)} mêmes_noms={sorted(apres) == sorted(avant)} triangles={sum(a[1] for a in apres.values())} (avant {sum(a[1] for a in avant.values())}) "
          f"ecart_corps={corps:.5f} ecart_couleur_corps={coul:.3f}")
    parts = [o for o in bpy.data.objects if o.type == "MESH"]
    data = json.load(open(os.path.join(folder, stem + "_rig.json"), encoding="utf-8"))
    loose = sum(len(o.data.vertices) - len({i for p in o.data.polygons for i in p.vertices}) for o in parts)
    bornes = max(3 * float(max(np.abs(v.min(0) - data["bounds"][n]["min"]).max(), np.abs(v.max(0) - data["bounds"][n]["max"]).max())) for n, (v, t, c) in apres.items())
    mir = 0.0
    for o in parts:
        if o.name.split("_")[0] in ("WingR", "WingR2"):
            v = apres[o.name][0] * (-1, 1, 1)
            b = apres[o.name.replace("WingR", "WingL")][0]
            mir = max(mir, max(float(np.sqrt(((b - p) ** 2).sum(1)).min()) for p in v))
    d, fl, sh = topologie(parts)
    print(f"[check] {stem} isoles={loose} bornes_studs={bornes:.4f} miroir_ailes={mir:.6f} degenerees={d} aretes_incoherentes={fl} normales_opposees={sh}")
    cj = json.load(open(os.path.join(folder, stem + "_colors.json"), encoding="utf-8"))
    print(f"[check] {stem} colors.json pièces={len(cj['pieces'])} identiques_au_fbx={sorted(cj['pieces']) == sorted(apres)} cles_rig={sorted(data)} flap={data['flap']} close={data['close']['hand']['k']}/{data['close']['arm']['k']}")
    H = p3.charnieres_ouvertes(data)
    flap = data["flap"]
    for st in STAGES:
        for label, f, a, w in (("ouverte", 0, 0, 0), ("mi-repli", .5, 0, 0), ("repliée", 1, 0, 0), ("sol bas", 0, flap["ground"][0], 0), ("sol haut", 0, flap["ground"][1], 0),
                               ("vol bas w.7", 0, flap["fly"][0], .7), ("vol bas w1.3", 0, flap["fly"][0], 1.3), ("vol haut w.7", 0, flap["fly"][1], .7),
                               ("vol haut w1.3", 0, flap["fly"][1], 1.3), ("repliée bas", 1, flap["folded"][0], 0), ("repliée haut", 1, flap["folded"][1], 0)):
            t = p3.traversees(data, H, parts, st, f, a, w)
            if any(t.values()):
                print(f"[check] {stem} {st:9s} {label:14s} {t}")
