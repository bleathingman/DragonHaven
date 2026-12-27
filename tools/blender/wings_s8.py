# Dragon Haven : refaire SEULEMENT les ailes d'un dragon S7 approuvé (standard de docs/DRAGON_WINGS.md).
# Principe : le corps, la tête, la queue et les pattes sont relus dans <Espece>_S7.fbx et réexportés tels quels ;
# seules les anciennes pièces Wing* sont retirées et remplacées par une aile à deux segments (bras + main).
# Le script S7 est rejoué jusqu'à sa partie « ailes » pour retrouver ses volumes : ils ne servent qu'à calculer le
# repli (obstacles) et les ombres douces des nouvelles ailes.
# S'appuie sur dragon_s8.py (toile, ourlet, repli, contrôles) sans le modifier.
# Il contient aussi la recherche de repli (ranger), la marge de battement ailes rangées et le rebouchage du cratère
# que l'ancienne aile laissait dans Body_Skin (reboucher).
from dragon_s8 import *
import dragon_s7
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
MARQUE = "# ---------------------------------------------------------------- ailes"


def corps_s7(script):
    """Rejoue le script S7 sans sa partie ailes (maillage grossier : seuls les volumes comptent). Renvoie ses noms."""
    src = open(os.path.join(HERE, script), encoding="utf-8").read()
    assert MARQUE in src
    ns = {"__file__": os.path.join(HERE, script), "__name__": "corps_s7"}
    fast, dragon_s7.FAST = dragon_s7.FAST, True
    try:
        exec(compile(src.split(MARQUE)[0], script, "exec"), ns)
    finally:
        dragon_s7.FAST = fast
    return ns


def relire(path):
    """Importe le FBX S7, supprime les anciennes ailes, renvoie les pièces gardées."""
    bpy.ops.import_scene.fbx(filepath=path)
    keep = []
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        if o.name.startswith("Wing"):
            me = o.data
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(me)
            continue
        assert max(abs(o.matrix_world[i][j] - (i == j)) for i in range(4) for j in range(4)) < 1e-5, o.name
        keep.append(o)
    return keep


