# Dragon Haven : outils des dragons « S2 » (seconde série, un style propre à chaque espèce).
# Complète dragon_common.py sans le modifier : volumes lissés le long d'un axe (Loft), ailes et
# nageoires profilées (Foil), plumes, blocs de pierre taillée, œil commun à toutes les espèces,
# simulation des poses de DragonRig, contrôles et rendus.
# Règles inchangées : +Y = avant, Z = haut, sol à z = 0, pièces <Groupe>_<Matière>, 3 studs par unité.
# Les rendus sont faits par Cycles sur le processeur : la carte graphique reste libre pour Studio.
import bpy, bmesh, math, json, os
from mathutils import Vector, Matrix
from dragon_common import *
from dragon_common import PALETTE, PARTS

UP, FWD, BACK, RIGHT = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0)), Vector((1, 0, 0))


# ---------------------------------------------------------------- maillages de base
def obj_from_bm(name, bm, flat=False, deg=50):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if flat:
        lp_shade_flat(o)
    else:
        smooth_angle(o, deg)
    return o


def mirror(o):
    """Copie symétrique (x -> -x), faces remises à l'endroit."""
    o2 = o.copy()
    o2.data = o.data.copy()
    bpy.context.collection.objects.link(o2)
    for v in o2.data.vertices:
        v.co.x = -v.co.x
    o2.data.flip_normals()
    return o2


def both(group, mat, o):
    """Membre pair : o est construit à droite (+X) ; ajoute <group>R_<mat> et son miroir <group>L_<mat>."""
    add(f"{group}L_{mat}", mirror(o))
    add(f"{group}R_{mat}", o)


def sym(part, o):
    """Détail pair d'une pièce centrale (tête, corps) : l'objet et son miroir dans la même pièce."""
    add(part, mirror(o))
    add(part, o)


def catmull(vals, t):
    """Interpolation de Catmull-Rom (nombres ou vecteurs), t de 0 à 1 sur toute la liste."""
    n = len(vals) - 1
    x = min(max(t, 0.0), 1.0) * n
    i = min(int(x), n - 1)
    f = x - i
    p1, p2 = vals[i], vals[i + 1]
    p0 = vals[i - 1] if i > 0 else p1 * 2 - p2
    p3 = vals[i + 2] if i + 2 <= n else p2 * 2 - p1
    return (p1 * 2 + (p2 - p0) * f + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * f * f
            + (p1 * 3 - p0 - p2 * 3 + p3) * f ** 3) * 0.5


