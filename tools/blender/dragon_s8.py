# Dragon Haven : outils des dragons « S8 » (vraies ailes à deux segments, voir docs/DRAGON_WINGS.md).
# S'appuie sur dragon_s7.py (volumes en fonctions de distance, peau continue, couleurs de sommets) sans le modifier.
# Ajoute : aile à deux segments (bras + main, os, membranes, nervures), pose identique au jeu (stades, repli,
# battement), recherche des angles de repli, mesures d'aile du standard, contrôles d'intersection par stade,
# export (avec le bloc "fold" du _rig.json), fichier .blend rangé, et aperçus.
# Variables d'environnement : S7_FAST=1 (maillage grossier), S8_WORK=1 (une seule planche de travail).
import sys, os, json, math, tempfile
import numpy as np
from dragon_s7 import *
from dragon_common import PALETTE

STAGES = {"Bebe": {}, "Juvenile": {"Head": .88, "Wing": 1.4, "Tail": 1.15, "Leg": 1.08},
          "Adulte": {"Head": .78, "Wing": 1.85, "Tail": 1.3, "Leg": 1.15}}
OBST = {}       # groupe -> solides (pour les contrôles d'intersection)
SHOULDER = .25  # voisinage toléré autour de l'épaule (unités, stade bébé)
TOL = .03       # profondeur de simple contact (unités)


# ---------------------------------------------------------------- pose des pièces (et mémoire des volumes)
def _reg(part, s):
    g = part.split("_")[0]
    if not g.startswith("Wing"):
        OBST.setdefault(g, []).append(s)


def mir(s):
    lo, hi = s.lo.copy(), s.hi.copy()
    lo[0], hi[0] = -s.hi[0], -s.lo[0]
    k = A(-1, 1, 1)
    return S(lambda P: s(P * k), lo, hi)


def G(part, s, tris, vox=.012, paint=None, hide=None, sym=False, skin=None):
    put(part, geo(s, tris, vox, hide, sym, skin), paint)
    _reg(part, s)


def GP(group, mat, s, tris, vox=.012, paint=None, hide=None, skin=None):
    """Membre pair, construit à droite : <Groupe>R_<mat> et son miroir ; "Wing2" donne WingR2 et WingL2."""
    r, l = (("WingR2_", "WingL2_") if group == "Wing2" else (group + "R_", group + "L_"))
    g = geo(s, tris, vox, hide, False, skin)
    put(r + mat, g, paint)
    put(l + mat, g.flip(), paint)
    _reg(r + mat, s)
    _reg(l + mat, mir(s))


def GT(part, s, tris, vox=.012, paint=None, hide=None, skin=None):
    """Détail pair d'une pièce centrale."""
    twin(part, geo(s, tris, vox, hide, False, skin), paint)
    _reg(part, s)
    _reg(part, mir(s))


def surf_pt(s, p, lift=0.0):
    """Point ramené sur la surface de s (beaucoup de petits pas : fiable même de loin), décollé de lift."""
    P = project(s, np.array([tuple(p)], np.float32), 40, .06)
    return Vector((P + unit(s.grad(P)) * lift)[0].tolist())


def top_z(s, x, y, z0=2.6):
    """Hauteur du dessus de s à la verticale de (x, y)."""
    z = np.linspace(z0, 0, 2600, dtype=np.float32)
    P = np.stack([np.full_like(z, x), np.full_like(z, y), z], 1)
    i = np.where(s(P) <= 0)[0]
    return float(z[i[0]]) if len(i) else None


def tint(c0, c1, fn):
    return lambda P, N: mix(c0, c1, fn(P, N))


def flat_paint(c):
    return lambda P, N: np.tile(np.asarray(c, float), (len(P), 1))


def along(chain, c0=(.6, .5, .5), c1=(1, 1, 1), a=.0, b=.8):
    """Dégradé peint le long d'une courbe."""
    return lambda P, N: mix(c0, c1, step(chain.param(P), a, b))


def mirrored_along(chain, c0=(.6, .5, .5), c1=(1, 1, 1), a=.0, b=.8):
    return lambda P, N: mix(c0, c1, step(chain.param(np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1).astype(np.float32)), a, b))


# ---------------------------------------------------------------- formes : feuilles, épines, cristaux
def leaf(base, tip, w, normal, lift=.0, curl=0.0, flat=.24, n=16):
    """Lame pointue (feuille, écaille, éclat) : base, pointe, largeur ; normal : face de la lame."""
    a, b = Vector(base), Vector(tip)
    nn = Vector(normal).normalized()
    m1 = a.lerp(b, .34) + nn * (lift + curl * .5)
    m2 = a.lerp(b, .70) + nn * (lift + curl * .4)
    return Chain([a, m1, m2, b], [w * .45, w, w * .66, .004], (nn, flat), n=n)


def thorn(base, mid, tip, r, n=14):
    return Chain([base, mid, tip], [r, r * .62, .004], n=n)


def kink(pts, radii, k=.012):
    """Ligne brisée à angles francs (cornes en éclair, os coudés)."""
    seg = [Chain([pts[i], pts[i + 1]], [radii[i], radii[i + 1]], n=5) for i in range(len(pts) - 1)]
    return uni(k, *seg) if len(seg) > 1 else seg[0]


def crystal_geo(base, d, length, r, sides=6, neck=.66, roll=0.0, squash=1.0, up=None):
    """Cristal à facettes franches (normales par face)."""
    base, d = Vector(base), Vector(d).normalized()
    u = d.orthogonal().normalized()
    u = Matrix.Rotation(roll, 3, d) @ u
    v = d.cross(u)
    if up is not None:          # lame plate : la petite épaisseur suit cette direction
        v = (Vector(up) - d * Vector(up).dot(d)).normalized()
        u = v.cross(d)
    ring = lambda t, k: [base + d * length * t + (u * math.cos(2 * math.pi * i / sides) + v * squash * math.sin(2 * math.pi * i / sides)) * r * k
                         for i in range(sides)]
    a, b, tip, foot = ring(0, .80), ring(neck, 1.0), base + d * length, base - d * length * .08
    F = []
    for i in range(sides):
        j = (i + 1) % sides
        F += [(a[i], a[j], b[j]), (a[i], b[j], b[i]), (b[i], b[j], tip), (a[j], a[i], foot)]
    V_ = np.array([tuple(p) for f in F for p in f])
    T = np.arange(len(V_)).reshape(-1, 3)
    fn = np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]])
    mid = np.array(tuple(base + d * length * .45))
    inv = (fn * (V_[T].mean(1) - mid)).sum(1) < 0
    T[inv] = T[inv][:, ::-1]
    fn[inv] *= -1
    N2 = np.zeros_like(V_)
    for z in range(3):
        N2[T[:, z]] = unit(fn)
    return Geo(V_, T, N2)


def crystal(part, base, d, length, r, paint=None, sides=6, neck=.66, roll=0.0, squash=1.0, both_=False):
    """Pose un cristal (both_=True : et son miroir), avec sa peinture claire vers la pointe."""
    g = crystal_geo(base, d, length, r, sides, neck, roll, squash)
    b, dd = Vector(base), Vector(d).normalized()
    B, D = A(*b), A(*dd)
    if paint is None:
        paint = lambda P, N: mix((.50, .66, .92), W1, step((np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1) * (A(1 if b.x >= 0 else -1, 1, 1)) - B) @ D / length, .05, .85))
    s = Chain([b, b + dd * length * .6, b + dd * length], [r * .85, r * .9, .004], n=8)
    put(part, g, paint)
    _reg(part, s)
    if both_:
        put(part, g.flip(), paint)
        _reg(part, mir(s))


# ---------------------------------------------------------------- plaques et rubans posés sur la peau (bords nets)
def _proj(s, P, out=.0):
    P = np.asarray(P, np.float32)
    Q = project(s, P, 40, .03)
    return Q, unit(s.grad(Q))


