# Dragon Haven : Mossboulder, hybride Terre + Nature (Rare), né d'un Stonehorn et d'un Thornback.
# « Il dort si longtemps que la mousse le recouvre entièrement : les randonneurs le prennent pour
# une colline. » Design original, même finition que l'Emberwing.
# Bébé rond comme un rocher (corps du Stonehorn, encore plus large et bombé), peau d'ardoise gris-bleu,
# dos recouvert d'un épais manteau de mousse bosselé dont le bord retombe en festons sur les flancs.
# Sur cette petite colline poussent des fougères (frondes découpées), des crosses de fougère enroulées,
# deux grappes de champignons à chapeau terre cuite tachetés de points lumineux, des fleurs lilas et
# des pierres moussues à moitié enterrées. Sous le bord de la mousse dépassent les dalles de pierre
# du parent Stonehorn ; le ventre garde ses bandes, ici couleur lichen.
# Grosse tête ronde, grands yeux ambre aux paupières lourdes (air endormi et paisible), corne frontale
# courte et arrondie (pierre polie) cerclée de mousse, petite bosse sur le front, oreilles en galets,
# touffe de mousse sur le crâne avec un champignon, une crosse de fougère et une fleur.
# Pattes en piliers (Stonehorn) coiffées de mousse, ongles de pierre polie. Petites ailes faites de
# trois frondes de fougère (héritage des ailes-feuilles du Thornback), repliées sur la mousse.
# Queue courte et épaisse, moussue sur le dessus, terminée par un rocher moussu où poussent des
# champignons et une fougère.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Moss, Leaf, Plates, Cap, Glow, Flower
#   Head  : Skin, Belly, Moss, Leaf, Horn, Cap, Glow, Flower, Eye, Pupil, Shine
#   LegFL / LegFR / LegBL / LegBR : Skin, Horn, Moss
#   WingL / WingR (frondes de fougère sur une motte de mousse) : Moss, Leaf
#   Tail1 : Skin, Belly, Moss          Tail2 : Skin, Belly, Moss, Plates, Leaf, Cap, Glow
# Articulations (Mossboulder_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Gros plans de contrôle facultatifs : variable MOSS_DEBUG=<dossier>.
# Usage : blender --background --factory-startup --python make_mossboulder.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Quaternion, Matrix, noise
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(23)

