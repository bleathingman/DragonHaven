# Dragon Haven : outils des dragons « S7 » (finition lisse et brillante).
# Nouvelle recette : chaque volume est une fonction de distance (SDF) calculée avec numpy. Les volumes se fondent
# par des congés exacts, les matières se partagent une seule peau avec un joint net et régulier (split), le maillage
# est tiré de la fonction puis réduit, et les normales viennent de la fonction elle-même : l'ombrage reste doux
# même avec peu de triangles. Les dégradés peints sont des couleurs de sommets, en multiplicateur (blanc = couleur
# de la pièce inchangée) : sans elles, le dragon reste correct en aplat.
# S7_FAST=1 : maillage grossier de travail.
import numpy as np
from dragon_s4 import *
from dragon_s4 import PALETTE

FAST = bool(os.environ.get("S7_FAST"))
A = lambda *p: np.array(p, np.float32)


# ---------------------------------------------------------------- fonctions de distance
class S:
    """Solide : f(P) donne la distance signée (négative dedans) des points P (N, 3) ; lo, hi : boîte englobante."""

    def __init__(s, f, lo, hi):
        s.f, s.lo, s.hi = f, np.asarray(lo, np.float32), np.asarray(hi, np.float32)

    def __call__(s, P):
        return s.f(P)

    def grad(s, P, h=.003):
        g = np.stack([s(P + e) - s(P - e) for e in np.eye(3, dtype=np.float32) * h], 1)
        return g / (2 * h)


def rotm(rot):
    M = Matrix.Identity(3)
    for ax, a in zip("XYZ", rot):
        M = Matrix.Rotation(math.radians(a), 3, ax) @ M
    return np.array(M, np.float32)


def ell(c, r, rot=(0, 0, 0)):
    """Ellipsoïde de centre c, demi-axes r, tourné de rot (degrés, X puis Y puis Z)."""
    c, r = A(*c), A(*((r,) * 3 if np.isscalar(r) else r))
    R = rotm(rot)

    def f(P):
        q = (P - c) @ R
        k0 = np.sqrt(((q / r) ** 2).sum(1)) + 1e-9
        k1 = np.sqrt(((q / r ** 2) ** 2).sum(1)) + 1e-9
        return k0 * (k0 - 1) / k1
    m = np.sqrt(((R * r) ** 2).sum(1))
    return S(f, c - m, c + m)


def cat(vals, t):
    """Catmull-Rom sur un tableau (n, d) pour un tableau de t (0..1)."""
    v = np.asarray(vals, float)
    v = v[:, None] if v.ndim == 1 else v
    n = len(v) - 1
    v = np.vstack([2 * v[0] - v[1], v, 2 * v[-1] - v[-2]])
    x = np.clip(np.asarray(t, float), 0, 1) * n
    i = np.minimum(x.astype(int), n - 1)
    f = (x - i)[:, None]
    p0, p1, p2, p3 = v[i], v[i + 1], v[i + 2], v[i + 3]
    return .5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)


class Chain(S):
    """Tube courbe à rayon variable. flat=(axe, k) : aplati, l'épaisseur le long de l'axe vaut k fois le rayon.
    param(P) donne la position (0..1) le long de la courbe."""

    def __init__(s, pts, radii, flat=None, n=None):
        n = n or max(8, 7 * (len(pts) - 1))
        t = np.linspace(0, 1, n + 1)
        C = cat(np.array([list(p) for p in pts], float), t)
        R = np.maximum(cat(radii, t)[:, 0], .0015 if flat is None else .007)
        s.C, s.R, s.t = C.astype(np.float32), R.astype(np.float32), t.astype(np.float32)
        s.flat = None if flat is None else (A(*Vector(flat[0]).normalized()), float(flat[1]))
        super().__init__(lambda P: s.near(P)[0], (C - R[:, None]).min(0), (C + R[:, None]).max(0))

    def near(s, P):
        best, bt = np.full(len(P), 1e9, np.float32), np.zeros(len(P), np.float32)
        for i in range(len(s.C) - 1):
            a, ab = s.C[i], s.C[i + 1] - s.C[i]
            q = P - a
            k = np.clip((q @ ab) / float(ab @ ab), 0, 1)
            q = q - k[:, None] * ab
            r = s.R[i] + k * (s.R[i + 1] - s.R[i])
            if s.flat:
                m, z = s.flat
                z = np.clip(.0105 / np.maximum(r, .0105), z, 1)       # jamais plus fin que le maillage
                w = q @ m
                e = np.maximum((q * q).sum(1) - w * w, 0)
                l = np.sqrt(e + (w / z) ** 2) + 1e-9
                d = (l - r) * l / (np.sqrt(e + (w / z ** 2) ** 2) + 1e-9)
            else:
                d = np.sqrt((q * q).sum(1)) - r
            u = d < best
            best[u], bt[u] = d[u], (s.t[i] + k * (s.t[i + 1] - s.t[i]))[u]
        return best, bt

    def param(s, P):
        return s.near(P)[1]


