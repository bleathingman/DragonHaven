# Performances (tâche T06)

Objectif : alléger le rendu pour un téléphone d'entrée de gamme (Galaxy A06), en visant aucun changement visible à distance normale. Aspect jugé sur quelques captures seulement : les dragons bougent, une comparaison au pixel près n'a pas été faite.
Mesures faites dans Studio, sur PC. **Rien n'a été vérifié sur un vrai téléphone.**

## Méthode

- Play avec la sauvegarde de test en mémoire. Scène remplie pour la mesure seulement (perdue à l'arrêt) : sur les six îles, 5 habitats de niveau 3 et 1 ferme par île, soit 150 dragons adultes ; l'île du joueur garde ses autres bâtiments.
- Personnage ancré au centre, caméra scriptée, qualité graphique de Studio forcée à `Level21` (remise ensuite sur automatique). En qualité automatique, les chiffres changent d'un lancement à l'autre.
- Moyenne de 120 images par vue, deux passes (`Stats`). Vues : A entrée de l'île 1, B centre vers l'île 1, D près des habitats de l'île 1.
- Les dragons sont animés : compter environ 3 % d'écart entre deux passes.

## Avant et après

Ombres (première passe) :

| Vue | Triangles d'ombre avant → après | Dessins d'ombre avant → après |
|---|---|---|
| A | 3 114 k → 2 154 k (-31 %) | 2 812 → 1 536 (-45 %) |
| B | 2 392 k → 1 635 k (-32 %) | 1 669 → 897 (-46 %) |
| D | 2 795 k → 1 898 k (-32 %) | 3 049 → 1 631 (-47 %) |

| Autre mesure | Avant | Après |
|---|---|---|
| Triangles de la scène, A / B / D | 1 359 k / 2 604 k / 796 k | 1 359 k / 2 604 k / 783 k (inchangés) |
| Dessins de la scène, A / B / D | 1 134 / 1 583 / 965 | 1 135 / 1 576 / 944 (inchangés) |
| Pièces qui projettent une ombre (client) | 23 780 sur 29 004 | 12 114 sur 29 004 |
| Temps GPU par image, A / B / D (ms) | 7,2 / 7,3 / 7,5 | 7,4 / 7,9 / 7,6 (pas de gain sur ce PC ; B un peu plus haut aux deux passes après, écart non expliqué) |
| Durée d'une image | 16,7 ms (plafond de 60) | 16,7 ms |
| Mémoire `BaseParts` / `GraphicsParts` (Mo) | 212 / 34 | 211 / 32 |

Le gain est donc un **nombre de dessins et de triangles d'ombre** en moins. Le PC est limité à 60 images par seconde et son temps GPU ne bouge pas. Sur un téléphone, les ombres sont probablement coupées aux bas niveaux de qualité (non vérifié) : le gain n'y vaut que si l'appareil les dessine.

Pendant un combat (vue vers le ciel vide, comparée à la vue A de la même séance) : triangles 1 359 k → moins de 1 k, dessins 1 135 → 6, temps GPU environ 7,5 → 3,7 ms, temps CPU de rendu environ 3,5 → 1,4 ms. En combat réel lancé par l'interface, l'outil a donné 6 triangles et 6 dessins (chiffre brut, à relire).

## Ce qui a changé

- **Dragons** (`DragonBuilder`) : plus d'ombre pour les pièces de moins de 60 % de la taille du corps, sauf la peau (`_Skin`), les membranes (`_Membrane`) et les ailes. C'est sans doute le gain principal (déduit de l'essai sur les bâtiments, pas mesuré seul).
- **Bâtiments construits par code** (`BuildingBuilder.trimShadows`) : plus d'ombre pour les pièces dont le plus grand côté fait moins de 2 studs, ou hautes de moins de 0,3 stud. Gain plus faible (vue B : environ -13 % de triangles d'ombre dans un essai à chaud, décor compris).
- **Décor de la place** : même règle, par `tools/studio/optimize_world.luau` (relançable, en Edit). 6 011 ombres retirées, 7 135 restantes. Copie d'avant : `ServerStorage.DH_Backup.World_avant_T06`. **La place doit être enregistrée pour garder ce changement.**
- **Combat** (`Arena`) : une fois le fond opaque, la caméra regarde le ciel vide ; elle est remise exactement à sa place à la fermeture (vérifié par un abandon).

## Essayé ou contrôlé, sans changement

- `CanTouch` et `CanQuery` coupés sur tout le décor à chaud : aucune différence de mémoire ni de temps de physique.
- 242 lumières éteintes à chaud : aucune différence mesurable (aucune n'avait d'ombre).
- `RenderFidelity` des dragons : déjà `Automatic`.
- `CollisionFidelity` des dragons : reste `Default` ; la mémoire `PhysicsCollision` mesurée est nulle.
- Rayon de streaming (1 024) : non changé. Les îles opposées sont à environ 600 studs ; le réduire assez pour gagner quelque chose les ferait disparaître.

## Ce qui reste

- Les dragons pèsent le plus lourd : environ 25 000 triangles chacun, et la scène pleine monte à 6,3 millions de triangles en vue aérienne. Seul un travail sur les modèles (moins de triangles, moins de pièces par dragon) peut le réduire.
- SLIM (modèles lointains simplifiés) : en bêta et demande une place publiée ; non essayé.
- Menus Dragons et Construire (L7) : non mesurés à nouveau, non modifiés.

## Non vérifiable ici

Images par seconde, mémoire et chauffe sur un vrai téléphone ; rendu des ombres aux niveaux de qualité d'un téléphone ; six vrais joueurs en même temps.
