# DÉPASSÉ pour les ailes : écrit quand les FBX étaient exportés ailes ouvertes. Depuis le format v3 (ailes à plat), utiliser
# check_v3_s8.py ; ici, seuls les contrôles du corps (triangles, trous, miroir, topologie) restent valables.
# Dragon Haven : contre-contrôle S8 sur les fichiers LIVRÉS (FBX et _rig.json relus), sans les volumes du modeleur.
# Triangles, noms, points isolés, faces dégénérées, miroir gauche / droite, hauteur des pattes, mesures d'aile,
# et croisements de surfaces (triangles qui se coupent) entre l'aile droite et le reste du corps, repliée et ouverte,
# aux trois stades. Un croisement dit que deux surfaces se traversent, pas de combien : les profondeurs sont données
# par make_<espece>_s8.py.
# Usage : blender -b --factory-startup -P check_dragons_s8.py -- <dossier_modeles>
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


for sp in ("Thornback", "Voltwing", "Frostbite"):
    stem = sp + "_S8"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, stem + ".fbx"))
    parts = [o for o in bpy.data.objects if o.type == "MESH"]
    data = json.load(open(os.path.join(folder, stem + "_rig.json"), encoding="utf-8"))
    H, fold_ = data["hinges"], data["fold"]
    tri, big, degen, loose, mirror_err = 0, 0, 0, 0, 0.0
    pts = {}
    for o in parts:
        o.data.calc_loop_triangles()
        n = len(o.data.loop_triangles)
        tri, big = tri + n, max(big, n)
        degen += sum(1 for p in o.data.polygons if p.area < 1e-9)
        loose += len(o.data.vertices) - len({i for p in o.data.polygons for i in p.vertices})
        pts[o.name] = np.array([tuple(o.matrix_world @ v.co) for v in o.data.vertices])
    names_bad = [n for n in pts if n.split("_")[0] not in GROUPS]
    for n, v in pts.items():
        g, mat = n.split("_", 1)
        if g in ("LegFR", "LegBR", "WingR", "WingR2"):
            other = g.replace("R2", "L2").replace("FR", "FL").replace("BR", "BL").replace("WingR", "WingL") + "_" + mat
            a, b = v * (-1, 1, 1), pts[other]
            # même nuage de points, quel que soit l'ordre
            mirror_err = max(mirror_err, max(float(np.sqrt(((b - p) ** 2).sum(1)).min()) for p in a))
    soles = {g: round(float(min(v[:, 2].min() for n, v in pts.items() if n.startswith(g + "_"))), 4) for g in ("LegFL", "LegFR", "LegBL", "LegBR")}
    print(f"[check] {stem} triangles={tri} max_maillage={big} pieces={len(parts)} degenerees={degen} isoles={loose} noms_inconnus={names_bad}")
    print(f"[check] {stem} miroir={mirror_err:.6f} semelles={soles} fold={fold_}")
    d, fl, sh = topologie(parts)
    print(f"[check] {stem} topologie : degenerees={d} aretes_incoherentes={fl} normales_opposees={sh}")
    print(f"[check] {stem} rayons traversants (pas 0.007 unité) : {trous(parts)}")
    for side in ("R", "L"):
        m, fails = wing_measures(parts, H, side)
        print(f"[check] {stem} aile {side} {m} {'ECHECS ' + str(fails) if fails else 'conforme'}")
    wing_objs = [o for o in parts if o.name.split("_")[0] in ("WingR", "WingR2")]
    rest = [o for o in parts if not o.name.startswith("Wing")]
    left = [o for o in parts if o.name.split("_")[0] in ("WingL", "WingL2")]
    for st in STAGES:
        for label, kw in (("repliee", dict(f=1.0)), ("repliee -0.12", dict(f=1.0, wing=-.12)), ("repliee +0.12", dict(f=1.0, wing=.12)),
                          ("ouverte -0.35", dict(wing=-.35)), ("ouverte 0", {}), ("ouverte +0.75", dict(wing=.75))):
            M = pose(H, fold_, st, **kw)
            Vw, Tw = joined(wing_objs, M)
            tw = BVHTree.FromPolygons(Vw, Tw)
            S_ = Vector(H["WingR"])
            R = SHOULDER * STAGES[st].get("Wing", 1)
            out = {}
            for fam, group in (("corps", ("Body",)), ("tête", ("Head",)), ("pattes", ("LegFR", "LegBR", "LegFL", "LegBL")),
                               ("queue", ("Tail1", "Tail2")), ("aile gauche", ("WingL", "WingL2"))):
                objs = [o for o in parts if o.name.split("_")[0] in group]
                Vo, To = joined(objs, M)
                pairs = tw.overlap(BVHTree.FromPolygons(Vo, To))
                c = 0
                for i, _ in pairs:
                    mid = sum((Vw[k] for k in Tw[i]), Vector()) / 3
                    c += (mid - S_).length > R
                out[fam] = c
            print(f"[check] {stem} {st:9s} {label:14s} croisements hors épaule {out}")