def box(ss):
    return np.min([s.lo for s in ss], 0), np.max([s.hi for s in ss], 0)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def smax(a, b, k):
    return -smin(-a, -b, k)


def uni(k, *ss):
    """Réunion avec congé de taille k."""
    def f(P):
        d = ss[0](P)
        for s in ss[1:]:
            d = smin(d, s(P), k)
        return d
    lo, hi = box(ss)
    return S(f, lo - k * .3, hi + k * .3)


def cut(a, b, k=.01):
    """a moins b, arête arrondie de k."""
    return S(lambda P: smax(a(P), -b(P), k), a.lo, a.hi)


def both_in(a, b, k=.01):
    return S(lambda P: smax(a(P), b(P), k), np.maximum(a.lo, b.lo) if b.lo is not None else a.lo, np.minimum(a.hi, b.hi))


def grow(s, d):
    """Peau décollée de d (nombre ou fonction de P)."""
    g = d if callable(d) else (lambda P: d)
    m = .05 if callable(d) else max(d, 0)
    return S(lambda P: s(P) - g(P), s.lo - m, s.hi + m)


def fold(s):
    """Volume et son miroir (x -> -x)."""
    lo, hi = s.lo.copy(), s.hi.copy()
    m = max(abs(lo[0]), abs(hi[0]))
    lo[0], hi[0] = -m, m
    return S(lambda P: s(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1)), lo, hi)


BIG = A(9, 9, 9)


def half(p, n):
    """Demi-espace : dedans du côté opposé à n."""
    p, n = A(*p), A(*Vector(n).normalized())
    return S(lambda P: (P - p) @ n, -BIG, BIG)


def split(s, region, e=.012, lift=0.0):
    """Partage une peau en deux matières : (dans region, hors de region), avec un joint net et arrondi."""
    a = S(lambda P: smax(s(P) - lift, region(P), e), np.maximum(s.lo - abs(lift), region.lo - .01), np.minimum(s.hi + abs(lift), region.hi + .01))
    return a, S(lambda P: smax(s(P), -region(P), e), s.lo, s.hi)


# ---------------------------------------------------------------- maillage
class Geo:
    """Maillage : sommets V, triangles T, normales N."""

    def __init__(g, V_, T, N, P=None):
        g.V, g.T, g.N = V_, T, N
        g.P = V_ if P is None else P      # points où lire la peinture et les ombres

    def flip(g):
        k = np.array([-1, 1, 1])
        return Geo(g.V * k, g.T[:, ::-1], g.N * k, g.P * k)


def sample(s, lo, vox, dim, L=1.35):
    """Grille de distances : calcul grossier partout, fin seulement près de la surface."""
    q = 4
    cd = [int(math.ceil((d - 1) / q)) + 1 for d in dim]
    ax = [lo[i] + np.arange(cd[i]) * vox[i] * q for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3).astype(np.float32)
    c = chunks(s, G).reshape(cd)
    band = L * q * float(np.linalg.norm(vox))
    near = np.abs(c) < band
    cell = np.zeros([d - 1 for d in cd], bool)
    for i in (0, 1):
        for j in (0, 1):
            for k in (0, 1):
                cell |= near[i:cd[0] - 1 + i, j:cd[1] - 1 + j, k:cd[2] - 1 + k]
    out = np.repeat(np.repeat(np.repeat(c, q, 0), q, 1), q, 2)[:dim[0], :dim[1], :dim[2]].copy()
    m = np.repeat(np.repeat(np.repeat(cell, q, 0), q, 1), q, 2)
    mask = np.zeros(out.shape, bool)
    for i in (0, 1):
        for j in (0, 1):
            for k in (0, 1):
                a = m[:dim[0] - i, :dim[1] - j, :dim[2] - k]
                mask[i:i + a.shape[0], j:j + a.shape[1], k:k + a.shape[2]] |= a
    I = np.argwhere(mask)
    out[mask] = chunks(s, (lo + I * vox).astype(np.float32))
    return out


def chunks(s, P, n=400000):
    return np.concatenate([s(P[i:i + n]) for i in range(0, len(P), n)]) if len(P) else np.zeros(0, np.float32)


