# Dragon Haven : génère src/shared/DragonWings.luau, les valeurs d'ailes des dragons S8, depuis leurs _rig.json
# (blocs fold, open, close et flap). Rien n'est recopié à la main : relancer après chaque nouvel export.
# Usage : blender --background --factory-startup --python make_dragon_wings.py
# DH_MODELS : dossier des _rig.json (assets/models sinon) ; DH_WINGS_OUT : fichier écrit (src/shared sinon).
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.environ.get("DH_MODELS") or os.path.join(HERE, "..", "..", "assets", "models")
OUT = os.environ.get("DH_WINGS_OUT") or os.path.join(HERE, "..", "..", "src", "shared", "DragonWings.luau")
ALL = ["Emberwing", "Solarius", "Thornback", "Voltwing", "Frostbite"]
# aile rangée : drapée contre le corps, elle peut s'en écarter mais jamais y entrer (au-dessus de 0).
FOLDED_TOP = 0


def fail(text):
    print("[ailes] REFUS :", text)
    sys.exit(2)


def lua(numbers, size, what):
    if not (isinstance(numbers, list) and len(numbers) == size and all(isinstance(n, (int, float)) for n in numbers)):
        fail(f"{what} : {size} nombres attendus, lu {numbers}")
    return "{ " + ", ".join(f"{round(n, 4) + 0.0:g}" for n in numbers) + " }"


def angles(block, what):
    return f"arm = {lua(block.get('arm'), 3, what + '.arm')}, hand = {lua(block.get('hand'), 3, what + '.hand')}"


out = """-- Dragon Haven : ailes en deux segments, par espèce (docs/DRAGON_WINGS.md). FICHIER GÉNÉRÉ par
-- tools/studio/make_dragon_wings.py depuis assets/models/<Espèce>_S8_rig.json : ne pas modifier à la main.
-- arm, hand : de la pose ouverte à la pose repliée ; open : de la pose à plat à la pose ouverte ;
-- close : pièces (matières) qui se resserrent, et facteur sur leur profondeur ;
-- flap : battement permis au sol (ground), en vol à plat (fly) et aile rangée (folded).
return {
"""
missing, two_ranges = [], []
for species in ALL:
    stem = f"{species}_S8"
    rig = json.load(open(os.path.join(MODELS, stem + "_rig.json"), encoding="utf-8"))
    if "fold" not in rig:
        fail(stem + " : pas de bloc fold")
    new = [key for key in ("open", "close", "flap") if key in rig]
    if new and len(new) != 3:
        fail(f"{stem} : open, close et flap vont ensemble, seulement {new}")
    out += f"\t{species} = {{\n\t\t{angles(rig['fold'], stem + ' fold')},\n"
    if new:
        out += f"\t\topen = {{ {angles(rig['open'], stem + ' open')} }},\n\t\tclose = {{\n"
        for segment in ("arm", "hand"):
            c = rig["close"][segment]
            if not 0 < c["k"] <= 1 or not c["parts"] or not all(p.isalnum() for p in c["parts"]):
                fail(f"{stem} close.{segment} : {c}")
            parts = ", ".join(f"{p} = true" for p in c["parts"])
            out += f"\t\t\t{segment} = {{ k = {c['k']:g}, parts = {{ {parts} }} }},\n"
        out += "\t\t},\n"
        flap = rig["flap"]
        if "open" in flap and "fly" not in flap:  # essais à deux plages : la même au sol et en vol
            two_ranges.append(species)
            flap = {"ground": flap["open"], "fly": flap["open"], "folded": flap["folded"]}
        flap = dict(flap, folded=[flap["folded"][0], min(flap["folded"][1], FOLDED_TOP)])
        ranges = []
        for key in ("ground", "fly", "folded"):
            text = lua(flap.get(key), 2, f"{stem} flap.{key}")
            if not flap[key][0] <= flap[key][1]:
                fail(f"{stem} flap.{key} : bas au-dessus du haut")
            ranges.append(f"{key} = {text}")
        out += f"\t\tflap = {{ {', '.join(ranges)} }},\n"
    else:
        missing.append(species)
    out += "\t},\n"
out += "}\n"
open(OUT, "w", encoding="utf-8", newline="\n").write(out)
print("[ailes] ok", OUT)
if two_ranges:
    print("[ailes] ATTENTION : flap à deux plages (ground et fly confondus) pour", ", ".join(two_ranges))
if missing:
    print("[ailes] ATTENTION : ancien format (fold seul, sans open/close/flap) pour", ", ".join(missing))