def _nappe(R, ref):
    """Grille de points (rangées x colonnes) -> Geo lisse, faces tournées du même côté que ref (normales de peau)."""
    m, q = R.shape[0], R.shape[1]
    V_ = R.reshape(-1, 3)
    F = []
    for i in range(m - 1):
        for j in range(q - 1):
            a, b, c, d = i * q + j, i * q + j + 1, (i + 1) * q + j + 1, (i + 1) * q + j
            F += [(a, b, c), (a, c, d)]
    F = np.array(F)
    fn = np.cross(V_[F[:, 1]] - V_[F[:, 0]], V_[F[:, 2]] - V_[F[:, 0]])
    if (fn * ref.reshape(-1, 3)[F].mean(1)).sum() < 0:
        F, fn = F[:, ::-1], -fn
    N = np.zeros_like(V_)
    for z in range(3):
        np.add.at(N, F[:, z], fn)
    return Geo(V_, F, unit(N))


def plaque(surf, c, axe, longueur, largeur, lift=.035, contour=None, bruit=0.0, graine=0, cotes=0.0, nu=7, nv=5, pointe=.55, facettes=False):
    """Plaque épaisse posée sur la peau, couchée vers `axe` comme une tuile : le bord avant plonge dans la peau, le bord
    arrière se relève avec une tranche nette, les flancs rentrent dans la peau. contour(u) : demi-largeur relative
    (u de -1 à 1) ; bruit : irrégularité des bords ; cotes : sillons en long."""
    rng = np.random.default_rng(graine)
    c0, n0 = _proj(surf, [tuple(c)])
    c0, n0 = Vector(c0[0].tolist()), Vector(n0[0].tolist())
    t = Vector(axe) - n0 * Vector(axe).dot(n0)
    t.normalize()
    b = n0.cross(t)
    cont = contour or (lambda u: max(1 - abs(u) ** 2.4, 0) ** .5 * (1 - pointe * max(u, 0) ** 2))
    us = np.concatenate([[-1.0], np.linspace(-.82, .86, nu), [1.0]])
    vs = np.concatenate([[-1.0], np.linspace(-.80, .80, nv), [1.0]])
    jl, jr = 1 + bruit * rng.uniform(-1, 1, len(us)), 1 + bruit * rng.uniform(-1, 1, len(us))
    P = np.zeros((len(us), len(vs), 3))
    H = np.zeros((len(us), len(vs)))
    for i, u in enumerate(us):
        for j, v in enumerate(vs):
            hw = largeur / 2 * max(cont(u), .16) * (jl[i] if v < 0 else jr[i])
            P[i, j] = tuple(c0 + t * (u * longueur / 2 * (1 + .10 * bruit * rng.uniform(-1, 1) - .12 * v * v)) + b * (v * hw))
            prof = .30 + .70 * ((u + 1) / 2) ** .8
            h = lift * prof * (1 if abs(v) < .9 else 0) + cotes * math.cos(v * 2.6 * math.pi) * (abs(v) < .7)
            if abs(v) >= .99:
                h = -.012
            elif abs(v) > .75:
                h *= .80
            if i == 0:
                h = -.014
            H[i, j] = h
    Q, N = _proj(surf, P.reshape(-1, 3))
    Q, N = Q.reshape(P.shape), N.reshape(P.shape)
    R = Q + N * H[:, :, None]
    jupe = (Q[-1] + (Q[-2] - Q[-1]) * .18 - N[-1] * .014)[None]          # tranche arrière
    biseau = R[-1:] - N[-1:] * (lift * .22) + (Q[-1:] - Q[-2:-1]) * .10
    top = _nappe(R, N)
    bord = np.concatenate([R[-1:], biseau, jupe])
    tq = unit(np.tile(np.array(tuple(t)), (3 * len(vs), 1)) + N[-1].repeat(3, 0).reshape(len(vs), 3, 3).transpose(1, 0, 2).reshape(-1, 3) * .25)
    side = _nappe(bord, tq.reshape(3, len(vs), 3))
    k = len(top.V)
    g = Geo(np.concatenate([top.V, side.V]), np.concatenate([top.T, side.T + k]), np.concatenate([top.N, side.N]))
    if facettes:                # pans coupés : une normale par face
        V3 = g.V[g.T].reshape(-1, 3)
        fn = unit(np.cross(g.V[g.T[:, 1]] - g.V[g.T[:, 0]], g.V[g.T[:, 2]] - g.V[g.T[:, 0]]))
        g = Geo(V3, np.arange(len(V3)).reshape(-1, 3), np.repeat(fn, 3, 0))
    return g


def ruban(surf, pts, demi, lift=.012, nv=5, pas=.035, fin=True):
    """Bande posée sur la peau le long d'une ligne brisée ; demi(t) : demi-largeur ; ses bords, rentrés dans la peau,
    suivent exactement le tracé demandé (limites de couleur nettes)."""
    pts = [np.array(tuple(p), float) for p in pts]
    L = [np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])]
    cum = np.concatenate([[0], np.cumsum(L)]) / sum(L)
    ts = sorted(set(np.round(np.concatenate([cum, np.linspace(0, 1, int(sum(L) / pas) + 2)]), 4)))
    C = np.array([[np.interp(t, cum, [p[i] for p in pts]) for i in range(3)] for t in ts])
    C, N = _proj(surf, C)
    T = np.gradient(C, axis=0)
    T = unit(T)
    B = unit(np.cross(N, T))
    vs = np.concatenate([[-1.0], np.linspace(-.72, .72, nv), [1.0]])
    W = np.array([demi(t) for t in ts])
    P = C[:, None, :] + B[:, None, :] * (vs[None, :, None] * W[:, None, None])
    Q, N2 = _proj(surf, P.reshape(-1, 3))
    H = np.where(np.abs(vs) > .99, -.008, lift)[None, :] * np.ones((len(ts), 1))
    if fin:
        H[0], H[-1] = -.008, -.008
    R = Q.reshape(P.shape) + N2.reshape(P.shape) * H[:, :, None]
    return _nappe(R, N2.reshape(P.shape))


def anneau(surf, z, lo=(-1, -1), hi=(1, 1), n=40):
    """Centre et points du tour d'un membre à la hauteur z (surf : solide du membre seul)."""
    g = np.stack(np.meshgrid(np.linspace(lo[0], hi[0], 120), np.linspace(lo[1], hi[1], 120)), -1).reshape(-1, 2)
    P = np.column_stack([g, np.full(len(g), z)]).astype(np.float32)
    c = P[surf(P) <= 0].mean(0)
    a = np.linspace(0, 2 * math.pi, n + 1)
    d = np.column_stack([np.cos(a), np.sin(a), np.zeros_like(a)])
    r = np.linspace(0, .45, 300)
    out_ = []
    for di in d:
        Q = (c + di * r[:, None]).astype(np.float32)
        i = np.argmax(surf(Q) > 0)
        out_.append(Q[i])
    return c, np.array(out_)


def manchette(surf, z, demi, lift=.016, dent=0.0, ndent=6, lo=(-1, -1), hi=(1, 1), n=42):
    """Ourlet régulier autour d'un membre : couvre le joint entre les deux matières ; dent : festons vers le haut."""
    c, ring = anneau(surf, z, lo, hi, n)
    rows = []
    for k, v in enumerate((-1.0, -.7, 0, .7, 1.0)):
        dz = v * demi + (dent * (1 - np.abs((np.linspace(0, ndent, n + 1) % 1) - .5) * 2) if v > .5 else 0)
        P = ring + np.array((0, 0, 1.0)) * np.atleast_1d(dz)[:, None]
        Q, N = _proj(surf, P)
        rows.append(Q + N * (-.008 if abs(v) > .99 else lift))
    R = np.array(rows)
    _, N = _proj(surf, R.reshape(-1, 3))
    return _nappe(R, N.reshape(R.shape))


def poser(part, g, paint=None, solide=None):
    """put d'une plaque ou d'un ruban ; "LegF" ou "LegB" : en paire, construit à droite. solide : obstacle."""
    fam, mat = part.split("_", 1)
    if fam in ("LegF", "LegB"):
        put(fam + "R_" + mat, g, paint)
        put(fam + "L_" + mat, g.flip(), paint)
        if solide is not None:
            OBST.setdefault(fam + "R", []).append(solide)
            OBST.setdefault(fam + "L", []).append(mir(solide))
    else:
        put(part, g, paint)
        if solide is not None:
            OBST.setdefault(fam, []).append(solide)