def nets(d, lo, vox):
    """« Surface nets » : un sommet par cellule traversée, un carré par arête traversée."""
    n = d < 0
    X, Y, Z = d.shape
    acc, cnt = {}, None
    cnt = np.zeros((X - 1, Y - 1, Z - 1), np.int16)
    pos = np.zeros((X - 1, Y - 1, Z - 1, 3), np.float32)
    corner = lambda a, i, j, k: a[i:X - 1 + i, j:Y - 1 + j, k:Z - 1 + k]
    for ax in range(3):
        for u in (0, 1):
            for v in (0, 1):
                o = [0, 0, 0]
                o[(ax + 1) % 3], o[(ax + 2) % 3] = u, v
                e = list(o)
                e[ax] = 1
                a, b = corner(d, *o), corner(d, *e)
                x = corner(n, *o) != corner(n, *e)
                t = a[x] / (a[x] - b[x])
                p = np.tile(np.array(o, np.float32), (len(t), 1))
                p[:, ax] = t
                pos[x] += p
                cnt[x] += 1
    act = cnt > 0
    idx = np.full(act.shape, -1, np.int64)
    idx[act] = np.arange(act.sum())
    V_ = (np.argwhere(act) + pos[act] / cnt[act][:, None]) * vox + lo
    F = []
    for ax in range(3):
        b, c = (ax + 1) % 3, (ax + 2) % 3
        sl = [slice(1, -1)] * 3
        sl[ax] = slice(0, None)
        s0, s1 = [slice(None)] * 3, [slice(None)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        x = n[tuple(s0)] != n[tuple(s1)]
        I = np.argwhere(x)
        I = I[(I[:, b] > 0) & (I[:, c] > 0) & (I[:, b] < d.shape[b] - 1) & (I[:, c] < d.shape[c] - 1)]
        inside = n[tuple(I.T)]
        q = []
        for u, v in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            J = I.copy()
            J[:, b] += u
            J[:, c] += v
            q.append(idx[tuple(J.T)])
        q = np.stack(q, 1)
        q[~inside] = q[~inside][:, ::-1]
        F.append(q)
    return V_, np.concatenate(F)


def to_mesh(V_, F):
    me = bpy.data.meshes.new("G")
    me.vertices.add(len(V_))
    me.vertices.foreach_set("co", np.asarray(V_, np.float32).ravel())
    k = F.shape[1]
    me.loops.add(F.size)
    me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel())
    me.polygons.add(len(F))
    me.polygons.foreach_set("loop_start", np.arange(0, F.size, k, dtype=np.int32))
    me.update(calc_edges=True)
    return me


def geo(s, tris, vox=.012, hide=None, sym_x=False, skin=None):
    """Maille un solide : environ tris triangles. hide(P) vrai : zone cachée, retirée. sym_x : grille centrée sur l'axe.
    skin : ensemble fondu dont on reprend les normales près de sa surface (raccord invisible entre deux pièces)."""
    vox = np.array((vox,) * 3 if np.isscalar(vox) else vox, float) * (1.5 if FAST else 1)
    lo = np.asarray(s.lo, float) - vox * 2.6
    dim = (np.ceil((np.asarray(s.hi, float) + vox * 2.6 - lo) / vox)).astype(int) + 1
    if sym_x:
        lo[0] = -(dim[0] - 1) / 2 * vox[0]
    V_, F = nets(sample(s, lo, vox, dim), lo, vox)
    if not len(F):
        raise ValueError("volume vide")
    V_ = project(s, V_, 2)
    if hide is not None:
        bad = hide(V_.astype(np.float32))
        F = F[~bad[F].all(1)]
    me = to_mesh(V_, F)
    o = bpy.data.objects.new("G", me)
    bpy.context.collection.objects.link(o)
    n0 = 2 * len(F)
    if tris < n0:
        m = o.modifiers.new("T", "TRIANGULATE")
        d = o.modifiers.new("D", "DECIMATE")
        d.ratio = tris / n0
    else:
        o.modifiers.new("T", "TRIANGULATE")
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg).to_mesh()
    V2 = np.zeros(len(ev.vertices) * 3, np.float32)
    ev.vertices.foreach_get("co", V2)
    V2 = V2.reshape(-1, 3)
    T = np.zeros(len(ev.loops), np.int32)
    ev.loops.foreach_get("vertex_index", T)
    T = T.reshape(-1, 3)
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)
    used = np.unique(T)
    re = np.full(len(V2), -1)
    re[used] = np.arange(len(used))
    V2, T = V2[used], re[T]
    V2 = project(s, V2, 2, .006)
    T = main_parts(V2, repair(V2, T))
    ar = np.linalg.norm(np.cross(V2[T[:, 1]] - V2[T[:, 0]], V2[T[:, 2]] - V2[T[:, 0]]), axis=1) / 2
    T = T[ar > 1e-8]
    P = V2.astype(np.float32)
    N = unit(s.grad(P))
    w, Q = np.zeros(len(P)), P
    if skin is not None:
        M_ = unit(skin.grad(P))
        sk = skin(P)
        w = (1 - step(-sk, .055, .10)) * (sk < .05) * step((N * M_).sum(1), -.6, -.2)
        N = unit(mix_v(N, M_, w))
        # parois du raccord : teinte et ombre lues sur la peau fondue, sinon des éclats sombres apparaissent
        Q = np.where((w > .5)[:, None], project(skin, P, 3, .10), P)
    # un triangle rebouché ou retourné reprend le sens de la peau
    fn = np.cross(V2[T[:, 1]] - V2[T[:, 0]], V2[T[:, 2]] - V2[T[:, 0]])
    inv = (unit(fn) * N[T].mean(1)).sum(1) < -.5
    T[inv] = T[inv][:, ::-1]
    # garde-fou : une normale qui contredit ses faces (pli très fin) est remplacée par la moyenne des faces
    fn = np.cross(V2[T[:, 1]] - V2[T[:, 0]], V2[T[:, 2]] - V2[T[:, 0]])
    M2 = np.zeros_like(N)
    for z in range(3):
        np.add.at(M2, T[:, z], fn)
    M2 = unit(M2)
    bad = ((N * M2).sum(1) < .10) & (w < .5)
    N[bad] = M2[bad]
    return Geo(V2, T, N, Q)


