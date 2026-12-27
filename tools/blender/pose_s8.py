# Dragon Haven : pose des ailes S8, version 3 (commune à finish_s8 et livrer).
# La géométrie des ailes ne change pas. Ce module :
#   - tourne l'aile entière à l'épaule pour la pose OUVERTE : rzw(montée) @ Rx(pente), une aile ouverte en V doux
#     dont la voile se voit de face (une aile à 30° d'inclinaison était exactement dans l'axe des caméras) ;
#   - referme l'éventail au repos (la main à 0,40 de sa profondeur, la voile du bras à 0,70) ;
#   - cherche le repli avec l'éventail fermé (poignet bas, doigts vers la queue) ;
#   - exporte les ailes À PLAT, alignées sur les axes, avec open / fold / close / flap dans _rig.json ;
#   - relit le FBX et vérifie que open, puis fold + close, redonnent les poses voulues.
# La même fonction appliquer() sert aux contrôles, à la vérification et aux planches.
# Repère Blender (X à droite, Y devant, Z haut) pour les positions ; angles Angles(x, y, z) du jeu, aile droite.
import os, json, math
import bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import dragon_s8 as d8
from dragon_s8 import (bpy, STAGES, OBST, SHOULDER, TOL, A, pose, angles_to_blender, blender_to_angles, around, rzw,
                       group_dist, apply_, frame_q, rotvec, export, write_palette, save_colors, wing_measures)

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
MIRROIR = Matrix.Diagonal((-1, 1, 1))
ETAPES_F = (0.0, .25, .5, .75, 1.0)
SEUIL = .15                       # l'éventail reste ouvert jusqu'à fold = 0,15
VOL_W = (.7, 1.0, 1.3)            # mise à plat en vol : facteur qui varie pendant le battement
CAMERAS = {"menu": (.75, 1, .40), "dessus": (0, -.06, 1), "face": (0, 1, .16)}


def camp(nom):
    """("R" ou "L", est-ce la main, matière) d'une pièce d'aile."""
    g, mat = nom.split("_", 1)
    return g[4], g.endswith("2"), mat


def repere(d, n):
    return frame_q(d, n)


def lire_maillage(o):
    me = o.data
    me.calc_loop_triangles()
    V = np.array([tuple(o.matrix_world @ v.co) for v in me.vertices], np.float64)
    T = np.array([tuple(t.vertices) for t in me.loop_triangles])
    return V, T


def ecrire_maillage(o, V, N=None):
    """Remplace les positions (monde = local, matrice identité) et, si donné, les normales par coin."""
    o.data.vertices.foreach_set("co", np.asarray(V, np.float32).ravel())
    o.data.update()
    if N is not None:
        o.data.normals_split_custom_set([tuple(float(a) for a in n) for n in N])
        o.data.update()


def normales(o):
    return np.array([tuple(n.vector) for n in o.data.corner_normals], np.float64)


def tourner(M, P, pivot):
    M = np.array(M)
    return (P - np.array(pivot)) @ M.T + np.array(pivot)


def refermer(data, nom, P, f):
    """Éventail refermé, dans la pose à plat : facteur sur la profondeur (axe Y), lerp(1, k, f)."""
    side, main, mat = camp(nom)
    c = data["close"]["hand" if main else "arm"]
    f = min(max((f - SEUIL) / (1 - SEUIL), 0.0), 1.0)
    if f == 0 or mat not in c["parts"]:
        return P
    piv = data["hinges"]["Wing" + side + ("2" if main else "")][1]       # ligne du poignet, ou épaule -> poignet
    k = 1 + (c["k"] - 1) * f
    Q = np.array(P, np.float64)
    Q[:, 1] = piv + (Q[:, 1] - piv) * k
    return Q


def ouvrir(data, nom, P):
    """Pose à plat -> pose ouverte : bras A = autour(S, open.arm) ; main A · autour(W, open.hand)."""
    side, main, _ = camp(nom)
    s = 1 if side == "R" else -1
    S, W = data["hinges"]["Wing" + side], data["hinges"]["Wing" + side + "2"]
    if main:
        P = tourner(angles_to_blender(data["open"]["hand"], s), P, W)
    return tourner(angles_to_blender(data["open"]["arm"], s), P, S)