# couleurs d'aperçu (Roblox recolore) : ardoise du Stonehorn + mousse et fleurs du Thornback
set_palette({
    "Skin": (0.1, 0.11, 0.12, 0),         # ardoise gris-bleu
    "Moss": (0.045, 0.15, 0.018, 0),      # mousse épaisse, vert profond
    "Leaf": (0.3, 0.68, 0.05, 0),         # fougères vert tendre
    "Belly": (0.55, 0.53, 0.33, 0),       # lichen pâle (ventre, menton, pieds de champignon)
    "Plates": (0.36, 0.34, 0.3, 0),       # pierres grises (dalles, rochers)
    "Horn": (0.66, 0.6, 0.47, 0),         # pierre polie claire (corne, ongles, oreilles)
    "Cap": (0.75, 0.22, 0.06, 0),         # chapeaux de champignon terre cuite
    "Glow": (0.8, 1.0, 0.35, 1.4),        # points lumineux (champignons, cœurs de fleurs)
    "Flower": (0.42, 0.2, 0.95, 0),       # fleurs lilas
    "Eye": (1.0, 0.55, 0.06, 0.5),        # ambre
    "Pupil": (0.01, 0.008, 0.006, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))
NOISE_OFF = Vector((3.7, 1.3, 8.1))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


# ---------------------------------------------------------------- outils (repris des parents)
class Hull:
    """Surface d'union de plusieurs ellipsoïdes vue depuis un centre commun (repris du Stonehorn)."""

    def __init__(self, ells, c):
        self.ells, self.c = ells, Vector(c)

    def point(self, d, lift=0.0):
        d = Vector(d).normalized()
        best = None
        for e in self.ells:
            q = self.c - e.c
            q = Vector((q.x / e.r.x, q.y / e.r.y, q.z / e.r.z))
            v = Vector((d.x / e.r.x, d.y / e.r.y, d.z / e.r.z))
            a, b, cc = v.dot(v), 2 * q.dot(v), q.dot(q) - 1
            disc = b * b - 4 * a * cc
            if disc < 0:
                continue
            t = (-b + math.sqrt(disc)) / (2 * a)
            if best is None or t > best[0]:
                best = (t, e)
        p = self.c + d * best[0]
        n = best[1].normal(p)
        return p + n * lift, n


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def orient(o, base, d, spin=0.0):
    """Pose un objet construit autour de +Z (depuis l'origine) sur base, son axe suivant d."""
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(d).normalized().to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), spin)
    o.location = base
    select_only(o)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def rock(name, c, r, sub=2, amp=0.12, quat=None, smooth=34):
    """Rocher facetté (repris du Stonehorn) : icosphère aux sommets déplacés au hasard.
    Sert aussi aux mottes de mousse (amp plus fort, lissage plus large)."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:
        v.co *= 1 + amp * rnd.uniform(-1, 1)
    o.scale = r
    if quat is not None:
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = quat
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    smooth_angle(o, smooth)
    return o


def slab(name, surf, dirfn, a, b, ra, rb, sides=6, lift=-0.004, thick=0.06, dome=0.03, bevel=0.016,
         jitter=0.16, smooth=32):
    """Dalle de pierre irrégulière (repris du Stonehorn), centrée sur dirfn(a, b)."""
    bm = bmesh.new()
    phase = rnd.uniform(0, 2 * math.pi)
    rk = [1 + jitter * rnd.uniform(-1, 1) for _ in range(sides)]

    def vert(f, k):
        th = phase + 2 * math.pi * k / sides
        d = dirfn(a + ra * f * rk[k] * math.cos(th), b + rb * f * rk[k] * math.sin(th))
        return bm.verts.new(surf.point(d, lift + dome * (1 - f * f))[0])

    c = bm.verts.new(surf.point(dirfn(a, b), lift + dome)[0])
    r0 = [vert(0.55, k) for k in range(sides)]
    r1 = [vert(1.0, k) for k in range(sides)]
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((c, r0[k], r0[k2]))
        bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - surf.c) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, thick, bevel, offset=1.0, smooth_deg=smooth)


# ---------------------------------------------------------------- mousse
def moss_cap(name, surf, edge_fn, n_az=40, n_s=11, lift=0.045, bump=0.04, thick=0.04, freq=4.5, seed=0.0):
    """Manteau de mousse bosselé posé sur surf (Ell ou Hull), du sommet (+Z) jusqu'à un bord festonné :
    edge_fn(az) donne l'élévation du bord (degrés) selon l'azimut (0 = avant). Les bosses viennent d'un
    bruit de Perlin : la mousse a l'air épaisse et irrégulière, pas d'une coque lisse.
    Le manteau est épaissi vers l'intérieur (le bord montre son épaisseur)."""
    off = NOISE_OFF + Vector((seed, seed * 0.7, -seed))

    def vtx(d, s):
        p0, nn = surf.point(d, 0.0)
        edge = min(1.0, (1 - s) / 0.22)             # 0 au bord, 1 dès qu'on s'en éloigne
        n1 = noise.noise(p0 * freq + off)
        n2 = noise.noise(p0 * freq * 2.6 + off * 1.7)
        l = lift * (0.6 + 0.4 * edge) + bump * (0.25 + 0.75 * edge) * (0.55 + 0.6 * n1 + 0.3 * n2)
        return bm.verts.new(p0 + nn * max(l, thick * 0.8))

    bm = bmesh.new()
    top = vtx(UP, 0.0)
    rows = []
    for i in range(1, n_s + 1):
        s = i / n_s
        row = []
        for j in range(n_az):
            az = 360 * j / n_az
            row.append(vtx(sph(az, 90 - s * (90 - edge_fn(az))), s))
        rows.append(row)
    for j in range(n_az):
        bm.faces.new((top, rows[0][j], rows[0][(j + 1) % n_az]))
    for i in range(n_s - 1):
        for j in range(n_az):
            j2 = (j + 1) % n_az
            bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j2], rows[i][j2]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - surf.c) < 0:
            f.normal_flip()
    return solid_mesh(name, bm, thick, offset=-1.0, smooth_deg=70)


def scallop(base_fn, amp=7.0, k1=7, k2=12, ph=0.0):
    """Bord festonné : élévation de base selon l'azimut + deux ondulations."""
    return lambda az: (base_fn(az) + amp * math.sin(math.radians(az * k1) + ph)
                       + amp * 0.5 * math.sin(math.radians(az * k2) + 2 * ph + 1))


def clump(part, p, n, size, flat=0.55):
    """Motte de mousse bosselée posée sur la surface (bosses de la colline, coulures du bord)."""
    add(part, rock("Clump", p, (size, size * 1.1, size * flat), sub=2, amp=0.12, quat=n.to_track_quat("Z", "Y"),
                   smooth=80))