def sur(surf, g, ep=.025):
    """Volume approché d'une plaque (pour les contrôles) : la peau épaissie, dans la boîte de la plaque."""
    lo, hi = g.V.min(0), g.V.max(0)
    mid, half_ = (lo + hi) / 2, (hi - lo) / 2 + .01
    return S(lambda P: np.maximum(surf(P) - ep, np.max(np.abs(P - mid.astype(np.float32)) - half_.astype(np.float32) * .88, 1)), lo, hi)


def sous_plastron(line, o, a1, marge=.025):
    """Zone de peau réellement recouverte par le plastron : seule celle-là peut être retirée (sinon un trou s'ouvre)."""
    a = math.radians(a1 - 9)

    def f(P):
        y, z = P[:, 1] - o[0], P[:, 2] - o[1]
        ang = np.arctan2(-z, y)
        return np.maximum(line(P) + marge, (ang - a) * np.hypot(y, z)).astype(np.float32)
    return S(f, line.lo, line.hi)


# ---------------------------------------------------------------- yeux
def eyes8(c, n, r, look=(.08, 0), iris=(.66, .68), pupil=(.20, .50), upper=.42, tilt=12, bow=.05, lower=-.80, lidmat="Shade", lidpaint=None, sclera=(1, 1, 1)):
    """Paire d'yeux de dragon : globe, grand iris dégradé cerné de sombre, pupille en fente, deux reflets."""
    L = eye_local(c, n, r)
    fx = lambda P: np.concatenate([np.abs(P[:, :1]), P[:, 1:]], 1)
    twin("Head_White", geo(ell(c, r), 300, .011, hide=lambda P: L(P)[:, 2] < -.30),
         lambda P, N: mix((.55, .55, .62), W1, step(-L(fx(P))[:, 1], -.75, -.05)) * np.asarray(sclera))
    ix, iy = iris
    twin("Head_Rim", disc(c, n, r, look, ix * 1.11, iy * 1.11, 1.010, 32, 1, hole=.82))
    twin("Head_Eye", disc(c, n, r, look, ix, iy, 1.016, 30, 4),
         lambda P, N: mix((.36, .26, .24), W1, step(-L(fx(P))[:, 1] + look[1], -.42, .34)))
    twin("Head_Pupil", disc(c, n, r, look, pupil[0], pupil[1], 1.025, 24, 2))
    lx, ly = look
    twin("Head_Shine", disc(c, n, r, (lx - .22, ly + .28), .17, .19, 1.036, 18, 2))
    twin("Head_Shine", disc(c, n, r, (lx + .22, ly - .28), .075, .075, 1.036, 10, 1))
    twin("Head_" + lidmat, geo(lid(c, n, r, upper, tilt, bow=bow), 260, .0085, hide=lambda P: L(P)[:, 2] < -.35), lidpaint)
    if lower is not None:
        twin("Head_" + lidmat, geo(lid(c, n, r, lower, 0, bow=-.12, sgn=-1), 110, .0085, hide=lambda P: L(P)[:, 2] < -.35), lidpaint)


# ---------------------------------------------------------------- aile à deux segments
class Wing8:
    """Aile droite décrite dans son plan : s = envergure (vers le bout), c = corde (positif vers l'avant).
    S : épaule ; montee, pente : inclinaison du plan (degrés) ; elbow, wrist, tips, attach : couples (s, c) ;
    tips va du doigt de bord d'attaque au doigt intérieur (qui pointe vers l'arrière : la membrane intérieure s'y
    raccorde, et le battement de la main tourne presque autour de lui)."""

    def __init__(w, S_, montee, pente, elbow, wrist, tips, attach, camber=.05):
        w.S = Vector(S_)
        m, p = math.radians(montee), math.radians(pente)
        U = Vector((math.cos(m), 0, math.sin(m)))
        V0 = Vector((0, math.cos(p), math.sin(p)))
        V_ = (V0 - U * V0.dot(U)).normalized()
        w.U, w.V, w.N = U, V_, U.cross(V_)
        w.M = np.array([tuple(w.U), tuple(w.V), tuple(w.N)], np.float32)
        w.O = A(*w.S)
        w.elbow, w.wrist, w.tips, w.attach, w.camber = elbow, wrist, tips, attach, camber
        w.W = w.pt(wrist)

    def w0(w, u):
        return w.camber * np.sin(np.pi * np.clip(u / 1.25, 0, 1))

    def pt(w, q, lift=0.0):
        s, c = q
        return w.S + w.U * s + w.V * c + w.N * (float(w.w0(np.array(s))) + lift)

    def memb(w, pts, arcs, dip, h=.012, notch=.010, grow_=0.0):
        """Toile : polygone (s, c) ; arcs : numéros des côtés festonnés ; dip : creux relatif du feston."""
        pts = [tuple(map(float, p)) for p in pts]
        mid = np.mean(pts, 0)
        C = []
        for i in arcs:
            a, b = np.array(pts[i]), np.array(pts[(i + 1) % len(pts)])
            l = np.linalg.norm(b - a)
            out_ = np.array([(b - a)[1], -(b - a)[0]]) / l
            out_ = out_ if out_ @ ((a + b) / 2 - mid) > 0 else -out_
            d = dip * l
            c = ((l / 2) ** 2 - d * d) / (2 * d)
            C.append(((a + b) / 2 + out_ * c, math.hypot(l / 2, c)))

        def edge(q):
            d = poly2(q[:, :2], pts)
            for c, r in C:
                d = smax(d, r - np.sqrt(((q[:, :2] - c) ** 2).sum(1)), notch)
            return d - grow_

        def f(P):
            q = (P - w.O) @ w.M.T
            return smax(np.abs(q[:, 2] - w.w0(q[:, 0])) - h, edge(q), .008).astype(np.float32)
        B = np.array([tuple(w.pt(p)) for p in pts])
        s = S(f, B.min(0) - .09, B.max(0) + .09)
        s.edge = lambda P: edge((P - w.O) @ w.M.T)
        return s


def _geo_faces(V_, F, ref):
    """Triangles à normales franches par groupe : F indices dans V_, ref : normale attendue par triangle."""
    F = np.array(F)
    fn = np.cross(V_[F[:, 1]] - V_[F[:, 0]], V_[F[:, 2]] - V_[F[:, 0]])
    inv = (fn * ref).sum(1) < 0
    F[inv] = F[inv][:, ::-1]
    fn[inv] *= -1
    N = np.zeros_like(V_)
    for z in range(3):
        np.add.at(N, F[:, z], fn)
    return Geo(V_, F, unit(N))


def _join(geos):
    k, T = 0, []
    for g in geos:
        T.append(g.T + k)
        k += len(g.V)
    return Geo(np.concatenate([g.V for g in geos]), np.concatenate(T), np.concatenate([g.N for g in geos]))


def _dedans(poly, p):
    x, y, c = p[0], p[1], False
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        if (a[1] > y) != (b[1] > y) and x < a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]):
            c = not c
    return c


def toile(w, poly, h=.008, pas=.085):
    """Membrane maillée directement (deux faces et tranche) : aucun maillage réduit, aucune face qui en traverse une
    autre, contour exactement celui demandé."""
    from mathutils.geometry import delaunay_2d_cdt
    poly = np.array(poly, float)
    n = len(poly)
    pts = [tuple(p) for p in poly]
    edges = [(i, (i + 1) % n) for i in range(n)]
    lo, hi = poly.min(0), poly.max(0)
    for x in np.arange(lo[0] + pas / 2, hi[0], pas):
        for y in np.arange(lo[1] + pas / 2, hi[1], pas):
            q = np.array((x, y))
            d = min(np.linalg.norm(q - (a + (b - a) * np.clip((q - a) @ (b - a) / max((b - a) @ (b - a), 1e-12), 0, 1)))
                    for a, b in zip(poly, np.roll(poly, -1, 0)))
            if d > pas * .42 and _dedans(poly, q):
                pts.append((x, y))
    V2, _, F2 = delaunay_2d_cdt([Vector(p) for p in pts], edges, [], 0, 1e-6)[:3]
    V2 = np.array([tuple(v) for v in V2])
    F2 = [f for f in F2 if len(f) == 3 and _dedans(poly, V2[list(f)].mean(0))]
    mid = np.array([tuple(w.pt(tuple(q))) for q in V2])
    N_ = np.array(tuple(w.N))
    parts = [_geo_faces(mid + N_ * h * k, F2, np.tile(N_ * k, (len(F2), 1))) for k in (1, -1)]
    # tranche, sur les arêtes libres
    use = {}
    for f in F2:
        for a, b, c in ((f[0], f[1], f[2]), (f[1], f[2], f[0]), (f[2], f[0], f[1])):
            use.setdefault((min(a, b), max(a, b)), []).append(c)
    V_, F, ref = [], [], []
    for (a, b), cs in use.items():
        if len(cs) != 1:
            continue
        o = mid[[a, b]].mean(0) - mid[cs[0]]
        e = mid[b] - mid[a]
        o = o - e * (o @ e) / (e @ e) - N_ * (o @ N_)
        k = len(V_)
        V_ += [mid[a] + N_ * h, mid[b] + N_ * h, mid[b] - N_ * h, mid[a] - N_ * h]
        F += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        ref += [o, o]
    parts.append(_geo_faces(np.array(V_), F, np.array(ref)))
    return _join(parts)


