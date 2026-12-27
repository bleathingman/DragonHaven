# Dragon Haven : Solarius S8 « le grand sourire du matin » : le modèle S7 approuvé, avec des ailes refaites.
# Ailes : le dessin de l'aile S7 (quatre longs rayons d'or en pointe, fenêtres ambre entre eux, ourlet ambre),
# reposé vers le côté et coupé au poignet. Plus long et plus noble qu'Emberwing, des rayons de soleil.
# Pièces d'aile : WingL/R (Skin : bras ; Feather : toile ; Amber : ourlet) et WingL2/R2 (Gold : rayons et griffe ;
# Feather ; Amber). Tout le reste vient de Solarius_S7.fbx, sans changement.
# Usage : blender -b --factory-startup -P make_solarius_s8.py -- <dossier_modeles>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wings_s8 import *

ns = corps_s7("make_solarius_s7.py")
out = ns["out"]
core, plein, tail1, tail2, armF, legB, skin, OR = (ns[k] for k in ("core", "plein", "tail1", "tail2", "armF", "legB", "skin", "OR"))
parts = relire(os.path.join(out, "Solarius_S7.fbx"))
obstacles(parts, {"Body": [core], "Head": [plein], "Tail1": [tail1], "Tail2": [tail2],
                  "LegFR": [armF], "LegFL": [mir(armF)], "LegBR": [legB], "LegBL": [mir(legB)]})

rig = dict(ns["rig"])
# l'aile du S7 (mêmes points que dans make_solarius_s7.py), reposée à plat vers le côté
elbow, wrist, tips = dessin_s7((.16, -.12, 1.18), (.48, -.20, 1.43), (.74, -.18, 1.70),
                               [(1.19, -.10, 2.14), (1.23, -.26, 1.74), (1.18, -.42, 1.34), (.86, -.52, .96)], (.20, -.44, .98),
                               (-.28, .90, .33), ang_bras=-5, ang_main=-42, k=.784, kc=1.97)
attach = (.030, -.390)
wg = Wing8((.22, -.10, 1.265), 24, 20, elbow=elbow, wrist=wrist, tips=tips, attach=attach)
rig["WingL"], rig["WingR"] = V(-wg.S.x, wg.S.y, wg.S.z), wg.S.copy()
rig["WingL2"], rig["WingR2"] = V(-wg.W.x, wg.W.y, wg.W.z), wg.W.copy()
outer, inner, doigts = contours_s7(wg.wrist, wg.tips, wg.attach, .11)

W = wg.W
dist = lambda P: np.linalg.norm(P - A(*W), axis=1)
paints = {"arm": lambda P, N: mix(skin(P, N), mix(OR, W1, step(P[:, 0], .10, .45)), step(core(P), .02, .16)),
          "bone": lambda P, N: mix((.86, .55, .35), W1, step(dist(P), .02, .30)),
          "membrane": lambda P, N: mix((1.0, .62, .34), W1, step(dist(P), .0, .60)),
          "hem": lambda P, N: W1 * np.ones((len(P), 1)),
          "claw": lambda P, N: mix((.86, .55, .35), W1, step(dist(P), .03, .12))}
aile(wg, {"arm": "Skin", "bone": "Gold", "membrane": "Feather", "hem": "Amber", "claw": "Gold"}, paints, doigts, outer, inner,
     arm_r=(.122, .086, .068), finger_r=.050, trim=.050, claw=((-.01, .0, .02), (.0, .07, .07), (.04, .11, .13)))

# repli : drapé contre le corps, réglé et vérifié aux trois âges et à toutes les étapes (docs/DRAGON_WINGS.md) ;
# retirer « fold » pour relancer la recherche de pose_s8
V3 = dict(w=wg, fold={"arm": [1.3607, 0.6381, 0.8045], "hand": [-1.3365, -0.778, -0.0072]},
          pente=22, montee=18, ligne="milieu", plan=5, bas_doigts=-.25, arriere="queue", bout=30, close={"hand": {"k": 0.48, "parts": ["Gold", "Feather", "Amber"]},
                                                       "arm": {"k": 0.05, "parts": ["Feather", "Amber"]}})
livrer("Solarius_S8", "Solarius", out, parts, rig, V3["fold"], {"Shine": "Neon"}, (.84, .58, .42), [core, plein, tail1], peau=(ns, "plein", {"LegF": .11, "LegB": .11, "Tail1": .06, "Head": .11}), v3=V3)
print("[dragon] Solarius_S8 ok")