def tube_moss(part, T, R, s0, s1, half=78, ns=8, na=8, lift=0.035, bump=0.03, thick=0.035, seed=0.0):
    """Bande de mousse bosselée sur le dessus d'un segment de queue (Bézier T, rayons R)."""
    bm = bmesh.new()
    rows = []
    for i in range(ns + 1):
        s = s0 + (s1 - s0) * i / ns
        p = bez3(*T, s)
        d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
        sd = d.cross(UP).normalized()
        up = sd.cross(d).normalized()
        r = R[0] + (R[1] - R[0]) * s
        h = half + 9 * math.sin(s * 23 + seed)        # bord festonné
        row = []
        for j in range(na + 1):
            a = math.radians(-h + 2 * h * j / na)
            dirv = up * math.cos(a) + sd * math.sin(a)
            edge = min(1.0, min(j, na - j) / 2)
            n1 = noise.noise((p + dirv * r) * 6 + NOISE_OFF + Vector((seed, 0, 0)))
            l = lift * (0.7 + 0.3 * edge) + bump * edge * (0.6 + 0.6 * n1)
            row.append(bm.verts.new(p + dirv * (r + max(l, thick * 0.8))))
        rows.append(row)
    for i in range(ns):
        for j in range(na):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    bm.normal_update()
    # normales vers l'extérieur de la queue
    for f in bm.faces:
        c = f.calc_center_median()
        s = max(s0, min(s1, (s0 + s1) / 2))
        best = min((bez3(*T, s0 + (s1 - s0) * k / 12) for k in range(13)), key=lambda q: (q - c).length)
        if f.normal.dot(c - best) < 0:
            f.normal_flip()
    add(part, solid_mesh("TailMoss", bm, thick, offset=-1.0, smooth_deg=70))


# ---------------------------------------------------------------- fougères, champignons, fleurs
class Frond:
    """Fronde de fougère : lame pennée (lobes découpés qui pointent vers le bout), posée à base, qui
    pousse vers axis ; normal = côté creux, curl < 0 : la pointe retombe (fronde arquée).
    Même principe de grille que les feuilles du Thornback, mais à lobes profonds."""

    def __init__(self, name, base, axis, normal, L, W, lobes=7, fold=0.22, curl=-0.18, sweep=0.55,
                 thick=0.02, stem=0.12):
        self.base, self.L, self.W, self.fold, self.curl, self.sweep = Vector(base), L, W, fold, curl, sweep
        self.lobes, self.t0, self.t1 = lobes, stem, 0.96
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        ts = [0.0, stem * 0.6]
        for k in range(lobes):
            for f in (0.0, 0.42, 0.86):
                ts.append(self.t0 + (self.t1 - self.t0) * (k + f) / lobes)
        ts.append(1.0)
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(t, j)) for j in (-1, 0, 1)] for t in ts]
        for i in range(len(ts) - 1):
            for j in range(2):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=50)

    def width(self, t):
        if t < self.t0:
            return 0.008 + 0.01 * t / self.t0                  # pétiole nu
        u = (t - self.t0) / (self.t1 - self.t0)
        env = math.sin(math.pi * min(1.0, 0.18 + 0.82 * u)) ** 0.7 * (1 - 0.35 * u)
        frac = (u * self.lobes) % 1.0
        lobe = 0.18 + 0.82 * math.sin(math.pi * min(1.0, frac / 0.86)) ** 0.8
        return max(0.006, self.W * env * lobe)

    def point(self, t, s, lift=0.0):
        w = self.width(t)
        return (self.base + self.axis * (t * self.L + self.sweep * abs(s) * w)
                + self.n * (self.curl * self.L * t * t + self.fold * abs(s) * w + lift) + self.side * (s * w))


def frond(part, *args, **kw):
    f = Frond(*args, **kw)
    add(part, f.obj)
    return f


def fiddlehead(part, base, up, fwd, h, r0=0.05, rad=0.016):
    """Crosse de fougère : jeune pousse enroulée en spirale (tige qui monte puis s'enroule vers l'avant)."""
    up, fwd = Vector(up).normalized(), Vector(fwd)
    fwd = (fwd - up * fwd.dot(up)).normalized()
    top = Vector(base) + up * h
    pts = [Vector(base) - up * 0.02, Vector(base) + up * h * 0.5]
    c = top + fwd * r0                       # centre de la spirale
    for k in range(10):
        a = math.pi - k * 0.75               # part de l'arrière, passe par le haut, s'enroule vers l'avant
        r = r0 * (1 - k / 13)
        pts.append(c + (fwd * math.cos(a) + up * math.sin(a)) * r)
    radii = [rad * (1 - 0.45 * k / (len(pts) - 1)) for k in range(len(pts))]
    add(part, tube("Fiddle", pts, radii, bevel_res=1, res_u=1))


