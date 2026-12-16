# Dragon Haven : Lilyfin, dragon hybride Eau + Nature (Rare), design original.
# « Floats on calm ponds disguised as a giant water lily. »
# Croisement de l'Aquafin (Eau) et du Thornback (Nature), même finition que les dragons de base.
#
# Design : bébé dragon d'étang, rond et calme, qui se fait passer pour un nénuphar géant.
#   - Corps aquatique arrondi de l'Aquafin (peau vert d'eau / sarcelle, ventre crème en bandes),
#     mais sur quatre petites pattes palmées (héritage du Thornback).
#   - Dos couvert de trois grandes feuilles de nénuphar rondes, échancrées (encoche en V), au bord
#     légèrement relevé et aux nervures rayonnantes lumineuses : vu de dessus, c'est un nénuphar.
#     Quelques gouttes d'eau (perles de rosée) posées sur les feuilles.
#   - Grosse tête ronde, grands yeux lilas, joues roses, petit sourire. Sur le crâne, un « chapeau »
#     de feuille de nénuphar d'où s'ouvre une fleur de nénuphar (deux couronnes de pétales roses et
#     blancs, cœur d'étamines dorées lumineuses) : elle remplace les cornes.
#   - Oreilles en nageoires-pétales roses translucides (nageoires de l'Aquafin, feuilles du Thornback).
#   - Barbillons terminés par une goutte d'eau, goutte de rosée sur le front.
#   - Ailes = nageoires pectorales faites de trois grands pétales de lotus translucides sur un bras
#     court (structure des ailes-feuilles du Thornback, matière des nageoires de l'Aquafin).
#   - Petite crête de pétales sur la nuque, petites nageoires-pétales aux coudes.
#   - Queue de poisson à rayures en chevrons (Aquafin) avec une crête festonnée, terminée par une
#     feuille de nénuphar flottante horizontale qui porte un bouton de fleur fermé et une goutte.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin, Belly, Pad, Fin, Glow, Drop
#   Head  : Skin, Belly, Scales, Pad, Petal, Pearl, Pollen, Fin, Glow, Drop, Eye, Pupil, Shine
#   LegFL / LegFR : Skin, Pearl, Fin        LegBL / LegBR : Skin, Pearl
#   WingL / WingR (nageoires-pétales) : Skin, Fin, Glow
#   Tail1 : Skin, Scales, Fin, Glow         Tail2 : Skin, Pad, Glow, Petal, Drop
# Total : 44 pièces, environ 25 400 triangles (plus grosse pièce : Body_Pad, ~2 100).
# Articulations (Lilyfin_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2.
# Pas de Flame : le bout de la queue porte une feuille de nénuphar (groupe Tail2).
# Usage : blender --background --factory-startup --python make_lilyfin.py -- <dossier_sortie>
# Gros plans de contrôle facultatifs (hors livrables) : variable LILY_DEBUG=<dossier>.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from dragon_common import *

out = out_dir()
reset()