def jonc(w, poly, i0, i1, larg, ep=.015):
    """Ourlet : jonc à six pans le long des côtés i0..i1 du contour, légèrement rentré, effilé aux deux bouts."""
    poly = np.array(poly, float)
    n = len(poly)
    aire = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, np.roll(poly, -1, 0)))
    sens = 1 if aire > 0 else -1

    def dedans(a, b):
        d = (b - a) / np.linalg.norm(b - a)
        return sens * np.array((-d[1], d[0]))
    line, side = [], []
    for i in range(i0, i1 + 1):
        a, p, b = poly[i - 1], poly[i % n], poly[(i + 1) % n]
        m = dedans(a, p) + dedans(p, b)
        m = m / max(np.linalg.norm(m), 1e-6)
        c = max(float(m @ dedans(p, b)), .42)
        line.append(p + m * (larg * .40 / c))
        side.append(m / c)
    N_ = np.array(tuple(w.N))
    prof = [(-.5, 0), (-.25, 1), (.25, 1), (.5, 0), (.25, -1), (-.25, -1)]
    rings, axis = [], []
    for i, (q, m) in enumerate(zip(line, side)):
        t = .45 if i in (0, len(line) - 1) else 1.0
        c = np.array(tuple(w.pt(tuple(q))))
        axis.append(c)
        rings.append([np.array(tuple(w.pt(tuple(q + m * (u * larg * t))))) + N_ * (v * ep * t) for u, v in prof])
    geos, K = [], len(prof)
    for i in range(len(rings) - 1):
        for j in range(K):
            V_ = np.array([rings[i][j], rings[i][(j + 1) % K], rings[i + 1][(j + 1) % K], rings[i + 1][j]])
            ref = V_.mean(0) - (axis[i] + axis[i + 1]) / 2
            geos.append(_geo_faces(V_, [(0, 1, 2), (0, 2, 3)], np.tile(ref, (2, 1))))
    for i, o in ((0, axis[0] - axis[1]), (len(rings) - 1, axis[-1] - axis[-2])):
        V_ = np.array(rings[i])
        F = [(0, j, j + 1) for j in range(1, K - 1)]
        geos.append(_geo_faces(V_, F, np.tile(o, (len(F), 1))))
    return _join(geos)


def membrane_pair(w, group, poly, i0, mats, trim, paint, hem_paint=None):
    """Toile et ourlet (deux matières) ; l'ourlet suit le bord de fuite, du point i0 à la fin du contour donné."""
    r, l = (("WingR2_", "WingL2_") if group == "Wing2" else (group + "R_", group + "L_"))
    i1 = len(poly) - 1
    for mat, g, pa in ((mats[0], toile(w, poly), paint), (mats[1], jonc(w, poly, i0, i1, trim * 1.25), hem_paint or paint)):
        put(r + mat, g, pa)
        put(l + mat, g.flip(), pa)


def creux(a, b, centre, prof=.20, n=8):
    """Feston rentrant net entre deux pointes (s, c) : profondeur prof x la longueur du côté."""
    a, b, c = np.array(a, float), np.array(b, float), np.array(centre, float)
    l = np.linalg.norm(b - a)
    o = np.array(((b - a)[1], -(b - a)[0])) / l
    o = o if o @ ((a + b) / 2 - c) > 0 else -o
    return [tuple(a + (b - a) * t - o * prof * l * 4 * t * (1 - t)) for t in np.linspace(0, 1, n)[1:-1]]


def lobes(a, b, centre, bombe=.045, n=1):
    """Bord lobé (feuille) entre deux points (s, c) : n lobes arrondis, bombés à l'opposé de centre."""
    a, b, c = np.array(a, float), np.array(b, float), np.array(centre, float)
    o = np.array(((b - a)[1], -(b - a)[0])) / np.linalg.norm(b - a)
    o = o if o @ ((a + b) / 2 - c) > 0 else -o
    return [tuple(a + (b - a) * t + o * bombe * abs(math.sin(math.pi * t * n)) ** .9) for t in np.linspace(0, 1, n * 7 + 1)[1:-1]]


def dents(a, b, centre, creux, pointe=0.0, n=1):
    """Bord en zigzag entre deux points (s, c) : n dents (creux, pointe, creux), pointe dépassant de `pointe`."""
    a, b, c = np.array(a, float), np.array(b, float), np.array(centre, float)
    o = np.array(((b - a)[1], -(b - a)[0])) / np.linalg.norm(b - a)
    o = o if o @ ((a + b) / 2 - c) > 0 else -o
    out_ = []
    for k in range(n):
        for t, d in ((.22, -creux), (.5, pointe), (.78, -creux)):
            out_.append(tuple(a + (b - a) * ((k + t) / n) + o * d))
    return out_


def build_wing(w, mats, paints, outer, inner, arm_r=(.105, .072, .060), finger_r=.042, trim=.045, tris=(340, 260),
               claw=("Horn", .13), extra_arm=None, facettes=False, branches=()):
    """Construit l'aile complète (droite et gauche). outer : contour (s, c) de la main, à partir du poignet ;
    inner : contour du bras au flanc ; facettes : doigts épais à pans coupés ; branches : (doigt, a, pointe (s, c))."""
    S_, E, W = w.S, w.pt(w.elbow), w.W
    ball = ell(tuple(S_), arm_r[0] * .74)
    hum = Chain([S_, S_.lerp(E, .45) + w.N * .012, E], [arm_r[0] * .72, arm_r[0] * .95, arm_r[1]], n=10)
    rad = Chain([E, E.lerp(W, .5) + w.N * .008, W], [arm_r[1], arm_r[1] * .84, arm_r[2]], n=10)
    arm = uni(.035, ball, hum, rad)
    if extra_arm:
        arm = uni(.02, arm, *extra_arm)
    GP("Wing", mats.get("arm", mats["bone"]), arm, 320, .0105, paints.get("arm", paints["bone"]))
    membrane_pair(w, "Wing", inner, 2, (mats["membrane"], mats["hem"]), trim, paints["membrane"], paints.get("hem"))
    membrane_pair(w, "Wing2", outer, 1, (mats["membrane"], mats["hem"]), trim, paints["membrane"], paints.get("hem"))
    n = len(w.tips)
    knuckle = ell(tuple(W), arm_r[2] * 1.18)
    if facettes:
        GP("Wing2", mats["bone"], knuckle, 80, .0095, paints["bone"])
        for i, t in enumerate(w.tips):
            tip = w.pt(t)
            d = (tip - W).normalized()
            g = crystal_geo(W, d, (tip - W).length + .05, finger_r * (1.08 if i == 0 else .92), sides=5, neck=.30, squash=.70, up=w.N)
            put("WingR2_" + mats["bone"], g, paints["bone"])
            put("WingL2_" + mats["bone"], g.flip(), paints["bone"])
    else:
        fingers = []
        for i, t in enumerate(w.tips):
            tip = w.pt(t)
            d = (tip - W).normalized()
            bow = w.V * (.022 if i < n - 1 else 0)
            r = finger_r * (1.10 if i == 0 else 1.0 if i < n - 1 else .88)
            fingers.append(Chain([W, W.lerp(tip, .45) + bow + w.N * .014, tip + d * .02], [r * 1.15, r * .76, .006], n=14))
        for i, a, q in branches:
            a_ = W.lerp(w.pt(w.tips[i]), a)
            fingers.append(Chain([a_, a_.lerp(w.pt(q), .5) + w.N * .006, w.pt(q)], [finger_r * .62, finger_r * .45, .005], n=8))
        GP("Wing2", mats["bone"], uni(.022, knuckle, *fingers), 150 * n + 50 * len(branches), .0090, paints["bone"])
    if claw:
        c = Chain([W + w.V * .03, W + w.V * claw[1] * .8 + w.N * .03, W + w.V * claw[1] + w.N * -.005], [.034, .026, .003], n=10)
        GP("Wing2", claw[0], c, 70, .0075, along(c, (.55, .42, .36), (1, 1, 1), 0, .7))