class Loft:
    """Volume lissé le long d'un axe. keys : (centre, demi-largeur, rayon dessus, rayon dessous, p),
    p = 2 pour une section ronde, plus grand pour une section carrée.
    fwd=True : l'axe va vers l'avant (corps, tête) ou vers le bas (pattes, « dessus » = avant).
    fwd=False : l'axe va vers l'arrière (queue). Angle a en degrés : 0 dessus, 90 droite, 180 dessous."""

    def __init__(self, keys, fwd=True):
        self.C = [Vector(k[0]) for k in keys]
        self.R = [[k[j] for k in keys] for j in (1, 2, 3)]
        self.pw = [k[4] if len(k) > 4 else 2.0 for k in keys]
        self.sg = 1 if fwd else -1

    def center(self, s):
        return catmull(self.C, s)

    def frame(self, s):
        T = (self.center(min(1, s + 0.01)) - self.center(max(0, s - 0.01))).normalized() * self.sg
        S = (RIGHT - T * T.x).normalized()
        return S, S.cross(T)

    def point(self, s, a, lift=0.0):
        S, U = self.frame(s)
        rx, ru, rd = (max(0.002, catmull(r, s)) for r in self.R)
        q = 2 / catmull(self.pw, s)
        a = math.radians(a)
        sn, cs = math.sin(a), math.cos(a)
        x = math.copysign(abs(sn) ** q, sn) * rx
        y = math.copysign(abs(cs) ** q, cs) * (ru if cs > 0 else rd)
        p = self.center(s) + S * x + U * y
        return p + self.normal(s, math.degrees(a)) * lift if lift else p

    def normal(self, s, a):
        e, h = 1e-2, 3.0
        n = (self.point(min(1, s + e), a) - self.point(max(0, s - e), a)).cross(
            self.point(s, a + h) - self.point(s, a - h))
        n = n.normalized() if n.length > 1e-9 else UP
        return n if n.dot(self.point(s, a) - self.center(s)) >= 0 else -n

    def mesh(self, name, n=20, seg=20, s0=0.0, s1=1.0, flat=False, deform=None, deg=60, phase=0.0):
        bm = bmesh.new()
        rings = []
        for i in range(n + 1):
            s = s0 + (s1 - s0) * i / n
            ring = [self.point(s, 360 * j / seg + phase) for j in range(seg)]
            if deform:
                ring = [deform(p) for p in ring]
            rings.append([bm.verts.new(p) for p in ring])
        for r0, r1 in zip(rings, rings[1:]):
            for j in range(seg):
                bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
        for r, s in ((rings[0], s0), (rings[-1], s1)):
            c = bm.verts.new(self.center(s))
            for j in range(seg):
                bm.faces.new((r[j], r[(j + 1) % seg], c))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return obj_from_bm(name, bm, flat, deg)

    def patch(self, name, s0, s1, a0, a1, ns=3, na=8, lift=0.012, sink=0.02, dome=0.0, flat=False, deg=35):
        """Plaque en relief posée sur le volume : dessus décollé de lift, bords plongés dans la peau
        (pas de face cachée). s0, s1 peuvent dépendre de l'angle, a0, a1 de la position (fonctions)."""
        fn = lambda v, x: v(x) if callable(v) else v
        bm = bmesh.new()

        def at(i, j, l):
            u, v = i / ns, j / na
            sm = fn(s0, v) + (fn(s1, v) - fn(s0, v)) * u
            am = fn(a0, u) + (fn(a1, u) - fn(a0, u)) * v
            return self.point(sm, am, l)
        g = [[bm.verts.new(at(i, j, lift + dome * math.sin(math.pi * i / ns) * math.sin(math.pi * j / na)))
              for j in range(na + 1)] for i in range(ns + 1)]
        for i in range(ns):
            for j in range(na):
                bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
        rim = ([(i, 0) for i in range(ns)] + [(ns, j) for j in range(na)]
               + [(i, na) for i in range(ns, 0, -1)] + [(0, j) for j in range(na, 0, -1)])
        low = [bm.verts.new(at(i, j, -sink)) for i, j in rim]
        m = len(rim)
        for k in range(m):
            (i, j), (i2, j2) = rim[k], rim[(k + 1) % m]
            bm.faces.new((g[i][j], low[k], low[(k + 1) % m], g[i2][j2]))
        # sens des faces : la première face du dessus doit regarder vers l'extérieur
        bm.normal_update()
        bm.faces.ensure_lookup_table()
        f = bm.faces[(ns // 2) * na + na // 2]
        mid = self.normal((fn(s0, .5) + fn(s1, .5)) / 2, (fn(a0, .5) + fn(a1, .5)) / 2)
        if f.normal.dot(mid) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return obj_from_bm(name, bm, flat, deg)


class Foil:
    """Aile ou nageoire profilée : at(u) -> (bord d'attaque, bord de fuite, normale, épaisseur),
    u de 0 (attache) à 1 (bout), c de 0 (bord d'attaque) à 1 (bord de fuite)."""

    def __init__(self, at):
        self.at = at

    def point(self, u, c, side=1, lift=0.0):
        le, te, n, th = self.at(u)
        prof = 2.6 * math.sqrt(max(0, c)) * (1 - c)
        n = Vector(n).normalized()
        return Vector(le).lerp(Vector(te), c) + n * side * (th * prof / 2 + lift)

    def mesh(self, name, c0=0.0, c1=1.0, nu=14, nc=6, u0=0.0, u1=1.0, sides=(1, -1), deg=60, tip=1.0):
        """tip > 1 : sections resserrées vers le bout, pour une pointe bien ronde."""
        ut = lambda x: u0 + (u1 - u0) * (1 - (1 - x) ** tip)
        bm = bmesh.new()
        for side in sides:
            # points resserrés vers le bord d'attaque pour un bord bien rond
            cs = [c0 + (c1 - c0) * (k / nc) ** (1.5 if c0 == 0 else 1) for k in range(nc + 1)]
            g = [[bm.verts.new(self.point(ut(i / nu), c, side)) for c in cs] for i in range(nu + 1)]
            fs, vote = [], 0
            for i in range(nu):
                up = Vector(self.at(ut((i + .5) / nu))[2]) * side
                for j in range(nc):
                    f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
                    f.normal_update()
                    fs.append(f)
                    vote += f.normal.dot(up) * f.calc_area()
            if vote < 0:
                bmesh.ops.reverse_faces(bm, faces=fs)
        return obj_from_bm(name, bm, False, deg)


def ring_mark(name, surf, c, r, hole=0.0, seg=14, lift=0.008, sink=0.006, stretch=1.0, along=FWD):
    """Marque ronde (disque bombé ou anneau) plaquée sur une surface : ocelles, taches."""
    p, n = surf.snap(c)
    ex = (Vector(along) - n * Vector(along).dot(n)).normalized()
    ey = n.cross(ex)
    bm = bmesh.new()

    def loop(rad, l):
        out = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            q, qn = surf.snap(p + (ex * math.cos(a) * stretch + ey * math.sin(a)) * rad)
            out.append(bm.verts.new(q + n * l))
        return out
    loops = [loop(r, -sink), loop((r + hole) / 2 if hole else r * 0.72, lift)]
    if hole:
        loops.append(loop(hole, -sink))
    for a, b in zip(loops, loops[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if not hole:
        top = bm.verts.new(p + n * lift * 1.25)
        for k in range(seg):
            bm.faces.new((loops[-1][k], loops[-1][(k + 1) % seg], top))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(n) < 0:
            f.normal_flip()
    return obj_from_bm(name, bm, False, 50)


# ---------------------------------------------------------------- plumes
def feather(name, base, d, n, length, width, bend=0.0, split=None, thick=0.012, sweep=0.0, pointy=False):
    """Plume : lame à arête centrale, courbée vers n (bend) et dans son plan (sweep).
    split : fraction de la longueur où commence la pointe d'une autre couleur.
    Renvoie [plume] ou [plume, pointe]."""
    d = Vector(d).normalized()
    n = (Vector(n) - d * Vector(n).dot(d)).normalized()
    b = d.cross(n)
    prof = ([(0, .3), (.2, .75), (.45, 1), (.7, .78), (.88, .4), (1, 0)] if pointy
            else [(0, .3), (.22, .72), (.5, .95), (.75, 1), (.92, .66), (1, 0)])
    if split is None and length < .3:   # petite plume entière : une section de moins
        prof = [prof[0], prof[2], prof[3], prof[5]] if not pointy else [prof[0], prof[2], prof[4], prof[5]]
    cut = None if split is None else min(range(1, 5), key=lambda k: abs(prof[k][0] - split))

    def ring(t, w):
        c = Vector(base) + d * length * t + n * bend * length * t * t + b * sweep * length * t * t
        w *= width / 2
        h = thick * (0.35 + 0.65 * w / (width / 2 + 1e-9))
        return [c + b * w, c + n * h, c - b * w, c - n * h]
    out = []
    spans = [(0, len(prof) - 1)] if cut is None else [(0, cut), (cut, 5)]
    for i0, i1 in spans:
        bm = bmesh.new()
        rs = [[bm.verts.new(p) for p in ring(*prof[k])] for k in range(i0, i1 + 1)]
        for r0, r1 in zip(rs, rs[1:]):
            for j in range(4):
                bm.faces.new((r0[j], r0[(j + 1) % 4], r1[(j + 1) % 4], r1[j]))
        if i0 == 0:
            bm.faces.new(list(reversed(rs[0])))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
        # tous les quadrilatères tournent dans le même sens : un seul vote pour toute la plume
        bm.normal_update()
        vote = 0
        for f in bm.faces:
            m = f.calc_center_median()
            t = max(0, min(1, (m - Vector(base)).dot(d) / length))
            c = Vector(base) + d * length * t + n * bend * length * t * t + b * sweep * length * t * t
            vote += f.normal.dot(m - c) * f.calc_area()
        if vote < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        out.append(obj_from_bm(name, bm, True))
    return out


# ---------------------------------------------------------------- pierre taillée
def block(name, c, size, rot=(0, 0, 0), taper=(1, 1), rnd=None, jitter=0.0, bevel=0.018):
    """Bloc de pierre taillé : boîte biseautée, dessus rétréci (taper), coins légèrement irréguliers."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        if v.co.z > 0:
            v.co.x *= taper[0]
            v.co.y *= taper[1]
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if rnd and jitter:
            v.co += Vector([rnd.uniform(-jitter, jitter) for _ in range(3)])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    M = Matrix.Translation(Vector(c))
    for ax, a in zip("ZYX", (rot[2], rot[1], rot[0])):
        M = M @ Matrix.Rotation(math.radians(a), 4, ax)
    bm.transform(M)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(name, bm, True)


def slab(name, c, rx, ry, h, rnd, sides=11, power=3.0, tilt=0.0, bevel=0.02, rough=0.06):
    """Strate : dalle au contour irrégulier (superellipse), dessus biseauté, inclinée de tilt (degrés, axe X)."""
    outline = []
    off = rnd.uniform(0, 1)
    for k in range(sides):
        a = 2 * math.pi * (k + off + rnd.uniform(-.2, .2)) / sides
        q = 2 / power
        cs, sn = math.cos(a), math.sin(a)
        r = 1 + rnd.uniform(-rough, rough)
        outline.append(Vector((math.copysign(abs(cs) ** q, cs) * rx * r, math.copysign(abs(sn) ** q, sn) * ry * r, 0)))
    bm = bmesh.new()
    rings = []
    for z, ins in ((0, 0), (h - bevel, 0), (h, bevel)):
        rings.append([bm.verts.new(p - p.normalized() * ins + UP * z) for p in outline])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    bm.faces.new(rings[-1])
    bm.faces.new(list(reversed(rings[0])))
    bm.transform(Matrix.Translation(Vector(c)) @ Matrix.Rotation(math.radians(tilt), 4, "X"))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(name, bm, True)


def gem(name, base, d, length, radius, sides=6, neck=0.62, roll=0.0):
    """Cristal : prisme évasé puis pointe, planté dans base vers d."""
    d = Vector(d).normalized()
    ex = d.orthogonal().normalized()
    ey = d.cross(ex)
    bm = bmesh.new()
    rings = []
    for t, r in ((0, .72), (neck, 1.0)):
        rings.append([bm.verts.new(Vector(base) + d * length * t + (ex * math.cos(roll + 2 * math.pi * k / sides)
                      + ey * math.sin(roll + 2 * math.pi * k / sides)) * radius * r) for k in range(sides)])
    tip = bm.verts.new(Vector(base) + d * length)
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((rings[0][k], rings[0][k2], rings[1][k2], rings[1][k]))
        bm.faces.new((rings[1][k], rings[1][k2], tip))
    bm.faces.new(rings[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(name, bm, True)


# ---------------------------------------------------------------- œil commun (signature de la collection)
def eye_pair(c, n, r, look=(0.0, 0.0), lid=0.62, tilt=0.0, pupil=(0.5, 0.68), lid_mat="Skin", flat=False,
             height=1.12, lid_scale=1.1):
    """Paire d'yeux : grand iris de couleur vive, pupille sombre, reflet principal en haut et petit reflet
    en bas, paupière supérieure. C'est le point commun de toutes les espèces.
    c : centre de l'œil droit, n : direction du regard, r : rayon, lid : part recouverte par la paupière
    (0 = aucune), tilt : inclinaison en degrés (positif = coin intérieur bas, air décidé)."""
    c, n = Vector(c), Vector(n).normalized()
    f = (UP - n * n.z).normalized()          # haut de l'œil
    s = f.cross(n)                           # vers l'avant ou l'arrière selon le côté
    if s.dot(FWD) < 0:
        s = -s
    A = (s * r, f * r * height, n * r * 0.72)

    def surf(x, y, z, k=1.0):
        return c + (A[0] * x + A[1] * y + A[2] * z) * k

    def cap(name, px, py, ax, ay, k, seg, rings=2):
        """Calotte elliptique de l'ellipsoïde autour de (px, py), demi-angles ax, ay (radians)."""
        bm = bmesh.new()
        w = Vector((px, py, math.sqrt(max(0.05, 1 - px * px - py * py)))).normalized()
        e1 = (Vector((1, 0, 0)) - w * w.x).normalized()
        e2 = w.cross(e1)
        top = bm.verts.new(surf(*w, k))
        prev = None
        for i in range(1, rings + 2):
            t = min(i, rings) / rings
            kk = k if i <= rings else 0.97
            ring = []
            for j in range(seg):
                a = 2 * math.pi * j / seg
                off = e1 * math.cos(a) * math.tan(ax * t) + e2 * math.sin(a) * math.tan(ay * t)
                ring.append(bm.verts.new(surf(*(w + off).normalized(), kk)))
            for j in range(seg):
                j2 = (j + 1) % seg
                bm.faces.new((top, ring[j], ring[j2]) if prev is None else (prev[j], ring[j], ring[j2], prev[j2]))
            prev = ring
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        if sum(g.normal.dot(n) for g in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return obj_from_bm(name, bm, False, 60)

    ball = ellipsoid("Eye", (0, 0, 0), (1, 1, 1), 18, 11)
    for v in ball.data.vertices:
        v.co = surf(*v.co)
    if A[0].cross(A[1]).dot(A[2]) < 0:
        ball.data.flip_normals()
    sym("Head_Eye", ball)
    sym("Head_Pupil", cap("Pupil", look[0], look[1], pupil[0], pupil[1], 1.02, 16))
    sym("Head_Shine", cap("Shine", look[0] + 0.24, look[1] + 0.34, 0.2, 0.22, 1.045, 10))
    sym("Head_Shine", cap("Shine2", look[0] - 0.22, look[1] - 0.32, 0.1, 0.1, 1.045, 8, 1))
    if lid > 0:
        bm = bmesh.new()
        q = Matrix.Rotation(math.radians(-tilt), 3, "Z")
        rings, seg = [], 18
        for i in range(6):
            th = math.radians(8 + (lid * 105 - 8) * min(i, 4) / 4)
            k = lid_scale if i < 5 else 0.96
            ring = []
            for j in range(seg):
                a = 2 * math.pi * j / seg
                w = q @ Vector((math.sin(th) * math.cos(a), math.cos(th), math.sin(th) * math.sin(a)))
                ring.append(bm.verts.new(surf(*w, k)))
            rings.append(ring)
        for r0, r1 in zip(rings, rings[1:]):
            for j in range(seg):
                bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j]))
        bm.faces.new(rings[0])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        sym("Head_" + lid_mat, obj_from_bm("Lid", bm, flat, 60))


def mouth_line(path, r=0.009, part="Head_Pupil"):
    add(part, tube("Mouth", [Vector(p) for p in path], [r * (0.45 + 0.55 * math.sin(math.pi * k / (len(path) - 1)))
                                                        for k in range(len(path))], bevel_res=1, res_u=2))


# ---------------------------------------------------------------- pose du jeu (DragonBuilder + DragonRig)
STAGE = {"Baby": {}, "Juvenile": {"Head": .88, "Wing": 1.4, "Tail": 1.15, "Leg": 1.08},
         "Adult": {"Head": .78, "Wing": 1.85, "Tail": 1.3, "Leg": 1.15}}


def game_matrices(hinges, stage="Baby", t=None, mode="fly", span=1.0):
    """Matrice de chaque groupe, comme en jeu : échelle du stade autour des articulations, puis pose.
    t=None : pose de repos. Repère Roblox (x, z, -y) : rotation Y -> axe Z, rotation Z -> axe -Y."""
    H = {k: Vector(v) for k, v in hinges.items()}
    k = dict(STAGE[stage])
    if "Wing" in k or span != 1:
        k["Wing"] = k.get("Wing", 1) * span

    def scl(h, f):
        return Matrix.Translation(h) @ Matrix.Scale(f, 4) @ Matrix.Translation(-h)

    def rot(h, a, b, c):
        R = Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(b, 4, "Z") @ Matrix.Rotation(-c, 4, "Y")
        return Matrix.Translation(h) @ R @ Matrix.Translation(-h)
    M = {"Body": Matrix.Identity(4)}
    S = {}
    for g in ("Head", "WingL", "WingR", "LegFL", "LegFR", "LegBL", "LegBR"):
        if g in H:
            S[g] = scl(H[g], k.get(g[:4] if g[0] in "WH" else "Leg", 1))
    if "Tail1" in H:
        S["Tail1"] = S["Tail2"] = scl(H["Tail1"], k.get("Tail", 1))
        H["Tail2"] = S["Tail1"] @ H["Tail2"]
    if t is None:
        return {**M, **S}
    fly = mode == "fly"
    flap = (.25 + .5 * math.sin(t * 7)) if fly else (.12 + .08 * math.sin(t * 1.8))
    tuck = (.45 + .08 * math.sin(t * 7 + 1)) if fly else 0
    ang = {"Head": (.07 * math.sin(t * 1.3), .28 * math.sin(t * .55), .05 * math.sin(t * .8)),
           "WingL": (0, 0, -flap), "WingR": (0, 0, flap), "LegFL": (tuck, 0, 0), "LegFR": (tuck * .9, 0, 0),
           "LegBL": (-tuck, 0, 0), "LegBR": (-tuck * .9, 0, 0),
           "Tail1": (.06 * math.sin(t * 1.6 + .5), .2 * math.sin(t * 1.6), 0)}
    for g, a in ang.items():
        if g in S:
            M[g] = rot(H[g], *a) @ S[g]
    if "Tail1" in H:
        M["Tail2"] = rot(H["Tail1"], *ang["Tail1"]) @ rot(H["Tail2"], 0, .32 * math.sin(t * 1.6 - .9), 0) @ S["Tail2"]
    return M


# ---------------------------------------------------------------- contrôles
def check(parts, rig, stem):
    """Contrôles avant export : triangles, faces dégénérées, sol, articulations dans leur membre."""
    total, bad = 0, 0
    for o in sorted(parts, key=lambda o: o.name):
        n = lp_tris(o)
        total += n
        bad += sum(1 for p in o.data.polygons if p.area < 1e-9)
        print(f"[dragon]   {o.name:16s} {n}")
    V = {o.name: [v.co for v in o.data.vertices] for o in parts}
    pts = [p for l in V.values() for p in l]
    size = [max(p[k] for p in pts) - min(p[k] for p in pts) for k in range(3)]
    print(f"[dragon] {stem} total={total} pieces={len(parts)} degenerees={bad} "
          f"taille={[round(s, 2) for s in size]} zmin={min(p.z for p in pts):.3f}")
    for g, h in rig.items():
        d = min(((p - Vector(h)).length for n, l in V.items() if n.startswith(g + "_") for p in l), default=None)
        if d is None:
            print(f"[dragon] ATTENTION articulation {g} sans piece")
    if "WingR" in rig:
        hx = rig["WingR"][0]
        tip = max(p.x for n, l in V.items() if n.startswith("WingR_") for p in l)
        print(f"[dragon] {stem} envergure adulte niveau 10 = {2 * (hx + (tip - hx) * 1.85) * 3 * 1.05 * 1.27:.1f} studs"
              " (hors bonus de rarete)")


def write_palette(stem, out, materials):
    """Ajoute au _rig.json les couleurs (sRGB 0-255) et le matériau Roblox conseillé de chaque matière."""
    def srgb(c):
        return round(255 * (12.92 * c if c <= .0031308 else 1.055 * c ** (1 / 2.4) - .055))
    path = os.path.join(out, stem + "_rig.json")
    rig = json.load(open(path, encoding="utf-8"))
    rig["palette"] = {k: {"color": [srgb(c) for c in m.diffuse_color[:3]], "material": materials.get(k, "SmoothPlastic")}
                      for k, m in PALETTE.items()}
    json.dump(rig, open(path, "w", encoding="utf-8"), indent=1)


# ---------------------------------------------------------------- rendus (processeur seul)
def studio(size=640, samples=24):
    """Éclairage neutre commun à tous les rendus S2 et aux planches de comparaison."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 2
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = size
    w = bpy.data.worlds.new("S2")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.66, 0.72, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    sc.world = w
    for loc, e, s in (((2.5, 3.0, 4.2), 330, 2.5), ((-3.2, -2.4, 3.0), 200, 2)):
        bpy.ops.object.light_add(type="AREA", location=loc)
        l = bpy.context.active_object
        l.data.energy, l.data.size = e, s
        l.rotation_euler = (Vector((0, 0, 0.8)) - l.location).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.lens = 60
    sc.camera = cam
    return cam


def shoot(cam, loc, target, path):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


VIEWS = {"preview": (3.3, 4.3, 2.3), "side": (6.4, -0.35, 1.35), "back": (-3.5, -4.9, 3.0),
         "front": (0.0, 6.0, 1.3), "top": (0.0, -0.42, 8.6), "face": (1.0, 3.3, 1.75)}


def finish_s2(stem, parts, out, rig, materials, target, only=None):
    """Contrôle, export, palette, puis aperçus (trois quarts avant, profil, arrière).
    S2_FAST=1 : petits rendus de travail."""
    for o in parts:
        if o.name in PARTS:
            o.data.update()
    check(parts, rig, stem)
    export(stem, parts, out, rig)
    write_palette(stem, out, materials)
    fast = os.environ.get("S2_FAST")
    cam = studio(420 if fast else 640, 10 if fast else 32)
    for v in (only or ("preview", "side", "back")):
        shoot(cam, VIEWS[v], target if v != "face" else Vector(rig["Head"]) + Vector((0, .25, .1)),
              os.path.join(out, f"{stem}_{v}.png"))