# couleurs d'aperçu (Roblox recolore) : eau d'étang, feuilles de nénuphar, fleur rose et blanche
set_palette({
    "Skin": (0.02, 0.3, 0.3, 0),          # vert d'eau / sarcelle (bleu Aquafin + vert Thornback)
    "Belly": (0.85, 0.92, 0.7, 0),        # crème d'écume
    "Scales": (0.005, 0.09, 0.1, 0),      # sarcelle profond (rayures, arcades)
    "Pad": (0.1, 0.4, 0.045, 0),          # vert feuille de nénuphar
    "Fin": (1.0, 0.32, 0.58, 0.1),        # rose translucide (nageoires-pétales)
    "Petal": (1.0, 0.36, 0.6, 0),         # rose nénuphar (pétales extérieurs, joues, bouton)
    "Pearl": (1.0, 0.9, 0.94, 0),         # blanc rosé (pétales intérieurs, ongles)
    "Pollen": (1.0, 0.75, 0.12, 1.4),     # étamines dorées lumineuses
    "Glow": (0.45, 1.0, 0.8, 1.6),        # nervures vert d'eau lumineuses
    "Drop": (0.4, 0.82, 1.0, 0.15),       # gouttes d'eau (verre)
    "Eye": (0.62, 0.38, 1.0, 0.5),        # lilas
    "Pupil": (0.01, 0.005, 0.03, 0),
    "Shine": (1.0, 1.0, 1.0, 1.5),
})
set_alpha("Fin", 0.7)
set_alpha("Drop", 0.55)

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def frame(z, y):
    """Quaternion qui envoie +Z local vers z et +Y local vers y (orthogonalisé)."""
    z = Vector(z).normalized()
    y = Vector(y)
    y = (y - z * y.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def basis(nrm, ref):
    """Base (u, v) du plan perpendiculaire à nrm, u aligné au mieux sur ref."""
    nrm = Vector(nrm).normalized()
    ref = Vector(ref)
    u = ref - nrm * ref.dot(nrm)
    if u.length < 1e-4:
        u = Vector((1, 0, 0)) - nrm * nrm.x
    u.normalize()
    return nrm, u, nrm.cross(u)


# ---------------------------------------------------------------- outils propres au Lilyfin
class Blade:
    """Pétale (ou feuille) posé à base, qui pousse vers axis. normal = côté creux : les bords se
    relèvent vers lui (fold) et la pointe s'enroule vers lui (curl > 0, < 0 = pointe qui s'ouvre).
    W = demi-largeur maximale ; shape = exposants du profil (base, pointe) : pétale de lotus large
    et arrondi, pointe douce. point(t, s, lift) : t = 0 base -> 1 pointe, s = -1..1 d'un bord à l'autre."""

    def __init__(self, name, base, axis, normal, L, W, fold=0.3, curl=0.1, thick=0.026, nl=8, nw=2,
                 shape=(0.5, 0.7)):
        self.base, self.L, self.W, self.fold, self.curl, self.shape = Vector(base), L, W, fold, curl, shape
        self.axis = Vector(axis).normalized()
        n = Vector(normal)
        self.n = (n - self.axis * n.dot(self.axis)).normalized()
        self.side = self.axis.cross(self.n).normalized()
        a, b = shape
        tm = a / (a + b)
        self.norm = tm ** a * (1 - tm) ** b
        bm = bmesh.new()
        rows = [[bm.verts.new(self.point(i / nl, j / nw)) for j in range(-nw, nw + 1)] for i in range(nl + 1)]
        for i in range(nl):
            for j in range(2 * nw):
                bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=60)

    def width(self, t):
        a, b = self.shape
        return max(self.W * (t ** a * (1 - t) ** b) / self.norm, 0.004)

    def point(self, t, s, lift=0.0):
        w = self.width(t)
        return (self.base + self.axis * (t * self.L) + self.n * (self.curl * self.L * t * t)
                + self.side * (s * w) + self.n * (self.fold * abs(s) ** 1.6 * w + lift))


def petal(part, glow, *args, rib=0.0, veins=0, lifts=(0.0,), vr=0.006, **kw):
    """Pétale + (facultatif) nervure centrale lumineuse et nervures secondaires.
    La nervure centrale est dans le plan médian : rib > demi-épaisseur pour dépasser des deux faces."""
    b = Blade(*args, **kw)
    add(part, b.obj)
    if rib > 0:
        ts = (0.03, 0.3, 0.6, 0.85)
        add(glow, tube("Rib", [b.point(t, 0) for t in ts], [rib * 1.1, rib * 0.95, rib * 0.7, rib * 0.4],
                       bevel_res=0, res_u=2))
    for k in range(veins):
        t = 0.18 + 0.42 * k / max(1, veins - 1) if veins > 1 else 0.3
        for s in (-1, 1):
            for lift in lifts:
                add(glow, tube("Vein", [b.point(t, 0, lift), b.point(t + 0.12, s * 0.45, lift),
                                        b.point(t + 0.22, s * 0.72, lift)], [vr, vr * 0.8, vr * 0.5],
                               bevel_res=0, poly=True))
    return b