def charnieres_ouvertes(data):
    """Articulations de la pose ouverte : le poignet W' = A · W (formule de repli inchangée ensuite)."""
    H = {k: list(v) for k, v in data["hinges"].items()}
    for side, s in (("R", 1), ("L", -1)):
        S, W = np.array(H["Wing" + side]), np.array(H["Wing" + side + "2"])
        H["Wing" + side + "2"] = list(tourner(angles_to_blender(data["open"]["arm"], s), W[None], S)[0])
    return H


def inclinaison_bras(data):
    """Angle entre la verticale et la normale du bras en pose ouverte (lu dans open.arm, comme le jeu)."""
    n = angles_to_blender(data["open"]["arm"], 1) @ Z
    return math.acos(max(-1.0, min(1.0, n.z)))


def mise_a_plat(data, H, side, P, w):
    """En vol, avant le battement : Rx(-(inclinaison - 30°) * w) à l'épaule (au sol et dans les menus, w = 0)."""
    if not w:
        return P
    R = Matrix.Rotation(-(inclinaison_bras(data) - math.radians(30)) * w, 3, "X")
    return tourner(R, P, H["Wing" + side])


def appliquer(data, nom, P, stage="Bebe", f=0.0, wing=0.0, H=None, w=0.0):
    """Positions en jeu d'une pièce d'aile (P : sommets exportés, à plat)."""
    H = H or charnieres_ouvertes(data)
    Q = mise_a_plat(data, H, camp(nom)[0], ouvrir(data, nom, refermer(data, nom, P, f)), w)
    M = np.array(pose(H, data["fold"], stage, f, wing)[nom.split("_")[0]])
    return Q @ M[:3, :3].T + M[:3, 3]


# ---------------------------------------------------------------- de la géométrie actuelle à la pose à plat
def normale_voile(objs):
    N = Vector((0, 0, 0))
    for o in objs:
        for p in o.data.polygons:
            c = p.normal
            N += c * p.area * (1 if c.z > 0 else -1)
    return N.normalized()


def ligne_fermeture(objs, W, N, side, choix):
    """Ligne vers laquelle l'éventail se referme : le doigt de tête (« bord ») ou le milieu de la main."""
    pts = [o.matrix_world @ v.co - W for o in objs for v in o.data.vertices]
    if choix == "bord":
        U = max(pts, key=lambda q: q.dot(Vector((side * .93, .37, .1))))
    else:
        U = sum(pts, Vector((0, 0, 0)))
    return (U - N * U.dot(N)).normalized()


def mettre_a_plat(ailes, rig, spec):
    """Tourne les maillages d'aile dans la pose à plat (pour de vrai) et renvoie le bloc data (hinges, open, close)."""
    Ro_, data = {}, {"hinges": {}, "open": {}, "close": spec["close"]}
    for side, s in (("R", 1), ("L", -1)):
        S, W = Vector(rig["Wing" + side]), Vector(rig["Wing" + side + "2"])
        main = [o for o in ailes if o.name.startswith("Wing" + side + "2_")]
        bras = [o for o in ailes if o.name.startswith("Wing" + side + "_")]
        N = normale_voile(main)
        c = ligne_fermeture(main, W, N, s, spec["ligne"])
        a = (W - S).normalized()
        na = (N - a * N.dot(a)).normalized()
        cible = X * s
        Qa = repere(cible, Z) @ repere(a, na).transposed()
        Qh = repere(cible, Z) @ repere(c, N).transposed()
        Ro = rzw(math.radians(spec["montee"]), s).to_3x3() @ Matrix.Rotation(math.radians(spec["pente"]), 3, "X")
        Wf = S + Qa @ (W - S)
        for lst, Q, piv, piv_plat in ((bras, Qa, S, S), (main, Qh, W, Wf)):
            for o in lst:
                V, _ = lire_maillage(o)
                n = normales(o) @ np.array(Q).T
                ecrire_maillage(o, tourner(Q, V, piv) + np.array(piv_plat - piv), n)
        data["hinges"]["Wing" + side], data["hinges"]["Wing" + side + "2"] = list(S), list(Wf)
        if s == 1:
            data["open"] = {"arm": blender_to_angles(Ro @ Qa.transposed()), "hand": blender_to_angles(Qa @ Qh.transposed())}
            Ro_ = {"Ro": Ro, "Qa": Qa, "Qh": Qh}
    data["open"] = {k: [round(float(v), 6) for v in a] for k, a in data["open"].items()}
    return data


