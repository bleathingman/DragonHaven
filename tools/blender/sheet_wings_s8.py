# Dragon Haven : planche « avant / après » des ailes d'Emberwing et de Solarius (S7 en jeu contre S8).
# S7 au-dessus, S8 dessous ; adulte et bébé ; ouvertes, repliées (menu, face, trois quarts arrière, côté, dessus),
# puis en vol, aile levée et baissée, avec la mise à plat du jeu (bornes de flap.fly).
# Les S7 n'ont qu'une pièce d'aile rigide : « repliées » y montre leur pose de repos, comme en jeu.
# Usage : blender -b --factory-startup -P sheet_wings_s8.py -- <dossier_modeles> [dossier_sortie]
import os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "sheet_dragons_s8.py"), encoding="utf-8").read()
exec(compile(src.split('if __name__ == "__main__":')[0], "sheet_dragons_s8.py", "exec"))

CELL = 440
VUES = (("menu", "menu"), ("face", "face"), ("3/4 arrière", "arriere34"), ("côté", "profil"), ("dessus", "dessus"))
SHOTS = [(f"{etat}, {nom}", d, f, None) for etat, f in (("ouvert", 0), ("replié", 1)) for nom, d in VUES]
SHOTS += [("vol, levée", "trois", 0, 1), ("vol, baissée", "trois", 0, 0)]
cells = []
for sp in ("Emberwing", "Solarius"):
    for stage, age in (("Adulte", "adulte"), ("Bebe", "bébé")):
        # même échelle avant et après : un premier passage mesure, le second rend
        cadres, rendus = {}, []
        for passe in (0, 1):
            for suffix in ("S7", "S8"):
                parts, base, data = load(f"{sp}_{suffix}")
                cam = make_camera(CELL) if passe else None
                flap = data.get("flap", {}).get("fly", (-.45, .5))
                for i, (label, d, f, vol) in enumerate(SHOTS):
                    wing, w = (0.0, 0.0) if vol is None else (flap[vol], 1.0 if "open" in data else 0.0)
                    pts = poser(parts, base, data, stage, f, wing, w)
                    if not passe:
                        half, tgt = cadre(pts, DIR[d])
                        cadres.setdefault(i, []).extend(pts)
                    else:
                        half, tgt = cadre(cadres[i], DIR[d])
                        cells.append(view(cam, f"{sp} {suffix} {age} : {label}", DIR[d], half, CELL, tgt))
        print("[planche]", sp, stage, flush=True)
montage(cells, len(SHOTS), os.path.join(dest, "DragonWings_S8_sheet.png"), 2)
print("[planche] ailes ok")