def veins(w, group, mat, lines, r=.0125, paint=None, h=.0):
    """Nervures fines posées dans la toile (visibles des deux côtés). lines : listes de points (s, c)."""
    for pts in lines:
        c = Chain([w.pt(p) for p in pts], [r * 1.15, r * .9, .004][:len(pts)] if len(pts) <= 3 else np.linspace(r * 1.15, .004, len(pts)), (w.N, 1.5), n=10)
        GP(group, mat, c, 30, .0075, paint)


# ---------------------------------------------------------------- pose identique au jeu
def rzw(a, side):
    """Angles(0, 0, a) du jeu (battement) dans Blender ; side = 1 à droite, -1 à gauche."""
    return Matrix.Rotation(-a * side, 4, "Y")


C_RB = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))       # Blender -> Roblox : (x, z, -y)


def angles_to_blender(a, side):
    """Angles(x, y, z) du jeu (Rx · Ry · Rz) en matrice Blender 3x3 ; side = -1 : Angles(x, -y, -z)."""
    x, y, z = a[0], a[1] * side, a[2] * side
    R = Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(z, 3, "Z")
    return C_RB.transposed() @ R @ C_RB


def blender_to_angles(R):
    Rg = C_RB @ R @ C_RB.transposed()
    e = Rg.to_euler("ZYX")
    out = (e.x, e.y, e.z)
    back = angles_to_blender(out, 1)
    assert max(abs(back[i][j] - R[i][j]) for i in range(3) for j in range(3)) < 1e-4, "décomposition des angles fausse"
    return out


def around(p, R4):
    return Matrix.Translation(p) @ R4 @ Matrix.Translation(-p)


def pose(hinges, fold_, stage="Bebe", f=0.0, wing=0.0, wing2=0.0):
    """Matrice de chaque groupe : échelle du stade autour de la première articulation de la famille (le poignet et
    Tail2 suivent), puis repli et battement des ailes, formule de docs/DRAGON_WINGS.md."""
    H = {k: Vector(v) for k, v in hinges.items()}
    k = STAGES[stage]
    sc = lambda p, v: Matrix.Translation(p) @ Matrix.Scale(v, 4) @ Matrix.Translation(-p)
    M = {"Body": Matrix.Identity(4)}
    for g in ("Head", "LegFL", "LegFR", "LegBL", "LegBR"):
        if g in H:
            M[g] = sc(H[g], k.get("Head" if g == "Head" else "Leg", 1))
    if "Tail1" in H:
        M["Tail1"] = M["Tail2"] = sc(H["Tail1"], k.get("Tail", 1))
    q0 = Matrix.Identity(3).to_quaternion()
    for side, n in ((1, "R"), (-1, "L")):
        if "Wing" + n not in H:
            continue
        S_ = H["Wing" + n]
        W = S_ + (H["Wing" + n + "2"] - S_) * k.get("Wing", 1)
        Ra = q0.slerp(angles_to_blender(fold_["arm"], side).to_quaternion(), f).to_matrix().to_4x4()
        Rh = q0.slerp(angles_to_blender(fold_["hand"], side).to_quaternion(), f).to_matrix().to_4x4()
        arm = around(S_, Ra @ rzw(wing, side))
        Sc = sc(S_, k.get("Wing", 1))
        M["Wing" + n] = arm @ Sc
        M["Wing" + n + "2"] = arm @ around(W, Rh @ rzw(wing2, side)) @ Sc
    return M


# ---------------------------------------------------------------- distances aux obstacles
def np4(M):
    return np.array(M, np.float32)


def apply_(M, P):
    m = np4(M)
    return P @ m[:3, :3].T + m[:3, 3]


def group_dist(g, M, P):
    """Distance signée des points P (monde posé) au groupe g, posé par la matrice M (similitude)."""
    k = M.to_scale().x
    Q = apply_(M.inverted(), P).astype(np.float32)
    d = np.full(len(Q), 9.0)
    for s in OBST.get(g, []):
        near = np.all((Q > s.lo - .06) & (Q < s.hi + .06), 1)
        if near.any():
            d[near] = np.minimum(d[near], s(Q[near]))
    return d * k


def wing_cloud(hinges, names=("WingR", "WingR2"), limit=None):
    """Points des pièces d'aile au repos (sommets et milieux de triangles), par groupe."""
    out = {n: [] for n in names}
    for part, lst in PIECES.items():
        g = part.split("_")[0]
        if g in out:
            for geo_, _ in lst:
                V_ = np.asarray(geo_.V, np.float32)
                out[g].append(V_)
                out[g].append(V_[geo_.T].mean(1))
    res = {n: np.concatenate(v) for n, v in out.items() if v}
    if limit:
        res = {n: v[np.random.default_rng(3).permutation(len(v))[:limit]] for n, v in res.items()}
    return res


def intersections(hinges, fold_, cloud, stage, f=0.0, wing=0.0, wing2=0.0):
    """Profondeur maximale (unités) de l'aile droite dans chaque obstacle, hors et dans le voisinage de l'épaule,
    et écart minimal au plan de symétrie (aile contre aile)."""
    M = pose(hinges, fold_, stage, f, wing, wing2)
    P = np.concatenate([apply_(M[g], c) for g, c in cloud.items()])
    S_ = np.array(hinges["WingR"], np.float32)
    zone = np.linalg.norm(P - S_, axis=1) < SHOULDER * STAGES[stage].get("Wing", 1)
    out, near = {}, 0.0
    for g in OBST:
        d = -group_dist(g, M.get(g, Matrix.Identity(4)), P)
        out[g] = float(max(0, d[~zone].max())) if (~zone).any() else 0.0
        near = max(near, float(d[zone].max()) if zone.any() else 0.0)
    minx = float(P[~zone, 0].min()) if (~zone).any() else 9.0
    return out, max(0.0, near), minx


FAMILY = {"Body": "corps", "Head": "tête", "LegFR": "pattes", "LegFL": "pattes", "LegBR": "pattes", "LegBL": "pattes", "Tail1": "queue", "Tail2": "queue"}


def report(hinges, fold_, cloud, stage, **kw):
    d, near, minx = intersections(hinges, fold_, cloud, stage, **kw)
    fam = {}
    for g, v in d.items():
        fam[FAMILY[g]] = max(fam.get(FAMILY[g], 0), v)
    worst = max(fam.values())
    ok = worst <= TOL and minx > .02
    return {"familles": {k: round(v, 3) for k, v in fam.items()}, "pire": round(worst, 3), "epaule": round(near, 3), "min_x": round(minx, 3), "ok": ok}


# ---------------------------------------------------------------- recherche des angles de repli
def frame_q(d, n):
    d = Vector(d).normalized()
    n = Vector(n)
    n = (n - d * n.dot(d)).normalized()
    return Matrix((d, n, d.cross(n))).transposed()


def rotvec(v):
    a = v.length
    return Matrix.Identity(3) if a < 1e-9 else Matrix.Rotation(a, 3, v / a)