# ---------------------------------------------------------------- contrôles
def nuage(ailes, n=520, graine=3):
    """Points (sommets et milieux de triangles) de chaque pièce de l'aile droite, à plat."""
    rng = np.random.default_rng(graine)
    pts = {}
    for o in ailes:
        if camp(o.name)[0] == "R":
            V, T = lire_maillage(o)
            pts[o.name] = np.concatenate([V, V[T].mean(1)])
    tot = sum(len(v) for v in pts.values())
    return {k: (v[rng.permutation(len(v))[:max(40, int(n * len(v) / tot))]] if n else v) for k, v in pts.items()}


def profondeur(data, H, pts, stage, f, wing, w=0.0):
    """Pénétration maximale par obstacle hors de l'épaule, et plus petit x (aile contre aile)."""
    P = np.concatenate([appliquer(data, k, v, stage, f, wing, H, w) for k, v in pts.items()])
    M = pose(H, data["fold"], stage, f, wing)
    S = np.array(H["WingR"])
    zone = np.linalg.norm(P - S, axis=1) < SHOULDER * STAGES[stage].get("Wing", 1)
    Q = P[~zone]
    pire = 0.0
    for g in OBST:
        pire = max(pire, float((-group_dist(g, M.get(g, Matrix.Identity(4)), Q)).max()))
    return max(0.0, pire), float(Q[:, 0].min())


def plage(data, H, parts, f, ws=(0.0,), borne=(-.6, .75), pas=.05):
    """Plus grand intervalle de battement autour de 0, commun aux trois âges et aux facteurs de mise à plat ws.
    Contrôle sur les maillages : au plus 6 triangles d'aile au contact de la tête (pointes des cornes), aucun dans
    l'autre aile, et pas plus qu'au repos
    (à deux triangles près) dans le corps, les pattes et la queue."""
    repos = {}

    def ok(a):
        for st, w in ((st, w) for st in STAGES for w in ws):
            if (st, w) not in repos:
                repos[st, w] = traversees(data, H, parts, st, f, 0, w)
            t, r = traversees(data, H, parts, st, f, a, w), repos[st, w]
            if t["tête"] > 6 or t["aile gauche"] or t["pattes"] > r["pattes"] + 2 or t["queue"] > r["queue"] + 2 or t["corps"] > r["corps"] + 2:
                return False
        return True
    out = []
    for sens, b in ((-1, borne[0]), (1, borne[1])):
        a = 0.0
        while abs(a + sens * pas) <= abs(b) + 1e-9 and ok(a + sens * pas):
            a += sens * pas
        out.append(round(a, 2))
    return out


def arbre(parts, coords):
    V, T, k = [], [], 0
    for o in parts:
        v = coords[o.name]
        o.data.calc_loop_triangles()
        T += [tuple(i + k for i in t.vertices) for t in o.data.loop_triangles]
        V += [Vector(p) for p in v]
        k += len(v)
    return V, T


def coords_pose(data, H, parts, stage, f, wing=0.0, w=0.0):
    """Sommets posés de toutes les pièces."""
    M = pose(H, data["fold"], stage, f, wing)
    out = {}
    for o in parts:
        V, _ = lire_maillage(o)
        if o.name.startswith("Wing"):
            out[o.name] = appliquer(data, o.name, V, stage, f, wing, H, w)
        else:
            m = np.array(M.get(o.name.split("_")[0], Matrix.Identity(4)))
            out[o.name] = V @ m[:3, :3].T + m[:3, 3]
    return out


