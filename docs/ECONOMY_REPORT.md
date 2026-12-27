# Économie et progression : rapport et proposition

**Proposition du 2026-12-23, acceptée en entier par l'utilisateur le 2026-12-27. Les neuf changements sont dans le jeu (`EconomyTests`).**

Trois agents : le premier a proposé, le deuxième a vérifié les calculs dans le vrai code, le troisième a jugé le plaisir de jeu. Cette version retient leurs corrections. Constats de départ : [PROJECT_AUDIT.md](PROJECT_AUDIT.md) (H6, H7, M2 à M6, M8, M9).

## Les changements proposés

| N° | Sujet | Aujourd'hui | Proposé | Pourquoi |
|---|---|---|---|---|
| 1 | XP des récoltes d'or | au moins 1 XP par récolte, même pour 1 pièce | 1 XP pour 25 or **au total** | récolter toutes les secondes ne rapporte plus rien en plus |
| 2 | Or gardé par un habitat (niveaux 1 / 2 / 3) | 500 / 1 500 / 4 000 | 1 000 / 2 500 / 4 000 | une meilleure première nuit, sans noyer la fin de partie sous l'or |
| 3 | XP demandée par niveau | +35 % à chaque niveau | +30 % après le niveau 15 | niveau 30 : 555 189 XP au lieu de 840 548 |
| 4 | Rejouer un combat gagné | récompense toutes les 10 min | toutes les 30 min | aujourd'hui, 3 372 XP par heure, loin devant tout le reste ; ensuite 1 124 |
| 5 | Vendre un œuf ou relâcher un dragon **né d'un croisement** | jusqu'à 1 500 or, pour environ 40 or de nourriture | 20 or, affiché sur le bouton | ferme une boucle qui rapporte 7 000 à 11 000 or par heure |
| 6 | Croisement de Prismora | certain (100 %) | 25 %, **garanti au 4e essai** ; sinon l'espèce d'un parent. Même durée dans tous les cas | le plus rare redevient rare, et le minuteur ne dévoile plus le résultat |
| 7 | Deux derniers combats | 19 : 4 % des équipes gagnent sans Prismora ; 20 : aucune | 19 : Arcanis niveau 9 → 6 ; 20 : Arcanis 10 → Nightfang 10, Prismora 10 → 6 | difficile mais possible avec n'importe quelle collection |
| 8 | XP d'éclosion d'une espèce **déjà connue** | entière | la moitié | acheter, éclore et relâcher en boucle n'est plus la meilleure façon de monter |
| 9 | Petits réglages | aliments du palier 3 moins bons que ceux du palier 2 ; quêtes du jour parfois impossibles | quantités 320 / 440 / 520 → 400 / 560 / 880 ; seulement des quêtes faisables | |

Sauvegarde version 6 : un compteur d'essais de Prismora est ajouté (avec les réglages du son). Personne ne perd d'or, de niveau ni de dragon. Seul effet sur l'existant : un dragon déjà né d'un croisement se relâche pour 20 or.

**Règle des quêtes (n° 9).** Une quête n'est tirée que si le joueur peut la faire : deux dragons de niveau 3 pour croiser, deux places libres pour éclore ou acheter des œufs, le premier combat déjà gagné (ou un dragon de niveau 3) pour combattre. L'objectif d'or vaut 30 minutes de production, entre 100 et l'objectif d'aujourd'hui (300 + 100 × niveau). Jamais « planter » et « récolter » le même jour, ni « acheter » et « éclore ».

## Effet sur la progression (simulation)

Assidu : 2 h par jour. Normal : 30 min par jour. Occasionnel : deux visites de 5 min par jour. Changements 1 à 4, 7 et 8 simulés ensemble.

| Niveau | 2 | 3 | 5 | 10 | 15 | 20 | 30 |
|---|---|---|---|---|---|---|---|
| Assidu | 1 min | 2 min | 4 → 5 min | 24 min | jour 2 | jour 4 | jour 43 → 33 |
| Normal | 1 min | 2 min | 4 → 5 min | jour 2 | jour 5 → 6 | jour 12 → 13 | jour 150 → 117 |
| Occasionnel | 1 min | 2 min | 4 → 5 min | jour 2 | jour 5 → 4 | jour 11 → 10 | jour 149 → 98 |

Or d'une nuit de 10 h, joueur normal : jour 1, 5 500 → 8 000 ; jour 3, 19 500 → 21 000 ; ensuite presque pareil (40 000 à 50 000).

## Difficulté des combats

Part des 816 équipes de trois dragons de niveau 10 **sans Prismora** qui gagnent au moins une fois sur deux, meilleur ordre, choix « Auto ».

| Combat | 1 à 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 |
|---|---|---|---|---|---|---|---|---|
| Aujourd'hui | 99 à 100 % | 69 % | 92 % | 49 % | 63 % | 47 % | **4 %** | **0 %** |
| Proposé | – | – | – | – | – | – | 31 % | 18 % |

Un joueur qui choisit ses attaques fait souvent mieux que le mode Auto.

## Idées écartées

- **Doubler tous les plafonds** (1 000 / 3 000 / 8 000) : il y a déjà trop d'or en fin de partie.
- **Plafond en heures de production** : 17 millions d'or en 30 jours, niveau 30 en 10 jours.
- **Combats rejoués toutes les heures** : le joueur actif perd sa principale activité.
- **Prismora à 25 % sans garantie** : un joueur sur dix raterait huit fois de suite.
- **XP d'éclosion réduite après 5 fois** : une règle cachée que personne ne comprendrait. La règle n° 8 se lit comme un bonus de découverte.

## Le problème que ces réglages ne règlent pas

**En fin de partie, il n'y a plus rien à acheter.** Le robot finit la campagne en une semaine et garde 2 à 11 millions d'or au bout de 30 jours, pour environ 500 000 or de choses à acheter. Il faudra du contenu : décorations, terrains, combats en plus. C'est une décision de jeu, à prendre avec l'utilisateur.

## Limites

- Une sauvegarde déjà au-delà du niveau 15 peut gagner des niveaux d'un coup avec la nouvelle courbe, sans l'or ni les gemmes de ces niveaux.
- Deux parents Prismora donnent toujours Prismora ; Prismora avec un élément hors de la recette garde moins de 1 % de chances.
- La simulation est un robot : ni marche, ni menus, ni gemmes dépensées, ni succès. Un vrai joueur ira plus lentement.
- Les changements 5, 6 et 9 sont calculés, pas simulés comme comportements.
- La courbe de niveau peut encore être adoucie après la sortie, jamais durcie : les classements en dépendent.
- Combats 19 et 20 vérifiés dans Studio avec le vrai moteur le 2026-12-23 : 3 % → 31 % et 0 % → 18 % des 816 équipes. Les autres combats viennent d'une copie du moteur, comparée ligne à ligne au vrai par deux agents.
