# Dragon Haven : Emberwing V3 (« Ember Baby »), dragon de feu commun (design original).
# Bébé dragon en style low-poly facetté : facettes planes bien visibles, ombrage plat.
# V3 = raffinement de la V2 (même corps, mêmes proportions d'ailes et de queue), puis passe « tête de dragon » :
# - Palette volcanique : peau rouge cramoisi, armure anthracite / noir volcanique, poitrail en plaques de
#   magma orange doré, membranes cramoisi sombre, cornes et griffes en obsidienne, yeux ambre.
# - Tête de bébé (toujours grosse) mais anatomie de reptile : crâne allongé vers l'arrière, front et
#   arcades en plans anguleux, museau long à flancs plats et arête nasale (deux petites écailles pointues),
#   mâchoire supérieure avancée, mâchoire inférieure séparée en retrait, bouche discrète, deux narines,
#   quatre petites dents à peine visibles, joues et coin de mâchoire en plaques anguleuses.
# - Yeux en amande (coin arrière relevé), iris ambre doré, pupille de reptile en fente verticale, un seul
#   petit reflet, paupières de roche sombre (épaisse au-dessus, fine en dessous) : regard vif, un peu
#   mystérieux, toujours amical.
# - Cornes de dragon : épaisses, plantées en haut à l'arrière du crâne, base large et pointe effilée,
#   balayées vers l'arrière et un peu vers l'extérieur ; obsidienne avec un anneau de lave à la base et
#   deux fissures courtes sur leur longueur. Petites cornes secondaires dessous, collerette d'épines.
# - Plaques de roche en relief intégrées à l'anatomie : front, arcades, tempes, joues, museau, nuque, cou,
#   haut du dos, épaules, flancs, cuisses, genoux, flancs de la queue. La lave longe le bord de plusieurs
#   plaques puis s'en échappe en fissure : elle semble couler sous l'armure.
# - Fissures de magma larges et ramifiées : front, joues, cou, poitrail, ventre, épaules, pattes, queue.
# - Poitrail : colonne de plaques de magma orange doré en chevrons, joints lumineux.
# - Ailes de chauve-souris : os sombres, membrane cramoisi sombre, veines orange discrètes.
# - Queue qui s'enroule sur le côté, terminée par une grande flamme facettée bien visible (orange autour,
#   jaune doré au cœur) posée sur une braise.
#
# Pièces (<Groupe>_<Matière>, une MeshPart chacune dans Roblox, animées en code par DragonRig) :
#   Body  : Skin (peau cramoisi, PrimaryPart qui porte les articulations), Plates (facettes et plaques
#           de roche sombre), Belly (plaques de magma du poitrail), Glow (fissures, joints et coulures de
#           magma), Horn (crête dorsale)
#   Head  : Skin (tête et mâchoire inférieure), Plates (facettes, plaques, paupières), Glow, Horn (cornes,
#           épines, écailles du nez, narines, bouche), Eye, Pupil (fentes), Shine, Tooth (NOUVEAU : dents)
#   LegFL / LegFR / LegBL / LegBR : Skin, Plates, Glow, Horn (griffes)
#   WingL / WingR : Skin (attache cramoisi de l'aile), Plates (os sombres), Membrane, Glow (veines),
#           Horn (griffe du pouce)
#   Tail1 : Skin, Plates, Glow, Horn
#   Tail2 : Skin, Plates, Glow (fissures et braise du bout), Horn, Flame, FlameCore
# Articulations (Emberwing_rig.json) : Head, LegFL, LegFR, LegBL, LegBR, WingL, WingR, Tail1, Tail2, Flame.
# 49 pièces : tous les noms de la V2, plus Body_Belly, WingL_Plates, WingR_Plates et Head_Tooth.
# ATTENTION, inversion par rapport à la V2 : Skin est maintenant le rouge cramoisi, Plates la roche sombre.
# Couleurs Roblox conseillées (SmoothPlastic sauf mention) :
#   Skin (150, 26, 30), Plates (44, 38, 38), Horn (24, 19, 19), Belly (235, 120, 32), Tooth (232, 214, 186),
#   Membrane (105, 20, 24), Glow Neon (255, 128, 24), Eye (255, 165, 30), Pupil (14, 10, 10),
#   Shine Neon (255, 255, 255), Flame Neon (255, 96, 18), FlameCore Neon (255, 214, 90).
# Le style facetté vient des fonctions lp_* de dragon_common (fusion voxel + réduction, ombrage plat) :
# importer le FBX tel quel, sans lisser les normales.
# Sorties : Emberwing.fbx, Emberwing_rig.json, Ember_Baby_V3.blend (et la même chose sous Emberwing.blend),
#   aperçus _preview, _side, _back, _3q.
# Vues de contrôle facultatives (face, dessus, contre-plongée) : variable EMBERWING_DEBUG=<dossier>.
# Usage : blender --background --factory-startup --python make_emberwing.py -- <dossier_sortie>
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Quaternion
from dragon_common import *

out = out_dir()
reset()
rnd = random.Random(11)


def lin(r, g, b):
    """Couleur sRGB 0-255 (celle à mettre dans Studio) -> valeur linéaire pour l'aperçu Blender."""
    return tuple((c / 255) ** 2.2 for c in (r, g, b))