def semis(names_prefix, n, seed=5):
    """n points tirés au hasard (selon l'aire) sur les pièces dont le nom commence par un des préfixes, au repos."""
    tri = []
    for part, lst in PIECES.items():
        if part.split("_")[0] in names_prefix:
            for g, _ in lst:
                tri.append(np.asarray(g.V, float)[g.T])
    T = np.concatenate(tri)
    ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
    rng = np.random.default_rng(seed)
    i = rng.choice(len(T), n, p=ar / ar.sum())
    u, v = rng.random(n), rng.random(n)
    fl = u + v > 1
    u[fl], v[fl] = 1 - u[fl], 1 - v[fl]
    return (T[i, 0] + (T[i, 1] - T[i, 0]) * u[:, None] + (T[i, 2] - T[i, 0]) * v[:, None]).astype(np.float32)


def cases(P, res=.05):
    k = np.floor(P[:, 1:] / res).astype(np.int64)
    return len(np.unique(k[:, 0] * 1000 + k[:, 1]))


def solve_fold(w, hinges, ratio, flancx, iters=5, haut=.34, verbose=True, graines=(), poids_aire=26):
    """Angles de repli : aile rangée, étroite, le long du flanc et montant vers le haut du dos, sans rien traverser
    avec une marge de battement de ±0,12 aux trois stades. ratio : aire de profil aile / corps visée (adulte) ;
    flancx : demi-largeur du flanc."""
    cloud = wing_cloud(hinges, limit=750)
    area_pts = {g: semis((g,), 2600) for g in ("WingR", "WingR2")}
    body_area = cases(semis(("Body",), 30000))
    S_, W = w.S, w.W
    d_arm0, d_hand0 = W - S_, w.pt(w.tips[0]) - W
    dK = (w.pt(w.tips[-1]) - W).normalized()

    def rots(ad, an, hd, hn):
        Ra = frame_q(ad, an) @ frame_q(d_arm0, w.N).transposed()
        Rm = frame_q(hd, hn) @ frame_q(d_hand0, w.N).transposed()
        return Ra, Ra.transposed() @ Rm

    def cost(ra, rh, dev=0.0, fin=True):
        if ra.to_quaternion().angle > 2.95 or rh.to_quaternion().angle > 2.95:
            return 99.0, None
        fold_ = {"arm": blender_to_angles(ra), "hand": blender_to_angles(rh)}
        c = .03 * dev
        for st in STAGES:
            k = STAGES[st].get("Wing", 1)
            for f, wg_, weight in ((1.0, 0.0, 1.0), (1.0, -.13, .55), (1.0, .13, .55), (.5, 0.0, .2), (.25, 0.0, .1)):
                if not fin and (wg_ or f < 1):
                    continue
                M = pose(hinges, fold_, st, f, wg_)
                P = np.concatenate([apply_(M[g], v) for g, v in cloud.items()])
                zone = np.linalg.norm(P - A(*S_), axis=1) < SHOULDER * k * .9
                d = np.full(len(P), 9.0)
                for g in OBST:
                    d = np.minimum(d, group_dist(g, M.get(g, Matrix.Identity(4)), P))
                bad = np.maximum(.020 - d[~zone], 0)
                c += weight * (220 * float(bad.mean()) + 40 * float(bad.max()) + 6 * float((bad > .012).mean()))
                if f == 1:                      # aile gauche et aile droite ne se touchent pas, même en battant de ±0,13
                    c += weight * 50 * float(np.maximum(.10 - P[~zone, 0], 0).max())
                if f < 1 or wg_:
                    continue
                Q = P[~zone]
                c += 5 * float(np.maximum(.42 - P[:, 2], 0).max())                              # pointe basse
                c += 9 * float(np.maximum(P[:, 2] - (S_.z + haut + .22 * (k - 1)), 0).max()) + 22 * float(np.maximum(P[:, 2] - (S_.z + haut * .7 + .22 * (k - 1)), 0).mean())      # pas dressée
                over = np.maximum(P[:, 0] - (flancx + .20), 0)                                    # pas évasée
                c += 30 * float(over.mean()) + 14 * float(over.max())
                na, nh = ra @ w.N, ra @ rh @ w.N
                c += 1.2 * max(0, abs(na.z) - .70) + 1.2 * max(0, abs(nh.z) - .55)
                tipdir = (ra @ rh @ d_hand0).normalized()
                c += 1.6 * (1 + tipdir.y) + 1.5 * max(0.0, tipdir.z + .05) + 1.0 * max(0.0, -tipdir.z - .55)   # vers la base de la queue
                c += 1.6 * (1 - dK.dot(rh @ dK))                                                  # membranes jointes
                Wp = apply_(M["WingR"], A(*W)[None])[0]
                c += 1.5 * max(0.0, (S_.z + .12 * k) - float(Wp[2]))                              # poignet haut
                c += 2.0 * max(0.0, (S_.y - float(Wp[1])) - .22 * k) + 2.0 * max(0.0, float(Wp[1]) - S_.y - .08 * k)   # près de l'épaule
                if st == "Adulte":
                    PA = np.concatenate([apply_(M[g], v) for g, v in area_pts.items()])
                    c += poids_aire * max(0.0, cases(PA) / body_area - ratio * .90) + .3 * cases(PA) / body_area
        return c, fold_

    starts = []
    for tilt in (.15, .5, .9):
        for ady, adz in ((-.75, .45), (-.45, .80), (-.95, .10), (-.15, .95)):
            for ax in (.20, .55):
                for hz in (-.05, -.35, -.65):
                    ra, rh = rots((ax, ady, adz), (-1, 0, -tilt), (.08, -1, hz), (-1, 0, -tilt))
                    starts.append((cost(ra, rh, fin=False)[0], len(starts), ra, rh))
    for tilt in (.25, .6):
        for up in (-.3, 0, .35):
            ra = frame_q((0, -1, up), (-1, 0, -tilt)) @ frame_q(w.U, w.N).transposed()
            for a in (-.5, 0.0, .5):
                rh = Matrix.Rotation(a, 3, w.N)
                starts.append((cost(ra, rh, fin=False)[0], len(starts), ra, rh))
    starts.sort(key=lambda s: s[0])
    rng = np.random.default_rng(7)
    keep = [(cost(s_[2], s_[3])[0], s_[1], s_[2], s_[3]) for s_ in starts[:14]]
    keep.sort(key=lambda s: s[0])
    results = []
    # graines : replis déjà connus comme bons, affinés en plus des meilleurs départs
    seeds = [(0, 0, angles_to_blender(g["arm"], 1), angles_to_blender(g["hand"], 1)) for g in graines]
    for _, _, ra0, rh0 in keep[:3] + seeds:
        rm0 = ra0 @ rh0

        def at(x):
            ra = rotvec(Vector(x[:3])) @ ra0
            rm = rotvec(Vector(x[3:])) @ rm0
            return cost(ra, ra.transposed() @ rm, float(np.dot(x, x)))
        x = np.zeros(6)
        best, fold_ = at(x)
        h = .32
        for it in range(iters):
            moved, n = True, 0
            while moved and n < 4:
                moved, n = False, n + 1
                moves = [s * np.eye(6)[i] for i in range(6) for s in (h, -h)]
                moves += [m / np.linalg.norm(m) * h for m in rng.normal(size=(8, 6))]
                for m in moves:
                    c, fo = at(x + m)
                    if c < best - 1e-4:
                        best, x, fold_, moved = c, x + m, fo, True
            h *= .55
        results.append((best, fold_))
        if verbose:
            print(f"[repli] depart cout={best:.3f} ecart={np.linalg.norm(x):.2f}")
    fold_ = min(results, key=lambda r: r[0])[1]
    M = pose(hinges, fold_, "Adulte", 1)
    PA = np.concatenate([apply_(M[g], v) for g, v in area_pts.items()])
    print(f"[repli] adulte : aire profil {cases(PA) / body_area:.2f} bas {PA[:, 2].min():.2f} x {PA[:, 0].max():.2f} y {PA[:, 1].min():.2f}..{PA[:, 1].max():.2f} z haut {PA[:, 2].max():.2f}")
    return {k: [round(a, 4) for a in v] for k, v in fold_.items()}