def traversees(data, H, parts, stage, f, wing=0.0, w=0.0):
    """Triangles de l'aile droite (hors épaule) qui coupent le reste, par famille."""
    C = coords_pose(data, H, parts, stage, f, wing, w)
    ailes = [o for o in parts if o.name.startswith(("WingR_", "WingR2_"))]
    Vw, Tw = arbre(ailes, C)
    bw = BVHTree.FromPolygons(Vw, Tw)
    S, R = Vector(H["WingR"]), SHOULDER * STAGES[stage].get("Wing", 1)
    out = {}
    for fam, pre in (("corps", ("Body",)), ("tête", ("Head",)), ("pattes", ("Leg",)), ("queue", ("Tail",)), ("aile gauche", ("WingL",))):
        Vo, To = arbre([o for o in parts if o.name.startswith(pre)], C)
        touche = {i for i, _ in bw.overlap(BVHTree.FromPolygons(Vo, To)) if (sum((Vw[k] for k in Tw[i]), Vector()) / 3 - S).length > R}
        out[fam] = len(touche)
    return out


def visibilite(data, H, parts, stage, pas=.012):
    """Part de la voile (aile proche, la droite : toile, doigts, ourlet) que montre chaque caméra : surface vue à
    l'écran (rayons en grille, ce que le dragon cache déduit) / surface de cette aile seule vue bien à plat."""
    C = coords_pose(data, H, parts, stage, 0)
    aile = [o for o in parts if o.name.startswith(("WingR_", "WingR2_"))]
    Va, Ta = arbre(aile, C)
    seule = BVHTree.FromPolygons(Va, Ta)
    V, T = arbre(aile + [o for o in parts if o not in aile], C)              # l'aile proche en tête de liste
    tout, n_aile = BVHTree.FromPolygons(V, T), len(Ta)
    pts = np.array([tuple(v) for v in Va])
    q = pts[np.array(Ta)]
    n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
    ar = np.linalg.norm(n, axis=1)
    n /= ar[:, None] + 1e-15
    plan = Vector(np.linalg.eigh((n * ar[:, None]).T @ n)[1][:, -1])

    def ecran(tree, d, limite):
        u = d.orthogonal().normalized()
        v = d.cross(u)
        a, b = pts @ np.array(u), pts @ np.array(v)
        vu = 0
        for x in np.arange(a.min(), a.max(), pas):
            for y in np.arange(b.min(), b.max(), pas):
                k = tree.ray_cast(u * float(x) + v * float(y) + d * 10, -d, 20)[2]
                vu += k is not None and k < limite
        return vu

    a_plat = ecran(seule, plan.normalized(), n_aile)
    return {nom: round(float(ecran(tout, Vector(d).normalized(), n_aile) / a_plat), 2) for nom, d in CAMERAS.items()}