class LilyPad:
    """Feuille de nénuphar ronde échancrée (encoche en V dirigée vers notch_dir), bord festonné qui
    se relève (rim), nervures rayonnantes. proj(q) -> (point, normale) plaque la feuille sur une
    surface (dos du dragon) ; sans proj, la feuille est plane (normale nrm).
    point(rf, a, lift) : rf = 0 centre -> 1 bord, a = angle depuis l'encoche (radians)."""

    def __init__(self, name, c, nrm, notch_dir, R, notch=36, rim=0.035, dome=0.0, wav=0.03,
                 nr=5, na=30, thick=0.03, proj=None):
        self.nrm, self.u, self.v = basis(nrm, notch_dir)
        self.c, self.R, self.rim, self.dome, self.wav, self.proj = Vector(c), R, rim, dome, wav, proj
        self.half = math.radians(notch / 2)
        self.thick = thick
        bm = bmesh.new()
        ctr = bm.verts.new(self.point(0.0, 0.0)[0])
        rings = []
        for i in range(1, nr + 1):
            rf = i / nr
            rings.append([bm.verts.new(self.point(rf, self.angle(j / na))[0]) for j in range(na + 1)])
        for j in range(na):
            bm.faces.new((ctr, rings[0][j], rings[0][j + 1]))
        for i in range(nr - 1):
            for j in range(na):
                bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1]))
        bm.normal_update()
        n0 = self.point(0.0, 0.0)[1]
        for f in bm.faces:
            if f.normal.dot(n0) < 0:
                f.normal_flip()
        self.obj = solid_mesh(name, bm, thick, offset=0.0, smooth_deg=50)

    def angle(self, f):
        """f = 0..1 -> angle de part et d'autre de l'encoche."""
        return self.half + (2 * math.pi - 2 * self.half) * f

    def point(self, rf, a, lift=0.0):
        rr = self.R * rf * (1 + self.wav * math.sin(6 * a + 0.8))
        q = self.c + (self.u * math.cos(a) + self.v * math.sin(a)) * rr
        if self.proj:
            q, n = self.proj(q)
        else:
            n = self.nrm
        h = self.rim * rf ** 4 + self.dome * (1 - rf * rf) + lift
        return q + n * h, n

    def veins(self, part, count=7, r=0.009):
        """Nervures lumineuses rayonnantes sur la face du dessus."""
        for k in range(count):
            a = self.angle((k + 0.5) / count)
            pts = [self.point(rf, a, self.thick / 2 + 0.002)[0] for rf in (0.06, 0.35, 0.62, 0.86)]
            add(part, tube("PadVein", pts, [r, r * 0.85, r * 0.65, r * 0.4], bevel_res=0, poly=True))
        add(part, ellipsoid("PadHeart", self.point(0, 0, self.thick / 2)[0], (r * 2.2,) * 3, 6, 4))

    def drop(self, part, rf, a, r):
        """Goutte d'eau (perle de rosée) posée sur la feuille."""
        p, n = self.point(rf, a, self.thick / 2 + r * 0.45)
        add(part, ellipsoid("Dew", p, (r, r, r * 0.78), 10, 6, n.to_track_quat("Z", "Y")))


def teardrop(name, tip_dir, c, r, smooth=True):
    """Goutte d'eau en larme : boule de rayon r dont le haut s'étire en pointe vers tip_dir."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=1)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:
        if v.co.z > 0:
            k = (1 - v.co.z) ** 0.8
            v.co.x *= k
            v.co.y *= k
            v.co.z *= 1.9
    o.scale = (r, r, r)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector(tip_dir).normalized().to_track_quat("Z", "Y")
    o.location = c
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if smooth:
        bpy.ops.object.shade_smooth()
    return o


def water_lily(outer, inner, heart, c, nrm, r, n=8, spin=0.0, ref=(0, 1, 0)):
    """Fleur de nénuphar ouverte : couronne extérieure de pétales (outer) bien ouverte, couronne
    intérieure (inner) plus droite et décalée d'un demi-pas, cœur doré et étamines (heart)."""
    nrm, u, v = basis(nrm, ref)
    for ring, (part, tilt, L, W, curl) in enumerate(((outer, 60, r, 0.36 * r, 0.12),
                                                      (inner, 26, 0.86 * r, 0.32 * r, 0.16))):
        for k in range(n):
            a = spin + 2 * math.pi * (k + 0.5 * ring) / n
            radial = u * math.cos(a) + v * math.sin(a)
            t = math.radians(tilt + (5 if k % 2 else 0))
            ax = nrm * math.cos(t) + radial * math.sin(t)
            inward = nrm * math.sin(t) - radial * math.cos(t)
            b = Blade("LilyPetal", c + radial * (0.05 * r) - nrm * (0.04 * r * (1 - ring)), ax, inward, L, W,
                      fold=0.35, curl=curl, thick=0.022, nl=5, nw=2, shape=(0.55, 0.62))
            add(part, b.obj)
    # cœur : disque doré et couronne d'étamines lumineuses
    add(heart, ellipsoid("LilyHeart", c + nrm * 0.1 * r, (0.24 * r, 0.24 * r, 0.12 * r), 12, 6, frame(nrm, u)))
    for k in range(8):
        a = spin + 2 * math.pi * k / 8
        radial = u * math.cos(a) + v * math.sin(a)
        b0 = c + nrm * 0.08 * r + radial * 0.17 * r
        tip = b0 + (nrm + radial * 0.35).normalized() * 0.26 * r
        add(heart, tube("Stamen", [b0, (b0 + tip) / 2, tip], [0.022 * r, 0.02 * r, 0.018 * r], bevel_res=0, res_u=1))
        add(heart, ellipsoid("Anther", tip, (0.045 * r,) * 3, 6, 4))


