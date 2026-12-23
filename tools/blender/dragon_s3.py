# Dragon Haven : outils des dragons « S3 » (créatures cartoon à fort caractère).
# Complète dragon_s2.py : volumes gonflés fondus en une seule peau lisse (blob), taches de couleur
# moulées sur la peau (pad), pétales gonflés, cornes rondes, yeux à paupières lourdes, table de couleurs.
# Règle de style : peu de formes, grandes et rondes ; un seul élément signature par dragon ; les ombres
# sont suggérées par des pièces plus sombres ou plus claires de la même teinte, jamais par un effet.
from dragon_s2 import *
from dragon_s2 import PALETTE, PARTS


def V(*a):
    return Vector(a)


def ball(c, r, rot=(0, 0, 0), seg=20):
    o = ellipsoid("Ball", (0, 0, 0), r, seg, seg // 2 + 1)
    o.rotation_mode = "XYZ"
    o.rotation_euler = tuple(math.radians(a) for a in rot)
    o.location = c
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def limb(pts, radii, seg=16, n=14):
    """Membre rond et courbe : tube lissé fermé par deux boules (section elliptique possible : (rx, ry))."""
    rr = [(r, r) if not isinstance(r, tuple) else r for r in radii]
    P = [Vector(p) for p in pts]
    bm = bmesh.new()
    rings = []
    N = None
    for i in range(n + 1):
        t = i / n
        c = catmull(P, t)
        T = (catmull(P, min(1, t + .02)) - catmull(P, max(0, t - .02))).normalized()
        if N is None:
            N = (RIGHT - T * T.x) if abs(T.x) < .9 else (UP - T * T.z)
        N = (N - T * N.dot(T)).normalized()
        B = T.cross(N)
        a, b = catmull([r[0] for r in rr], t), catmull([r[1] for r in rr], t)
        rings.append(([c + (N * math.cos(2 * math.pi * j / seg) * a + B * math.sin(2 * math.pi * j / seg) * b)
                       for j in range(seg)], c, T, N, B, a, b))
    vs = [[bm.verts.new(p) for p in r[0]] for r in rings]
    for r0, r1 in zip(vs, vs[1:]):
        for j in range(seg):
            bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
    for (pts_, c, T, N_, B, a, b), v, s in ((rings[0], vs[0], -1), (rings[-1], vs[-1], 1)):
        prev = v
        for k in (1, 2):
            th = math.radians(30 * k)
            cur = [bm.verts.new(c + (p - c) * math.cos(th) + T * s * min(a, b) * math.sin(th)) for p in pts_]
            for j in range(seg):
                bm.faces.new((prev[j], prev[(j + 1) % seg], cur[(j + 1) % seg], cur[j]))
            prev = cur
        tip = bm.verts.new(c + T * s * min(a, b))
        for j in range(seg):
            bm.faces.new((prev[j], prev[(j + 1) % seg], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm("Limb", bm, False, 180)


def blob(objs, tris=1500, voxel=.02, smooth=8, symmetric=True):
    """Fond des volumes en une seule peau lisse : aucune couture, aucun cou pincé."""
    o = join("Blob", objs) if len(objs) > 1 else objs[0]
    m = o.modifiers.new("R", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    s = o.modifiers.new("S", "SMOOTH")
    s.factor, s.iterations = .5, smooth
    apply_modifiers(o)
    d = o.modifiers.new("D", "DECIMATE")
    d.ratio = min(1, tris / max(1, lp_tris(o)))
    d.use_symmetry, d.symmetry_axis = symmetric, "X"
    apply_modifiers(o)
    select_only(o)
    bpy.ops.object.shade_smooth()
    return o


def pad(surf, P, lift=.014, sink=.02, p=2.0, seg=28, flat_to=.8):
    """Tache de couleur moulée sur la peau, bord rond et net. P(x, y) donne un point proche de la
    surface pour (x, y) dans le disque unité ; p > 2 : contour plus carré."""
    bm = bmesh.new()
    ks = ((.40, 1), (flat_to, .97), (.94, .72), (1.0, .25), (1.012, -sink / lift))
    q, n = surf.snap(P(0, 0))
    top = bm.verts.new(q + n * lift)
    prev = None
    for k, h in ks:
        ring = []
        for j in range(seg):
            a = 2 * math.pi * j / seg
            x = math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)) * k
            y = math.copysign(abs(math.sin(a)) ** (2 / p), math.sin(a)) * k
            q, m = surf.snap(P(x, y))
            ring.append(bm.verts.new(q + m * lift * h))
        for j in range(seg):
            j2 = (j + 1) % seg
            bm.faces.new((top, ring[j], ring[j2]) if prev is None else (prev[j], ring[j], ring[j2], prev[j2]))
        prev = ring
    bm.normal_update()
    vote = sum(f.normal.dot(surf.snap(f.calc_center_median())[1]) for f in bm.faces)
    if vote < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return obj_from_bm("Pad", bm, False, 70)


def petal(base, d, n, length, width, thick, curl=0.0, side=0.0, seg=10, rings=8, cut=None, root=.45, fat=.42):
    """Pétale gonflé (rayon, plume, flamme) : base ronde, ventre plein à `fat`, pointe douce.
    curl courbe vers n, side courbe dans le plan. cut : fraction où commence une pointe d'une autre couleur
    (renvoie alors [plume, pointe], raccord net)."""
    d = Vector(d).normalized()
    n = (Vector(n) - d * Vector(n).dot(d)).normalized()
    b = d.cross(n)

    def C(t):
        return Vector(base) + d * length * t + n * curl * length * t * t + b * side * length * t * t

    def W(t):
        if t < fat:
            return root + (1 - root) * math.sin(math.pi / 2 * t / fat)
        return math.cos(math.pi / 2 * (t - fat) / (1 - fat)) ** .85
    out = []
    for t0, t1 in ([(0, 1)] if cut is None else [(0, cut), (cut, 1)]):
        bm, rs = bmesh.new(), []
        m = rings if cut is None else max(4, round(rings * (t1 - t0)) + 1)
        for i in range(m):
            x = i / (m - 1)
            t = min(.985, t0 + (t1 - t0) * (1 - (1 - x) ** 1.25 if t1 == 1 else x))
            T = (C(min(1, t + .02)) - C(max(0, t - .02))).normalized()
            nn = (n - T * n.dot(T)).normalized()
            bb = T.cross(nn)
            w = W(t)
            rs.append([bm.verts.new(C(t) + bb * math.cos(2 * math.pi * j / seg) * width / 2 * w
                                    + nn * math.sin(2 * math.pi * j / seg) * thick / 2 * w ** .8) for j in range(seg)])
        for r0, r1 in zip(rs, rs[1:]):
            for j in range(seg):
                bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
        for r, c in ((rs[0], C(t0 - .03 * (t0 == 0))), (rs[-1], C(t1))):
            v = bm.verts.new(c)
            for j in range(seg):
                bm.faces.new((r[j], r[(j + 1) % seg], v))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        out.append(obj_from_bm("Petal", bm, False, 80))
    return out[0] if cut is None else out


def front(surf, x, z, y=3.0):
    """Point de la surface vu de face en (x, z) : pour mouler un plastron sans pli."""
    hit = surf.bvh.ray_cast(V(x, y, z), V(0, -1, 0))[0]
    return hit if hit is not None else V(x, 0, z)


def above(surf, x, y, z=4.0):
    """Point de la surface vu de dessus en (x, y) : pour mouler une selle ou une calotte."""
    hit = surf.bvh.ray_cast(V(x, y, z), V(0, 0, -1))[0]
    return hit if hit is not None else V(x, y, .8)


def stripe(surf, axis, ang, nu=8, nv=18, lift=.013, sink=.02, up=1):
    """Bande de couleur le long du dos, moulée sur la peau par rayons partant de l'axe du corps :
    bord net partout. ang : demi-ouverture en degrés, constante ou une valeur par point d'axe."""
    A = [Vector(p) for p in axis]
    ang = ang if isinstance(ang, (list, tuple)) else [ang] * len(A)
    bm = bmesh.new()

    def at(u, v, l):
        t = (v + 1) / 2
        c = catmull(A, t)
        T = (catmull(A, min(1, t + .02)) - catmull(A, max(0, t - .02))).normalized()
        D = T.cross(RIGHT) * up
        D = D if (D.z > 0 or (abs(D.z) < .3 and D.y < 0)) else -D
        a = math.radians(catmull(ang, t)) * u * max(.12, (1 - abs(v) ** 4) ** .5)
        d = D * math.cos(a) + RIGHT * math.sin(a)
        q, n, _, _ = surf.bvh.ray_cast(c + d * 1.2, -d)
        return (q if q is not None else c + d * .1) + (n if q is not None else d) * l

    def lf(u, v):
        return lift * (1 if max(abs(u), abs(v)) < .9 else .45)
    g = [[bm.verts.new(at(2 * i / nu - 1, 2 * j / nv - 1, lf(2 * i / nu - 1, 2 * j / nv - 1))) for j in range(nv + 1)] for i in range(nu + 1)]
    fs = [bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1])) for i in range(nu) for j in range(nv)]
    rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    low = [bm.verts.new(at(2 * i / nu - 1, 2 * j / nv - 1, -sink)) for i, j in rim]
    for k in range(len(rim)):
        (i, j), (i2, j2) = rim[k], rim[(k + 1) % len(rim)]
        fs.append(bm.faces.new((g[i][j], low[k], low[(k + 1) % len(rim)], g[i2][j2])))
    bm.normal_update()
    if sum(f.normal.dot(surf.snap(f.calc_center_median())[1]) for f in fs[:nu * nv]) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return obj_from_bm("Stripe", bm, False, 70)