# ---------------------------------------------------------------- repli, éventail fermé
def chercher_repli(data, H, pts, w_tips, dos, spec, essais=200, affine=7, graine=5):
    """Poignet bas près de l'épaule, doigts vers la queue le long du flanc, rien ne traverse. data["fold"] est rempli."""
    S = Vector(H["WingR"])
    W = Vector(H["WingR2"])
    haut_poignet, flanc = dos + spec.get("poignet", .22), spec.get("flanc", .88)
    plats = {k: v for k, v in pts.items()}
    base = {f: np.concatenate([ouvrir(data, k, refermer(data, k, v, f)) for k, v in plats.items()]) for f in ETAPES_F}
    groupe = np.concatenate([[k.split("_")[0]] * len(v) for k, v in plats.items()])
    mr = groupe == "WingR2"
    tips = [ouvrir(data, "WingR2_Skin", refermer(data, "WingR2_Skin", np.array([t]), 1))[0] for t in w_tips]
    dos_doigts = [Vector(t) - W for t in tips]

    def normale(sel):                                  # normale de la toile d'un segment, en pose ouverte
        q = np.concatenate([ouvrir(data, k, v) for k, v in plats.items() if sel(k)])
        n_ = np.linalg.svd(q - q.mean(0), full_matrices=False)[2][-1]
        return Vector(n_)
    toile_ = spec["close"]["arm"]["parts"][0]                             # Membrane, ou Feather (Solarius)
    n_main = normale(lambda k: k == "WingR2_" + toile_)
    n_bras = normale(lambda k: k == "WingR_" + toile_)

    def cost(ra, rm, plein=True):
        rh = ra.transposed() @ rm
        if ra.to_quaternion().angle > 2.95 or rh.to_quaternion().angle > 2.95:
            return 999.0
        F = {"arm": blender_to_angles(ra), "hand": blender_to_angles(rh)}
        plan = spec.get("plan", 0)                                                    # voile verticale contre le flanc
        c = plan * ((1 - abs((rm @ n_main).x)) + .5 * (1 - abs((ra @ n_bras).x)))
        poses = ((1.0, 0.0, 1.0), (1.0, -.12, .5), (1.0, .12, .5), (.75, 0.0, .2), (.5, 0.0, .2), (.25, 0.0, .1))
        for st in (("Adulte", "Juvenile", "Bebe") if plein else ("Adulte",)):
            k = STAGES[st].get("Wing", 1)
            for f, wg_, poids in (poses if plein else poses[:1]):
                M = pose(H, F, st, f, wg_)
                P = np.empty_like(base[f])
                for g, sel in (("WingR", ~mr), ("WingR2", mr)):
                    m = np.array(M[g])
                    P[sel] = base[f][sel] @ m[:3, :3].T + m[:3, 3]
                loin = np.linalg.norm(P - np.array(S), axis=1) >= SHOULDER * k * .9
                Q = P[loin]
                d = np.full(len(Q), 9.0)
                for g in OBST:
                    d = np.minimum(d, group_dist(g, M.get(g, Matrix.Identity(4)), Q))
                bad = np.maximum(.022 - d, 0)
                c += poids * (500 * float(bad.mean()) + 90 * float(bad.max()) + 14 * float((bad > .012).mean()))
                if f == 1:
                    c += poids * 50 * float(np.maximum(.10 - Q[:, 0], 0).max())
                if f < 1 or wg_:
                    continue
                c += 8 * float(np.maximum(.45 - P[:, 2], 0).max())
                if st != "Adulte":
                    continue
                over = np.maximum(P[:, 0] - flanc, 0)
                c += 25 * float(over.mean()) + 8 * float(over.max())                          # près du flanc
                top = np.maximum(P[:, 2] - (dos + spec.get("sommet", .45)), 0)
                c += 6 * float(top.max()) + 14 * float(top.mean())                            # pas tenue en drapeau
                bas = np.maximum(S.z - spec.get("bas", .45) - P[:, 2], 0)
                c += 5 * float(bas.max()) + 12 * float(bas.mean())                            # pas de cape aux pieds
                c += spec.get("bout", 7) * max(0.0, float(-P[:, 1].min()) - spec.get("arriere", 1.6))  # pas au-delà de la queue
                Wp = apply_(M["WingR"], A(*W)[None])[0]
                c += 9 * max(0.0, float(Wp[2]) - haut_poignet) + 3 * max(0.0, float(Wp[1]) - S.y - .05 * k)
                c += 3 * max(0.0, float(Wp[0]) - .60)
                for t in dos_doigts:                                                          # doigts vers la queue
                    u = (rm @ t).normalized()
                    if "bas_doigts" in spec:                                                  # vers l'arrière, un peu en bas
                        c += (1.3 * (1 + u.y) + 1.6 * abs(u.z - spec["bas_doigts"])) / len(dos_doigts)
                    else:
                        c += (1.3 * (1 + u.y) + 1.2 * max(0.0, u.z - .10) + 1.0 * max(0.0, -u.z - .50)) / len(dos_doigts)
        return c

    rng = np.random.default_rng(graine)
    a0 = W - S
    n0 = Vector((0, 0, 1))
    n0 = (n0 - a0.normalized() * n0.dot(a0.normalized())).normalized()
    d0 = sum(dos_doigts, Vector((0, 0, 0))).normalized()
    nh = (n0 - d0 * n0.dot(d0)).normalized()
    Fa, Fh = repere(a0, n0).transposed(), repere(d0, nh).transposed()
    starts = []
    for i in range(essais):
        q = [Matrix.Rotation(rng.uniform(0, 2.8), 3, Vector(rng.normal(size=3)).normalized()) for _ in range(2)]
        starts.append((q[0], q[0] @ q[1]))
    for ax in (.25, .60, 1.1):
        for az in (-.10, .25, .70, 1.6):
            for na in ((1, 0, .2), (-1, 0, .2), (.4, 0, 1), (-.4, 0, 1)):
                ra = repere((ax, -1, az), na) @ Fa
                for hz in (-.30, -.05, .15):
                    for n2 in ((1, 0, .25), (-1, 0, .25), (.7, 0, .7), (-.7, 0, .7)):
                        starts.append((ra, repere((.08, -1, hz), n2) @ Fh))
    rank = sorted(range(len(starts)), key=lambda i: cost(*starts[i], plein=False))[:affine * 6]
    rank = sorted(rank, key=lambda i: cost(*starts[i]))[:affine]
    best = (1e9, None)
    for i in rank:
        ra0, rm0 = starts[i]

        def at(x):
            return cost(rotvec(Vector(x[:3])) @ ra0, rotvec(Vector(x[3:])) @ rm0)
        x = np.zeros(6)
        c, h = at(x), .30
        for it in range(6):
            moved, n = True, 0
            while moved and n < 3:
                moved, n = False, n + 1
                moves = [s * np.eye(6)[j] for j in range(6) for s in (h, -h)]
                moves += [m / np.linalg.norm(m) * h for m in rng.normal(size=(8, 6))]
                for m in moves:
                    c2 = at(x + m)
                    if c2 < c - 1e-4:
                        c, x, moved = c2, x + m, True
            h *= .55
        print(f"[v3] repli : départ {i}, coût {c:.3f}", flush=True)
        if c < best[0]:
            ra, rm = rotvec(Vector(x[:3])) @ ra0, rotvec(Vector(x[3:])) @ rm0
            best = (c, {"arm": blender_to_angles(ra), "hand": blender_to_angles(ra.transposed() @ rm)})
    return {k: [round(float(v), 4) for v in a] for k, a in best[1].items()}