# ---------------------------------------------------------------- mesures d'aile (docs/DRAGON_WINGS.md)
# Deux barèmes : « modelee », l'aile telle qu'elle sort du modeleur (avant la pose v3) ; « ouverte », la pose ouverte
# du standard v3, celle qu'on voit dans le jeu.
WING_LIMITS = {
    "modelee": {"inclinaison": (15, 35), "montee": (8, 28), "montee_de_face": (8, 28), "recul": (5, 35), "X_sur_Y": (2, 99),
                "Z_sur_X": (.4, 99), "envergure_adulte10_studs": (0, 17.5)},
    "ouverte": {"inclinaison": (55, 60), "montee": (15, 36), "montee_de_face": (15, 40), "recul": (5, 35), "X_sur_Y": (1.1, 99),
                "Z_sur_X": (.35, 99), "envergure_adulte10_studs": (0, 17.5)},
}


def wing_measures(objs, hinges, side="R", bareme="modelee"):
    P, T, k = [], [], 0
    for o in objs:
        if o.name.split("_")[0] not in ("Wing" + side, "Wing" + side + "2"):
            continue
        me = o.data
        me.calc_loop_triangles()
        v = np.array([tuple(o.matrix_world @ p.co) for p in me.vertices])
        t = np.array([tuple(x.vertices) for x in me.loop_triangles])
        P.append(v), T.append(t + k)
        k += len(v)
    P, T = np.concatenate(P), np.concatenate(T)
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    ar = np.linalg.norm(n, axis=1)
    n = n / (ar[:, None] + 1e-12)
    w, V_ = np.linalg.eigh((n * ar[:, None]).T @ n)
    nd = V_[:, -1]
    S_ = np.array(hinges["Wing" + side])
    q = P - S_
    far = q[np.argmax(np.linalg.norm(q, axis=1))]
    sx = 1 if side == "R" else -1
    ext = P.max(0) - P.min(0)
    hx, tip = abs(S_[0]), float(np.abs(P[:, 0]).max())
    half = hx + (tip - hx) * 1.85
    m = {"inclinaison": math.degrees(math.acos(min(1, abs(nd[2])))),
         "montee": math.degrees(math.atan2(far[2], math.hypot(far[0], far[1]))),
         "montee_de_face": math.degrees(math.atan2(far[2], sx * far[0])),
         "recul": math.degrees(math.atan2(-far[1], sx * far[0])),
         "X_sur_Y": ext[0] / ext[2], "Z_sur_X": ext[1] / ext[0],
         "envergure_adulte10_studs": 2 * half * 3 * 1.05 * 1.27}
    m = {k: round(float(v), 2) for k, v in m.items()}
    fails = [k for k, (a, b) in WING_LIMITS[bareme].items() if not a <= m[k] <= b]
    return m, fails


# ---------------------------------------------------------------- finitions
def compact():
    """Retire les sommets sans face et les triangles écrasés."""
    # les quatre pattes touchent le sol à la même hauteur : la semelle la plus haute est descendue, rien ne passe dessous
    for leg in ("LegFL", "LegFR", "LegBL", "LegBR"):
        names = [n for n in PIECES if n.startswith(leg + "_")]
        if not names:
            continue
        low = min(float(g.V[g.T, 2].min()) for n in names for g, _ in PIECES[n])
        for n in names:
            for g, _ in PIECES[n]:
                z = g.V[:, 2]
                if low > 0:
                    z = z - low * np.clip(1 - (z - low) / .15, 0, 1)
                g.V[:, 2] = np.maximum(z, 0)
    for name, lst in PIECES.items():
        out = []
        for g, paint in lst:
            V_, T = np.asarray(g.V, np.float64), g.T
            ar = np.linalg.norm(np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]), axis=1) / 2
            T = T[ar > 4e-9]
            used = np.unique(T)
            re = np.full(len(g.V), -1)
            re[used] = np.arange(len(used))
            out.append((Geo(g.V[used], re[T], g.N[used], g.P[used]), paint))
        PIECES[name] = out


def checks(parts, rig, fold_, cloud, stem):
    tot, worst_mesh, degen, loose = 0, 0, 0, 0
    pts = {}
    print(f"[s8] ---- {stem} : pièces")
    for o in sorted(parts, key=lambda o: o.name):
        o.data.calc_loop_triangles()
        n = len(o.data.loop_triangles)
        tot += n
        worst_mesh = max(worst_mesh, n)
        degen += sum(1 for p in o.data.polygons if p.area < 1e-9)
        used = {i for p in o.data.polygons for i in p.vertices}
        loose += len(o.data.vertices) - len(used)
        pts[o.name] = np.array([tuple(v.co) for v in o.data.vertices])
        print(f"[s8]   {o.name:18s} {n}")
    res = {"triangles": tot, "pieces": len(parts), "max_par_maillage": worst_mesh, "faces_degenerees": degen, "points_isoles": loose}
    allp = np.concatenate(list(pts.values()))
    res["taille_unites"] = [round(float(v), 2) for v in allp.max(0) - allp.min(0)]
    res["sol_pattes"] = {g: round(float(min(v[:, 2].min() for n, v in pts.items() if n.startswith(g + "_"))), 4) for g in ("LegFL", "LegFR", "LegBL", "LegBR")}
    err = 0.0
    for n, v in pts.items():
        g, mat = n.split("_", 1)
        if g[-1] == "R" or g.endswith("R2"):
            o2 = n.replace("R_", "L_", 1) if g[-1] == "R" else n.replace("R2_", "L2_", 1)
            a, b = v * (-1, 1, 1), pts[o2]
            err = max(err, max(float(np.sqrt(((b - q) ** 2).sum(1)).min()) for q in a))
    res["erreur_miroir"] = round(err, 6)
    for g, h in rig.items():
        assert any(n.startswith(g + "_") for n in pts), "articulation sans pièce : " + g
    print("[s8] géométrie", res)
    m, fails = wing_measures(parts, rig)
    mL, failsL = wing_measures(parts, rig, "L")
    print("[s8] aile droite", m, "ECHECS" if fails else "conforme", fails)
    print("[s8] aile gauche", mL, "ECHECS" if failsL else "conforme", failsL)
    res["aile"], res["aile_echecs"] = m, fails + failsL
    # intersections
    res["intersections"] = {}
    for st in STAGES:
        lst = [("repliee", dict(f=1.0))] + [(f"ouverte w={w:+.2f}", dict(wing=w)) for w in (-.35, 0.0, .3, .6)] \
            + [(f"ouverte w2={w:+.2f}", dict(wing2=w)) for w in (-.25, .35)]
        for name, kw in lst:
            r = report(rig, fold_, cloud, st, **kw)
            res["intersections"][f"{st} {name}"] = r
            print(f"[s8] {st:9s} {name:17s} {'ok ' if r['ok'] else 'NON'} pire={r['pire']:.3f} {r['familles']} épaule={r['epaule']:.3f} min_x={r['min_x']:.2f}")
    # plage de battement sûre aux trois stades (autour de 0)
    safe = {}
    for st in STAGES:
        lo = hi = 0.0
        while lo > -1.4 and report(rig, fold_, cloud, st, wing=lo - .05)["ok"]:
            lo -= .05
        while hi < 1.4 and report(rig, fold_, cloud, st, wing=hi + .05)["ok"]:
            hi += .05
        safe[st] = (round(lo, 2), round(hi, 2))
    res["battement_sur"] = [max(v[0] for v in safe.values()), min(v[1] for v in safe.values())]
    print("[s8] battement sûr par stade", safe, "commun", res["battement_sur"])
    # repli à mi-course, pour information
    res["mi_repli"] = {st: report(rig, fold_, cloud, st, f=.5)["pire"] for st in STAGES}
    print("[s8] mi-repli (information), pire profondeur", res["mi_repli"])
    return res


def save_blend(path, parts, rig):
    """.blend éditable : collections par partie, repères des articulations et lumières dans Reference."""
    sc = bpy.context.scene
    cols = {}
    for n in ("Body", "Head", "Wings", "Legs", "Tail", "Reference"):
        cols[n] = bpy.data.collections.new(n)
        sc.collection.children.link(cols[n])

    def move(o, c):
        for u in list(o.users_collection):
            u.objects.unlink(o)
        cols[c].objects.link(o)
    for o in parts:
        g = o.name.split("_")[0]
        move(o, "Wings" if g.startswith("Wing") else "Legs" if g.startswith("Leg") else "Tail" if g.startswith("Tail") else g)
    for g, h in rig.items():
        e = bpy.data.objects.new("Hinge_" + g, None)
        e.location, e.empty_display_size = h, .08
        cols["Reference"].objects.link(e)
    for o in list(sc.collection.objects):
        move(o, "Reference")
    for me in list(bpy.data.meshes):
        if not me.users:
            bpy.data.meshes.remove(me)
    bpy.context.preferences.filepaths.save_version = 0          # pas de fichier .blend1
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path), compress=True, copy=True)