def repair(V_, T):
    """La réduction de maillage laisse parfois un trou d'un ou deux triangles sur l'axe : on le referme."""
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in V_.tolist()]
    for t in T.tolist():
        if len(set(t)) == 3:
            try:
                bm.faces.new([vs[i] for i in t])
            except ValueError:
                pass          # triangle en double
    bm.verts.index_update()
    r = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=7)["faces"]
    if r:
        bmesh.ops.triangulate(bm, faces=r)
    out = np.array([[v.index for v in f.verts] for f in bm.faces], np.int64)
    bm.free()
    return out


def main_parts(V_, T, small=.03):
    """Retire les miettes détachées (moins de 3 % de l'aire du plus gros morceau), fréquentes aux pointes très fines."""
    g = np.arange(len(V_))
    while True:
        h = g.copy()
        m = g[T].min(1)
        for z in range(3):
            np.minimum.at(h, T[:, z], m)
        h = h[h]
        if (h == g).all():
            break
        g = h
    ar = np.linalg.norm(np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]), axis=1)
    tot = np.bincount(g[T[:, 0]], ar, len(V_))
    return T[tot[g[T[:, 0]]] > small * tot.max()]


def narine(part, surf, c, r, rot=(0, 0, -25), tris=90):
    """Narines : deux pastilles ovales au bord net, posées à fleur de peau."""
    p = tuple(hug(surf, [c])[0])
    twin(part, geo(S(lambda P: smax(np.abs(surf(P)) - .005, ell(p, r, rot)(P), .004), A(*p) - max(r) * 1.3, A(*p) + max(r) * 1.3), tris, .0055, lambda P: surf(P) < -.001))


def unit(g):
    return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)


def mix_v(a, b, t):
    return a * (1 - t[:, None]) + b * t[:, None]


def project(s, V_, n=2, cap=.02):
    P = V_.astype(np.float32)
    for _ in range(n):
        g = s.grad(P)
        d = s(P)[:, None] * g / ((g * g).sum(1, keepdims=True) + 1e-6)
        l = np.linalg.norm(d, axis=1, keepdims=True)
        P = (P - d * np.minimum(1, cap / (l + 1e-9))).astype(np.float32)
    return P


# ---------------------------------------------------------------- pièces, peinture, assemblage
PIECES = {}      # nom -> liste de (Geo, peinture)
SOLIDS = []      # gros volumes : servent à calculer les ombres douces


def put(part, g, paint=None):
    PIECES.setdefault(part, []).append((g, paint))


def pair(group, mat, g, paint=None):
    """Membre pair, construit à droite : <group>R_<mat> et son miroir."""
    put(f"{group}R_{mat}", g, paint)
    put(f"{group}L_{mat}", g.flip(), paint)


def twin(part, g, paint=None):
    """Détail pair d'une pièce centrale."""
    put(part, g, paint)
    put(part, g.flip(), paint)


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return np.asarray(a, float) * (1 - t[:, None]) + np.asarray(b, float) * t[:, None]


W1 = np.ones(3)


def shade_at(P, N):
    """Ombre douce des creux (0 = creux profond, 1 = à l'air libre)."""
    lo, hi = box(SOLIDS)
    occ = np.zeros(len(P))
    d0 = np.clip(np.min([s(P.astype(np.float32)) for s in SOLIDS], 0), -.06, 0)
    for h, w in ((.03, .25), (.07, .3), (.14, .3), (.24, .25)):
        Q = (P + N * h).astype(np.float32)
        d = np.min([s(Q) for s in SOLIDS], 0) - d0
        occ += w * np.clip((h - d) / h, 0, 1.4)
    return np.clip(1 - occ * 1.15 + .16, 0, 1)


def assemble(dark=(.42, .30, .38)):
    """Crée les objets : normales exactes, couleurs de sommets « Col » (ombres douces + peinture de chaque pièce)."""
    objs = []
    for name, lst in PIECES.items():
        V_, T, N, C, k = [], [], [], [], 0
        for g, paint in lst:
            P = g.P.astype(np.float32)
            ao = shade_at(P, g.N) if SOLIDS else np.ones(len(P))
            c = mix(dark, W1, ao)
            if paint:
                c = c * paint(P, g.N)
            V_.append(g.V), T.append(g.T + k), N.append(g.N), C.append(c)
            k += len(g.V)
        V_, T, N, C = (np.concatenate(x) for x in (V_, T, N, C))
        me = to_mesh(V_, T)
        me.name = name
        me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
        ca = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        rgba = np.ones((T.size, 4), np.float32)
        rgba[:, :3] = np.clip(C, 0, 1)[T.ravel()]
        ca.data.foreach_set("color", rgba.ravel())
        me.normals_split_custom_set_from_vertices([tuple(n) for n in N])
        me.materials.append(PALETTE[name.split("_", 1)[1]])
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        objs.append(o)
    return objs