def fern(part, base, nrm, L, count=3, spin=0.0, lean=48, fiddle=True, lobes=7):
    """Touffe de fougère : count frondes en couronne autour de nrm (+ une crosse au centre)."""
    nrm = Vector(nrm).normalized()
    ref = Vector((1, 0, 0)) if abs(nrm.x) < 0.9 else Vector((0, 1, 0))
    u = (ref - nrm * ref.dot(nrm)).normalized()
    v = nrm.cross(u)
    for k in range(count):
        a = spin + 2 * math.pi * k / count + rnd.uniform(-0.25, 0.25)
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(lean + rnd.uniform(-8, 8))
        ax = nrm * math.cos(t) + radial * math.sin(t)
        Lk = L * rnd.uniform(0.82, 1.05)
        frond(part, "Fern", base + radial * 0.02, ax, nrm * math.sin(t) - radial * math.cos(t) * 0.2 + nrm * 0.6,
              Lk, 0.27 * Lk, lobes=lobes, curl=-0.22, fold=0.2)
    if fiddle:
        fiddlehead(part, base, nrm, u, L * 0.42, r0=0.035 * L / 0.4, rad=0.014 * max(0.8, L / 0.4))


def mushroom(stem_part, cap_part, spot_part, base, up, h, R, lean=(0, 0, 0), spots=4):
    """Champignon bébé : pied lichen un peu courbé, chapeau bombé terre cuite, points lumineux."""
    up = (Vector(up).normalized() + Vector(lean)).normalized()
    top = Vector(base) + up * h
    mid = Vector(base) + up * (h * 0.5) + Vector(lean) * h * 0.25
    add(stem_part, tube("Stem", [Vector(base) - up * 0.03, mid, top], [R * 0.34, R * 0.3, R * 0.27],
                        bevel_res=1, res_u=2))
    # chapeau : demi-sphère bombée dessus, dessous presque plat (lamelles cachées)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=1)
    cap = bpy.context.active_object
    cap.name = "Cap"
    for vv in cap.data.vertices:
        z = vv.co.z
        vv.co = Vector((vv.co.x * R, vv.co.y * R, z * (0.62 * R if z > 0 else 0.18 * R)))
    bpy.ops.object.shade_smooth()
    q = up.to_track_quat("Z", "Y")
    orient(cap, top, up)
    add(cap_part, cap)
    for k in range(spots):
        az = 2 * math.pi * k / spots + rnd.uniform(-0.4, 0.4)
        el = math.radians(28 if k else 80) if spots > 1 else math.radians(60)
        loc = Vector((R * math.cos(el) * math.cos(az), R * math.cos(el) * math.sin(az), 0.62 * R * math.sin(el)))
        nl = Vector((loc.x / R ** 2, loc.y / R ** 2, loc.z / (0.62 * R) ** 2)).normalized()
        p = top + q @ loc
        nw = q @ nl
        sz = R * (0.2 if k else 0.17)
        add(spot_part, ellipsoid("Spot", p - nw * sz * 0.15, (sz, sz, sz * 0.3), 6, 3, nw.to_track_quat("Z", "Y")))


def flower(petal_part, heart_part, c, nrm, r, spin=0.0, petals=5):
    """Petite fleur à cinq pétales (comme sur le Thornback, en plus léger), cœur lumineux."""
    nrm = Vector(nrm).normalized()
    ref = Vector((1, 0, 0)) if abs(nrm.x) < 0.9 else Vector((0, 1, 0))
    u = (ref - nrm * ref.dot(nrm)).normalized()
    v = nrm.cross(u)
    for k in range(petals):
        a = spin + 2 * math.pi * k / petals
        d = u * math.cos(a) + v * math.sin(a)
        dd = (d + nrm * 0.3).normalized()
        add(petal_part, ellipsoid("Petal", c + dd * r * 0.6, (r * 0.42, r * 0.62, r * 0.16), 6, 4,
                                  frame(nrm, dd)))
    add(heart_part, ellipsoid("Heart", c + nrm * r * 0.12, (r * 0.3,) * 3, 6, 4))