# ---------------------------------------------------------------- vérification du FBX
def verifier(stem, out, data, voulu_ouvert, voulu_replie):
    """Relit le FBX, applique open puis fold + close tels que le jeu les lit, compare sommet à sommet."""
    from mathutils.kdtree import KDTree
    avant = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(out, stem + ".fbx"))
    nouveaux = [o for o in bpy.data.objects if o not in avant]
    lu = json.load(open(os.path.join(out, stem + "_rig.json"), encoding="utf-8"))
    pire, bornes = [0.0, 0.0], 0.0
    for o in nouveaux:
        if o.type == "MESH":
            V = np.array([tuple(o.matrix_world @ v.co) for v in o.data.vertices])
            b = lu["bounds"][o.name.split(".")[0] if o.name.split(".")[0] in lu["bounds"] else o.name]
            bornes = max(bornes, 3 * float(max(np.abs(V.min(0) - b["min"]).max(), np.abs(V.max(0) - b["max"]).max())))
    H = charnieres_ouvertes(lu)
    for o in nouveaux:
        nom = o.name.split(".")[0]
        if o.type != "MESH" or not nom.startswith("Wing"):
            continue
        V, _ = lire_maillage(o)
        for k, (got, want) in enumerate(((ouvrir(lu, nom, V), voulu_ouvert[nom]), (appliquer(lu, nom, V, "Bebe", 1, 0, H), voulu_replie[nom]))):
            t = KDTree(len(want))
            for i, p in enumerate(want):
                t.insert(p, i)
            t.balance()
            pire[k] = max(pire[k], max(t.find(p)[2] for p in got))
    for o in nouveaux:
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o)
        if me and not me.users:
            bpy.data.meshes.remove(me)
    return {"ouvert": round(pire[0], 6), "replie": round(pire[1], 6), "bornes_studs": round(bornes, 4)}


