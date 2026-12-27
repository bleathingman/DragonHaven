# Dragon Haven : Emberwing S8 « le garnement » : le modèle S7 approuvé, avec des ailes refaites au standard.
# Ailes : le dessin de l'aile S7 (trois doigts en pointe, creux nets, grande griffe ivoire au poignet, ourlet braise),
# reposé vers le côté et coupé au poignet. Nerveux et déchiqueté.
# Pièces d'aile : WingL/R (Skin : bras ; Membrane ; Ember) et WingL2/R2 (Skin : doigts ; Membrane ; Ember ;
# Horn : griffe). Tout le reste vient de Emberwing_S7.fbx, sans changement.
# Usage : blender -b --factory-startup -P make_emberwing_s8.py -- <dossier_modeles>
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wings_s8 import *

ns = corps_s7("make_emberwing_s7.py")
out = ns["out"]
core, skull, tail1, tail2, armF, legB, skin, DEEP = (ns[k] for k in ("core", "skull", "tail1", "tail2", "armF", "legB", "skin", "DEEP"))
parts = relire(os.path.join(out, "Emberwing_S7.fbx"))
obstacles(parts, {"Body": [core], "Head": [skull], "Tail1": [tail1], "Tail2": [tail2],
                  "LegFR": [armF], "LegFL": [mir(armF)], "LegBR": [legB], "LegBL": [mir(legB)]})

rig = dict(ns["rig"])
# l'aile du S7 (mêmes points que dans make_emberwing_s7.py), reposée à plat vers le côté
elbow, wrist, tips = dessin_s7((.12, -.08, .96), (.40, -.17, 1.18), (.62, -.17, 1.41),
                               [(1.24, -.14, 1.88), (1.30, -.30, 1.38), (1.00, -.42, .93)], (.17, -.40, .86), (-.28, .90, .33),
                               ang_bras=-4, ang_main=-55, k=.80, kc=1.60)
attach = (.030, -.350)
wg = Wing8((.185, -.05, 1.055), 27.5, 16, elbow=elbow, wrist=wrist, tips=tips, attach=attach)
rig["WingL"], rig["WingR"] = V(-wg.S.x, wg.S.y, wg.S.z), wg.S.copy()
rig["WingL2"], rig["WingR2"] = V(-wg.W.x, wg.W.y, wg.W.z), wg.W.copy()
outer, inner, doigts = contours_s7(wg.wrist, wg.tips, wg.attach, .15)

W = wg.W
paints = {"arm": lambda P, N: mix(skin(P, N), mix(DEEP, W1, step(P[:, 0], .10, .42)), step(core(P), .02, .14)),
          "bone": lambda P, N: mix(mix(DEEP, W1, step(P[:, 0], .10, .42)), W1, step(np.linalg.norm(P - A(*W), axis=1), .05, .45)),
          "membrane": lambda P, N: mix((.85, .25, .25), W1, step(np.linalg.norm(P - A(*W), axis=1), .0, .70)),
          "hem": lambda P, N: W1 * np.ones((len(P), 1)),
          "claw": lambda P, N: mix((.6, .4, .3), W1, step(np.linalg.norm(P - A(*W), axis=1), .05, .12))}
aile(wg, {"arm": "Skin", "bone": "Skin", "membrane": "Membrane", "hem": "Ember", "claw": "Horn"}, paints, doigts, outer, inner,
     arm_r=(.108, .076, .060), finger_r=.047, trim=.048, claw=((-.01, .0, .02), (.0, .07, .09), (.03, .11, .18)))

# repli : drapé contre le corps, réglé et vérifié aux trois âges et à toutes les étapes (docs/DRAGON_WINGS.md) ;
# retirer « fold » pour relancer la recherche de pose_s8
V3 = dict(w=wg, fold={"arm": [1.4564, 0.9491, 0.6196], "hand": [-1.1061, -1.1982, 0.1035]},
          pente=22, montee=18, ligne="milieu", plan=5, bas_doigts=-.25, arriere="queue", bout=30, close={"hand": {"k": 0.4, "parts": ["Skin", "Membrane", "Ember"]},
                                                       "arm": {"k": 0.05, "parts": ["Membrane", "Ember"]}})
livrer("Emberwing_S8", "Emberwing", out, parts, rig, V3["fold"], {"Shine": "Neon"}, (.40, .16, .26), [core, skull, tail1], peau=(ns, "skull", {"LegF": .10, "LegB": .10, "Tail1": .06, "Head": .10}), v3=V3)
print("[dragon] Emberwing_S8 ok")