def paint_materials(on=True, rough=.42):
    """Aperçu : couleur de la pièce fois couleur de sommet (on=False : aplat, comme si Roblox les ignorait)."""
    for m in [m for m in bpy.data.materials if m.use_nodes and "Principled BSDF" in m.node_tree.nodes]:
        paint_material(m, on, rough)


def paint_material(m, on=True, rough=.42):
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    if "base" not in m:
        m["base"] = list(b.inputs["Base Color"].default_value)
    base = tuple(m["base"])
    for l in list(b.inputs["Base Color"].links):
        nt.links.remove(l)
    b.inputs["Base Color"].default_value = base
    b.inputs["Roughness"].default_value = rough
    if on:
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        x = nt.nodes.new("ShaderNodeMix")
        x.data_type, x.blend_type = "RGBA", "MULTIPLY"
        x.inputs["Factor"].default_value = 1
        x.inputs["A"].default_value = base
        nt.links.new(a.outputs["Color"], x.inputs["B"])
        nt.links.new(x.outputs["Result"], b.inputs["Base Color"])


# ---------------------------------------------------------------- articulations sans raccord
def joints(core, limbs, k=.09, m=.034, e=.007, sink=.003):
    """Fond les membres dans le corps, puis les sépare : au repos la peau est continue, et chaque morceau garde
    dessous sa propre forme pleine, pour ne rien ouvrir quand il tourne.
    limbs : nom -> solide (déjà en paire avec fold si besoin). Renvoie (corps, {nom: morceau}, ensemble fondu)."""
    ks = k if isinstance(k, dict) else {n: k for n in limbs}

    def blend(P, c):
        d = c
        for n, s in limbs.items():
            d = smin(d, s(P), ks[n])
        return d

    def fbody(P):
        c = core(P)
        U = blend(P, c)
        g = np.min([s(P) for s in limbs.values()], 0) - c
        return np.minimum(smax(U + sink * step(-g, -.10, -.02), -g - m, e), c + sink)

    def fl(s, n):
        def f(P):
            c, l = core(P), s(P)
            U = smin(c, l, ks[n])
            return np.minimum(smax(U, l - c - m, e), l + sink)
        return f
    pad_ = max(ks.values()) * .3
    lo, hi = box([core])
    body = S(fbody, lo - pad_, hi + pad_)
    lo, hi = box([core, *limbs.values()])
    return body, {n: S(fl(s, n), s.lo - pad_, s.hi + pad_) for n, s in limbs.items()}, S(lambda P: blend(P, core(P)), lo - pad_, hi + pad_)


def deep(s, d=.05):
    """Test « enfoncé de plus de d dans s », pour retirer les faces cachées."""
    return lambda P: s(P) < -d


def right(s):
    """Moitié droite d'un volume pair (x > 0 dans la boîte)."""
    lo = s.lo.copy()
    lo[0] = max(lo[0], -.02)
    return S(s.f, lo, s.hi)