# ---------------------------------------------------------------- livraison
def plages_du_fichier(stem, out):
    """Battements permis, mesurés sur le FBX relu (le fichier livré, pas la scène de construction), puis écrits
    dans _rig.json."""
    avant = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(out, stem + ".fbx"))
    nouveaux = [o for o in bpy.data.objects if o not in avant]
    path = os.path.join(out, stem + "_rig.json")
    data = json.load(open(path, encoding="utf-8"))
    anciens = {}                                        # les noms d'origine sont repris le temps de la mesure
    for o in [o for o in nouveaux if o.type == "MESH"]:
        nom = o.name.split(".")[0]
        if nom in bpy.data.objects and bpy.data.objects[nom] != o:
            autre = bpy.data.objects[nom]
            anciens[autre] = nom
            autre.name = "_" + nom
        o.name = nom
    parts = [o for o in nouveaux if o.type == "MESH"]
    H = charnieres_ouvertes(data)
    data["flap"] = {"ground": plage(data, H, parts, 0), "fly": plage(data, H, parts, 0, VOL_W), "folded": plage(data, H, parts, 1)}
    for o in nouveaux:
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o)
        if me and not me.users:
            bpy.data.meshes.remove(me)
    for o, nom in anciens.items():
        o.name = nom
    json.dump(data, open(path, "w", encoding="utf-8"), indent=1)
    return data["flap"]


def sans_points_isoles(o):
    """Retire les sommets sans face (normales personnalisées et couleurs gardées)."""
    me = o.data
    used = {i for p in me.polygons for i in p.vertices}
    if len(used) == len(me.vertices):
        return 0
    avant, n = normales(o), len(me.vertices) - len(used)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.normals_split_custom_set([tuple(float(a) for a in q) for q in avant])
    me.update()
    return n