def lily_bud(part, base_part, c, nrm, r, spin=0.0):
    """Bouton de nénuphar fermé : cinq pétales serrés qui se rejoignent en pointe, sépales verts."""
    nrm, u, v = basis(nrm, (1, 0, 0))
    for k in range(5):
        a = spin + 2 * math.pi * k / 5
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(18)
        ax = nrm * math.cos(t) + radial * math.sin(t)
        b = Blade("BudPetal", c + radial * 0.02, ax, -radial, 1.6 * r, 0.5 * r, fold=0.5, curl=0.32,
                  thick=0.02, nl=6, nw=2, shape=(0.45, 0.6))
        add(part, b.obj)
    for k in range(4):   # sépales verts qui s'écartent à la base
        a = spin + 0.6 + 2 * math.pi * k / 4
        radial = u * math.cos(a) + v * math.sin(a)
        t = math.radians(52)
        ax = nrm * math.cos(t) + radial * math.sin(t)
        b = Blade("Sepal", c - nrm * 0.01, ax, nrm * math.sin(t) - radial * math.cos(t), 1.0 * r, 0.3 * r,
                  fold=0.3, curl=-0.05, thick=0.018, nl=4, nw=1)
        add(base_part, b.obj)


def top_z(y):
    """Hauteur du dos (corps + poitrail) dans le plan médian."""
    z = 0.0
    for e in (body, chest):
        dy = (y - e.c.y) / e.r.y
        if abs(dy) < 1:
            z = max(z, e.c.z + e.r.z * math.sqrt(1 - dy * dy))
    return z


def on(ell, lift=0.0):
    """Projection radiale sur un ellipsoïde (pour plaquer une feuille de nénuphar)."""
    return lambda q: ell.point(q - ell.c, lift)


def shell(origin, ells, lift=0.0):
    """Projection sur l'union de plusieurs ellipsoïdes (dos = corps + poitrail) : on lance un rayon
    depuis origin vers le point et on garde l'intersection la plus lointaine. Une feuille peut ainsi
    chevaucher le corps et le poitrail sans se casser."""
    o = Vector(origin)

    def proj(q):
        d = (Vector(q) - o).normalized()
        best = None
        for e in ells:
            oc = o - e.c
            a = sum((d[i] / e.r[i]) ** 2 for i in range(3))
            b = 2 * sum(oc[i] * d[i] / e.r[i] ** 2 for i in range(3))
            c = sum((oc[i] / e.r[i]) ** 2 for i in range(3)) - 1
            disc = b * b - 4 * a * c
            if disc < 0:
                continue
            t = (-b + math.sqrt(disc)) / (2 * a)
            if best is None or t > best[0]:
                best = (t, e)
        t, e = best
        p = o + d * t
        n = e.normal(p)
        return p + n * lift, n
    return proj


# ---------------------------------------------------------------- corps (rond, aquatique, bas)
body = Ell((0, -0.08, 0.52), (0.46, 0.62, 0.4))
chest = Ell((0, 0.28, 0.67), (0.38, 0.36, 0.4))
add("Body_Skin", body.mesh("Body", 24, 12))
add("Body_Skin", chest.mesh("Chest", 20, 12))

# ventre et poitrail : bandes crème
bands = [(-150, -124), (-120, -96), (-92, -68), (-64, -40), (-36, -12)]
for k, (t0, t1) in enumerate(bands):
    e = chest if t0 > -70 else body
    add("Body_Belly", ell_patch(f"Belly{k}", e, sphx, -40, 40, t0, t1, na=5, nb=2,
                                lift=0.01, thick=0.03, dome=0.012))

# ligne de vague lumineuse sur chaque flanc (héritage Aquafin), sous les feuilles
for side in (-1, 1):
    azs = list(range(60, 166, 6))
    pts = [body.point(sph(side * az, -12 + 7 * math.sin(math.radians(az - 60) * 4.2)), 0.004)[0] for az in azs]
    add("Body_Glow", tube("FlankWave", pts, [0.016 - 0.007 * k / len(pts) for k in range(len(pts))],
                          bevel_res=0, res_u=1))

