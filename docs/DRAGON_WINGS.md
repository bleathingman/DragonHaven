# Ailes des dragons : audit et standard

Mesures faites dans Studio le 23 décembre 2026 sur les 17 modèles en jeu (stade bébé, ailes telles que modélisées).

- **Inclinaison** : angle entre la surface de l'aile et l'horizontale (normale dominante, pondérée par l'aire). 0° = à plat comme une aile d'avion, 90° = panneau debout.
- **Montée** et **recul** : direction de l'épaule vers le point le plus éloigné de l'aile, vers le haut et vers l'arrière.

## Audit

Classe A : anatomie correcte (40° ou moins). B : défaut mineur d'orientation ou de proportion (40 à 55°, attache basse, pas d'os visibles). C : défaut majeur (plus de 55°).

| Espèce | Inclinaison | Montée / recul | Structure | Problème | Correction | Classe | Priorité |
|---|---|---|---|---|---|---|---|
| Emberwing (S7) | 71° | 41° / 0° | bras, doigts, membrane | panneau debout, tourné vers l'avant ; presque rien vu de dessus | refaire l'aile au standard | **C** | 1 |
| Solarius (S7) | 71° | 42° / 1° | bras, doigts, membrane | même défaut | refaire l'aile au standard | **C** | 1 |
| Skydancer | 63° | 17° / 28° | voile, attache basse | voile dressée, attachée sous le dos | à traiter avec sa refonte | **C** | 2 |
| Lilyfin | 55° | 48° / 9° | nageoire, sans bras | dressée ; nageoire voulue par l'espèce | rabattre vers l'horizontale | B | 3 |
| Thornback | 50° | 43° / 9° | feuille, sans bras | dressée, trop petite | **refait dans ce lot** | B | fait ici |
| Prismora | 44° | 8° / 38° | éventail de cristal | un peu dressée | à traiter avec sa refonte | B | 4 |
| Magmor | 41° | 38° / 14° | bras, membrane | trop petite pour son corps | agrandir avec sa refonte | B | 4 |
| Voltwing | 41° | 8° / 32° | bras, doigts, membrane | correcte ouverte, ne se replie pas | **refait dans ce lot** | B | fait ici |
| Aquafin (S7) | 38° | 33° / 27° | nageoire de raie | attache basse, sans bras : choix de l'espèce | garder | B | 5 |
| Mossboulder | 27° | 22° / 37° | feuilles, sans bras | pas d'os visibles, petite | à traiter avec sa refonte | B | 4 |
| Mirescale | 26° | 19° / 24° | nageoire courte | trop petite pour voler | agrandir avec sa refonte | B | 4 |
| Arcanis | 40° | 3° / 38° | bras, doigts, membrane | ne se replie pas | repli lors de sa refonte | A | 5 |
| Frostbite | 39° | 5° / 38° | bras, doigts, membrane | ne se replie pas | **refait dans ce lot** | A | fait ici |
| Nightfang | 38° | 3° / 36° | bras, doigts, membrane | ne se replie pas | repli lors de sa refonte | A | 5 |
| Vaporis | 38° | 8° / 35° | bras, doigts, membrane | ne se replie pas | repli lors de sa refonte | A | 5 |
| Cinderbloom | 36° | 3° / 42° | bras, doigts, membrane | ne se replie pas | repli lors de sa refonte | A | 5 |
| Stonehorn (S7) | sans ailes | | | | | | |

**Cause commune.** Chaque aile est une seule pièce rigide qui tourne à l'épaule : elle peut battre, pas se replier. Les passes S5 à S7 l'ont redressée pour qu'elle se voie de face dans le livre ; c'est ce qui donne l'effet « nageoire debout ».

## Standard (version 3, corrigé le 23 décembre 2026)

Le tableau d'audit ci-dessus garde les mesures faites avant correction, avec l'ancien barème.

### Pourquoi l'ancien standard était faux
Il demandait une aile inclinée de 15 à 35° seulement. Les caméras du jeu (menu, Livre) sont devant le dragon et un peu au-dessus : une aile inclinée d'environ 30° est exactement dans leur axe et se voit par la tranche. Les cinq premiers S8 avaient ce défaut. La géométrie des ailes était bonne ; c'est la **pose** qui a changé.

### Aile ouverte
- L'aile part du haut du dos, à l'épaule, et s'étend sur le côté en V doux, gauche et droite en miroir exact. Jamais un panneau dressé.
- L'aile entière (bras et main, d'un bloc) est tournée à l'épaule : `rzw(montée) @ Rx(pente)` en repère Blender, par-dessus une aile construite inclinée d'environ 32°.
- Bord d'attaque levé : inclinaison totale de 55 à 60° à l'arrêt. En vol, l'animation la remet plus à plat (voir plus bas).
- Os visibles : épaule, bras, avant-bras, poignet, 3 ou 4 doigts, membrane tendue entre les doigts et jusqu'au flanc.
- Envergure adulte de niveau 10 : 17,5 studs au plus.