def distance_maillage(objs, pas=.022, marge=.11):
    """Distance (sans signe) à la surface d'un groupe de pièces, précalculée sur une grille : voit les détails
    (mèches, épines, rayons) que les gros volumes ne contiennent pas."""
    V_, T = [], []
    for o in objs:
        o.data.calc_loop_triangles()
        k = len(V_)
        V_ += [o.matrix_world @ v.co for v in o.data.vertices]
        T += [tuple(i + k for i in t.vertices) for t in o.data.loop_triangles]
    bvh = BVHTree.FromPolygons(V_, T)
    P = np.array([tuple(v) for v in V_])
    lo, hi = P.min(0) - marge, P.max(0) + marge
    n = np.ceil((hi - lo) / pas).astype(int) + 1
    grid = np.full(n, marge, np.float32)
    for i in range(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                h = bvh.find_nearest(Vector((lo[0] + i * pas, lo[1] + j * pas, lo[2] + k * pas)), marge)
                if h[0] is not None:
                    grid[i, j, k] = h[3]

    def f(Q):
        x = np.clip((np.asarray(Q, float) - lo) / pas, 0, n - 1.001)
        i = x.astype(int)
        t = x - i
        out = 0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w_ = (t[:, 0] if a else 1 - t[:, 0]) * (t[:, 1] if b else 1 - t[:, 1]) * (t[:, 2] if c else 1 - t[:, 2])
                    out = out + w_ * grid[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return np.asarray(out, np.float32)
    return S(f, A(*(lo + marge - .06)), A(*(hi - marge + .06)))


def obstacles(parts, volumes):
    """OBST : volumes pleins du S7 (pour l'intérieur) et surfaces réelles relues (pour les détails)."""
    OBST.clear()
    for g, lst in volumes.items():
        OBST[g] = list(lst)
    for g in sorted({o.name.split("_")[0] for o in parts}):
        OBST.setdefault(g, []).append(distance_maillage([o for o in parts if o.name.split("_")[0] == g]))


def courbe(pts, n=7):
    """Courbe lisse (Catmull-Rom) passant par les points (s, c)."""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = [tuple(p[1])]
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n)[1:]:
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


def dessin_s7(epaule, coude, poignet, bouts, attache, n, ang_bras, ang_main, k, kc, plie=.05):
    """Reprend le dessin de l'aile S7 : ses points sont relus dans le plan de l'aile S7 (s = vers le bout, c = le haut
    du dessin, qui devient l'avant), puis posés dans le plan latéral du standard. Le bras est orienté à ang_bras degrés,
    la main tourne d'un bloc de ang_main degrés autour du poignet : longueurs, écarts entre doigts et découpes sont
    ceux du S7. k : échelle ; kc : profondeur en plus. Renvoie (coude, poignet, pointes) en (s, c)."""
    n = Vector(n).normalized()
    es = (Vector((1, 0, 0)) - n * n.x).normalized()
    ec = n.cross(es)
    ec = ec if ec.z > 0 else -ec
    p2 = lambda p: np.array(((Vector(p) - Vector(epaule)).dot(es), (Vector(p) - Vector(epaule)).dot(ec)))
    W0 = p2(poignet)
    ab = math.radians(ang_bras)
    axe = np.array((math.cos(ab), math.sin(ab)))
    W = axe * np.linalg.norm(W0)
    E = axe * np.linalg.norm(p2(coude)) + np.array((axe[1], -axe[0])) * plie
    am = math.radians(ang_main)
    R = np.array(((math.cos(am), -math.sin(am)), (math.sin(am), math.cos(am))))
    tips = [W + R @ (p2(t) - W0) for t in bouts]
    ech = np.array((k, k * kc))
    out = tuple(E * ech), tuple(W * ech), [tuple(t * ech) for t in tips]
    print("[s8] dessin S7 reposé", {"coude": np.round(out[0], 3).tolist(), "poignet": np.round(out[1], 3).tolist(), "pointes": np.round(out[2], 3).tolist()})
    return out


def contours_s7(wrist, tips, attach, prof=.17):
    """Les contours du S7 : bord d'attaque droit, un creux net en arc entre deux pointes, un dernier jusqu'au flanc."""
    outer = [wrist] + [tuple(np.array(wrist) * (1 - t) + np.array(tips[0]) * t) for t in (.25, .5, .75)] + [tips[0]]
    for a, b in zip(tips, tips[1:]):
        outer += creux(a, b, wrist, prof, 12) + [b]
    inner = [(-.03, -.02), wrist, tips[-1]] + creux(tips[-1], attach, (wrist[0] * .5, wrist[1] * .5 + .05), prof, 12) + [attach]
    doigts = [[tuple((np.array(wrist) + np.array(t)) / 2), tuple(np.array(t) + (np.array(t) - np.array(wrist)) / np.linalg.norm(np.array(t) - np.array(wrist)) * .035)] for t in tips]
    return outer, inner, doigts


def aile(w, mats, paints, doigts, outer, inner, arm_r, finger_r, trim, claw):
    """Bras, doigts courbes, griffe de poignet et les deux toiles (droite et gauche).
    doigts : listes de points (s, c) après le poignet ; outer / inner : contours de la main et du bras."""
    S_, E, W = w.S, w.pt(w.elbow), w.W
    ball = ell(tuple(S_), arm_r[0] * .78)
    hum = Chain([S_, S_.lerp(E, .45) + w.N * .012, E], [arm_r[0] * .74, arm_r[0] * .94, arm_r[1]], n=10)
    rad = Chain([E, E.lerp(W, .5) + w.N * .008, W], [arm_r[1], arm_r[1] * .84, arm_r[2]], n=10)
    GP("Wing", mats["arm"], uni(.035, ball, hum, rad), 360, .0105, paints["arm"])
    membrane_pair(w, "Wing", inner, 2, (mats["membrane"], mats["hem"]), trim, paints["membrane"], paints["hem"])
    membrane_pair(w, "Wing2", outer, 1, (mats["membrane"], mats["hem"]), trim, paints["membrane"], paints["hem"])
    fingers = []
    for i, pts in enumerate(doigts):
        P = [W] + [w.pt(q, .004) for q in pts]
        r = finger_r * (1.12 if i == 0 else 1.0)
        rr = [r * 1.15] + [r * (1 - .72 * (j / len(pts)) ** 1.4) for j in range(1, len(pts))] + [.007]
        fingers.append(Chain(P, rr, n=18))
    GP("Wing2", mats["bone"], uni(.022, ell(tuple(W), arm_r[2] * 1.16), *fingers), min(190 * len(doigts), 620), .0090, paints["bone"])
    c = Chain([W + w.U * u + w.V * v + w.N * h for u, v, h in claw], [.044, .034, .006], n=12)
    GP("Wing2", mats["claw"], c, 80, .0070, paints["claw"])


def reboucher(parts, ns, tete, k, dark):
    """L'attache de l'ancienne aile laissait dans Body_Skin du S7 un cratère : un bourrelet (le congé avec le volume de
    l'aile) autour d'un fond plat, visible comme un trou dès que la nouvelle aile ne le couvre plus. Les sommets proches
    de l'ancienne attache sont ramenés sur la peau « sans aile », puis leurs normales et leurs couleurs sont recalculées.
    Mêmes sommets et mêmes triangles ; rien d'autre ne bouge. C'est la seule retouche faite au corps."""
    limbs = {"LegF": fold(ns["armF"]), "LegB": fold(ns["legB"]), "Tail1": ns["tail1"], "Head": ns[tete]}
    ferme = joints(ns["core"], limbs, k)[2]
    o = [o for o in parts if o.name == "Body_Skin"][0]
    me = o.data
    V_ = np.array([tuple(v.co) for v in me.vertices], np.float32)
    lv = np.array([l.vertex_index for l in me.loops])
    N = np.array([tuple(n.vector) for n in me.corner_normals], np.float32)
    d = ns["wingarm"](V_ * np.array((0, 1, 1), np.float32) + np.abs(V_) * np.array((1, 0, 0), np.float32))
    t = step(-d, -.15, -.08)                                           # 1 près de l'ancienne aile, 0 au loin
    zone = (t > 0) & (np.abs(ferme(V_)) < .06)
    t = t * zone
    W_ = V_.copy()
    for _ in range(3):
        g = unit(ferme.grad(W_))
        W_ = W_ - (ferme(W_) * t)[:, None] * g
    me.vertices.foreach_set("co", W_.astype(np.float32).ravel())
    me.update()
    g = unit(ferme.grad(W_))
    tl = t[lv][:, None]
    N2 = N * (1 - tl) + g[lv] * tl
    N2 /= np.linalg.norm(N2, axis=1, keepdims=True)
    garde = list(SOLIDS)
    SOLIDS[:] = [ferme, ns["tail2"]]
    F = mix(dark, W1, shade_at(W_[lv], N2.astype(np.float32))) * ns["skin"](W_[lv], N2)
    SOLIDS[:] = garde
    ca = me.color_attributes[0]
    C = np.zeros(len(ca.data) * 4, np.float32)
    ca.data.foreach_get("color", C)
    C = C.reshape(-1, 4)
    C[:, :3] = np.clip(C[:, :3] * (1 - tl) + F * tl, 0, 1)
    ca.data.foreach_set("color", C.ravel())
    me.normals_split_custom_set([tuple(float(a) for a in n) for n in N2])
    me.update()
    move = np.linalg.norm(W_ - V_, axis=1)
    print(f"[s8] épaule rebouchée : {int((move > .002).sum())} sommets de Body_Skin déplacés sur {len(V_)} (au plus {move.max():.3f})")


def marge_rangee(rig, fold_, cloud):
    """Marge de battement permise quand les ailes sont rangées (pas de 0,05 rad, limite ±0,8), par âge."""
    out = {}
    for st in STAGES:
        bornes = []
        for sens in (-1, 1):
            a = 0.0
            while a < .8 - 1e-9 and report(rig, fold_, cloud, st, f=1.0, wing=sens * (a + .05))["ok"]:
                a += .05
            bornes.append(round(sens * a, 2))
        out[st] = bornes
    print("[s8] battement permis ailes rangées (rad)", out)
    return out


def livrer(stem, species, out, parts, rig, fold_, mats, dark, ao_volumes, peau=None, v3=None):
    """Assemble les ailes seules, les joint aux pièces S7 relues, contrôle, exporte, range le .blend, aperçus."""
    for name in list(PIECES):
        if not name.startswith("Wing"):
            del PIECES[name]
    SOLIDS[:] = ao_volumes
    compact()
    cloud = wing_cloud(rig)
    for o in parts:
        o.data.materials.clear()
        o.data.materials.append(PALETTE[o.name.split("_", 1)[1]])
    if peau:
        reboucher(parts, *peau, dark)
    parts = parts + assemble8(dark)
    if v3:
        return finir_v3(stem, species, out, parts, rig, v3, mats)
    res = checks(parts, rig, fold_, cloud, stem)
    res["marge_rangee"] = marge_rangee(rig, fold_, cloud)
    export(stem, parts, out, rig)
    write_palette(stem, out, mats)
    path = os.path.join(out, stem + "_rig.json")
    data = json.load(open(path, encoding="utf-8"))
    data["fold"] = fold_
    json.dump(data, open(path, "w", encoding="utf-8"), indent=1)
    save_colors(stem, out, species, mats)
    json.dump(res, open(os.path.join(os.environ.get("S8_LOG", tempfile.gettempdir()), stem + "_controles.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    if os.environ.get("S8_WORK"):
        work_sheet(os.path.join(out, stem + "_work.png"), parts, rig, fold_)
        return res
    paint_materials(True)
    pts = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    cam = studio(800, 32)
    for name, loc in (("preview", book(pts)[0]), ("hero", V(*HERO[0])), ("side", V(6.4, -.2, 1.35)), ("back", V(-3.5, -4.9, 3.0))):
        tgt, cam.data.lens = fit(loc, pts)
        shoot(cam, loc, tgt, os.path.join(out, f"{stem}_{name}.png"))
    save_blend(os.path.join(out, stem + ".blend"), parts, rig)
    return res


def ranger(w, hinges, depart, flancx, haut, ratio, essais=260, affine=8, graine=11, detail=False, poignet=9.0, dresse=1.0, serre=1.0):
    """Seconde passe du repli : part de solve_fold et de nombreux départs au hasard, et favorise une aile étroite,
    collée au flanc et basse (les grandes ailes rangées étaient le défaut relevé sur les premiers S8)."""
    cloud = wing_cloud(hinges, limit=600)
    area_pts = {g: semis((g,), 2200) for g in ("WingR", "WingR2")}
    body_area = cases(semis(("Body",), 30000))
    S_, W = w.S, w.W
    d_hand0 = w.pt(w.tips[0]) - W
    dK = (w.pt(w.tips[-1]) - W).normalized()

    def cost(ra, rm, plein=True):
        rh = ra.transposed() @ rm
        if ra.to_quaternion().angle > 2.95 or rh.to_quaternion().angle > 2.95:
            return 999.0
        fold_ = {"arm": blender_to_angles(ra), "hand": blender_to_angles(rh)}
        c = 0.0
        poses = ((1.0, 0.0, 1.0), (1.0, -.13, .55), (1.0, .13, .55), (.75, 0.0, .15), (.5, 0.0, .2), (.25, 0.0, .1))
        for st in (("Adulte", "Juvenile", "Bebe") if plein else ("Adulte",)):
            k = STAGES[st].get("Wing", 1)
            for f, wg_, weight in (poses if plein else poses[:1]):
                M = pose(hinges, fold_, st, f, wg_)
                P = np.concatenate([apply_(M[g], v) for g, v in cloud.items()])
                zone = np.linalg.norm(P - A(*S_), axis=1) < SHOULDER * k * .9
                d = np.full(len(P), 9.0)
                for g in OBST:
                    d = np.minimum(d, group_dist(g, M.get(g, Matrix.Identity(4)), P))
                bad = np.maximum(.020 - d[~zone], 0)
                c += weight * (500 * float(bad.mean()) + 90 * float(bad.max()) + 14 * float((bad > .012).mean()))
                if f == 1:
                    c += weight * 50 * float(np.maximum(.10 - P[~zone, 0], 0).max())
                if f < 1 or wg_:
                    continue
                c += 8 * float(np.maximum(.42 - P[:, 2], 0).max())
                if st != "Adulte":
                    continue
                over = np.maximum(P[:, 0] - (flancx + .15), 0)
                c += serre * (60 * float(over.mean()) + 16 * float(over.max()))                  # collée au flanc
                top = P[:, 2] - (S_.z + haut)
                c += dresse * (9 * float(np.maximum(top, 0).max()) + 14 * float(np.maximum(top, 0).mean()))  # pas dressée
                c += 7 * max(0.0, float(-P[:, 1].min()) - 1.25)                                    # pas plus longue que la queue
                PA = np.concatenate([apply_(M[g], v) for g, v in area_pts.items()])
                c += 14 * max(0.0, cases(PA) / body_area - ratio) + 5.0 * cases(PA) / body_area
                na, nh = ra @ w.N, ra @ rh @ w.N
                c += 1.0 * max(0, abs(na.z) - .70) + 1.5 * max(0, abs(nh.z) - .55)
                tipdir = (ra @ rh @ d_hand0).normalized()
                c += 1.4 * (1 + tipdir.y) + 1.0 * max(0.0, tipdir.z - .05) + 1.0 * max(0.0, -tipdir.z - .55)
                c += .8 * (1 - dK.dot(rh @ dK))
                Wp = apply_(M["WingR"], A(*W)[None])[0]
                c += 1.0 * max(0.0, (S_.z + .08 * k) - float(Wp[2])) + 1.5 * max(0.0, float(Wp[1]) - S_.y - .10 * k)
                c += 12 * max(0.0, float(Wp[2]) - poignet)
        return c

    rng = np.random.default_rng(graine)
    a0, h0 = angles_to_blender(depart["arm"], 1), angles_to_blender(depart["hand"], 1)
    starts = [(a0, a0 @ h0)]
    for i in range(essais):
        if i % 2:
            starts.append((rotvec(Vector(rng.normal(size=3) * .6)) @ a0, rotvec(Vector(rng.normal(size=3) * .9)) @ a0 @ h0))
        else:
            q = [Matrix.Rotation(rng.uniform(0, 2.8), 3, Vector(rng.normal(size=3)).normalized()) for _ in range(2)]
            starts.append((q[0], q[0] @ q[1]))
    # départs construits : le poignet file vers l'arrière le long du flanc, la main pointe vers la queue
    d_arm0 = W - S_
    for ax in (.30, .50, .75, 1.1):
        for az in (-.10, .20, .60, 1.50, 3.0):
            for sens in (-1, 1):
                for tilt in (.0, .35):
                    ra = frame_q((ax, -1, az), (sens, 0, -tilt)) @ frame_q(d_arm0, w.N).transposed()
                    for hz in (-.45, -.15, .15):
                        for sens_h in (-1, 1):
                            starts.append((ra, frame_q((.05, -1, hz), (sens_h, 0, -tilt)) @ frame_q(d_hand0, w.N).transposed()))
    # départs « doigts vers la queue » : bras couché en arrière, premier doigt vers l'arrière, voile en toit le long du flanc
    dA = (w.pt(w.tips[0]) - W).normalized()
    cote = w.N.cross(dA).normalized()
    cote = cote if cote.dot(w.V) < 0 else -cote                       # du premier doigt vers le bord de fuite
    ref = Matrix((dA, cote, dA.cross(cote))).transposed()
    for az in (.10, .35, .70):
        for ax in (.20, .50, .90):
            for tilt in (0.0, .5):
                for sens in (-1, 1):
                    ra = frame_q((ax, -1, az), (sens * .3, .0, 1)) @ frame_q(d_arm0, w.N).transposed()
                    for hz in (-.20, .05, .30):
                        for phi in (.25, .65, 1.05, 1.45):
                            d = Vector((.10, -1, hz)).normalized()
                            c_ = Vector((math.cos(phi), 0, -math.sin(phi)))
                            c_ = (c_ - d * c_.dot(d)).normalized()
                            starts.append((ra, Matrix((d, c_, d.cross(c_))).transposed() @ ref.transposed()))
    rank = sorted(range(len(starts)), key=lambda i: cost(*starts[i], plein=False))[:affine * 5]
    rank = sorted(rank, key=lambda i: cost(*starts[i]))[:affine]
    if 0 not in rank:
        rank.append(0)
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
        print(f"[ranger] cout={c:.3f}", flush=True)
        if detail:
            F = {"arm": blender_to_angles(rotvec(Vector(x[:3])) @ ra0), "hand": blender_to_angles((rotvec(Vector(x[:3])) @ ra0).transposed() @ rotvec(Vector(x[3:])) @ rm0)}
            M = pose(hinges, F, "Adulte", 1)
            for g_, v in cloud.items():
                P = apply_(M[g_], v)
                zone = np.linalg.norm(P - A(*S_), axis=1) < SHOULDER * STAGES["Adulte"]["Wing"] * .9
                pen = {o: round(float(np.maximum(.02 - group_dist(o, M.get(o, Matrix.Identity(4)), P)[~zone], 0).max()), 3) for o in OBST}
                j = P[:, 0].argmax()
                print("[ranger]   ", g_, "xmax", np.round(P[j], 2), "y", np.round([P[:, 1].min(), P[:, 1].max()], 2), "z", np.round([P[:, 2].min(), P[:, 2].max()], 2), {k: v for k, v in pen.items() if v > 0}, flush=True)
        if c < best[0]:
            ra, rm = rotvec(Vector(x[:3])) @ ra0, rotvec(Vector(x[3:])) @ rm0
            best = (c, {"arm": blender_to_angles(ra), "hand": blender_to_angles(ra.transposed() @ rm)})
    fold_ = best[1]
    M = pose(hinges, fold_, "Adulte", 1)
    PA = np.concatenate([apply_(M[g], v) for g, v in area_pts.items()])
    print("[ranger] fold", {k: [round(a, 4) for a in v] for k, v in fold_.items()})
    print(f"[ranger] adulte : aire {cases(PA) / body_area:.2f} bas {PA[:, 2].min():.2f} x {PA[:, 0].max():.2f} y {PA[:, 1].min():.2f}..{PA[:, 1].max():.2f} haut {PA[:, 2].max():.2f}")
    return {k: [round(a, 4) for a in v] for k, v in fold_.items()}