def plastron(body, region, o, a0, a1, count, amp=.022, lo=.004, nu=12, xmax=.42, far=1.0):
    """Ventre en écailles imbriquées, sur une grille alignée sur les écailles : lignes parfaitement nettes.
    Chaque rangée part du point o (y, z) dans le plan du profil, à l'angle a (0 = avant, 90 = bas)."""
    prof = ((0.0, 0.0), (.45, .55), (.92, 1.0), (1.0, .86))      # hauteur le long d'une écaille
    V_, T, N = [], [], []

    def hit(x, a):
        """Point de la peau sur la rangée d'angle a, pour les abscisses x."""
        d = A(0, math.cos(a), -math.sin(a))
        P0 = np.stack([x, np.full_like(x, o[0]), np.full_like(x, o[1])], 1).astype(np.float32)
        t = np.full(len(x), far, np.float32)
        for _ in range(60):
            t -= np.clip(body(P0 + d * t[:, None]), -.02, .08) * .8
            t = np.maximum(t, 0)
        return P0 + d * t[:, None]
    xs = np.linspace(0, xmax, 120).astype(np.float32)

    def width(a):
        P = hit(xs, a)
        out_ = np.where((region(P) > .004) | (np.abs(body(P)) > .006))[0]
        return float(xs[out_[0]]) if len(out_) else xmax
    us = np.concatenate([[-1.0, -1.0, -.965], np.linspace(-.90, .90, nu - 1), [.965, 1.0, 1.0]])
    hk = np.concatenate([[-1, .10, .80], np.ones(nu - 1), [.80, .10, -1]])
    A_ = np.linspace(a0, a1, 40)
    Wd = np.array([width(math.radians(a)) for a in A_])
    Wd = np.convolve(np.pad(Wd, 2, mode="edge"), np.array([1, 2, 3, 2, 1]) / 9, "valid")
    k = 0
    for c in range(count):
        rows, sizes = [], []
        for f, h in prof:
            a = a0 + (a1 - a0) * (c + f) / count
            w = float(np.interp(a, A_, Wd))
            if w < .008:
                continue
            P = hit((us * w).astype(np.float32), math.radians(a))
            n = unit(body.grad(P))
            fin = 1 - step(np.array([(c + f) / count]), .66, 1.0)[0]      # le relief s'éteint sous le ventre
            l = np.where(hk < 0, -.022, (lo + amp * h) * hk * fin - .006 * (1 - fin))
            rows.append(P + n * l[:, None])
            sizes.append(n)
        if len(rows) < 2:
            continue
        # contremarche : du bord de l'écaille jusque sous la suivante
        a = math.radians(a0 + (a1 - a0) * (c + 1.0) / count)
        w = float(np.interp(math.degrees(a), A_, Wd))
        P = hit((us * w).astype(np.float32), a)
        rows.append(P - unit(body.grad(P)) * .012)
        R = np.array(rows)
        m, q = R.shape[0], R.shape[1]
        g = lambda i, j: i * q + j
        F = []
        for i in range(m - 1):
            for j in range(q - 1):
                F += [(g(i, j), g(i, j + 1), g(i + 1, j + 1)), (g(i, j), g(i + 1, j + 1), g(i + 1, j))]
        F, VV = np.array(F), R.reshape(-1, 3)
        fn = np.cross(VV[F[:, 1]] - VV[F[:, 0]], VV[F[:, 2]] - VV[F[:, 0]])
        ref = np.repeat(np.array(sizes)[:1], 1, 0).reshape(-1, 3)
        if (fn * np.tile(ref.mean(0), (len(fn), 1))).sum() < 0:
            F, fn = F[:, ::-1], -fn
        ok = np.linalg.norm(fn, axis=1) > 1e-8
        F, fn = F[ok], fn[ok]
        NN = np.zeros_like(VV)
        for z in range(3):
            np.add.at(NN, F[:, z], fn)
        # dessus de l'écaille : normale de la peau, à peine inclinée ; la contremarche garde la sienne
        NN = unit(NN)
        S0 = np.array(sizes)
        top = unit(NN[:len(S0) * q].reshape(len(S0), q, 3) + S0 * 1.2).reshape(-1, 3)
        NN[:len(S0) * q] = top
        V_.append(VV), T.append(F + k), N.append(NN)
        k += len(VV)
    V_, T, N = np.concatenate(V_), np.concatenate(T), np.concatenate(N)
    u, inv = np.unique(T, return_inverse=True)
    return Geo(V_[u], inv.reshape(-1, 3), N[u])


def patte(top, path, radii, foot, toes, toe_r, ty, k=.05):
    """Patte entière : épaule ou cuisse (top), tube, pied (centre, rayons) et trois doigts bien séparés."""
    c, r = foot
    f = uni(.026, ell(c, r), *[ell((c[0] + dx, ty - abs(dx) * .45, toe_r[2] + .008), toe_r) for dx in toes])
    return uni(.06, uni(.08, top, Chain(path, radii)), f)


def claws(g, mat, x, toes, y, r=.040, l=.130, z=.090, tris=62, tint=(.62, .40, .30)):
    """Griffes courbes et effilées, base plus sombre."""
    for dx in toes:
        b = y - abs(dx) * .45
        pair(g, mat, geo(Chain([(x + dx, b, z), (x + dx * 1.06, b + l * .54, z * .9), (x + dx * 1.10, b + l, .016)], [r, r * .85, .003]), tris, .009),
             lambda P, N, b=b: mix(tint, W1, step(P[:, 1], b, b + l * .45)))


class Sourire:
    """Bouche ouverte en croissant : lèvre haute z = z0 + a x², lèvre basse z = z0 - h + b x², coins en ±w ;
    slope relève la bouche vers l'arrière."""

    def __init__(s, z0, yf, w, a, h, slope, yb):
        b = a + h / w ** 2
        s.up = lambda x, y: z0 + slope * (yf - y) + a * x * x
        s.dn = lambda x, y: z0 - h + slope * (yf - y) + b * x * x

        def f(P):
            x, y, z = P.T
            k = np.sqrt(1 + (2 * a * x) ** 2), np.sqrt(1 + (2 * b * x) ** 2)
            return smax(smax((z - s.up(x, y)) / k[0], (s.dn(x, y) - z) / k[1], .012), yb - y, .02).astype(np.float32)
        s.vol = S(f, (-w - .03, yb - .02, z0 - h - .05), (w + .03, yf + .3, z0 + a * w * w + slope * (yf - yb) + .05))


def slab(base, c, r, rot, lift, k=.03):
    """Dalle posée sur un volume : épaisseur régulière, bord arrondi. lift : nombre ou fonction de P."""
    reg = ell(c, r, rot)
    g = lift if callable(lift) else (lambda P: lift)
    return S(lambda P: smax(base(P) - g(P), reg(P), k), reg.lo - .02, reg.hi + .02)