| Espèce | Pente / montée ajoutées | Inclinaison | Montée | Envergure adulte |
|---|---|---|---|---|
| Emberwing | 22° / 18° | 59° | 28° | 15,3 studs |
| Solarius | 22° / 18° | 59° | 34° | 15,2 studs |
| Voltwing | 32° / 12° | 56° | 20° | 16,0 studs |
| Frostbite | 32° / 12° | 58° | 23° | 16,4 studs |
| Thornback | 32° / 8° | 59° | 22° | 14,6 studs |

### Visibilité (critère à mesurer)
Surface de l'aile proche vue à l'écran (ce que le dragon cache déduit), divisée par la surface de cette même aile vue seule, bien à plat.
- Caméra du menu, direction (0,75 ; 1 ; 0,4) en repère Blender : **45 % au moins**.
- Vue de dessus : **40 % au moins**.

### Aile repliée
Troisième version, après deux refus. La première était « en balai » : poignet haut, éventail vu par la tranche. La deuxième longeait le flanc, mais le poignet restait en l'air (Frostbite semblait lever les bras de face) et la voile pendait à un stud du corps. La pose actuelle est **drapée** : l'aile suit la surface du dos, puis du flanc.

- **Bras** couché vers l'arrière sur le dos, presque dans l'axe du corps, et tourné de 42 à 81° sur lui-même pour que la voile suive la pente du dos. Le poignet reste sous l'arête du dos.
- **Main** qui redescend du poignet le long du flanc et de la cuisse, sans les toucher. De profil et de trois quarts arrière, on voit la surface de sa voile, pas sa tranche.
- **L'éventail se referme** : la main à 0,40 à 0,70 de sa profondeur, la voile du bras selon l'espèce. Chez Emberwing et Solarius, dont le bras est droit et épais, elle rentre entièrement dans le bras (0,05) : entre 0,12 et 0,4, des bouts de voile perceraient la peau. Chez Voltwing et Frostbite, coude plié, 0,28 et 0,33 : au-delà, un coin sort devant l'épaule.
- Le bout de l'aile ne dépasse pas le bout de la queue.
- Ne traverse ni le corps, ni les pattes, ni la queue au repos, aux trois âges. Contrôlé tous les 5 % du repli, **et avec la queue en mouvement** : une pose juste à l'arrêt peut être fausse dès que la queue se balance.
- Au repos l'aile respire de 0,03 radian contre le corps. La borne `folded` s'arrête à 0 : au-delà, elle entrerait dedans.
- Emberwing et Solarius ont l'aile la plus basse sur le flanc : ailes rangées, leur queue se balance moins loin (70 % et 55 % de son amplitude, dans `DragonProfiles`). Elle retrouve toute son amplitude dès que les ailes s'ouvrent.

| Espèce | Recul / montée du bras | Fermeture main / bras | Sommet au-dessus du dos | Débord sur le côté, avant → après |
|---|---|---|---|---|
| Emberwing | 20° / 3° | 0,40 / 0,05 | 0,41 stud | 1,11 → 0,29 stud |
| Solarius | 16° / 0° | 0,48 / 0,05 | 0,12 stud | 0,96 → 0,13 stud |
| Voltwing | 9° / -9° | 0,70 / 0,28 | 0,49 stud | 1,11 → 0,42 stud |
| Frostbite | 3° / -24° | 0,70 / 0,33 | 0,13 stud | 0,08 → -0,11 stud |
| Thornback | 6° / -11° | 0,70 / 0,50 | 0,64 stud | 0,48 → -0,22 stud |

Dragon adulte. « Recul » : écart du bras vers l'extérieur par rapport à l'axe du corps. « Débord » : ce qui dépasse des flancs et des pattes, vu de dessus ; négatif, rien ne dépasse. « Avant » : deuxième version. Angles exacts dans `_rig.json` (`fold`), repris dans `make_*_s8.py` (`V3["fold"]`).

**K.O.** Le ventre est au sol et les pattes sont couchées. Distances mesurées sur le modèle à sa taille d'import.

- **Emberwing et Solarius : ailes étalées** de chaque côté du corps, à demi repliées (0,6), bras à l'horizontale. Entièrement rangées, leurs ailes restaient au-dessus du corps couché et semblaient deux bras levés, vues de face. Le bras descend plus bas que tout battement : c'est le canal `low` d'une pose, réservé au K.O. L'aile se ramasse d'abord, puis descend : dans l'autre ordre, encore ouverte, elle traverserait la patte arrière.
- **Voltwing, Frostbite, Thornback : ailes rangées**, écartées de 0,5, 0,08 et 0,15 radian pour laisser la place aux pattes couchées. Celles de Thornback restent sur son dos.
- La pointe arrive près du sol chez l'adulte, sans s'y enfoncer. Elle reste plus haut chez les jeunes, dont l'aile est plus courte pour le même corps.

| Espèce | Pointe au-dessus du sol, adulte | Juvénile | Bébé |
|---|---|---|---|
| Emberwing | 0,10 à 0,59 stud | 0,54 à 0,92 | 0,92 à 1,22 |
| Solarius | 0,08 stud | 0,62 | 1,10 |
| Voltwing | 0 à 0,35 stud | 0,43 à 0,74 | 0,85 à 1,09 |
| Frostbite | 0,25 à 0,37 stud | 0,97 à 1,08 | 1,61 à 1,71 |
| Thornback (sur le dos) | 1,15 à 1,33 stud | 1,51 à 1,67 | 1,83 à 1,97 |