# trois grandes feuilles de nénuphar sur le dos (de l'arrière vers l'avant, chacune un peu plus haute
# pour se chevaucher sans se traverser), encoches orientées différemment comme sur un étang
ORIGIN = Vector((0, -0.02, 0.45))
PADS = [
    # (direction du centre depuis ORIGIN, encoche, rayon, décollement, gouttes (rf, angle, rayon))
    (Vector((0, -0.8, 0.62)), Vector((1, -0.2, 0)), 0.44, 0.012, [(0.55, 2.4, 0.04)]),
    (Vector((0, -0.08, 1)), Vector((-1, -0.6, 0)), 0.52, 0.032, [(0.45, 1.1, 0.055), (0.66, 3.9, 0.036)]),
    (Vector((0, 0.62, 0.78)), Vector((0.8, 1, 0)), 0.36, 0.052, [(0.5, 4.4, 0.04)]),
]
for k, (d, notch, R, lift, drops) in enumerate(PADS):
    proj = shell(ORIGIN, (body, chest), lift)
    c, n = proj(ORIGIN + d)
    pad = LilyPad(f"BackPad{k}", c, n, notch, R, rim=0.03, nr=4, na=26, thick=0.032, proj=proj)
    add("Body_Pad", pad.obj)
    pad.veins("Body_Glow", 8 if R > 0.4 else 7)
    for rf, a, r in drops:
        pad.drop("Body_Drop", rf, a, r)
# deux petites feuilles qui descendent sur les hanches (le camouflage se voit aussi de profil)
for side in (-1, 1):
    proj = shell(ORIGIN, (body, chest), 0.0)
    c, n = proj(ORIGIN + Vector((side * 0.8, -0.62, 0.62)))
    pad = LilyPad("HipPad", c, n, Vector((0, -0.3, -1)), 0.21, notch=34, rim=0.025, nr=4, na=24, thick=0.03,
                  proj=proj)
    add("Body_Pad", pad.obj)
    pad.veins("Body_Glow", 6, 0.008)

# ---------------------------------------------------------------- cou (court) et crête de pétales
neck_pts = [Vector((0, 0.42, 0.8)), Vector((0, 0.54, 0.98)), Vector((0, 0.64, 1.13))]
add("Body_Skin", tube("Neck", neck_pts, [0.24, 0.22, 0.2], bevel_res=3, res_u=6))
neck = Ell((0, 0.55, 0.97), (0.21, 0.21, 0.22))
for k, t in enumerate((-35, -10, 15)):   # gorge crème
    add("Body_Belly", ell_patch(f"Throat{k}", neck, sphx, -44, 44, t - 11, t + 11, na=6, nb=2,
                                lift=0.008, thick=0.025))
for k, t in enumerate((112, 140)):       # deux pétales roses sur la nuque, penchés vers l'arrière
    p, nrm = neck.point(sphx(0, t), -0.03)
    petal("Body_Fin", "Body_Glow", "NapePetal", p, (nrm + BACK * 0.7), (1, 0, 0), 0.2 - 0.03 * k, 0.07,
          fold=0.3, curl=0.04, thick=0.022, nl=6, nw=1, rib=0.014)

# ---------------------------------------------------------------- tête (grosse et ronde : bébé)
skull = Ell((0, 0.8, 1.36), (0.37, 0.34, 0.31))
snout = Ell((0, 1.08, 1.24), (0.25, 0.23, 0.15))
jaw = Ell((0, 1.0, 1.14), (0.22, 0.2, 0.1))
add("Head_Skin", skull.mesh("Skull", 24, 12))
add("Head_Skin", snout.mesh("Snout", 20, 10))
add("Head_Belly", jaw.mesh("Jaw", 20, 10))       # menton crème
rig["Head"] = Vector((0, 0.62, 1.12))

# chapeau : feuille de nénuphar sur le crâne (encoche vers l'arrière), fleur ouverte au centre
c, n = skull.point(sphx(0, 98), 0.0)
hat = LilyPad("HeadPad", c, n, Vector((0.3, -1, 0)), 0.32, rim=0.04, nr=4, na=24, thick=0.03,
              proj=on(skull, 0.02))
add("Head_Pad", hat.obj)
hat.veins("Head_Glow", 7, 0.008)
hat.drop("Head_Drop", 0.62, 1.4, 0.035)
fc, fn = skull.point(sphx(0, 96), 0.012)     # la fleur sort du chapeau-feuille
water_lily("Head_Petal", "Head_Pearl", "Head_Pollen", fc, fn + BACK * 0.12, 0.27, spin=0.2)