# ---------------------------------------------------------------- yeux : globe brillant logé dans la tête
def frame(c, n):
    c, n = Vector(c), Vector(n).normalized()
    f = (UP - n * n.z).normalized()
    s = f.cross(n)
    s = -s if s.x > 0 else s          # x local positif : vers le nez
    return c, s, f, n


def disc(c, n, r, look, rx, ry, k, seg=28, rings=5, hole=0.0, power=2.0):
    """Calotte ronde posée sur le globe (iris, pupille, reflet), bord net, légèrement décollée (k)."""
    c, s, f, n = frame(c, n)
    w = Vector((look[0], look[1], math.sqrt(max(.05, 1 - look[0] ** 2 - look[1] ** 2))))
    e1 = (Vector((1, 0, 0)) - w * w.x).normalized()
    e2 = w.cross(e1)
    pts, ang = [], []
    ts = [hole + (1 - hole) * i / rings for i in range(rings + 1)] + [1.0]
    for i, t in enumerate(ts):
        kk = k if i <= rings else .985
        for j in range(seg):
            a = 2 * math.pi * j / seg
            ca, sa = math.cos(a), math.sin(a)
            x, y = math.copysign(abs(ca) ** (2 / power), ca), math.copysign(abs(sa) ** (2 / power), sa)
            q = (w + e1 * math.tan(rx * t) * x + e2 * math.tan(ry * t) * y).normalized()
            pts.append(c + (s * q.x + f * q.y + n * q.z) * r * kk)
    V_ = np.array([tuple(p) for p in pts])
    T = []
    for i in range(len(ts) - 1):
        for j in range(seg):
            a, b, d, g = i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j
            if i or hole:
                T.append((a, b, d))
            T.append((a, d, g))
    T = np.array(T)
    N = V_ - np.array(tuple(c))
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    if (np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]) * N[T[:, 0]]).sum() < 0:
        T = T[:, ::-1]
    ar = np.linalg.norm(np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]), axis=1)
    return Geo(V_, T[ar > 1e-9], N)


def eye_local(c, n, r):
    """Coordonnées dans l'œil : x vers le nez, y vers le haut, z vers l'avant, en rayons."""
    c, s, f, n = frame(c, n)
    M = np.array([tuple(s), tuple(f), tuple(n)], np.float32)
    c = A(*c)
    return lambda P: (P - c) @ M.T / r


def hug(surf, pts, lift=0.0, sx=1):
    """Ramène des points sur une surface, décollés de lift : pour qu'un détail épouse la peau."""
    P = project(surf, np.array([list(p) for p in pts], np.float32), 6, .2)
    P = P + unit(surf.grad(P)) * np.asarray(lift, np.float32).reshape(-1, 1)
    return [Vector(p.tolist()) for p in P * np.array([sx, 1, 1])]


def lid(c, n, r, cover, tilt=0.0, k=1.09, bow=.0, sgn=1):
    """Paupière : calotte de sphère au bord franc et arrondi. cover : hauteur du bord (-1 bas, 1 haut), en rayons ;
    tilt : degrés, positif = regard dur ; bow : bord courbé (positif = bord bombé vers le haut)."""
    L = eye_local(c, n, r)
    t = math.radians(tilt)

    def f(P):
        q = L(P)
        ball_ = (np.sqrt((q * q).sum(1)) - k) * r
        edge = (cover - (q[:, 1] * math.cos(t) + q[:, 0] * math.sin(t)) - bow * q[:, 0] ** 2) * r * sgn
        return smax(ball_, edge, .012)
    c = A(*c)
    return S(f, c - r * k, c + r * k)


def eyes7(c, n, r, look=(.08, 0), iris=.60, pupil=.33, upper=.42, tilt=0.0, bow=0.0, lower=None, lidmat="Shade", tris=1.0, lidpaint=None, squint=.12):
    """Paire d'yeux : globe blanc, iris en deux tons (cerne sombre, cœur clair), grande pupille, reflet net."""
    L = eye_local(c, n, r)
    sph_ = ell(c, r)
    twin("Head_White", geo(sph_, int(330 * tris), .014, hide=lambda P: L(P)[:, 2] < -.30),
         lambda P, N: mix((.62, .66, .80), W1, step(-L(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1))[:, 1], -.75, -.15)))
    lx, ly = look
    twin("Head_Rim", disc(c, n, r, look, iris * 1.10, iris * 1.10, 1.008, 32, 1, hole=.80))
    # iris : sombre en haut, lumineux en bas (dégradé peint)
    twin("Head_Eye", disc(c, n, r, look, iris, iris, 1.014, 28, 4),
         lambda P, N: mix((.34, .22, .22), W1, step(-L(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1))[:, 1] + ly, -.42, .30)))
    twin("Head_Pupil", disc(c, n, r, look, pupil, pupil * 1.14, 1.022, 26, 2))
    twin("Head_Shine", disc(c, n, r, (lx - .24, ly + .30), .20, .22, 1.032, 20, 2))
    twin("Head_Shine", disc(c, n, r, (lx + .24, ly - .30), .085, .085, 1.032, 12, 1))
    if upper is not None:
        twin("Head_" + lidmat, geo(lid(c, n, r, upper, tilt, bow=bow), int(300 * tris), .0095, hide=lambda P: L(P)[:, 2] < -.35), lidpaint)
    if lower is not None:
        twin("Head_" + lidmat, geo(lid(c, n, r, lower, 0, bow=-squint, sgn=-1), int(170 * tris), .0095, hide=lambda P: L(P)[:, 2] < -.35), lidpaint)