def livrer_v3(stem, species, out, parts, rig, spec, mats, previous=None):
    """parts : toutes les pièces, ailes dans leur géométrie de construction. rig : articulations de construction.
    spec : pente, montee (degrés), ligne ("bord" ou "milieu"), close, tips (pointes des doigts, repère Wing8 w),
    w (Wing8), fold (None : recherché), et réglages facultatifs du repli (poignet, sommet, bas, flanc).
    Laisse la scène en pose OUVERTE (pour le .blend et les aperçus) et renvoie (data, contrôles)."""
    spec = {**spec, **json.loads(os.environ.get("S8_ESSAI", "{}"))}
    if spec.get("arriere") == "queue":                                    # le repli ne dépasse pas le bout de la queue
        spec["arriere"] = -min((o.matrix_world @ v.co).y for o in parts if o.name.startswith("Tail2") for v in o.data.vertices)
        print("[v3]", stem, "bout de queue", round(spec["arriere"], 2))
    ailes = [o for o in parts if o.name.startswith("Wing")]
    w = spec["w"]
    main_tips = [np.array(tuple(w.pt(t))) for t in w.tips]                # pointes dans la géométrie de construction
    S0, W0 = Vector(rig["WingR"]), Vector(rig["WingR2"])
    data = mettre_a_plat(ailes, rig, spec)
    plat = {o.name: lire_maillage(o)[0] for o in ailes}
    # pointes à plat : la même rotation que la main droite
    Qa = angles_to_blender(data["open"]["arm"], 1)
    Ro = rzw(math.radians(spec["montee"]), 1).to_3x3() @ Matrix.Rotation(math.radians(spec["pente"]), 3, "X")
    Wf = Vector(data["hinges"]["WingR2"])
    Wo = S0 + Ro @ (W0 - S0)
    inv_h = angles_to_blender(data["open"]["hand"], 1).transposed()
    tips = []
    for t in main_tips:
        t_ouvert = S0 + Ro @ (Vector(t) - S0)
        tips.append(tuple(Wf + inv_h @ (Qa.transposed() @ (t_ouvert - Wo))))
    data["fold"] = spec.get("fold") or {"arm": [0, 0, 0], "hand": [0, 0, 0]}
    H = charnieres_ouvertes(data)
    body = [o for o in parts if o.name == "Body_Skin"][0]
    dos = max(v.co.z for v in body.data.vertices if abs(v.co.x) < .12 and -.5 < v.co.y < .0)
    if not spec.get("fold"):
        data["fold"] = chercher_repli(data, H, nuage(ailes, 480), tips, dos, spec)
    print("[v3]", stem, "open", data["open"], "fold", data["fold"], "dos", round(dos, 3), flush=True)
    pts = nuage(ailes, 900)
    data["flap"] = {}
    # fichiers : FBX à plat, articulations à plat, couleurs
    for o in parts:                                                       # sommets sans face hérités des S7 : ils
        sans_points_isoles(o)                                             # décalaient la boîte du FBX de _rig.json
    export(stem, parts, out, {**{k: tuple(v) for k, v in rig.items()}, **{k: tuple(v) for k, v in data["hinges"].items()}})
    write_palette(stem, out, mats)
    path = os.path.join(out, stem + "_rig.json")
    j = json.load(open(path, encoding="utf-8"))
    for k in ("open", "fold", "close", "flap"):
        j[k] = data[k]
    json.dump(j, open(path, "w", encoding="utf-8"), indent=1)
    save_colors(stem, out, species, mats)
    data = {**data, "hinges": j["hinges"]}
    H = charnieres_ouvertes(data)
    res = {}
    res["fbx"] = verifier(stem, out, data, {k: ouvrir(data, k, v) for k, v in plat.items()},
                          {k: appliquer(data, k, v, "Bebe", 1, 0, H) for k, v in plat.items()})
    data["flap"] = plages_du_fichier(stem, out)
    # mesures sur la pose ouverte
    normal = {o.name: normales(o) for o in ailes}
    for o in ailes:
        side, main, _ = camp(o.name)
        s = 1 if side == "R" else -1
        R = angles_to_blender(data["open"]["arm"], s)
        if main:
            R = R @ angles_to_blender(data["open"]["hand"], s)
        ecrire_maillage(o, ouvrir(data, o.name, plat[o.name]), normal[o.name] @ np.array(R).T)
    res["aile"], res["aile_echecs"] = wing_measures(parts, H, "R", "ouverte")
    # pour les contrôles en jeu, on repart des sommets à plat
    ouverts = {o.name: lire_maillage(o)[0] for o in ailes}
    for o in ailes:
        ecrire_maillage(o, plat[o.name])
    bas, haut = data["flap"]["ground"]
    vbas, vhaut = data["flap"]["fly"]
    res["inclinaison_bras"] = round(math.degrees(inclinaison_bras(data)), 1)
    res["traversees"] = {st: {nom: traversees(data, H, parts, st, f, a, w) for nom, f, a, w in
                              (("ouvertes", 0, 0, 0), ("mi-repli", .5, 0, 0), ("rangées", 1, 0, 0),
                               ("vol w=1", 0, 0, 1.0), ("sol bas", 0, bas, 0), ("sol haut", 0, haut, 0),
                               ("vol bas", 0, vbas, .7), ("vol haut", 0, vhaut, 1.3))} for st in STAGES}
    res["profondeur_repli"] = {st: round(profondeur(data, H, pts, st, 1, 0)[0], 3) for st in STAGES}
    res["mi_repli"] = {st: round(max(profondeur(data, H, pts, st, f, 0)[0] for f in (.25, .5, .75)), 3) for st in STAGES}

    res["visibilite"] = {st: visibilite(data, H, parts, st) for st in ("Bebe", "Adulte")}
    M = pose(H, data["fold"], "Adulte", 1)
    res["poignet_adulte"] = round(float(apply_(M["WingR"], A(*H["WingR2"])[None])[0][2]), 2)
    res["sommet_adulte"] = round(float(max(appliquer(data, k, v, "Adulte", 1, 0, H)[:, 2].max() for k, v in pts.items())), 2)
    res["dos"] = round(float(dos), 2)
    res["flap"] = data["flap"]
    res["triangles"] = sum(len(o.data.polygons) for o in parts)
    for o in ailes:
        ecrire_maillage(o, ouverts[o.name])
    for k, v in res.items():
        print("[v3]", stem, k, v)
    return H, res