# goutte de rosée sur le front (à la place de la perle de l'Aquafin)
p, nrm = skull.point(sphx(0, 42), 0.0)
add("Head_Drop", ellipsoid("ForeheadDrop", p + nrm * 0.022, (0.045, 0.045, 0.034), 12, 8,
                           nrm.to_track_quat("Z", "Y")))

for side in (-1, 1):
    # arcades sourcilières sarcelle profond
    add("Head_Scales", ell_patch("Brow", skull, sph, side * 22, side * 50, 31, 40, na=6, nb=2,
                                 lift=0.008, thick=0.035, dome=0.014))
    # grands yeux lilas, grosse pupille ronde, deux reflets
    p, nrm = skull.point(sph(side * 36, 12))
    q = nrm.to_track_quat("Z", "Y")
    add("Head_Eye", ellipsoid("Eye", p - nrm * 0.02, (0.118, 0.133, 0.075), 18, 10, q))
    add("Head_Pupil", ellipsoid("Pupil", p + nrm * 0.036, (0.072, 0.085, 0.03), 12, 7, q))
    add("Head_Shine", ellipsoid("Shine", p + nrm * 0.058 + Vector((side * 0.012, 0.0, 0.04)), (0.027,) * 3, 10, 6))
    add("Head_Shine", ellipsoid("Shine2", p + nrm * 0.06 + Vector((-side * 0.022, 0.0, -0.028)), (0.012,) * 3, 8, 5))
    # joues roses
    p, nrm = skull.point(sph(side * 60, -14), 0.0)
    add("Head_Petal", ellipsoid("Blush", p, (0.06, 0.045, 0.014), 10, 5, frame(nrm, UP)))
    # oreilles en nageoires-pétales roses translucides, nervure lumineuse
    root, nr = skull.point(sph(side * 108, 20), -0.04)
    petal("Head_Fin", "Head_Glow", "EarPetal", root, X(side, (1, -0.45, 0.25)), X(side, (0.1, 0.8, 0.6)),
          0.34, 0.11, fold=0.32, curl=-0.06, thick=0.022, nl=9, nw=2, rib=0.014, veins=2, lifts=(0.013,))
    root2, _ = skull.point(sph(side * 120, 38), -0.04)
    petal("Head_Fin", "Head_Glow", "EarPetal2", root2, X(side, (0.75, -0.6, 0.55)), X(side, (0.0, 0.7, 0.7)),
          0.24, 0.08, fold=0.32, curl=-0.05, thick=0.02, nl=7, nw=1, rib=0.012)
    # barbillons souples terminés par une goutte d'eau
    b, _ = snout.point(sph(side * 74, 2), -0.012)
    bar = [b, b + X(side, (0.07, -0.03, -0.01)), b + X(side, (0.12, -0.07, -0.06)), b + X(side, (0.13, -0.1, -0.11))]
    add("Head_Skin", tube("Barbel", bar, [0.022, 0.017, 0.013, 0.011], bevel_res=1, res_u=3))
    add("Head_Drop", teardrop("BarbelDrop", UP, bar[-1] + Vector((0, 0, -0.03)), 0.034))
    # taches de rousseur lumineuses sous les yeux
    for k in range(3):
        p, nrm = skull.point(sph(side * (48 + 8 * k), -1 + 3 * k), 0.0)
        add("Head_Glow", ellipsoid("Freckle", p, (0.017, 0.017, 0.009), 8, 5, nrm.to_track_quat("Z", "Y")))
    # narines
    p, nrm = snout.point(sph(side * 22, 40))
    add("Head_Pupil", ellipsoid("Nostril", p - nrm * 0.004, (0.022, 0.016, 0.01), 8, 5, nrm.to_track_quat("Z", "Y")))
# petit sourire, coins relevés
add("Head_Pupil", tube("Mouth", [snout.point(sph(a, -33 + 9 * (abs(a) / 50) ** 2), 0.002)[0]
                                 for a in range(-50, 51, 10)], [0.009] * 11, bevel_res=1, res_u=1))