def lid(part, c, r, nrm, side, cut=0.22, droop=0.4):
    """Paupière lourde : ellipsoïde un peu plus grand que l'œil, coupé sous un plan incliné
    (le coin extérieur tombe : regard endormi), trou rebouché."""
    q = nrm.to_track_quat("Z", "Y")
    o = ellipsoid("Lid", c, r, 16, 9, q)
    upv = (UP - nrm * UP.dot(nrm)).normalized()
    outv = X(side, (1, 0, 0))
    outv = (outv - nrm * outv.dot(nrm) - upv * outv.dot(upv)).normalized()
    pn = (upv + outv * droop).normalized()
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=c + upv * (cut * r[1]),
                           plane_no=pn, clear_inner=True)
    edges = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.contextual_create(bm, geom=edges)
    bm.to_mesh(o.data)
    bm.free()
    smooth_angle(o, 50)
    add(part, o)


# ---------------------------------------------------------------- corps (rocher rond, colline moussue)
body = Ell((0, -0.12, 0.66), (0.58, 0.74, 0.5))
chest = Ell((0, 0.3, 0.7), (0.5, 0.44, 0.47))
add("Body_Skin", body.mesh("Body", 20, 10))   # presque tout caché sous la mousse
add("Body_Skin", chest.mesh("Chest", 20, 11))
hull = Hull([body, chest], (0, 0.02, 0.7))

# ventre et poitrail : bandes de lichen (héritage du Stonehorn)
bands = [(-160, -140), (-135, -115), (-110, -90), (-85, -65), (-60, -40), (-35, -15), (-10, 10)]
for k, (t0, t1) in enumerate(bands):
    w = 34 if t0 < -20 else 36 - 0.25 * (t0 + 20)
    add("Body_Belly", ell_patch(f"Belly{k}", hull, sphx, -w, w, t0, t1, na=6, nb=2,
                                lift=0.006, thick=0.03, dome=0.014,
                                bevel=0.0 if t0 < -80 else 0.008))   # bandes cachées dessous : sans chanfrein


# manteau de mousse : couvre tout le dos, descend sous l'équateur sur les flancs et la croupe,
# remonte à l'avant pour dégager le poitrail et le cou
def body_edge(az):
    c = math.cos(math.radians(az))
    return -4 + 44 * max(0.0, c) ** 1.6 - 6 * max(0.0, -c)


body_moss_edge = scallop(body_edge, amp=6.5, k1=7, k2=13, ph=0.6)
add("Body_Moss", moss_cap("BackMoss", hull, body_moss_edge, n_az=48, n_s=8, lift=0.05, bump=0.085,
                          thick=0.045, freq=2.6))
# mottes : petites bosses de colline sur le dessus, coulures le long du bord
for az, el, sz in ((-35, 58, 0.14), (95, 62, 0.13), (175, 48, 0.13), (-150, 40, 0.12), (40, 40, 0.11)):
    p, n = hull.point(sph(az, el), 0.06)
    clump("Body_Moss", p, n, sz)

# dalles de pierre du Stonehorn qui dépassent sous le bord de la mousse, sur les flancs
for side in (-1, 1):
    for az, el, ra in ((68, -16, 15), (100, -20, 17), (132, -16, 15)):
        add("Body_Plates", slab("FlankSlab", hull, sph, side * az, el, ra, 12, sides=6, thick=0.06, dome=0.03))

# pierres moussues à moitié enterrées dans la mousse du dos (une petite touffe de mousse dessus)
for az, el, s in ((-58, 52, 0.13), (150, 58, 0.11), (62, 34, 0.09), (-158, 16, 0.09)):
    p, n = hull.point(sph(az, el), 0.04)
    add("Body_Plates", rock("Stone", p + n * 0.02, (s, s * 0.85, s * 0.7), sub=2, amp=0.1, quat=n.to_track_quat("Z", "Y")))
    t = n.cross(UP if abs(n.z) < 0.95 else FWD).normalized()
    clump("Body_Moss", p + n * s * 0.25 + t * s * 0.75, n, s * 0.45, flat=0.5)

# fougères, champignons et fleurs sur la colline
for az, el, L, cnt in ((-15, 72, 0.4, 3), (-110, 42, 0.36, 2), (170, 30, 0.32, 2)):
    p, n = hull.point(sph(az, el), 0.05)
    fern("Body_Leaf", p, (n + UP * 0.6).normalized(), L, count=cnt, spin=rnd.uniform(0, 6))