# ---------------------------------------------------------------- ailes : membrane tendue en arcs nets
class Plan:
    """Repère d'aile : u, v dans le plan, w le long de la normale."""

    def __init__(s, o, u, n):
        n = Vector(n).normalized()
        u = (Vector(u) - n * Vector(u).dot(n)).normalized()
        s.o, s.M = A(*o), np.array([tuple(u), tuple(n.cross(u)), tuple(n)], np.float32)
        s.n = n

    def uv(s, P):
        return (np.asarray(P, np.float32) - s.o) @ s.M.T


def poly2(q, pts):
    """Distance signée 2D à un polygone (positive dehors)."""
    d, ins = np.full(len(q), 1e9), np.zeros(len(q), bool)
    n = len(pts)
    for i in range(n):
        a, b = np.array(pts[i]), np.array(pts[(i + 1) % n])
        e, w = b - a, q - a
        t = np.clip((w @ e) / (e @ e), 0, 1)
        d = np.minimum(d, ((w - t[:, None] * e) ** 2).sum(1))
        c = (a[1] <= q[:, 1]) != (b[1] <= q[:, 1])
        x = a[0] + (q[:, 1] - a[1]) * e[0] / (e[1] if abs(e[1]) > 1e-9 else 1e-9)
        ins ^= c & (q[:, 0] < x)
    d = np.sqrt(d)
    return np.where(ins, -d, d)


def wing(o, u, n, arm, tips, attach, h=.015, dip=.22, trim=.07, camber=.16, notch=.012):
    """Aile tendue entre des doigts. arm : points du bras (épaule, coude, poignet) ; tips : bouts des doigts ;
    attach : attache arrière. Bord de fuite en arcs de cercle réguliers, ourlet de largeur constante.
    Renvoie (toile, ourlet, place) : place(p) ramène un point sur la nappe légèrement bombée."""
    pl = Plan(o, u, n)
    w0 = lambda q: camber * np.maximum(q[:, 0], 0) ** 2
    pts = [tuple(pl.uv([p])[0][:2]) for p in (*arm, *tips, attach)]
    chain = pts[len(arm):]
    mid = np.mean(pts, 0)
    arcs = []
    for a, b in zip(chain, chain[1:]):
        a, b = np.array(a), np.array(b)
        l = np.linalg.norm(b - a)
        out_ = np.array([(b - a)[1], -(b - a)[0]]) / l
        out_ = out_ if out_ @ ((a + b) / 2 - mid) > 0 else -out_
        d = dip * l
        c = ((l / 2) ** 2 - d * d) / (2 * d)
        arcs.append(((a + b) / 2 + out_ * c, math.hypot(l / 2, c)))

    def edge(q):
        d = poly2(q[:, :2], pts)
        for c, r in arcs:
            d = smax(d, r - np.sqrt(((q[:, :2] - c) ** 2).sum(1)), notch)
        return d

    def f(P):
        q = pl.uv(P)
        return smax(np.abs(q[:, 2] - w0(q)) - h, edge(q), .012).astype(np.float32)

    def place(p):
        q = pl.uv([p])[0]
        q[2] = w0(q[None])[0]
        return V(*(pl.o + q @ pl.M))
    P = np.array([tuple(place(p)) for p in (*arm, *tips, attach)])
    s = S(f, P.min(0) - .06, P.max(0) + .06)
    inside = S(lambda P: edge(pl.uv(P)) + trim, s.lo, s.hi)
    return (*split(s, inside, .008), place)


def finish_s7(stem, species, out, rig, mats, dark=(.42, .30, .38)):
    """Assemble, contrôle, exporte (couleurs de sommets comprises), puis aperçus."""
    parts = assemble(dark)
    check(parts, rig, stem)
    export(stem, parts, out, rig)
    write_palette(stem, out, mats)
    save_colors(stem, out, species, mats)
    if os.environ.get("S4_NORENDER"):
        return parts
    paint_materials(True)
    pts = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    cam = studio(800, 32)
    for name, loc in (("preview", book(pts)[0]), ("hero", V(*HERO[0])), ("side", V(6.4, -.2, 1.35)), ("back", V(-3.5, -4.9, 3.0))):
        tgt, cam.data.lens = fit(loc, pts)
        shoot(cam, loc, tgt, os.path.join(out, f"{stem}_{name}.png"))
    return parts