# couleurs d'aperçu = palette Roblox conseillée (Roblox recolore chaque matière d'après son suffixe)
set_palette({
    "Skin": (*lin(150, 26, 30), 0),        # rouge cramoisi profond
    "Plates": (*lin(44, 38, 38), 0),       # anthracite, roche volcanique
    "Horn": (*lin(24, 19, 19), 0),         # obsidienne
    "Belly": (*lin(235, 120, 32), 0.25),   # plaques de magma du poitrail (SmoothPlastic dans Roblox)
    "Glow": (*lin(255, 128, 24), 2.2),     # magma orange doré (Neon)
    "Membrane": (*lin(105, 20, 24), 0),    # cramoisi sombre
    "Eye": (*lin(255, 165, 30), 0.45),     # ambre doré
    "Pupil": (*lin(14, 10, 10), 0),
    "Tooth": (*lin(232, 214, 186), 0),     # dents ivoire (SmoothPlastic)
    "Shine": (1.0, 1.0, 1.0, 1.5),
    "Flame": (*lin(255, 96, 18), 2.6),
    "FlameCore": (*lin(255, 214, 90), 3.0),
})

rig = {}
UP, FWD, BACK = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((0, -1, 0))
WIDEN = 1.3   # largeur des fissures de magma (V3 : plus visibles que la V2)


def X(side, v):
    """Miroir gauche / droite : side = -1 (gauche, -X) ou 1 (droite, +X)."""
    return Vector((side * v[0], v[1], v[2]))


def two_tone(group, obj, pick):
    """Facettes de roche sombre (pick) dans <group>_Plates, le reste en cramoisi dans <group>_Skin."""
    dark = lp_split(obj, pick, group + "Dark")
    if dark is not None:
        add(group + "_Plates", dark)
    add(group + "_Skin", obj)


def armor(group, surf, at, r, aspect=1.0, along=None, height=0.032, sides=None, cracks=(), mat="Plates"):
    """Plaque de roche en relief (pièce <group>_Plates) d'où s'échappent des coulures de magma (<group>_Glow).
    cracks : liste de (direction, pas, largeur, arêtes longées). La lave longe d'abord le bord de la plaque
    sur quelques arêtes (comme si elle coulait dessous) puis s'en échappe dans la direction donnée."""
    o, c, n, outline = lp_shard(group + "Shard", surf, at, r, rnd, sides=sides or rnd.choice((5, 6, 6, 7)),
                                height=height, aspect=aspect, along=along)
    add(f"{group}_{mat}", o)
    for d, steps, w, seam in cracks:
        d = Vector(d) - n * Vector(d).dot(n)
        i_end = max(range(len(outline)), key=lambda i: (outline[i] - c).dot(d))
        lead = lp_rim_arc(surf, c, outline, i_end, seam) if seam else None
        start = lead[-1] if lead else outline[i_end]
        for g in lp_crack_walk(group + "Crack", surf, start, d, steps, rnd, step=0.06, width=w * WIDEN,
                               branches=1 if steps >= 4 else 0, lead=lead):
            add(group + "_Glow", g)
    return c, n