for az, el, sizes in ((-70, 30, ((0.2, 0.11), (0.13, 0.075))), (118, 44, ((0.22, 0.12), (0.14, 0.08), (0.09, 0.055)))):
    p0, n0 = hull.point(sph(az, el), 0.05)
    t1 = n0.cross(FWD).normalized()
    for k, (h, R) in enumerate(sizes):
        off = t1 * (0.11 * k) * (1 if k % 2 else -1) + FWD.cross(n0).normalized() * 0.05 * k
        p, n = hull.point(sph(az, el) + off, 0.05)
        mushroom("Body_Belly", "Body_Cap", "Body_Glow", p, (n + UP).normalized(), h, R,
                 lean=t1 * 0.25 * (1 if k % 2 else -1))
for az, el in ((25, 52), (-40, 30), (72, 62), (-172, 26)):
    p, n = hull.point(sph(az, el), 0.075)
    flower("Body_Flower", "Body_Glow", p, (n + UP * 0.5), 0.065, spin=rnd.uniform(0, 3))

# ---------------------------------------------------------------- cou (court et épais)
neck_pts = [Vector((0, 0.48, 0.84)), Vector((0, 0.6, 0.96)), Vector((0, 0.7, 1.05))]
add("Body_Skin", tube("Neck", neck_pts, [0.29, 0.27, 0.24], bevel_res=3, res_u=6))
neck = Ell((0, 0.59, 0.95), (0.28, 0.27, 0.27))
for k, t in enumerate((-40, -14, 12)):   # gorge lichen
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -42, 42, t - 11, t + 11, na=6, nb=2,
                                lift=0.008, thick=0.025))

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.9, 1.22), (0.4, 0.37, 0.34))
snout = Ell((0, 1.19, 1.08), (0.29, 0.26, 0.18))
jaw = Ell((0, 1.1, 0.97), (0.25, 0.23, 0.105))
add("Head_Skin", skull.mesh("Skull", 26, 14))
add("Head_Skin", snout.mesh("Snout", 20, 10))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))        # menton lichen
rig["Head"] = Vector((0, 0.66, 1.0))

# touffe de mousse sur le crâne (comme une frange), qui descend sur la nuque
head_edge = scallop(lambda az: 44 + 6 * math.cos(math.radians(az)) - 26 * max(0.0, -math.cos(math.radians(az))),
                    amp=5, k1=6, k2=11, ph=1.3)
add("Head_Moss", moss_cap("HeadMoss", skull, head_edge, n_az=24, n_s=6, lift=0.04, bump=0.045, thick=0.04,
                          freq=5.0, seed=4.0))
# corne frontale courte et arrondie (pierre polie), collier de mousse à la base
b, n = snout.point(sph(0, 26), -0.03)
hp = [b, b + Vector((0, 0.05, 0.05)), b + Vector((0, 0.06, 0.095)), b + Vector((0, 0.05, 0.13))]
add("Head_Horn", tube("Horn", hp, [0.08, 0.075, 0.062, 0.05], bevel_res=3, res_u=4))
add("Head_Horn", ellipsoid("HornTip", hp[-1], (0.05,) * 3, 12, 7))
# petite bosse ronde sur le front, entre les yeux
p, n = skull.point(sph(0, 38), -0.02)
add("Head_Horn", ellipsoid("Nub", p + n * 0.02, (0.045, 0.05, 0.04), 10, 6, n.to_track_quat("Z", "Y")))
# sur la touffe : un champignon, une crosse de fougère et une fleur
p, n = skull.point(sph(-24, 66), 0.05)
mushroom("Head_Belly", "Head_Cap", "Head_Glow", p, (n + UP).normalized(), 0.12, 0.075, lean=(-0.15, -0.1, 0))
p, n = skull.point(sph(14, 78), 0.04)
fiddlehead("Head_Leaf", p, (n + UP * 0.5).normalized(), FWD, 0.13, r0=0.04, rad=0.016)
p, n = skull.point(sph(-2, 86), 0.04)
frond("Head_Leaf", "HeadFern", p, (n * 0.6 + BACK * 0.6 + X(1, (0.25, 0, 0))), UP, 0.26, 0.07, lobes=5,
      curl=-0.2)
p, n = skull.point(sph(44, 58), 0.04)
flower("Head_Flower", "Head_Glow", p, (n + UP * 0.4), 0.08, spin=0.5)