# ---------------------------------------------------------------- pattes (courtes, palmées)
LEGS = {"FL": (-1, 0.3), "FR": (1, 0.3), "BL": (-1, -0.38), "BR": (1, -0.38)}
for tag, (side, y) in LEGS.items():
    back = y < 0
    g = "Leg" + tag
    hip = Vector((side * 0.3, y, 0.46))
    rig[g] = hip
    thigh = Ell(hip + Vector((side * 0.07, -0.02 if back else 0.02, -0.06)),
                (0.18, 0.25, 0.23) if back else (0.15, 0.18, 0.2))
    add(g + "_Skin", thigh.mesh("Thigh", 14, 8))
    ankle = Vector((side * 0.38, y + 0.05, 0.1))
    add(g + "_Skin", tube("Shin", [thigh.c, (thigh.c + ankle) / 2 + Vector((0, 0.03 if back else -0.02, 0)), ankle],
                          [0.14, 0.12, 0.105], bevel_res=2, res_u=4))
    foot = Ell((side * 0.39, y + 0.12, 0.065), (0.15, 0.19, 0.075))
    add(g + "_Skin", foot.mesh("Paw", 12, 7))
    for a in (-34, 0, 34):
        b, _ = foot.point(sph(a, 6), -0.012)
        add(g + "_Skin", ellipsoid("Toe", b, (0.048, 0.05, 0.042), 8, 5))
        d = sph(a * 0.8, -12)
        add(g + "_Pearl", ellipsoid("Nail", b + d * 0.045, (0.03, 0.042, 0.022), 8, 5, d.to_track_quat("Y", "Z")))
    if not back:
        # petite nageoire-pétale au coude
        root, _ = thigh.point(sph(side * 125, 10), -0.03)
        petal(g + "_Fin", g + "_Fin", "ElbowPetal", root, X(side, (0.5, -0.8, 0.45)), X(side, (-0.2, 0.2, 1)),
              0.2, 0.065, fold=0.3, curl=0.0, thick=0.02, nl=6, nw=1)
        petal(g + "_Fin", g + "_Fin", "ElbowPetal2", root, X(side, (0.35, -0.9, 0.0)), X(side, (-0.2, 0.0, 1)),
              0.16, 0.05, fold=0.3, curl=0.0, thick=0.02, nl=5, nw=1)

# ---------------------------------------------------------------- nageoires-pétales (à la place des ailes)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.29, 0.2, 0.9)), X(side, (0.5, 0.14, 1.08))
    rig[g] = S
    add(g + "_Skin", tube("Arm", [S, (S + W) / 2 + Vector((0, 0.02, 0.03)), W], [0.072, 0.062, 0.048], bevel_res=2))
    add(g + "_Skin", ellipsoid("Wrist", W, (0.055,) * 3, 12, 8))
    dirs = (X(side, (0.7, -0.05, 0.85)), X(side, (0.95, -0.5, 0.4)), X(side, (0.6, -0.95, 0.05)))
    nw_ = dirs[0].cross(dirs[2]).normalized()
    if nw_.z < 0:
        nw_ = -nw_
    for k, (d, L, Wd) in enumerate(zip(dirs, (0.62, 0.58, 0.46), (0.2, 0.19, 0.15))):
        petal(g + "_Fin", g + "_Glow", "WingPetal", W + nw_ * (0.016 * (k - 1)), d, nw_, L, Wd,
              fold=0.24, curl=0.06, thick=0.024, nl=10, nw=2, rib=0.016, veins=2, lifts=(0.014, -0.014),
              vr=0.0065, shape=(0.5, 0.6))

# ---------------------------------------------------------------- queue de poisson (deux segments)
T1 = [(0, -0.52, 0.48), (0, -0.82, 0.36), (0, -1.04, 0.26), (0.03, -1.22, 0.23)]
T2 = [(0.02, -1.16, 0.235), (0.05, -1.44, 0.2), (0.16, -1.64, 0.2), (0.28, -1.78, 0.23)]
R1, R2 = (0.27, 0.15), (0.15, 0.065)
rig["Tail1"], rig["Tail2"] = Vector(T1[0]), Vector(T2[0])


def tail_r(R, s):
    return R[0] + (R[1] - R[0]) * s ** 0.9


def tail_frame(T, s):
    """Point de l'axe, direction (vers le bout) et côté (+X local) de la queue."""
    p = bez3(*T, s)
    d = (bez3(*T, min(1, s + 0.02)) - bez3(*T, max(0, s - 0.02))).normalized()
    return p, d, d.cross(UP).normalized()


def chevron(k=0.45):
    return lambda a, b: sphx(a, b + k * abs(a))