def crack_ell(name, surf, ell, d0, h0, steps, step=0.13, width=0.035, branches=1, turn=34):
    """Fissure ramifiée guidée par un ellipsoïde de référence (comme lp_crack), en veines lp_vein."""
    def one(path, w):
        k_n = len(path) - 1
        ws = [w * (0.35 + 0.65 * math.sin(math.pi * k / k_n)) for k in range(k_n + 1)]
        ws[-1] = w * 0.1
        return lp_vein(name, surf, [ell.point(d)[0] for d in path], ws)
    path = magma_path(d0, h0, steps, step, rnd, turn)
    width *= WIDEN
    objs = [one(path, width)]
    for _ in range(branches):
        i = rnd.randint(1, max(1, steps - 2))
        hb = Quaternion(path[i], math.radians(rnd.choice((-1, 1)) * rnd.uniform(40, 70))) @ Vector(h0)
        objs.append(one(magma_path(path[i], hb, max(2, steps // 2), step * 0.85, rnd, turn), width * 0.62))
    return objs


def curve_pt(pts, s):
    """Point d'un axe de queue (3 ou 4 points de contrôle) : Bézier quadratique ou cubique."""
    if len(pts) == 4:
        return bez3(*pts, s)
    p0, p1, p2 = pts
    return (1 - s) ** 2 * p0 + 2 * (1 - s) * s * p1 + s * s * p2


def zigzag_line(name, surf, path, n, amp, side_fn, w, rnd):
    """Fissure en zigzag plaquée le long d'un trajet : path(s) donne le point, side_fn(s) la direction
    du décalage alterné. Suit les courbes (queue, cornes) au lieu de couper en ligne droite."""
    pts = []
    for k in range(n + 1):
        s = k / n
        p = path(s)
        if 0 < k < n:
            p += side_fn(s) * amp * (1 if k % 2 else -1) * rnd.uniform(0.5, 1.1)
        pts.append(p)
    ws = [w * (0.4 + 0.6 * math.sin(math.pi * k / n)) for k in range(n + 1)]
    ws[-1] = w * 0.15
    return lp_vein(name, surf, pts, ws)


# ================================================================ corps (court, poitrail relevé)
belly = Ell((0, -0.15, 0.56), (0.4, 0.43, 0.38))
chest = Ell((0, 0.2, 0.74), (0.36, 0.33, 0.42))
neck = Ell((0, 0.34, 1.0), (0.25, 0.24, 0.26))
body = lp_fuse("Body", [belly.mesh("Belly", 24, 14), chest.mesh("Chest", 24, 14), neck.mesh("Neck", 20, 12)],
               voxel=0.028, tris=400, jitter=0.01, seed=1)
bs = LpSurface(body)
# facettes de roche : une bande le long de l'échine, des taches sur le dessus et les épaules, des facettes
# isolées. Body_Skin (cramoisi, dessous du ventre compris) couvre tout le corps :
# sa boîte englobante sert d'échelle et son centre de pivot, comme pour la V2.
two_tone("Body", body, lambda c, n: (n.z > 0.55 and abs(c.x) < 0.13 + 0.06 * lp_noise(c, 5, 3))
         or (n.z > 0.3 and lp_noise(c, 3.0, 1) > 0.22) or (n.z > 0 and rnd.random() < 0.05))

# poitrail : colonne de plaques de magma (Belly) en chevrons (pointe vers le bas, comme des écailles
# empilées), posée sur une sous-couche lumineuse (Glow) un peu plus large : la lave brille dans tous les
# joints et déborde sur les côtés de la colonne
def chevron(u, t):
    return sphx(u, t + 0.32 * abs(u))


bands = [(chest, 10, -14), (chest, -19, -41), (chest, -46, -68), (belly, -72, -94), (belly, -99, -121)]
for k, (e, t0, t1) in enumerate(bands):
    w = 30 - 2 * k   # la colonne s'affine vers le ventre
    add("Body_Belly", lp_patch(f"Belly{k}", bs, e, chevron, -w, w, t0, t1, na=4, nb=1, lift=0.016,
                               thick=0.045, dome=0.022))
for e, t0, t1 in ((chest, 14, -71), (belly, -69, -125)):
    add("Body_Glow", lp_patch("BellyLava", bs, e, chevron, -34, 34, t0, t1, na=6, nb=7, lift=0.006, thick=0.008,
                              dome=0.0))


# crête dorsale : pointes d'obsidienne aplaties, du garrot jusqu'à la queue
for k, t in enumerate(range(70, 168, 14)):
    e = chest if t < 85 else belly
    p, n = bs.snap(e.point(sphx(0, t))[0])
    add("Body_Horn", lp_spike("Spike", p - n * 0.03, (n + BACK * 0.5).normalized(), 0.2 - 0.008 * k, 0.07,
                              along=FWD, thin=0.4, bend=0.3))

# armure du corps (symétrique, contours tirés au hasard) : cou, haut du dos, épaules, flancs
for side in (-1, 1):
    out_x = X(side, (1, 0, 0))
    # flanc du cou, sous la tête
    armor("Body", bs, neck.point(sph(side * 80, 8))[0], 0.085, aspect=1.35, along=UP,
          cracks=[((0, 0.5, -1), 3, 0.032, 2)])
    # haut du dos : une plaque de chaque côté de la crête, une plus petite derrière
    armor("Body", bs, chest.point(sphx(side * 30, 106))[0], 0.1, aspect=1.5, along=BACK,
          cracks=[(out_x + Vector((0, 0, -0.4)), 4, 0.034, 2)])
    armor("Body", bs, belly.point(sphx(side * 34, 132))[0], 0.085, aspect=1.4, along=BACK)
    # épaule : grande plaque au-dessus de la patte avant, la lave coule vers le poitrail et vers l'arrière
    armor("Body", bs, chest.point(sph(side * 84, 22))[0], 0.13, aspect=1.3, along=FWD, height=0.042,
          cracks=[((0, 0.6, -1), 5, 0.042, 2), ((0, -1, -0.3), 4, 0.034, 1)])
    # flanc : plaque au-dessus de la cuisse
    armor("Body", bs, belly.point(sph(side * 112, 28))[0], 0.1, aspect=1.35, along=BACK,
          cracks=[((0, -0.4, -1), 4, 0.036, 2)])

# fissures de magma du poitrail et des flancs (ramifiées, plus larges que la V2)
for side in (-1, 1):
    for o in crack_ell("ChestCrack", bs, chest, sph(side * 50, 24), (side * 0.3, -0.4, -1), 6, step=0.14,
                       width=0.042, branches=2):
        add("Body_Glow", o)
    for o in crack_ell("FlankCrack", bs, belly, sph(side * 140, 35), (0, -0.6, 1), 6, width=0.038):
        add("Body_Glow", o)
    for o in crack_ell("FlankCrack", bs, belly, sph(side * 100, -5), (0, -1, -0.4), 5, width=0.036):
        add("Body_Glow", o)

# ================================================================ tête (grosse tête de bébé, anatomie de dragon)
# Le générateur aléatoire est resynchronisé après la tête (voir RNG_HEAD plus bas) : pattes, ailes et
# queue gardent exactement les mêmes fissures et facettes que la version validée.
_rng_before_head = rnd.getstate()
RNG_HEAD = 1364   # mots de 32 bits consommés par l'ancienne tête (mesuré), rejoués après la nouvelle

# volumes : crâne allongé vers l'arrière, front et arcades en plans nets (boîtes), museau de reptile avec
# arête nasale plate, lèvre supérieure qui avance au-dessus de la mâchoire, joues, bosses des narines
cranium = Ell((0, 0.44, 1.5), (0.41, 0.43, 0.36))
occiput = Ell((0, 0.27, 1.57), (0.3, 0.24, 0.25))
snout = Ell((0, 0.9, 1.36), (0.13, 0.31, 0.1))
muzzle = Ell((0, 0.84, 1.28), (0.18, 0.32, 0.085))
vols = [cranium.mesh("Cranium", 24, 14), occiput.mesh("Occiput", 16, 10), snout.mesh("Snout", 20, 12),
        muzzle.mesh("Muzzle", 20, 10),
        lp_box("Forehead", (0, 0.64, 1.69), (0.32, 0.32, 0.15), rot=(-24, 0, 0)),
        lp_box("Nasal", (0, 0.9, 1.43), (0.12, 0.36, 0.06), rot=(-13, 0, 0)),
        lp_box("SnoutBox", (0, 0.88, 1.35), (0.22, 0.42, 0.14), rot=(-9, 0, 0))]   # flancs plats du museau
for side in (-1, 1):
    vols.append(ellipsoid("Cheek", X(side, (0.25, 0.56, 1.32)), (0.18, 0.2, 0.16), 16, 10))
    # arcade sourcilière anguleuse : le bout extérieur plus haut et plus en arrière (regard en amande)
    vols.append(lp_box("Brow", X(side, (0.19, 0.73, 1.6)), (0.21, 0.13, 0.07), rot=(-12, -side * 14, -side * 22)))
    vols.append(ellipsoid("NostrilBump", X(side, (0.05, 1.1, 1.43)), (0.04, 0.045, 0.03), 10, 6))
head = lp_fuse("Head", vols, voxel=0.022, tris=620, jitter=0.007, seed=2)
hs = LpSurface(head)
rig["Head"] = Vector((0, 0.36, 1.08))

# mâchoire inférieure : volume séparé, plus étroit et en retrait sous la lèvre supérieure ; la jonction
# des deux forme la ligne de la bouche
jaw = lp_fuse("Jaw", [ellipsoid("JawFront", (0, 0.76, 1.155), (0.14, 0.25, 0.058), 16, 8),
                      ellipsoid("JawBack", (0, 0.6, 1.18), (0.19, 0.17, 0.075), 16, 8)],
              voxel=0.02, tris=140, jitter=0.006, seed=5)
add("Head_Skin", jaw)

# yeux en amande : posés sous l'arcade, coin arrière relevé
eye_at = {side: hs.snap(X(side, (0.27, 0.8, 1.52)))[0] for side in (-1, 1)}
# facettes de roche : masque autour des yeux, arcades et dessus du front, taches sur le crâne, nuque
two_tone("Head", head, lambda c, n: any((c - p).length < 0.17 and (c - p).dot(UP) > -0.03 and abs(c.x) > 0.12
                                            for p in eye_at.values())
         or (c.z > 1.6 and c.y > 0.6 and abs(c.x) > 0.07 and n.z > 0.2)          # arcades et front
         or (n.z > 0.5 and c.y < 0.6 and lp_noise(c, 3.0, 4) > 0.1)               # taches sur le crâne
         or (c.y < 0.3 and abs(c.x) < 0.1 + 0.05 * lp_noise(c, 6, 8))             # bande de l'échine
         or rnd.random() < 0.03)

for side in (-1, 1):
    fwd = Vector((-side * 0.35, 1, -0.08))
    eye, up_arc, dn_arc, ec, en, ef, eu = lp_almond_eye("Eye", hs, eye_at[side], fwd, 0.14, 0.115, 0.085,
                                                        depth=0.042, tilt=0.2)
    add("Head_Eye", eye)
    es = LpSurface(eye)
    apex = ec + en * 0.03
    # pupille de reptile : fente verticale fine
    add("Head_Pupil", lp_decal("Pupil", es, apex + ef * 0.008, ef, UP - en * UP.dot(en), 0.017, 0.064, seg=10))
    # un seul petit reflet, en haut vers l'avant
    sp, sn = es.snap(apex + ef * 0.035 + eu * 0.035, 0.006)
    add("Head_Shine", ellipsoid("Shine", sp, (0.017, 0.017, 0.008), 8, 5, sn.to_track_quat("Z", "Y")))
    # paupières volcaniques : arête épaisse au-dessus (qui pointe vers l'arrière), plus fine en dessous
    lid = [up_arc[0] - ef * 0.05 + eu * 0.03] + [q + eu * 0.012 for q in up_arc] + [up_arc[-1] + ef * 0.02]
    add("Head_Plates", lp_vein("UpperLid", hs, lid, [0.02] + [0.03 + 0.03 * math.sin(math.pi * k / 8)
                                                              for k in range(9)] + [0.016], lift=0.035, sub=1))
    low = [dn_arc[0] - ef * 0.02] + [q - eu * 0.008 for q in dn_arc] + [dn_arc[-1] + ef * 0.012]
    add("Head_Plates", lp_vein("LowerLid", hs, low, [0.012] + [0.02 + 0.008 * math.sin(math.pi * k / 8)
                                                               for k in range(9)] + [0.01], lift=0.018, sub=1))

# cornes principales : épaisses, plantées en haut à l'arrière du crâne, base large et pointe effilée,
# balayées vers l'arrière et un peu vers l'extérieur. Obsidienne fendue de magma à la base et à mi-hauteur.
for side in (-1, 1):
    b, n = hs.snap(cranium.point(sph(side * 108, 50))[0])
    b -= n * 0.05
    hp = [b, b + X(side, (0.05, -0.04, 0.2)), b + X(side, (0.13, -0.2, 0.33)), b + X(side, (0.2, -0.44, 0.36))]
    horn, frames = lp_horn("Horn", hp, 0.125, sides=6, segs=7, up=(0, 1, 0), power=1.25)
    add("Head_Horn", horn)
    hsf = LpSurface(horn)
    # anneau de lave en zigzag juste au-dessus du crâne
    c1, r1, n1 = frames[1]
    t1 = (frames[2][0] - frames[0][0]).normalized()
    b1 = t1.cross(n1)
    ring = [c1 + (n1 * math.cos(a) + b1 * math.sin(a)) * r1 + t1 * 0.026 * (1 if k % 2 else -1)
            for k, a in ((k, 2 * math.pi * k / 12) for k in range(13))]
    add("Head_Glow", lp_vein("HornRing", hsf, ring, [0.026] * len(ring), sub=1))
    # fissures courtes sur quelques sections : face avant (vers le crâne) et face extérieure
    for s0, s1, off in ((0.22, 0.45, X(side, (0.4, 1, 0.3))), (0.5, 0.72, X(side, (1, 0.1, 0.4)))):
        o_d = off.normalized()
        add("Head_Glow", zigzag_line("HornCrack", hsf, lambda s, s0=s0, s1=s1, o_d=o_d: bez3(*hp, s0 + (s1 - s0) * s)
                                     + o_d * 0.12, 3, 0.022, lambda s: UP, 0.022, rnd))
    # petite corne secondaire, sous la grande, pointée vers l'arrière
    b2, n2 = hs.snap(cranium.point(sph(side * 128, 20))[0])
    b2 -= n2 * 0.02
    add("Head_Horn", lp_horn("Horn2", [b2, b2 + X(side, (0.06, -0.08, 0.04)), b2 + X(side, (0.08, -0.22, 0.05))],
                             0.05, sides=4, segs=3, power=1.1)[0])
    # épines des joues : collerette vers l'arrière, derrière la mâchoire
    for k, (az, el) in enumerate(((112, -4), (118, -24), (106, -40))):
        c, n3 = hs.snap(cranium.point(sph(side * az, el))[0])
        add("Head_Horn", lp_spike("CheekSpike", c - n3 * 0.02, X(side, (0.6, -1, 0.1 - 0.15 * k)),
                                  0.15 - 0.025 * k, 0.045, along=FWD, thin=0.45, bend=0.15))
    # narines : deux petites fentes sombres sur le devant des bosses du museau
    c, n4 = hs.snap(X(side, (0.052, 1.16, 1.44)))
    add("Head_Horn", ellipsoid("Nostril", c, (0.024, 0.014, 0.01), 6, 4,
                               n4.to_track_quat("Z", "Y") @ Quaternion(UP, math.radians(side * 30)), smooth=False))

# crête du crâne : pointes du haut du crâne à la nuque, et deux rangées plus courtes de part et d'autre
for k, d in enumerate((sph(180, 84), sph(180, 64), sph(180, 44), sph(180, 24))):
    c, n = hs.snap(occiput.point(d)[0] if k else cranium.point(d)[0])
    add("Head_Horn", lp_spike("CrestSpike", c - n * 0.02, (n + BACK * 0.6).normalized(), 0.14 - 0.014 * k, 0.05,
                              along=FWD, thin=0.4, bend=0.3))
for side in (-1, 1):
    for k, (az, el) in enumerate(((150, 40), (158, 18))):
        c, n = hs.snap(occiput.point(sph(side * az, el))[0])
        add("Head_Horn", lp_spike("NapeSpike", c - n * 0.02, (n + BACK * 0.7).normalized(), 0.1 - 0.015 * k, 0.04,
                                  along=FWD, thin=0.4, bend=0.3))

# bouche discrète : trait sombre sous la lèvre supérieure, coins à peine relevés (air paisible)
mouth = [muzzle.point(sph(a, -60 + 0.14 * abs(a)))[0] for a in range(-60, 61, 10)]
add("Head_Horn", lp_ribbon("Mouth", hs, mouth, [0.011] * len(mouth), lift=0.004))
# petites dents pointues à peine visibles sous la lèvre (2 crocs à l'avant, 2 plus petites derrière)
for a, ln in ((-12, 0.045), (12, 0.045), (-26, 0.032), (26, 0.032)):
    c, n = hs.snap(muzzle.point(sph(a, -50 + 0.14 * abs(a)))[0])
    add("Head_Tooth", lp_spike("Tooth", c - n * 0.012 - UP * 0.006, (-UP + FWD * 0.15 + n * 0.25), ln, 0.013,
                               along=FWD, thin=0.6, bend=0.1))

# armure de la tête : plaque du front (la lave descend sur l'arête du nez), arcades, tempes, joues
# anguleuses, coin de la mâchoire, nuque, arête du museau
armor("Head", hs, (0, 0.68, 1.79), 0.1, aspect=1.4, along=FWD, height=0.03, sides=5,
      cracks=[((0, 1, -0.4), 2, 0.028, 2)])
for o in crack_ell("BrowCrack", hs, cranium, sph(0, 86), (0, -1, 0.2), 4, step=0.14, width=0.032):
    add("Head_Glow", o)
for side in (-1, 1):
    armor("Head", hs, X(side, (0.2, 0.76, 1.68)), 0.06, aspect=1.35, along=X(side, (0.6, -1, 0.3)),
          height=0.016, sides=5)
    armor("Head", hs, X(side, (0.34, 0.5, 1.64)), 0.07, aspect=1.25, along=UP, height=0.026,
          cracks=[((0, -1, 0.1), 3, 0.028, 1)])
    armor("Head", hs, X(side, (0.44, 0.56, 1.3)), 0.095, aspect=1.6, along=Vector((0, 1, -0.35)), height=0.036,
          sides=4, cracks=[((0, -1, -0.3), 4, 0.032, 2)])
    armor("Head", hs, X(side, (0.36, 0.4, 1.2)), 0.06, aspect=1.4, along=Vector((0, 1, -0.6)), height=0.028,
          sides=4)
    armor("Head", hs, occiput.point(sph(side * 125, 38))[0], 0.08, aspect=1.25, along=BACK, height=0.028)
armor("Head", hs, (0, 0.84, 1.53), 0.055, aspect=1.5, along=FWD, height=0.022, sides=4)
# deux petites écailles pointues sur l'arête du nez
for k, (y, ln) in enumerate(((1.02, 0.06), (0.95, 0.045))):
    c, n = hs.snap((0, y, 1.5))
    add("Head_Horn", lp_spike("NoseSpike", c - n * 0.015, (n + BACK * 0.5).normalized(), ln, 0.03, along=FWD,
                              thin=0.45, bend=0.3))

# resynchronisation : le reste du dragon retrouve la même suite aléatoire que la version validée
rnd.setstate(_rng_before_head)
for _ in range(RNG_HEAD):
    rnd.getrandbits(32)

# ================================================================ pattes (courtes et trapues)
LEGS = {"FL": (-1, True), "FR": (1, True), "BL": (-1, False), "BR": (1, False)}
for tag, (side, front) in LEGS.items():
    g = "Leg" + tag
    if front:
        hip = X(side, (0.24, 0.28, 0.56))
        top = Ell(X(side, (0.29, 0.3, 0.42)), (0.17, 0.18, 0.22))
        ankle = X(side, (0.33, 0.36, 0.11))
        paw = Ell(X(side, (0.33, 0.43, 0.075)), (0.15, 0.18, 0.085))
    else:
        hip = X(side, (0.27, -0.3, 0.52))
        top = Ell(X(side, (0.33, -0.28, 0.4)), (0.2, 0.28, 0.27))
        ankle = X(side, (0.38, -0.12, 0.11))
        paw = Ell(X(side, (0.38, -0.05, 0.075)), (0.16, 0.19, 0.085))
    rig[g] = hip
    shin = tube("Shin", [top.c, (top.c + ankle) / 2, ankle], [0.15, 0.135, 0.12], bevel_res=2, res_u=4)
    leg = lp_fuse(g, [top.mesh("Top", 18, 10), shin, paw.mesh("Paw", 16, 8)], voxel=0.022, tris=170,
                  jitter=0.008, seed=3 + len(rig))
    ls = LpSurface(leg)
    # bas des pattes en roche sombre (avec un bord irrégulier), quelques facettes isolées
    two_tone(g, leg, lambda c, n: c.z < 0.19 + 0.05 * lp_noise(c, 6, 2) or rnd.random() < 0.06)
    # griffes d'obsidienne
    for a in (-32, 0, 32):
        c, n = ls.snap(paw.point(sph(a, 5))[0])
        add(g + "_Horn", lp_spike("Claw", c - n * 0.015, sph(a * 0.6, -25), 0.1, 0.035, along=UP, thin=0.8,
                                  bend=0.35))
    # plaque de l'épaule / de la cuisse, côté extérieur, d'où la lave coule vers le bas ; plaque du genou
    if front:
        armor(g, ls, top.point(X(side, (1, 0.15, 0.35)))[0], 0.09, aspect=1.4, along=UP,
              cracks=[((0, 0.3, -1), 4, 0.034, 2)])
        armor(g, ls, ankle + X(side, (0.02, 0.12, 0.1)), 0.06, aspect=1.2, along=UP, sides=5)
    else:
        armor(g, ls, top.point(X(side, (1, -0.1, 0.45)))[0], 0.115, aspect=1.35, along=FWD, height=0.038,
              cracks=[((0, 0.5, -1), 4, 0.036, 2), ((0, -1, -0.5), 3, 0.03, 1)])
        armor(g, ls, top.point(X(side, (0.5, 0.9, -0.1)))[0], 0.065, aspect=1.2, along=UP, sides=5)
    # fissure sur l'intérieur visible de la cuisse
    for o in crack_ell("LegCrack", ls, top, sph(side * 60 if front else side * 40, 10),
                       (0, 0.2 if front else 0.6, -1), 4, step=0.2, width=0.032, branches=0):
        add(g + "_Glow", o)

# ================================================================ ailes (petites, chauve-souris)
for tag, side in (("L", -1), ("R", 1)):
    g = "Wing" + tag
    S, W = X(side, (0.2, -0.02, 1.0)), X(side, (0.48, -0.06, 1.34))
    F = [X(side, (0.92, -0.16, 1.52)), X(side, (1.0, -0.38, 1.2)), X(side, (0.78, -0.52, 0.92))]
    R = X(side, (0.22, -0.28, 0.94))
    rig[g] = S
    # attache de l'aile : bosse cramoisi enfoncée dans le dos (bouge avec l'aile)
    add(g + "_Skin", lp_shade_flat(ellipsoid("WingRoot", S + X(side, (-0.04, -0.02, -0.05)), (0.065, 0.075, 0.055),
                                             7, 5, smooth=False)))
    # os sombres : bras, poignet et doigts
    add(g + "_Plates", lp_shade_flat(tube("Arm", [S, (S + W) / 2 + Vector((0, 0.03, 0.04)), W],
                                          [0.065, 0.05, 0.04], bevel_res=0, res_u=2)))
    add(g + "_Plates", lp_shade_flat(ellipsoid("Wrist", W, (0.05, 0.05, 0.05), 6, 4, smooth=False)))
    for f in F:
        add(g + "_Plates", lp_shade_flat(tube("Finger", [W, (W + f) / 2 + Vector((0, 0, 0.03)), f],
                                              [0.034, 0.024, 0.008], bevel_res=0, res_u=2)))
    add(g + "_Horn", lp_spike("Thumb", W, X(side, (0.3, 0.6, 0.7)), 0.12, 0.035, along=UP, thin=0.7))

    def dip(a, b, k=0.3):   # la membrane se creuse entre chaque doigt
        m = (a + b) / 2
        return m + (W - m) * k
    outline = [S, W, F[0]]
    outline += bezier_pts(F[0], dip(F[0], F[1]), F[1], 3)[1:]
    outline += bezier_pts(F[1], dip(F[1], F[2]), F[2], 3)[1:]
    outline += bezier_pts(F[2], dip(F[2], R, 0.2), R, 3)[1:]
    outline += [S]
    add(g + "_Membrane", lp_shade_flat(membrane("Membrane", outline, 0.022)))
    # veines orange discrètes, des deux côtés de la membrane (fines, un peu courbées)
    n = (F[0] - W).cross(F[2] - W).normalized()
    if n.z < 0:
        n = -n
    for a, b in ((F[0], F[1]), (F[1], F[2]), (F[2], R)):
        tip = W + (dip(a, b, 0.0) - W) * 0.78
        mid = (W + tip) / 2 + (b - a).normalized() * 0.03
        for sgn in (1, -1):
            add(g + "_Glow", lp_shade_flat(tube("Vein", [W + n * 0.014 * sgn, mid + n * 0.014 * sgn,
                                                         tip + n * 0.014 * sgn],
                                                [0.01, 0.007, 0.002], bevel_res=0, res_u=2)))

# ================================================================ queue (s'enroule sur le côté) et flamme
t1 = [Vector((0, -0.48, 0.52)), Vector((0, -0.82, 0.36)), Vector((0.08, -1.12, 0.3))]
t2 = [Vector((0.06, -1.08, 0.3)), Vector((0.28, -1.4, 0.28)), Vector((0.6, -1.5, 0.42)), Vector((0.74, -1.34, 0.7))]
rig["Tail1"], rig["Tail2"] = t1[0], t2[0]
for g, pts, radii, tris in (("Tail1", t1, [0.22, 0.17, 0.14], 200), ("Tail2", t2, [0.145, 0.11, 0.08, 0.06], 180)):
    tail = lp_fuse(g, [tube(g, pts, radii, bevel_res=3, res_u=6)], voxel=0.022, tris=tris, jitter=0.005,
                   seed=len(g) + len(pts))
    ts = LpSurface(tail)
    # la bande de roche de l'échine continue sur le dessus de la queue
    two_tone(g, tail, lambda c, n: (n.z > 0.6 and lp_noise(c, 4, 5) > -0.25) or rnd.random() < 0.03)
    # crête d'épines sur le dessus
    m = len(pts) - 1
    for k in range(5 if g == "Tail1" else 4):
        s = (k + 0.5) / (5 if g == "Tail1" else 4)
        i = min(int(s * m), m - 1)
        p = pts[i].lerp(pts[i + 1], s * m - i)
        tang = (pts[i + 1] - pts[i]).normalized()
        c, n = ts.snap(p + UP * 0.3)
        add(g + "_Horn", lp_spike("TailSpike", c - n * 0.02, (n - tang * 0.4).normalized(), 0.15 - 0.03 * s - (
            0.04 if g == "Tail2" else 0), 0.055 if g == "Tail1" else 0.04, along=-tang, thin=0.4, bend=0.3))

    def lat(s, side, pts=pts):   # direction latérale de la queue au point s
        a, b = curve_pt(pts, max(0, s - 0.05)), curve_pt(pts, min(1, s + 0.05))
        return (b - a).cross(UP).normalized() * side

    def tang_at(s, pts=pts):
        return (curve_pt(pts, min(1, s + 0.05)) - curve_pt(pts, max(0, s - 0.05))).normalized()
    # petites plaques sur le haut des flancs, en quinconce d'un flanc à l'autre ; la lave longe le bas
    # des premières
    r0 = radii[0]
    for side in (-1, 1):
        for s in ((0.15, 0.48, 0.8) if g == "Tail1" else (0.2, 0.55)):
            s += 0.08 if side > 0 else 0
            rr = r0 * (1 - 0.35 * s)
            at = curve_pt(pts, s) + lat(s, side) * rr * 1.2 + UP * rr * 0.6
            armor(g, ts, at, rr * (0.45 if g == "Tail1" else 0.55), aspect=1.45, along=tang_at(s), height=0.026,
                  sides=5, cracks=[((-UP - tang_at(s) * 0.4), 2, 0.026, 2)] if s < 0.6 else ())
    # fissures en zigzag sur les deux flancs : deux tronçons par flanc, décalés d'un flanc à l'autre
    for side in (-1, 1):
        for s0, s1 in (((0.04, 0.4), (0.5, 0.9)) if side < 0 else ((0.15, 0.55), (0.62, 0.95))):
            add(g + "_Glow", zigzag_line(
                "TailCrack", ts, lambda s, side=side, s0=s0, s1=s1: curve_pt(pts, s0 + (s1 - s0) * s) + lat(
                    s0 + (s1 - s0) * s, side) * 0.3 - UP * 0.04 + UP * 0.03 * math.sin(math.pi * s), 4, 0.05,
                lambda s: UP, 0.042, rnd))

# braise au bout de la queue et grande flamme facettée (pièces Flame / FlameCore, articulation Flame)
tip = t2[-1]
tipdir = (t2[-1] - t2[-2]).normalized()
# la flamme se penche un peu vers l'extérieur (+X) : elle dépasse du corps en vue de face
up = (tipdir + UP * 1.4 + Vector((0.4, 0, 0))).normalized()
add("Tail2_Glow", lp_shade_flat(ellipsoid("TailEmber", tip, (0.1, 0.1, 0.1), 7, 5, smooth=False)))
# couronne de langues : une grande au centre, quatre autour (orange) ; trois au cœur (jaune doré)
# (inclinaison avant / arrière, inclinaison latérale, échelle, sens de la torsion)
FLAME = {
    "Flame": [(0, 0, 1.0, 1), (0.55, 0, 0.7, 1), (-0.55, 0, 0.7, -1), (0, 0.6, 0.62, 1), (0, -0.6, 0.62, -1)],
    "FlameCore": [(0, 0, 0.62, 1), (0.45, 0.2, 0.42, 1), (-0.45, -0.2, 0.42, -1)],
}
SIZE = {"Flame": (1.05, 0.27), "FlameCore": (1.05, 0.16)}
for mat, tongues in FLAME.items():
    H, Wd = SIZE[mat]
    for tilt_x, tilt_y, s, sd in tongues:
        f = tongue(H * s, Wd * s, tilt=0, side=sd, curl=0.2, thick=0.62, seg=7, rings=6)
        f.rotation_euler = (tilt_y, tilt_x, 0)
        select_only(f)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        f.rotation_mode = "QUATERNION"
        f.rotation_quaternion = up.to_track_quat("Z", "Y")
        f.location = tip - up * 0.05 + up * (0.02 if mat == "FlameCore" else 0)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        add("Tail2_" + mat, lp_shade_flat(f))
rig["Flame"] = tip

parts = build_parts()
total = 0
for o in sorted(parts, key=lambda o: o.name):
    total += lp_tris(o)
    print(f"[dragon]   {o.name}: {lp_tris(o)} triangles")
print(f"[dragon] total {total} triangles, {len(parts)} pièces")
export("Emberwing", parts, out, rig)
# projet Blender (modèle tel qu'exporté, avant la pose des aperçus)
bpy.context.preferences.filepaths.save_version = 0   # pas de copie .blend1 à chaque génération
for blend in ("Ember_Baby_V3.blend", "Emberwing.blend"):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(out), blend), copy=True)

# aperçus : tête légèrement tournée vers le spectateur (pose du rendu uniquement, pas du FBX)
for o in parts:
    if o.name.startswith("Head_"):
        o.location -= rig["Head"]
        select_only(o)
        bpy.ops.object.transform_apply(location=True)
        o.location = rig["Head"]
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.radians(-16))
views = [
    ("preview", (2.6, 3.6, 1.9)),
    ("side", (5.1, -0.4, 1.35)),
    ("back", (-2.9, -4.0, 2.6)),
    ("3q", (1.5, 4.1, 1.65)),   # trois quarts face, cadrage proche de la référence
]
# vues de contrôle facultatives (face, dessus) dans un autre dossier : EMBERWING_DEBUG=<dossier>
dbg = os.environ.get("EMBERWING_DEBUG")
if dbg:
    os.makedirs(dbg, exist_ok=True)
    views = [("front", (0.25, 4.6, 1.35)), ("top", (0.02, -0.25, 5.2)), ("low", (-2.8, 2.6, 0.6))]
render_previews("Emberwing", dbg or out, (0.1, -0.2, 0.95), views)
print("[dragon] Emberwing ok")