for side in (-1, 1):
    # grands yeux ambre, paupières lourdes : air endormi mais regard bien visible
    p, nrm = skull.point(sph(side * 36, 10))
    q = nrm.to_track_quat("Z", "Y")
    upv = (UP - nrm * UP.dot(nrm)).normalized()
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.12, 0.135, 0.075), 16, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.034 - upv * 0.022, (0.074, 0.084, 0.03), 12, 7, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 - upv * 0.005 + Vector((side * 0.014, 0, 0)),
                                (0.024,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.058 - upv * 0.065 + Vector((-side * 0.02, 0, 0)),
                                (0.011,) * 3, 8, 5))
    lid("Head_Skin", p - nrm * 0.022, (0.132, 0.147, 0.092), nrm, side, cut=0.2, droop=0.35)
    # oreilles en galets de pierre polie, posées vers l'arrière
    b, nr = skull.point(sph(side * 108, 24), -0.02)
    add("Head_Horn", rock("Ear", b + nr * 0.03, (0.06, 0.12, 0.035), sub=2, amp=0.06,
                          quat=frame(nr, (BACK + UP * 0.5 + X(side, (0.3, 0, 0))).normalized())))
    # joues rebondies
    p, nrm = skull.point(sph(side * 60, -22), -0.06)
    add("Head_Skin", ellipsoid("Cheek", p, (0.12, 0.12, 0.1), 12, 8))
    # narines
    p, nrm = snout.point(sph(side * 34, 12))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.024, 0.017, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# petit sourire paisible, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -20 + 8 * (abs(a) / 34) ** 2), 0.002)[0]
                                 for a in range(-34, 35, 8)], [0.009] * 9, bevel_res=1, res_u=1))

# ---------------------------------------------------------------- pattes (piliers courts, coiffés de mousse)
LEGS = {"FL": (-1, 0.36), "FR": (1, 0.36), "BL": (-1, -0.44), "BR": (1, -0.44)}
for i, (tag, (side, y)) in enumerate(LEGS.items()):
    back = y < 0
    g = "Leg" + tag
    hip = X(side, (0.36, y, 0.5))
    rig[g] = hip
    thigh = Ell(hip + X(side, (0.09, -0.02 if back else 0.02, -0.06)),
                (0.2, 0.27, 0.26) if back else (0.19, 0.23, 0.24))
    add(g + "_Skin", thigh.mesh("Thigh", 16, 9))
    ankle = X(side, (0.45, y + 0.03, 0.13))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.02 if back else -0.02, 0)), ankle],
                          [0.17, 0.16, 0.15], bevel_res=2, res_u=2))
    foot = Ell(X(side, (0.45, y + 0.08, 0.08)), (0.18, 0.2, 0.085))
    add(g + "_Skin", foot.mesh("Foot", 14, 7))
    for a in (-36, 0, 36):   # orteils ronds, ongles de pierre polie
        b, _ = foot.point(sph(a, 8), -0.015)
        add(g + "_Skin", ellipsoid("Toe", b, (0.055, 0.055, 0.048), 7, 4))
        d = sph(a * 0.8, -10)
        add(g + "_Horn", ellipsoid("Nail", b + d * 0.05, (0.038, 0.045, 0.03), 8, 5, d.to_track_quat("Y", "Z")))
    # mousse sur l'épaule / la cuisse (côté extérieur), et une motte sur le dessus du pied
    th_edge = scallop(lambda az: 8.0, amp=7, k1=5, k2=9, ph=i)
    add(g + "_Moss", moss_cap("LegMoss", thigh, th_edge, n_az=16, n_s=5, lift=0.035, bump=0.04, thick=0.035,
                              freq=6.0, seed=10.0 + i))
    p, n = foot.point(sph(side * 40, 55), 0.0)
    clump(g + "_Moss", p, n, 0.06, flat=0.5)

# ---------------------------------------------------------------- ailes : trois frondes de fougère repliées
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S = hull.point(sph(side * 58, 42), -0.05)[0]
    rig[g] = S
    W = S + X(side, (0.14, -0.06, 0.16))
    add(g + "_Moss", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.02, 0.03)), W], [0.07, 0.065, 0.06], bevel_res=2))
    add(g + "_Moss", rock("Wrist", W, (0.085, 0.09, 0.06), sub=2, amp=0.12, smooth=80))
    for k, (d, L) in enumerate(((X(side, (0.55, -0.25, 0.75)), 0.5), (X(side, (0.75, -0.6, 0.35)), 0.56),
                                (X(side, (0.3, -0.95, 0.3)), 0.46))):
        nw = (UP + X(side, (0.3, 0, 0))).normalized()
        frond(g + "_Leaf", "WingFrond", W + Vector(d).normalized() * 0.02, d, nw, L, 0.28 * L, lobes=6,
              curl=-0.16, fold=0.22, thick=0.022)
    fiddlehead(g + "_Leaf", W + UP * 0.03, (UP + X(side, (0.2, 0.3, 0))).normalized(), FWD, 0.1, r0=0.035, rad=0.014)