# ---------------------------------------------------------------- rendus
def montage(cells, cols, path, pad_=2):
    h, w = cells[0].shape[:2]
    rows = (len(cells) + cols - 1) // cols
    out = np.ones((rows * h, cols * w, 4), np.float32)
    for i, c in enumerate(cells):
        r, k = divmod(i, cols)
        y = (rows - 1 - r) * h
        out[y + pad_:y + h - pad_, k * w + pad_:(k + 1) * w - pad_] = c[pad_:-pad_, pad_:-pad_]
    im = bpy.data.images.new("M", cols * w, rows * h)
    im.pixels = out.ravel()
    im.filepath_raw = os.path.abspath(path)
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def grab(cam, loc, tgt, size):
    path = os.path.join(tempfile.gettempdir(), f"s8_{os.getpid()}.png")
    shoot(cam, loc, tgt, path)
    im = bpy.data.images.load(path)
    a = np.array(im.pixels[:], np.float32).reshape(size, size, 4)
    bpy.data.images.remove(im)
    return a


def posed_points(parts, base, M):
    for o in parts:
        o.matrix_world = M[o.name.split("_")[0]] @ base[o.name]
    bpy.context.view_layer.update()
    return [o.matrix_world @ v.co for o in parts for v in o.data.vertices]


def work_sheet(path, parts, rig, fold_, size=420):
    """Planche de travail : livre, visage, face, profil, dessus, dos, replié (livre, profil, dessus), adulte."""
    paint_materials(True)
    cam = studio(size, 14)
    base = {o.name: o.matrix_world.copy() for o in parts}
    head = Vector(rig["Head"])
    cells = []
    views = [("Bebe", 0, "book"), ("Bebe", 0, "face"), ("Bebe", 0, (0, 7, 1.6)), ("Bebe", 0, (7, 0, 1.2)),
             ("Bebe", 0, (0, -.3, 8)), ("Bebe", 0, (-3.4, -4.8, 3.0)), ("Bebe", 1, "book"), ("Bebe", 1, (7, 0, 1.6)),
             ("Bebe", 1, (-3.4, -4.8, 3.6)), ("Adulte", 0, (4.6, 6, 3.4)), ("Adulte", 1, (6, 3.0, 2.4)), ("Adulte", 1, (-1.5, -5, 5))]
    for st, f, loc in views:
        pts = posed_points(parts, base, pose(rig, fold_, st, f))
        if loc == "face":
            tgt, lens, loc = head + V(0, .42, .24), 66, head + V(1.9, 2.75, .65)
        else:
            if loc == "book":
                loc = book(pts)[0]
            tgt, lens = fit(loc, pts, .92)
        cam.data.lens = lens
        cells.append(grab(cam, V(*loc), tgt, size))
    montage(cells, 4, path)
    posed_points(parts, base, pose(rig, fold_))
    for o in parts:
        o.matrix_world = base[o.name]


def nettoyer(V_, T, N):
    """Triangles écrasés retirés, faces voisines tournées dans le même sens. Renvoie (T, normales par coin)."""
    _, inv = np.unique(np.round(V_ / 2e-5).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.ravel()
    W = inv[T]
    ar = np.linalg.norm(np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]), axis=1) / 2
    ok = (ar > 3e-8) & (W[:, 0] != W[:, 1]) & (W[:, 1] != W[:, 2]) & (W[:, 0] != W[:, 2])
    T, W = T[ok], W[ok]
    edges = {}
    for f, t in enumerate(W.tolist()):
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            edges.setdefault((min(a, b), max(a, b)), []).append((f, 1 if a < b else -1))
    adj = [[] for _ in range(len(T))]
    for l in edges.values():
        if len(l) == 2:
            (f, x), (g, y) = l
            adj[f].append((g, x == y))
            adj[g].append((f, x == y))
    flip = np.zeros(len(T), int) - 1
    fn = np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]])
    vote = (fn * N[T].mean(1)).sum(1)
    for f0 in range(len(T)):
        if flip[f0] >= 0:
            continue
        flip[f0] = 0
        comp, stack = [f0], [f0]
        while stack:
            f = stack.pop()
            for g, diff in adj[f]:
                if flip[g] < 0:
                    flip[g] = flip[f] ^ int(diff)
                    comp.append(g)
                    stack.append(g)
        comp = np.array(comp)
        if (vote[comp] * np.where(flip[comp] == 1, -1, 1)).sum() < 0:
            flip[comp] ^= 1
    m = flip == 1
    T = T.copy()
    T[m] = T[m][:, ::-1]
    fn = unit(np.cross(V_[T[:, 1]] - V_[T[:, 0]], V_[T[:, 2]] - V_[T[:, 0]]))
    CN = N[T]                                    # normale par coin : celle du sommet, sauf si elle contredit la face
    bad = (CN * fn[:, None, :]).sum(2) < .15
    CN = np.where(bad[:, :, None], fn[:, None, :], CN)
    return T, CN


def assemble8(dark):
    """Comme assemble() de dragon_s7, avec nettoyage des faces et normales par coin."""
    objs = []
    for name, lst in PIECES.items():
        V_, T, N, C, k = [], [], [], [], 0
        for g, paint in lst:
            P = g.P.astype(np.float32)
            ao = shade_at(P, g.N) if SOLIDS else np.ones(len(P))
            c = mix(dark, W1, ao)
            if paint:
                c = c * paint(P, g.N)
            V_.append(np.asarray(g.V, float)), T.append(g.T + k), N.append(g.N), C.append(c)
            k += len(g.V)
        V_, T, N, C = (np.concatenate(x) for x in (V_, T, N, C))
        T, CN = nettoyer(V_, T, N)
        used = np.unique(T)
        re = np.full(len(V_), -1)
        re[used] = np.arange(len(used))
        V_, N, C, T = V_[used], N[used], C[used], re[T]
        me = to_mesh(V_, T)
        me.name = name
        me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
        ca = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        rgba = np.ones((T.size, 4), np.float32)
        rgba[:, :3] = np.clip(C, 0, 1)[T.ravel()]
        ca.data.foreach_set("color", rgba.ravel())
        me.normals_split_custom_set([tuple(n) for n in CN.reshape(-1, 3)])
        me.materials.append(PALETTE[name.split("_", 1)[1]])
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        objs.append(o)
    return objs


def finish_s8(stem, species, out, rig, fold_, mats, dark, v3=None):
    """Assemble, contrôle, exporte, range le .blend, puis aperçus (ou planche de travail si S8_WORK=1).
    v3 : réglage de pose_s8 (pose ouverte, éventail fermé, export à plat) ; sans lui, ancien format."""
    compact()
    cloud = wing_cloud(rig)
    parts = assemble8(dark)
    if v3:
        return finir_v3(stem, species, out, parts, rig, v3, mats)
    res = checks(parts, rig, fold_, cloud, stem)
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


def finir_v3(stem, species, out, parts, rig, v3, mats):
    """Fin de livraison version 3 (commune aux ailes neuves des S7 et aux S8 complets)."""
    from pose_s8 import livrer_v3
    H, res = livrer_v3(stem, species, out, parts, rig, v3, mats)
    json.dump(res, open(os.path.join(os.environ.get("S8_LOG", tempfile.gettempdir()), stem + "_controles.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    if os.environ.get("S8_NORENDER"):
        return res
    paint_materials(True)
    pts = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    cam = studio(800, 32)
    for name, loc in (("preview", book(pts)[0]), ("hero", V(*HERO[0])), ("side", V(6.4, -.2, 1.35)), ("back", V(-3.5, -4.9, 3.0))):
        tgt, cam.data.lens = fit(loc, pts)
        shoot(cam, loc, tgt, os.path.join(out, f"{stem}_{name}.png"))
    save_blend(os.path.join(out, stem + ".blend"), parts, {k: Vector(h) for k, h in H.items()})
    return res
