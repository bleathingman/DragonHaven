# Contrôle qualité

2026-12-27, branche `feature/global-polish`. Chaque tâche est passée par trois agents : A réalise, B contrôle sans se fier à A, C regarde le jeu comme un joueur. Les limites propres à un sujet sont dans son rapport.

## Tests automatiques

**398 sur 398**, 24 suites, lancés dans Studio le 2026-12-27 vers 15 h 35, sur la version finale, en environ 30 secondes. Avant le polissage : 187 sur 187, 11 suites. Aucun test n'a été retiré ni assoupli pour passer.

Pour les relancer, en Play et côté serveur : `require(game.ServerStorage.DH_Tests.RunAll)()`.

## Verdict par tâche

| Tâche | B | C | État |
|---|---|---|---|
| T01 Sauvegardes et serveur | approuvée avec limites | approuvée avec limites | **approuvée, limites documentées** |
| T02 Ailes et dragons S8 | approuvée avec limites (3D), approuvée (code) | approuvée avec limites | **approuvée, limites documentées** |
| T03 Interface, téléphone, manette | approuvée | approuvée avec limites | **approuvée, limites documentées** |
| T04 Début de partie | approuvée avec limites | approuvée avec limites | **approuvée, limites documentées** |
| T05 Économie | approuvée avec limites | approuvée avec limites | **approuvée, limites documentées** |
| T06 Performances | approuvée avec limites | approuvée | **approuvée, limites documentées** |
| T07 Sons | approuvée avec limites | approuvée | **approuvée, limites documentées** |
| T08 Monde | rejetée, corrigée, puis approuvée avec limites | approuvée avec limites | **approuvée, limites documentées** |
| T09 Inviter un ami | approuvée après correction | approuvée | **approuvée, limites documentées** |
| T10 Dix dragons restants | – | – | **plan seulement**, attend l'utilisateur |
| T11 Sécurité et rapports | approuvée avec limites | – | **approuvée, limites documentées** |

## Défauts de l'audit

| Gravité | Trouvés | Corrigés | Reste |
|---|---|---|---|
| Critique | 0 | – | – |
| Élevé | 7 | 7 | aucun |
| Moyen | 21 | 20 | M18, corrigé en partie : le petit décor est allégé, le rayon de chargement est gardé, sinon les îles d'en face disparaissent |
| Faible | 18 | voir ci-dessous | aucun ne bloque une sortie |

Faibles encore ouverts :
- **L6** : la durée d'un croisement laisse deviner le résultat, sauf quand Prismora est possible. Accepté.
- **L7** : petit à-coup possible à l'ouverture du menu des dragons. Pas mesuré de nouveau.
- **L8** : une notification peut couvrir un bouton un instant ; elle laisse passer le toucher.
- **L12** : sursaut des ailes de Stonehorn et Aquafin (S7) si un coup tombe au mauvais moment.
- **L13** : deux grands dragons d'un même habitat peuvent encore se frôler (mesures plus bas).
- **L16** : essais S2 à S6 non suivis par Git, laissés en place.
- **L17** : trois lignes `rbxassetid://203785492` dans la console au démarrage. Cet identifiant n'est ni dans le code ni dans la place ; origine inconnue, aucun effet visible.
- **L18** : jusqu'à 2 minutes perdues si un serveur ne répond plus. Choix voulu : deux serveurs n'écrivent jamais en même temps.

## Défauts trouvés pendant le contrôle

Les plus sérieux, tous corrigés :

| Défaut | Trouvé par | Correction |
|---|---|---|
| Mourir pendant un combat laissait la caméra sur l'ancien personnage | C, en jouant | la caméra suit toujours le nouveau personnage ; rejoué par C jusqu'à l'abandon, la victoire et la défaite |
| Une erreur d'animation bloquait l'arène | B | l'arène se ferme, le joueur garde la main |
| Dragons adultes les uns dans les autres | C | une hauteur de vol par place |
| Script du décor : des lampes effacées sans copie à part | B | lampes rangées dans `DH_Backup`, script relançable |

**Dragons d'un habitat plein**, calcul sur 80 secondes, adultes de niveau 10, part du temps où deux corps se touchent :

| Habitat | Avant | Après |
|---|---|---|
| Emberwing × 2 et Magmor | 96 % | 21 % |
| Magmor, Emberwing × 3, Vaporis | 65 % | 13 % |
| Magmor × 2 et Vaporis | 33 % | 0 % |
| Solarius, Voltwing, Thornback | 82 % | 41 % |
| Emberwing × 5 | 84 % | 62 % |
| Frostbite × 3 | 95 % | 44 % |

Le reste vient surtout des dragons posés : l'habitat est petit pour cinq adultes. Les corps sont comparés par des boîtes un peu plus petites qu'eux : c'est une estimation.

Remarques de C gardées telles quelles, sans gravité : dans un habitat plein, les noms des dragons cachent en partie son panneau vu de derrière ; le dragon le plus haut paraît un peu détaché de son habitat ; les rochers de l'habitat Terre cachent les dragons posés, vus de l'arrière.

## Jamais vérifié

- Un vrai téléphone, une vraie tablette, une vraie manette ([MOBILE_TEST_PLAN.md](MOBILE_TEST_PLAN.md)).
- Plusieurs joueurs en même temps, deux serveurs, un DataStore réel lent ou en panne, l'arrêt d'un serveur.
- La fenêtre d'invitation de Roblox : le bouton s'affiche, personne n'a envoyé d'invitation.
- Les chances des croisements sur un grand nombre d'essais réels (la règle est couverte par les tests).
