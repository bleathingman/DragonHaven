# Dragon Haven : mêmes contre-contrôles que check_dragons_s8.py, appliqués à Emberwing S8 et Solarius S8.
# Usage : blender -b --factory-startup -P check_wings_s8.py -- <dossier_modeles>
import os
HERE = os.path.dirname(os.path.abspath(__file__))
__file__ = os.path.join(HERE, "check_dragons_s8.py")
src = open(__file__, encoding="utf-8").read()
old = 'for sp in ("Thornback", "Voltwing", "Frostbite"):'
assert src.count(old) == 1
exec(compile(src.replace(old, 'for sp in ("Emberwing", "Solarius"):'), "check_dragons_s8.py", "exec"))
