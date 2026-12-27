# Dragons S8 : rapport en dix points

2026-12-27. Mots employés : **Fait**, **Testé** (un test ou une mesure a tourné), **Vu** (jugé à l'œil sur des images ou en jeu), **Accepté** (par l'utilisateur), **Pas vérifié**.

## 1. Les dragons

| Espèce | Travail | Triangles | Pièces | Envergure adulte |
|---|---|---|---|---|
| Emberwing | ailes refaites, corps du S7 gardé | 25 174 | 44 | 15,3 studs |
| Solarius | ailes refaites, corps du S7 gardé | 25 824 | 44 | 15,2 studs |
| Thornback | refait en entier | 23 587 | 51 | 14,6 studs |
| Voltwing | refait en entier, museau classique demandé par l'utilisateur | 24 048 | 51 | 16,0 studs |
| Frostbite | refait en entier | 19 517 | 56 | 16,4 studs |

Fait, Testé, Vu, **Accepté** en jeu le 2026-12-27. Stonehorn et Aquafin restent en S7, déjà acceptés.

## 2. Sources Blender

- Modèles : `assets/models/<Espèce>_S8.blend`, `.fbx`, `_rig.json` (articulations et poses), `_colors.json`.
- Scripts : `tools/blender/make_<espèce>_s8.py`, avec `dragon_s8.py`, `wings_s8.py` et `pose_s8.py`.
- Testé : reconstruits depuis leurs scripts, les modèles sont identiques au sommet près.

## 3. Images

[Planche des dragons](../assets/models/DragonStyles_S8_sheet.png), [planche des ailes](../assets/models/DragonWings_S8_sheet.png), et pour chaque espèce `_hero`, `_side`, `_back`, `_views` et `_preview` dans `assets/models`.

## 4. Audit des ailes

Les 17 modèles en jeu ont été mesurés ([DRAGON_WINGS.md](DRAGON_WINGS.md)). Défaut majeur sur trois espèces : Emberwing et Solarius (71° d'inclinaison), Skydancer (63°). Cause commune : une aile en une seule pièce, qui bat mais ne se replie pas.

## 5. Corrections

- Aile en deux segments (bras et main), éventail qui se referme, repli drapé sur le dos et le flanc.
- La pose repliée en est à sa troisième version : les deux premières ont été refusées par le contrôle.
- Part de voile visible depuis la caméra des menus : 0,36 → 0,69 (Emberwing).
- Emberwing et Solarius sont corrigés. **Skydancer ne l'est pas** : il attend sa refonte ([PLAN_DRAGONS_RESTANTS.md](PLAN_DRAGONS_RESTANTS.md)).

## 6. Articulations et animations

- Marche, vol, atterrissage, repos, trois attaques, coup reçu, victoire et K.O. pour les cinq espèces.
- Testé : aucun saut de plus de 0,22 hauteur de hanches par image en combat (limite 0,25) ; ailes repliées sans traverser le corps, queue en mouvement comprise.
- Vu : posés, en vol et au combat.

## 7. Import dans Roblox

**Fait.** Les cinq FBX sont importés et actifs, à 0,0008 stud près des mesures de Blender. Deux petits défauts n'apparaissaient que sur les vrais modèles (aile d'Emberwing 0,04 stud sous le sol, repli saccadé de l'éventail de Solarius) : corrigés, sans toucher aux limites des tests.

## 8. Contrôle qualité

Contrôle 3D indépendant : approuvés avec limites. Relecture du code : approuvée. Regard du joueur en jeu : approuvé avec limites (adultes trop serrés dans un habitat, traité ensuite par des hauteurs de vol différentes).

## 9. Ce qui reste

- Dix espèces gardent leur ancien modèle : Lilyfin, Magmor, Skydancer, Arcanis, Nightfang, Mossboulder, Mirescale, Cinderbloom, Vaporis, Prismora. Un plan est écrit ; leur dessin attend l'accord de l'utilisateur.
- Environ 25 000 triangles par dragon : lourd pour un téléphone d'entrée de gamme. **Pas vérifié** sur un vrai appareil.
- Deux grands adultes d'un même habitat peuvent encore se frôler, surtout au sol.

## 10. Refaire l'import

Déjà fait ; utile seulement pour une autre place ou un retour en arrière.

1. Dans Studio, menu **File → Import 3D** : choisir chaque `assets/models/<Espèce>_S8.fbx`, sans fusionner ni renommer les pièces. Les modèles arrivent dans `Workspace`, gris et à la mauvaise échelle : c’est normal.
2. En mode Edit, lancer `tools/studio/setup_dragons_s8.luau`. Il corrige l’échelle, les couleurs, les articulations et la pose des ailes, puis range une copie prête dans `ServerStorage.DH_Import`. Il ne remplace rien. Lire son compte rendu : l’écart doit rester très faible.
3. Déplacer le modèle actuel dans `ServerStorage.DH_Backup`, et le nouveau dans `ReplicatedStorage.DragonHavenAssets.Dragons`, sous le nom de l’espèce.
4. Lancer tous les tests, regarder les dragons en jeu, puis enregistrer la place.

Retour en arrière : les anciens modèles sont dans `ServerStorage.DH_Backup`, sous le nom `<Espèce>_avant_S8`.