def horn3(pts, r0, cut=None, seg=14, n=16, power=.7, flat=1.0):
    """Corne ronde et épaisse, à pointe douce. cut : fraction(s) où la couleur change (raccord net).
    Renvoie la liste des tronçons, de la base à la pointe."""
    P = [Vector(p) for p in pts]
    out = []
    cuts = [] if cut is None else (list(cut) if isinstance(cut, (list, tuple)) else [cut])
    for t0, t1 in zip([0] + cuts, cuts + [1]):
        bm = bmesh.new()
        N, rs = None, []
        m = max(5, round(n * (t1 - t0)))
        for i in range(m + 1):
            t = t0 + (t1 - t0) * i / m
            T = (catmull(P, min(1, t + .02)) - catmull(P, max(0, t - .02))).normalized()
            N = Vector(N or RIGHT)
            N = (N - T * N.dot(T))
            N = N.normalized() if N.length > .2 else (UP - T * T.z).normalized()
            B = T.cross(N)
            r = r0 * max(.0, 1 - t ** 1.15) ** power + .004
            rs.append([bm.verts.new(catmull(P, t) + (N * math.cos(2 * math.pi * j / seg) + B * flat * math.sin(2 * math.pi * j / seg)) * r)
                       for j in range(seg)])
        for r0_, r1 in zip(rs, rs[1:]):
            for j in range(seg):
                bm.faces.new((r0_[j], r0_[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
        for r in (rs[0], rs[-1]):
            v = bm.verts.new(sum((x.co for x in r), Vector()) / seg)
            for j in range(seg):
                bm.faces.new((r[j], r[(j + 1) % seg], v))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        out.append(obj_from_bm("Horn", bm, False, 60))
    return out


def eyes3(c, n, r, look=(0, 0), upper=.42, lower=.16, tilt=0.0, iris=.62, pupil=.34, lid="Skin", height=1.1, sq=.8):
    """Grands yeux de personnage : blanc, iris, pupille, deux reflets, paupières épaisses.
    upper / lower : part de l'œil couverte ; tilt en degrés : positif = regard dur, négatif = regard doux."""
    c, n = Vector(c), Vector(n).normalized()
    f = (UP - n * n.z).normalized()
    s = f.cross(n)
    if s.x > 0:               # x local positif = vers le nez
        s = -s
    A = (s * r, f * r * height, n * r * sq)

    def at(x, y, z, k=1.0):
        return c + (A[0] * x + A[1] * y + A[2] * z) * k

    def cap(px, py, ang, k, seg, rings=3, ay=None):
        bm = bmesh.new()
        w = Vector((px, py, math.sqrt(max(.05, 1 - px * px - py * py))))
        e1 = (Vector((1, 0, 0)) - w * w.x).normalized()
        e2 = w.cross(e1)
        top, prev = bm.verts.new(at(*w, k)), None
        for i in range(1, rings + 2):
            t = min(i, rings) / rings
            ring = []
            for j in range(seg):
                a = 2 * math.pi * j / seg
                off = e1 * math.cos(a) * math.tan(ang * t) + e2 * math.sin(a) * math.tan((ay or ang) * t)
                ring.append(bm.verts.new(at(*(w + off).normalized(), k if i <= rings else .97)))
            for j in range(seg):
                j2 = (j + 1) % seg
                bm.faces.new((top, ring[j], ring[j2]) if prev is None else (prev[j], ring[j], ring[j2], prev[j2]))
            prev = ring
        bm.normal_update()
        if sum(g.normal.dot(n) for g in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return obj_from_bm("Cap", bm, False, 60)

    def lid_shell(cover, sgn, tl):
        bm = bmesh.new()
        q = Matrix.Rotation(math.radians(-tl), 3, "Z")
        rings, seg = [], 18
        end = cover * 180
        for th, k in ((6, 1.13), (end * .3, 1.13), (end * .6, 1.135), (end * .85, 1.15), (end * .97, 1.14), (end + 2, 1.08), (end + 1, .97)):
            t = math.radians(th)
            rings.append([bm.verts.new(at(*(q @ Vector((math.sin(t) * math.cos(2 * math.pi * j / seg), sgn * math.cos(t),
                                                        math.sin(t) * math.sin(2 * math.pi * j / seg)))), k)) for j in range(seg)])
        for r0, r1 in zip(rings, rings[1:]):
            for j in range(seg):
                bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return obj_from_bm("Lid", bm, False, 70)
    b = ellipsoid("White", (0, 0, 0), (1, 1, 1), 18, 10)
    for v in b.data.vertices:
        v.co = at(*v.co)
    if A[0].cross(A[1]).dot(A[2]) < 0:
        b.data.flip_normals()
    sym("Head_White", b)
    lx, ly = look
    sym("Head_Eye", cap(lx, ly, iris, 1.012, 22))
    sym("Head_Pupil", cap(lx, ly, pupil, 1.028, 18, 2, pupil * 1.2))
    sym("Head_Shine", cap(lx - .20, ly + .26, .17, 1.045, 12, 2))
    sym("Head_Shine", cap(lx + .20, ly - .20, .08, 1.045, 8, 1))
    if upper:
        sym("Head_" + lid, lid_shell(upper, 1, tilt))
    if lower:
        sym("Head_" + lid, lid_shell(lower, -1, 0))


def save_colors(stem, out, species, mats):
    """<nom>_colors.json : tout ce qu'il faut pour habiller un FBX importé gris et à la mauvaise échelle.
    pieces : couleur sRGB, matériau et taille attendue en studs de chaque MeshPart."""
    def srgb(c):
        return round(255 * (12.92 * c if c <= .0031308 else 1.055 * c ** (1 / 2.4) - .055))
    rig = json.load(open(os.path.join(out, stem + "_rig.json"), encoding="utf-8"))
    B = rig["bounds"]
    lo = [min(b["min"][k] for b in B.values()) for k in range(3)]
    hi = [max(b["max"][k] for b in B.values()) for k in range(3)]
    col = {m: {"color": [srgb(c) for c in PALETTE[m].diffuse_color[:3]], "material": mats.get(m, "SmoothPlastic")} for m in PALETTE}
    size = lambda b: [round(3 * (b["max"][k] - b["min"][k]), 4) for k in (0, 2, 1)]
    data = {"species": species, "studsPerUnit": 3, "primaryPart": "Body_Skin",
            "modelSizeStuds": [round(3 * (hi[k] - lo[k]), 4) for k in (0, 2, 1)],
            "note": "Couleurs en sRGB 0-255 (Color3.fromRGB). Tailles en studs, ordre Roblox X, Y, Z, modele bebe avant "
                    "DragonBuilder. Echelle = taille attendue / taille importee. Articulations : voir _rig.json.",
            "materials": col,
            "pieces": {n: {**col[n.split("_", 1)[1]], "size": size(b)} for n, b in sorted(B.items())}}
    json.dump(data, open(os.path.join(out, stem + "_colors.json"), "w", encoding="utf-8"), indent=1)


HERO = ((2.05, 3.25, .80), 32)      # trois quarts dramatique : caméra basse et proche


def fit(loc, pts, fill=.90):
    """Cadrage automatique, image carrée : point visé et focale pour que le modèle remplisse l'image depuis loc."""
    loc, tgt = Vector(loc), sum(pts, Vector()) / len(pts)
    for _ in range(6):
        q = (tgt - loc).to_track_quat("-Z", "Y")
        L = [q.inverted() @ (p - loc) for p in pts]
        X, Y = [p.x / -p.z for p in L], [p.y / -p.z for p in L]
        half = max(max(X) - min(X), max(Y) - min(Y)) / 2
        tgt = loc + (q @ Vector(((max(X) + min(X)) / 2, (max(Y) + min(Y)) / 2, -1))) * (tgt - loc).length
    return tgt, 18 * fill / half


def finish_s3(stem, species, parts, out, rig, mats, target):
    for m in PALETTE.values():      # rendu plat : pas de reflet que Roblox n'aurait pas
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .65
    check(parts, rig, stem)
    export(stem, parts, out, rig)
    write_palette(stem, out, mats)
    save_colors(stem, out, species, mats)
    pts = [o.matrix_world @ v.co for o in (parts.values() if hasattr(parts, "values") else parts) for v in o.data.vertices]
    fast = os.environ.get("S2_FAST")
    cam = studio(480 if fast else 800, 10 if fast else 32)
    views = [("preview", HERO[0], 0), ("side", (6.4, -.2, 1.35), 60), ("back", (-3.5, -4.9, 3.0), 60)]
    if fast:
        views += [("front", (0, 6, 1.3), 70), ("face", (.95, 3.0, 1.5), 60), ("three", (3.3, 4.3, 2.0), 60)]
    for name, loc, lens in views:
        cam.data.lens = lens
        tgt = Vector(rig["Head"]) + V(0, .25, .15) if name == "face" else target
        if name == "preview":
            tgt, cam.data.lens = fit(loc, pts)
        shoot(cam, loc, tgt, os.path.join(out, f"{stem}_{name}.png"))