Deux valeurs : une par aile, le corps étant un peu penché sur le côté.

**Limites connues.** Toutes sont brèves ou visibles de près seulement :
- Au tout début du repli (5 à 15 %), l'aile encore grande ouverte frôle la cuisse arrière : Emberwing juvénile 0,11 stud, Solarius adulte 0,05 stud. À l'envol de Solarius, 0,10 stud.
- Pendant un geste vif, la queue d'Emberwing peut entrer dans la main repliée (0,29 stud au plus chez l'adulte, 0,27 chez le juvénile), et ses deux ailes se frôlent vers 80 % du repli. Les trois autres espèces : 0,03 stud au plus.
- En vol, les ailes d'Emberwing bébé effleurent ses cornes (0,06 stud).
- Pendant la chute du K.O., l'aile de Solarius effleure une fois la patte arrière (0,12 stud chez l'adulte, 0,05 chez le juvénile) ; celle d'Emberwing frôle la tête du bébé (0,07) et la patte du juvénile (0,03).
- Vu de près, le bras replié d'Emberwing et de Solarius ressemble à un tube nu : sa voile est rentrée dedans. Un bras aminci au repli a été essayé (72 % et 55 % de son épaisseur) : trop peu de différence pour compliquer le format.
- De trois quarts arrière, l'une des deux mains de Frostbite se présente par la tranche ; vue de derrière, la main d'Emberwing et de Solarius laisse un jour avec la queue ; repliée, l'aile de Thornback se lit comme un bras couvert de feuilles.

### Deux segments
| Groupe | Contenu | Articulation |
|---|---|---|
| `WingL`, `WingR` | épaule, bras, avant-bras, membrane intérieure | à l'épaule |
| `WingL2`, `WingR2` | main : doigts et membrane extérieure | au poignet |

Les espèces sans `Wing?2` continuent de marcher comme avant.

### Format v3 (FBX à plat et `<Espèce>_S8_rig.json`)
Dans Roblox, une pièce ne s'étire que selon ses propres axes : les ailes sont donc exportées **à plat** (bras selon X, plan horizontal, profondeur avant/arrière ; main avec sa ligne de fermeture selon X). Le script de préparation les met en pose ouverte. Positions en repère Blender, angles `Angles(x, y, z)` du jeu pour l'aile droite, gauche = `(x, -y, -z)`.

| Clé | Contenu |
|---|---|
| `hinges` | `WingR` = épaule S ; `WingR2` = poignet W dans la pose à plat |
| `open` | `arm`, `hand` : de la pose à plat à la pose ouverte. Bras `A = autour(S, arm)`, main `A · autour(W, hand)`, poignet ouvert `W' = A · W` |
| `fold` | `arm`, `hand` : de la pose ouverte à la pose repliée (épaule S, poignet W') |
| `close` | `hand` et `arm` : `k` (facteur sur la profondeur) et `parts` (matières concernées ; les griffes et le bras n'y sont pas) |
| `flap` | `ground`, `fly`, `folded` : `[bas, haut]` en radians, commun aux trois âges |

### Calcul de la pose (le même en jeu et dans Blender)
Repère du jeu : X à droite, Y en haut, l'avant vers -Z. `f` va de 0 (ouverte) à 1 (repliée), `wing` est le battement, `wing2` celui de la main.

```
bras droit   A = autour(S,  lerp(I, Angles(fold.arm), f)  · Angles(0, 0, wing))
main droite  M = A · autour(W', lerp(I, Angles(fold.hand), f) · Angles(0, 0, wing2))
```

- Éventail : ouvert jusqu'à `f = 0,15`, puis il se referme linéairement jusqu'à 1 (main autour du poignet, voile du bras autour de la ligne épaule-poignet).
- Vol : avant le battement, rotation `Rx(-(inclinaison - 30°) × w)` à l'épaule, `w` de 0,7 à 1,3. Au sol et dans les menus, `w = 0`. L'inclinaison est lue dans `open.arm`.
- Battement permis : `ground` au sol, `fly` en vol, `folded` rangée. Seul le K.O. descend plus bas (`low`, retiré à `wing` après ces bornes).
- Combat : ces ailes sont grandes, elles suivent le corps avec un temps de retard et moins loin que lui (`setWings` et `withoutWings` dans `DragonProfiles`). Aucune pièce ne doit bouger de plus de 0,25 hauteur de hanches par image à 60 images par seconde (`AnimationTests` 06 et 17) ; avec les vraies tailles des cinq S8 : 0,22 au plus.
- Par stade, les pièces de l'aile grandissent autour de l'épaule : ×1, ×1,4 et ×1,85.

Module Blender commun : `tools/blender/pose_s8.py`. Contre-contrôle des fichiers livrés : `tools/blender/check_v3_s8.py`.