# ---------------------------------------------------------------- queue courte et épaisse, rocher moussu
T1 = [(0, -0.7, 0.6), (0, -1.0, 0.48), (0, -1.22, 0.38), (0.02, -1.38, 0.33)]
T2 = [(0.01, -1.32, 0.34), (0.04, -1.48, 0.28), (0.1, -1.6, 0.25), (0.18, -1.68, 0.26)]
R1, R2 = (0.31, 0.2), (0.2, 0.14)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_frame(T, s):
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, d.cross(UP).normalized()


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [R[0] + (R[1] - R[0]) * s for s in ss],
                          bevel_res=3, res_u=3))
    # plaques de lichen sous la queue (le ventre continue)
    for s in ((0.2, 0.5, 0.8) if g == "Tail1" else (0.15, 0.5)):
        p, d, _ = tail_frame(T, s)
        r = R[0] + (R[1] - R[0]) * s
        w = math.degrees(0.05 / r)
        o = ell_patch("TailBelly", Ell(p, (r, r, r)), sphx, -50, 50, -90 - w, -90 + w, na=6, nb=1,
                      lift=0.008, thick=0.024, dome=0.008, bevel=0.006)
        rot = Vector((0, 1, 0)).rotation_difference(-d)
        for v in o.data.vertices:
            v.co = p + rot @ (v.co - p)
        add(g + "_Belly", o)
    # mousse sur le dessus (la queue de la colline)
    tube_moss(g + "_Moss", T, R, 0.0 if g == "Tail1" else 0.05, 0.98 if g == "Tail1" else 0.85,
              half=70 if g == "Tail1" else 62, ns=8 if g == "Tail1" else 5, seed=2.0 if g == "Tail1" else 5.0)

# rocher moussu au bout de la queue : pierre grise, calotte de mousse, champignons et fougère
p, d, sd = tail_frame(T2, 1.0)
club_c = p + d * 0.12 + UP * 0.03
club_r = (0.22, 0.24, 0.19)
add("Tail2_Plates", rock("Boulder", club_c, club_r, sub=2, amp=0.07,
                         quat=Vector((0, 1, 0)).rotation_difference(d)))
club = Ell(club_c, club_r)
add("Tail2_Moss", moss_cap("BoulderMoss", club, scallop(lambda az: 6.0, amp=9, k1=5, k2=9, ph=2.0), n_az=20,
                           n_s=5, lift=0.035, bump=0.04, thick=0.035, freq=7.0, seed=7.0))
for k, (az, el, h, R) in enumerate(((60, 40, 0.15, 0.085), (100, 28, 0.1, 0.06))):
    pp, n = club.point(sph(az, el), 0.03)
    mushroom("Tail2_Belly", "Tail2_Cap", "Tail2_Glow", pp, (n + UP * 0.8).normalized(), h, R,
             lean=X(1, (0.1, 0, 0)) * (1 if k else -1))
pp, n = club.point(sph(-60, 50), 0.03)
fern("Tail2_Leaf", pp, (n + UP).normalized(), 0.3, count=2, spin=1.0, fiddle=False, lobes=6)

parts = build_parts()
export("Mossboulder", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    # les pièces nées d'un ellipsoïde orienté sont en mode QUATERNION : retour en XYZ partout,
    # sinon rotation_euler ne les tournerait pas avec le reste de la tête
    o.rotation_mode = "XYZ"
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Mossboulder", out, (0.05, -0.1, 0.7), [
    ("preview", (2.9, 3.3, 1.95)),
    ("side", (4.8, -0.1, 1.3)),
    ("back", (-2.8, -3.8, 2.6)),
])
dbg = os.environ.get("MOSS_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 1.0, 1.15), [("head", (0.9, 2.7, 1.5))], size=480)
    render_previews("dbg", dbg, (0.0, -0.2, 1.0), [("top", (0.6, -0.4, 4.2))], size=480)
    render_previews("dbg", dbg, (0.2, -1.6, 0.4), [("tail", (1.6, -2.4, 1.2))], size=480)
print("[dragon] Mossboulder ok")