for g, T, R in (("Tail1", T1, R1), ("Tail2", T2, R2)):
    ss = [k / 7 for k in range(8)]
    add(g + "_Skin", tube(g, [bez3(*T, s) for s in ss], [tail_r(R, s) for s in ss], bevel_res=3, res_u=3))
    if g == "Tail1":
        # rayures sarcelle profond en chevrons (héritage Aquafin)
        for s in (0.32, 0.62, 0.9):
            p, d, _ = tail_frame(T, s)
            r = tail_r(R, s)
            w = math.degrees(0.034 / r)
            o = ell_patch("TailStripe", Ell(p, (r, r, r)), chevron(), -48, 48, 90 - w, 90 + w, na=8, nb=1,
                          lift=0.006, thick=0.02, dome=0.0, bevel=0.0)
            rot = Vector((0, 1, 0)).rotation_difference(-d)
            for v in o.data.vertices:
                v.co = p + rot @ (v.co - p)
            add(g + "_Scales", o)
    # points lumineux sur les côtés (bulles)
    for k, s in enumerate((0.35, 0.72) if g == "Tail1" else (0.25, 0.6)):
        p, d, sd = tail_frame(T, s)
        r = tail_r(R, s)
        for side in (-1, 1):
            nr = (sd * side * 0.95 + UP * 0.3).normalized()
            sz = 0.032 * (1 - 0.15 * k) * (1 if g == "Tail1" else 0.75)
            add(g + "_Glow", ellipsoid("TailDot", p + nr * r, (sz, sz, sz * 0.45), 8, 5,
                                       nr.to_track_quat("Z", "Y")))

# crête festonnée rose sur la première moitié de la queue (nageoire dorsale de l'Aquafin)
base, top, peaks = [], [], []
n = 19
for k in range(n):
    s = 0.04 + 0.86 * k / (n - 1)
    p, d, _ = tail_frame(T1, s)
    b = p + UP * (tail_r(R1, s) - 0.04)
    h = (0.12 - 0.07 * s) * (0.72 + 0.28 * abs(math.cos(math.pi * 3 * k / (n - 1))))
    base.append(b)
    top.append(b + (UP - d * 0.5).normalized() * (h + 0.04))
    if k in (3, 9, 15):
        peaks.append((b, top[-1]))
add("Tail1_Fin", strip_fin("TailCrest", base, top, 0.022))
for b, t in peaks:
    add("Tail1_Glow", tube("CrestRay", [b, b.lerp(t, 0.5), b.lerp(t, 0.9)], [0.012, 0.01, 0.005],
                           bevel_res=1, res_u=2))

# feuille de nénuphar flottante au bout de la queue (horizontale, encoche vers la queue),
# un bouton de fleur fermé et une goutte posés dessus
tip, d, sd = tail_frame(T2, 1.0)
dh = Vector((d.x, d.y, 0)).normalized()
add("Tail2_Skin", ellipsoid("TailKnob", tip, (0.07,) * 3, 12, 8))
pc = tip + dh * 0.03 - UP * 0.06     # la queue arrive au centre par l'encoche, comme une tige
fluke = LilyPad("TailPad", pc, UP, -dh, 0.36, notch=40, rim=0.05, dome=0.0, wav=0.02, nr=4, na=26, thick=0.034)
add("Tail2_Pad", fluke.obj)
fluke.veins("Tail2_Glow", 7)
fluke.drop("Tail2_Drop", 0.6, 2.0, 0.045)
bp, bn = fluke.point(0.6, 3.3, fluke.thick / 2)
lily_bud("Tail2_Petal", "Tail2_Pad", bp, UP + dh * 0.15, 0.11, spin=0.3)

parts = build_parts()
export("Lilyfin", parts, out, rig)
for o in sorted(parts, key=lambda o: o.name):
    print(f"[dragon]   {o.name:16s} {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    o.rotation_mode = "XYZ"      # les ellipsoïdes orientés sont en QUATERNION : sinon pas de rotation
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_euler = (0, 0, math.radians(-16))
render_previews("Lilyfin", out, (0.05, -0.2, 0.7), [
    ("preview", (2.9, 3.3, 2.0)),
    ("side", (5.2, -0.2, 1.3)),
    ("back", (-3.0, -4.0, 2.8)),
])
dbg = os.environ.get("LILY_DEBUG")   # gros plans de contrôle facultatifs (hors livrables)
if dbg:
    render_previews("dbg", dbg, (0.0, 0.9, 1.35), [("head", (0.9, 2.7, 1.9))], size=480)
    render_previews("dbg", dbg, (0.3, -1.9, 0.3), [("tail", (1.4, -2.6, 1.4))], size=480)
    render_previews("dbg", dbg, (0.0, -0.1, 0.7), [("top", (0.01, -0.1, 4.8))], size=480)
print("[dragon] Lilyfin ok")
