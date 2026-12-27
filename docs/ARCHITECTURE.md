# Architecture

## Fichiers → Studio (Rojo, voir `default.project.json`)

| Fichier | Devient dans Studio |
|---|---|
| `src/shared/*.luau` | `ReplicatedStorage.DragonHaven.*` (ModuleScripts) |
| `src/server/Main.server.luau` | `ServerScriptService.DragonHaven.Main` (Script) |
| `src/server/*.luau` (autres) | `ServerScriptService.DragonHaven.*` (ModuleScripts) |
| `src/client/init.client.luau` | `StarterPlayer.StarterPlayerScripts.DragonHavenClient` (LocalScript) |
| `src/client/*.luau` (autres) | ModuleScripts enfants de `DragonHavenClient` |
| `tests/*.luau` | `ServerStorage.DH_Tests.*` (ModuleScripts, jamais lancés tout seuls) |

Le monde (`Workspace.DragonHaven`) n'est pas géré par Rojo : il reste dans la place. Il faut donc enregistrer la place après l'avoir modifié.

## Style de l'interface

C'est le style « simulateur » qu'on voit le plus sur Roblox :
- Polices FredokaOne (texte) et LuckiestGuy (titres).
- Contours foncés épais (UIStroke 3 px) et texte blanc contouré.
- Boutons avec un dégradé clair vers foncé, qui rebondissent au survol et au clic.
- Fenêtres avec un en-tête coloré selon le menu, un gros bouton X rouge dans le coin et une ouverture en « pop ».
- Monnaies à gauche avec de grosses icônes rondes, gros boutons de menu carrés en dessous (2 par ligne), niveau en haut au centre (étoile + barre d'XP).
- Dragons et œufs en aperçu 3D (ViewportFrame) dans les listes.

Toute nouvelle interface doit suivre ces règles. Le thème et les briques de base sont dans `src/client/UI.luau` : `makeButton`, `label`, `outline`, `shade`, `bounce`, `viewport`, `showToast`. Les briques des menus sont dans `src/client/MenuKit.luau` : `addRow`, `addButtons`, `confirmButton`, `sectionTitle`, `hint`, `darkRow`, `addPreview`, textes à compte à rebours et réserve de modèles 3D. Chaque menu a son module (`…View`), qui les reçoit du script principal par `X.Init(kit)`.

**Petits écrans** (`fitScreen`, script principal) : le HUD et la fenêtre sont dessinés pour 600 px de haut et 480 px de large. En dessous, une échelle (`UIScale`, 0,5 au moins) les réduit et la fenêtre prend presque tout l'écran. Téléphone en paysage : le menu passe en haut à droite (3 × 2) pour laisser la place au joystick. `showToast` réduit un message trop large.

Les glyphes ✕, ✔, ↻, 🪨 et 🫐 s'affichent mal avec la police du jeu. Utiliser des lettres ou des emojis courants (X, ✅, 🔄, ⛰️, 🍇).

## Emplacement du code

```
ReplicatedStorage/DragonHaven/          (src/shared)
  Config           Données de jeu : éléments, raretés, dragons, aliments, fermes, coûts, timers,
                   niveaux des bâtiments, zones d'extension, formules.
  Grid             Grille de construction : emprise, rotation, zones, vérification de placement.
                   Utilisé par le client (aperçu) ET le serveur (validation).
  BuildingBuilder  Modèles des habitats (petite île ronde, décor propre à chaque élément)
                   et de la tour de la couveuse (BuildHatchery : un nid par niveau),
                   apparence selon le niveau.
  FarmBuilder      Modèles des 3 fermes (même emprise, 20 × 20 studs), appelés par BuildingBuilder.
  FantasyKit       Palette et éléments communs au sanctuaire et à la boutique (statues, lanternes, cristaux…).
  SanctuaryBuilder Modèle du sanctuaire, et positions des socles et de l'œuf.
  ShopBuilder      Modèle de la boutique.
  LeaderboardBuilder Modèle du monument des classements.
  FoodBuilder      Modèles des 9 aliments (icônes, récolte) et de leurs plants en 3 stades.
  Flowers          Fleurs du décor.
  DragonBuilder    Modèles des dragons et des œufs.
  DragonRig        Animation par code des dragons modélisés (un seul BulkMoveTo par dragon).
  DragonProfiles   Profils d'animation par espèce (voir « Animation des dragons »).
  DragonWings      Réglages des ailes en deux segments, générés depuis les _rig.json (ne pas modifier à la main).
  Battle           Moteur de combat (tour par tour, 3 contre 3) : coups, efficacité, dégâts, IA.
                   Joué par le serveur ; le client s'en sert pour afficher les coups et le mode Auto.
  Goals            Objectifs du nouveau joueur, déduits de ses données : rien n'est enregistré.
  EggHome          Où ira le dragon d'un œuf : place libre, habitat à construire ou à agrandir.
  BattleOdds       Chances de victoire à un combat : le vrai moteur joué en mode Auto, par tranches.
  ReadyNews        Ce qui vient d'être prêt (œufs, croisement, récoltes), annoncé une seule fois.
  Remotes/         Créé par le serveur (Net) : Action, State, Notify.

ServerScriptService/DragonHaven/        (src/server)
  Main             Point d'entrée : branche les remotes et les événements,
                   boucle (attributs des panneaux chaque seconde, sauvegarde toutes les 2 min).
                   Chaque joueur est traité à part : une erreur pour l'un n'arrête pas les autres.
  Dispatcher       Répartiteur des actions : cadence, achats, erreurs, envoi des données au joueur.
  PlayerSessions   Arrivée, départ, sauvegarde et fermeture du serveur (dépendances injectées).
  Net              Création des remotes, envoi des notifications.
  DataService      Chargement / sauvegarde, verrou de session, migrations, nettoyage des données.
  Progression      XP, récompenses de niveau, leaderstats.
  PlotService      Attribution des îles et rendu (bâtiments, dragons, œufs, zones verrouillées).
                   Panneaux d'île : attributs seulement (DH_LiveLabel), le texte est fait par le client.
  BuildingService  Actions : build, move, upgrade, sellBuilding, expand, collect.
  FarmService      Productions des fermes. Actions : startFood, collectFood, harvest, skipFood.
  InventoryService Seul module qui modifie l'inventaire d'aliments : Add, Take, PayValue.
  DragonService    Actions : buyEgg, sellEgg, placeEgg, feed, sellDragon, renameDragon, breed,
                   collectBreed.
  BattleService    Actions : setTeam, startBattle, battleMove, forfeitBattle. Le combat en cours
                   reste en mémoire (prof.battle), il n'est pas sauvegardé.
  QuestService     Quêtes du jour (Refresh, tirage à minuit UTC), compteurs (Track), succès.
                   Actions : claimQuest, claimDailyBonus, claimAchievement.
  GemService       Dépenses en gemmes. Actions : skipEgg, skipBreed, buyGemEgg, buyPack,
                   buySlot. Les prix sont toujours recalculés par le serveur.
  VisitService     Voyages entre îles et position des joueurs. Actions : visit, goHome.
  ProfileService   Fiche publique d'un joueur, dragon favori. Actions : viewProfile, setFavorite, setSettings.
  LeaderboardService   Classements mondiaux : relie les modules ci-dessous. Action : leaderboard.
  LeaderboardScores    Calcul et contrôle des scores, clés des joueurs.
  LeaderboardSync      File d'écriture des scores.
  LeaderboardReads     Lecture et cache des listes, calcul des places.
  LeaderboardNames     Noms des joueurs classés.
  LeaderboardTimeout   Durée limite d'un appel à Roblox (classements et filtre des surnoms).
  LeaderboardPreview   Joueurs d'exemple, dans Studio seulement.
  LeaderboardMonument  Pose le monument sur l'île centrale.

StarterPlayer/StarterPlayerScripts/DragonHavenClient/   (src/client)
  (LocalScript)    HUD, fenêtre et navigation, état reçu du serveur, prompts, animation des dragons.
  UI               Thème et briques d'interface, ScreenGui, notifications.
  MenuKit          Briques communes des menus : lignes, tuiles, titres, boutons, confirmation,
                   comptes à rebours, réserve de modèles 3D.
  DragonView       Liste de mes dragons et fiche d'un dragon.
  HatcheryView     Couveuse et placement d'un œuf dans un habitat.
  BuildView        Construire, habitat, amélioration / déplacement / vente, achat de terrain.
  BookView         Livre des dragons et fiche d'une espèce.
  BattleView       Équipe et campagne (le combat se joue dans Arena).
  QuestView        Quêtes du jour et succès.
  GuideView        Carte d'objectif, « Go » (menu ou flèche vers un bâtiment), avis « prêt », avertissement
                   d'un œuf sans place.
  FarmView         Menus de la ferme, de l'inventaire et du nourrissage.
  SanctuaryView    Menu du croisement.
  SanctuaryFx      Runes et parents animés, scène de croisement, révélation de l'œuf.
  ShopView         Menu de la boutique (4 rayons, fiches, achat).
  VisitView        Barre de voyage et liste des îles à visiter.
  ProfileView      Fiche publique d'un joueur.
  LeaderboardView  Menu des classements : 3 onglets, 5 pages de 20, carte du joueur.
  HarvestFx        Aliments qui volent de la ferme au joueur, ou du joueur au dragon.
  Placement        Mode placement : fantôme, quadrillage, commandes.
  EggIdle          Flottement et fissures des œufs posés sur les îles.
  IslandLabels     Textes et comptes à rebours des panneaux d'île, d'après leurs attributs.
  DecorSpin        Fait tourner les groupes de décor tagués DH_Spin (moulin, moulinets, cubes arcanes).
  Hatch            Animations d'éclosion et d'évolution.
  Arena            Arène de combat plein écran : dragons face à face, PV, coups, Auto, résultat.
  Audio            Mélangeur : trois groupes (musique, ambiance, effets) vers la sortie, réglages du joueur.
  AudioRules       Règles pures des sons (ordre des morceaux, lieu → ambiance, écart entre deux lectures).
  SoundList        Table de tous les sons : identifiant, volume, second choix. Un son se change ici.
  Sfx              Joue un effet : Sfx.Play("coins"). Cris et battements d'ailes des dragons.
  Music            Musique du moment : Music.Set("day" | "sanctuary" | "battle" | "boss" | "none").
  Ambience         Ambiance du lieu où se trouve le joueur (oiseaux, mer, lave, vent froid, ferme).
  SettingsView     Réglages Music et Sounds (Off, Low, High), enregistrés (`data.settings`).

Workspace/DragonHaven/
  Hub/        Île centrale : point d'apparition, place pavée (Plaza), statue, monument des classements (posé par le serveur)
  Bridges/    Ponts
  Plots/PlotN Île N : Island, Sand, Origin, Spawn, OwnerSign, Hatchery, Sanctuary, Shop, Decor,
              Dynamic/ (créé par le serveur : Buildings, Zones, œufs)
```

Le monde (îles, ponts, décor) a été généré une fois avec un script lancé via MCP, puis enregistré dans la place. Il n'est pas recréé à chaque partie.
Les 6 îles font 220 studs de diamètre, à 300 studs du centre du hub (110 studs de diamètre) ; les ponts font 140 studs.

## Animation des dragons

Les dragons n'ont pas de squelette : le client fait tourner les groupes de pièces (`Body`, `Head`, `WingL`, `LegFL`, `Tail1`…) autour des attachments `Hinge_<Groupe>`. Rien n'est publié sur Roblox.

- **Sans profil** : `DragonRig.Pose(rig, pivot, t, mode)`, animation commune (`fly` ou `idle`).
- **Avec profil** (`DragonProfiles.<Espèce>`, choisi par l'attribut `Species` que pose `DragonBuilder`) : une pose est une table de canaux (tête, ailes, pattes, queue, corps) remplie par de petites fonctions continues du temps. Profils actuels : Stonehorn, Solarius, Emberwing et Aquafin. Ceux de Thornback, Voltwing et Frostbite attendent leur modèle (champ `needs`).
  - `DragonRig.Island(rig, place, placeAuSol, t)` : Stonehorn reste au sol. Les autres volent en boucle, se posent, font leurs gestes, puis repartent ; dans un habitat, chacun son tour (`DragonRig.Stagger`).
  - `DragonRig.Battle(...)` : attaque, coup reçu, K.O., arrivée et victoire. Les durées restent celles d'`Arena` et de `Config.BattleTimings`.
  - `DragonRig.Pose` (sanctuaire) : même appel qu'avant, avec un passage doux entre posé et en l'air.
- **Ailes en deux segments (S8)** : le FBX les exporte à plat ; le script de préparation (`tools/studio/make_setup_dragons.py`) contrôle l'import dans cette pose puis les range en pose ouverte, celle des menus et du Livre. Les valeurs de chaque espèce (`fold`, `open`, `close`, `flap`) viennent des `_rig.json` : `tools/studio/make_dragon_wings.py` génère `DragonWings.luau`, lu par `DragonProfiles` (ne rien recopier à la main, relancer après chaque export).
  - **Éventail** : quand l'aile se range, les pièces citées dans `close` rétrécissent en profondeur vers le poignet (main) ou la ligne du bras. `DragonRig` part toujours des tailles ouvertes, n'écrit `Size` que lorsque le repli change (32 crans, au-delà de 0,15 : rien en vol) et reconnaît une pièce déjà resserrée à ses proportions (attribut `OpenRatio`). `DragonRig.Prepare` s'appelle une fois le modèle à sa taille (après tout `ScaleTo`).
  - **Vol** : le canal `tilt` met l'aile à plat autour de l'axe X à l'épaule (angle = 30° moins l'inclinaison de la pose ouverte), avec un léger roulis du bord d'attaque ; il s'efface quand l'aile se replie.
  - **Battement** : trois plages par espèce (`flap` : `ground`, `fly`, `folded`). En vol, centre et amplitude viennent de `fly` ; sinon la plage sert de sécurité, abordée en douceur (0,08 rad). Sans bloc `flap`, les constantes communes restent.
  - **Emberwing et Solarius** : le profil S7 reste tant que le modèle de la place n'a pas l'articulation `WingR2` ; le profil S8 (`upgrade`) prend alors le relais.
- **Place au sol** : `PlotService` pose l'attribut `GroundSpot` sur chaque dragon d'habitat (`BuildingBuilder.GroundSpots`, plus près du centre que les places de vol, à l'écart des décors).
- **Hauteur de vol** : `BuildingBuilder.DragonSpot(place, espèce, niveau)` ajoute une montée différente par place, pour que les adultes ne se traversent pas. En partie pour les jeunes, de moitié pour les espèces sans profil, qui ne se posent jamais.
- **Pattes au sol** : la hauteur vient des pièces réelles du modèle, à tous les âges. Rien ne dépend de la forme des pièces.
- **Ailes** : d'un seul tenant (elles battent et pivotent vers l'arrière), ou en deux segments, bras et main (`WingR` et `WingR2`), qui se replient le long du corps. Angles et règles dans [DRAGON_WINGS.md](DRAGON_WINGS.md).
- **Ajouter une espèce** : écrire son profil (`ground`, `air`, `attack`, `hit`, `faint`, `enter`, `win`, `flies`, `shake`, et pour un volant `island` et `bob`), puis lancer `AnimationTests`.

## Grille de construction

- **Repère :** la pièce invisible `PlotN.Origin` est au centre de l'île, au niveau du sol, avec -Z tourné vers le hub (l'entrée). Vu depuis l'entrée, +X est à gauche.
- **Cases :** 4 studs (`Config.GridCell`). Un bâtiment est enregistré par la case de son coin (`x`, `z`) et sa rotation `rot` (quarts de tour, 0 à 3). Habitats et fermes font 5×5 cases.
- **Zones** (`Config.Zones`, en cases) :

| Zone | Cases | Prix | Niveau requis |
|---|---|---|---|
| Centre | 20 × 14 | gratuite | 1 |
| Prairie (fond de l'île) | 20 × 12 | 750 | 3 |
| Côte Ouest (gauche vu de l'entrée) | 12 × 18 | 2000 | 5 |
| Côte Est (droite) | 12 × 18 | 2000 | 5 |

Les îles bonus (`Config.Islands`) ajoutent chacune 4 parcelles, à une autre hauteur (`Grid.HeightAt`) : Volcanic Isle (niveau 6) et Frozen Isle (niveau 9), +25 % d'or pour les habitats Feu et Glace qui y sont posés.

- **Placement valide** (`Grid.CanPlace`) : coordonnées entières dans les bornes, toutes les cases dans des zones débloquées, aucun chevauchement. Le client l'utilise pour colorer le fantôme en vert ou en rouge. Le serveur refait la même vérification avant d'accepter.

## Mode placement (client)

- **Input Action System :** des InputContexts créés dans `ReplicatedStorage.DH_Inputs`.
  - `PlacementKeys` (Sink) : R / Y pour tourner, Q / B pour annuler, A pour placer à la manette.
  - `PlacementPointer` (sans Sink, pour ne pas bloquer la caméra) : position de la souris ou du doigt, et clic gauche.
- Le clic place directement, sauf s'il tombe sur notre interface. Au tactile, toucher déplace le fantôme, et le bouton « Placer » confirme. À la manette, on vise avec le centre de l'écran.
- Pendant un déplacement, le bâtiment d'origine est masqué localement (`LocalTransparencyModifier`).

## Flux d'une action

1. Le joueur déclenche un ProximityPrompt ou clique un bouton. Le client appelle `Action:InvokeServer(nom, ...)`.
2. `Dispatcher` vérifie le profil chargé et l'anti-spam (0,1 s ; 0,4 s après un achat accepté). L'action vérifie les types et les bornes des arguments, l'appartenance, les ressources et les règles.
3. Le serveur modifie les données, met à jour le rendu de l'île, puis envoie `State` au joueur.
4. Le client redessine le HUD et le menu ouvert. Les comptes à rebours sont calculés localement avec `workspace:GetServerTimeNow()`, sans échange réseau.

Actions disponibles : `sync`, puis celles de BuildingService, FarmService, DragonService, BattleService, QuestService, GemService, VisitService, ProfileService et LeaderboardService (listées plus haut). Le répartiteur refuse au démarrage deux actions de même nom.

Réponse d'une action : `{ ok, message, data }`. Une action renvoie `ok, message, payload` ; `payload` part dans `data` (ex. l'état du combat). Les actions listées dans `Service.Quiet` (combat, classements) n'envoient pas `State`, sauf si leur payload porte `dirty = true` (victoire récompensée) : sinon chaque tour renverrait toutes les données du joueur. Un refus n'envoie rien, sauf avec `dirty = true` : `claimQuest` et `claimDailyBonus` s'en servent quand la demande vient de renouveler les quêtes (minuit).

Les données envoyées portent `saveOk` (absent de la sauvegarde) : `false` quand la partie n'est pas enregistrée (chargement raté ou illisible, dernière sauvegarde automatique en échec, verrou perdu). Le serveur renvoie `State` quand il change.

## Fermes à aliments

**Paliers** (`Config.FarmTiers`) : le niveau du bâtiment est son palier.

| Palier | Ferme | Niveau joueur | Emplacements | Prix |
|---|---|---|---|---|
| 1 | Basic Food Farm | 1 | 1 | 1re gratuite, puis 60 💰 |
| 2 | Advanced Food Farm | 10 | 2 | 10 000 💰 |
| 3 | Dragon Food Farm | 20 | 3 | 50 000 💰 |

**Aliments** (`Config.Foods`) : une ferme produit les aliments de son palier et des paliers inférieurs.

| Aliment | Palier | Valeur | Coût | Temps | Récolte | XP joueur |
|---|---|---|---|---|---|---|
| Ember Berries | 1 | 10 | 50 | 1 min | 50 | 2 |
| Sun Apples | 1 | 15 | 85 | 2 min | 60 | 3 |
| Sweet Roots | 1 | 20 | 120 | 3 min | 65 | 5 |
| Solar Melons | 2 | 30 | 400 | 5 min | 150 | 10 |
| Mystic Nectar | 2 | 40 | 650 | 10 min | 190 | 20 |
| Dragon Roots | 2 | 50 | 900 | 15 min | 220 | 30 |
| Dragon Fruits | 3 | 75 | 2 000 | 30 min | 400 | 60 |
| Astral Fruits | 3 | 100 | 3 500 | 1 h | 560 | 120 |
| Ancient Truffles | 3 | 125 | 5 000 | 2 h | 880 | 220 |

**Production**
- `startFood(ferme, emplacement, aliment)` : le serveur vérifie l'appartenance, le palier, le niveau, l'emplacement libre et l'or, puis retire le coût et note `startedAt` et `readyAt` (horloge serveur). Le client n'envoie jamais de prix, de quantité ni de date.
- Aucune boucle : une production est prête quand `readyAt` est passé, joueur connecté ou non.
- `collectFood(ferme, emplacement)` et `harvest(ferme)` retirent la production **avant** d'ajouter les aliments : impossible de récolter deux fois. La quantité est celle notée au lancement.
- `skipFood` finit une production en 💎, au même tarif que les autres minuteurs.
- L'amélioration change le palier et le modèle, sans toucher aux productions. Une vente les perd, le bouton le dit avant de confirmer.

**Nourrissage**
- Il faut `Config.FeedCost[niveau]` points de croissance pour passer au niveau suivant (100 au niveau 1, 7 500 au niveau 9). La jauge est gardée dans `dragon.growth`.
- Un aliment donne sa valeur, +20 % (`FavoriteFoodBonus`) s'il est du palier préféré du stade : bébé 1, juvénile 2, adulte 3.
- `Config.FeedResult` calcule l'effet des deux côtés ; seul le résultat du serveur compte. Rien n'est consommé au-delà du niveau maximum.
- Le croisement coûte 500 de valeur, payés avec les aliments les moins chers d'abord (`Config.PlanFood`).

**Affichage** : le serveur pose les aliments et leurs heures en attributs sur l'étiquette de la ferme (`Slots`, `Food<n>`, `ReadyAt<n>`), le client écrit le texte. Les plants changent d'aspect en 3 stades.

## Sanctuaire et boutique

**Bâtiments** : au démarrage, `PlotService` retire l'ancien décor de chaque île et pose les modèles de `BuildingBuilder.BuildSanctuary` et `BuildShop`. `Sanctuary.Base` et `Shop.Counter` restent, invisibles : ils portent les invites et les panneaux.

**Croisement**
- `breed(idA, idB)` : le serveur vérifie les deux dragons, leur niveau et la nourriture, tire le résultat, puis note `startedAt` et `readyAt` (horloge serveur). Aucune boucle : l'œuf est prêt quand `readyAt` est passé, joueur connecté ou non.
- Le client reçoit une copie de `breeding` **sans `species`** : le résultat n'est révélé qu'à la récolte. Il reçoit `startedAt` et `readyAt`, et la durée dépend de l'espèce : un résultat ordinaire se devine, choix accepté. Exception : quand Prismora est possible, la durée est la même pour tous les résultats (`Config.BreedFixedTime`).
- **Recette de Prismora** (les quatre éléments réunis) : 25 % (`PrismoraChance`), certaine au 4e essai (`PrismoraGuarantee`), sinon l'espèce d'un parent. `data.prismoraTries` compte les essais dès le lancement ; il n'est jamais envoyé au client. Deux parents Prismora donnent toujours Prismora.
- **Revente** : un œuf ou un dragon né d'un croisement (`source = "breeding"`) vaut 20 💰 (`BreedSellValue`), pour ne pas rapporter plus que son coût.
- Un parent ne peut pas être relâché avant la récolte, et le dernier dragon ne peut jamais l'être (sans lui, ni or ni combat).
- `collectBreed` retire le croisement avant d'ajouter l'œuf. Couveuse pleine : l'œuf attend au sanctuaire.
- `Config.BreedingParents(data)` donne les dragons occupés. Pendant le croisement, ils quittent leur habitat à l'écran seulement : ils y restent dans les données et produisent toujours de l'or.
- Rendu : le serveur pose l'attribut `BreedReadyAt` sur le bâtiment (tag `DH_Sanctuary`) et les parents (tag `DH_SanctuaryDragon`). `SanctuaryFx` en déduit runes, faisceaux et animations, sans échange réseau.

**Boutique**
- `ShopView` ne fait qu'afficher `Config`. Chaque achat passe par une action existante (`buyEgg`, `buyGemEgg`, `buyPack`, `buySlot`, `expand`, ou `build` par le mode placement), et le serveur recalcule le prix.
- Double achat : bouton bloqué pendant la réponse côté client, et 0,4 s minimum après un achat accepté côté serveur (`SPACED` dans `Dispatcher`, qui espace aussi les déplacements).
- Ajouter un article : une entrée dans la fonction du rayon concerné, reliée à une vraie action.

## Combat (phase 5)

- **Campagne** (`Config.Campaign`) : 20 combats contre l'ordinateur, débloqués un par un ; les 10e et 20e sont des boss (récompense ×1,5).
- **Équipe** : jusqu'à 3 dragons (`data.team`) ; vide = les plus forts (`Config.BattleTeam`, même calcul des deux côtés).
- **Tour** : le joueur choisit un coup (Strike, puissance 40, ou une capacité par élément, puissance 65, recharge 2 tours) ; l'ennemi prend le coup qui fait le plus de dégâts. Le plus rapide agit d'abord. Dégâts = puissance/40 × attaque × 30/(30 + défense) × efficacité (produit sur les éléments de la cible, entre 0,45 et 2,25) × aléa de ±10 %. Un dragon K.O. est remplacé en fin de tour. Au-delà de 30 tours, le combat est perdu.
- **Récompenses** : or et XP joueur seulement. Entières à la première victoire, puis 15 % au plus toutes les 30 min (`data.campaign[id]` = heure de la dernière récompense).
- **Anti-triche** : le serveur garde l'état et le tirage aléatoire, le client n'envoie que l'identifiant du coup.
- **Rythme** : le serveur calcule la durée d'animation du tour (`Battle.PlayTime`, durées dans `Config.BattleTimings`, communes au client et au serveur) et refuse le coup suivant avant la fin, à 0,1 s près. Un coup refusé ne change rien et peut être renvoyé. Recommencer ou abandonner un combat n'efface pas l'attente. Il faut donc au moins 2,24 s entre deux victoires. Le mode Auto réessaie après un refus et s'arrête au 3e de suite. Toute attente ajoutée dans `Arena` doit l'être aussi dans `Config.BattleTimings`.
- **K.O.** (`BattleTimings.faint`, 1,2 s) : chute 0,7 s, au sol 0,2 s, disparition 0,3 s. Le dernier dragon battu reste couché sous l'écran de résultat.

## Sons

- **Sources** : bibliothèques sous licence du Creator Store (ProSoundEffects, APM). Aucun fichier envoyé par nous.
- **Volumes** : calés sur la force mesurée de chaque fichier (`AudioPlayer:GetWaveformAsync`, sans lecture), pour viser environ -30 dB pour une action, -35 pour l'interface, -31 pour la musique de jour, -28 en combat, -43 pour une ambiance. En changeant un son, refaire la mesure : d'un fichier à l'autre, l'écart dépasse 30 dB.
- **Branchements** : un clic et un refus viennent de `UI` ; les actions, d'une seule table dans le script principal (`ACTION_SOUNDS`), jouée seulement si le serveur accepte.
- **Démarrage** : rien n'attend un son. Un son qui ne charge pas reste muet.

## Progression (phase 6)

- **XP de l'or** : 1 XP pour 25 or récoltés **au total** (`Config.GoldPerXp`, d'après `stats.goldCollected`) : récolter plus souvent ne rapporte rien de plus.
- **Courbe** (`Config.LevelFromXp`) : +35 % par niveau jusqu'au 15, +30 % ensuite. Elle peut encore être adoucie, jamais durcie : la sauvegarde ne garde que l'XP totale. Les niveaux gagnés par un changement de courbe ne donnent pas leur récompense.
- **XP d'éclosion** : entière pour une espèce nouvelle, la moitié pour une espèce déjà au livre.
- **XP des améliorations** : améliorer un bâtiment donne 15 XP × son nouveau niveau, seulement si l'île dépasse son record d'améliorations (`Config.UpgradeCount` comparé à `data.maxUpgrades`). Avant, vendre et refaire le même bâtiment redonnait l'XP à chaque fois. Conséquence : remplacer un bâtiment amélioré ne donne pas d'XP tant que l'ancien record n'est pas dépassé.
- **Gemmes 💎** : gagnées seulement en jouant : quêtes du jour (10 à 15), bonus des 3 quêtes (20), paliers de succès (15, 30, 60, 100), montée de niveau (10 par niveau, avec 100 💰 × niveau). Pas de Robux pour l'instant (phase 8).
- **Dépenses** : finir un minuteur (œuf, croisement, production de ferme) pour 1 💎 par tranche de 30 s restantes, sans plafond (2 h = 240 💎) ; Œuf mystique (120 💎, hybride au hasard, chances affichées : `Config.GemEgg`) ; échanges contre or ou nourriture, montant × niveau (`Config.GemPacks`) ; places en plus : couveuse de 1 à 5 nids (15, 40, 100, 250 💎), équipe de 3 à 4 dragons (300 💎).
- **Quêtes du jour** : 3 tirées dans `Config.QuestPool` à minuit UTC (`Config.Today`), seulement parmi celles que le joueur peut faire (`can`) ; deux quêtes liées ne tombent jamais le même jour (`excludes`). Chaque quête retient la valeur du compteur au tirage (`base`) : la progression est `stats[stat] - base`. Main les renouvelle chaque seconde si le jour a changé, puis prévient le joueur ; une réclamation arrivée avant les renouvelle elle-même.
- **Succès** (`Config.Achievements`) : paliers permanents, d'après un compteur ou une valeur calculée (nombre de dragons, espèces, niveau, combats de campagne). On réclame un palier à la fois.
- **Compteurs** (`data.stats`, `QuestService.Track`) : appelés par les actions après leur réussite (nourrir, récolter, planter, éclore, acheter un œuf, croiser, gagner un combat, or collecté).

## Données joueur (DataStore `DragonHaven_v1`, clé `User_<UserId>`)

Enregistrement : `{ data = <données>, lock = { session, time } | nil }` (la v1 stockait les données à la racine).

```lua
data = {
  version = 6,
  gold, xp, nextId, nextBuildingId, nextEggId, maxBuildings,
  maxUpgrades = 0,                                -- record d'améliorations présentes en même temps sur l'île ; absent = celles de l'île au chargement
  inventory = { ["<aliment>"] = n },               -- entiers positifs, aliments de Config.Foods seulement
  buildings = { ["<id>"] = { kind = "habitat", element, x, z, rot, level, stored, since }
                         | { kind = "farm", x, z, rot, level, free?,
                             jobs = { ["<emplacement>"] = { food, qty, startedAt, readyAt } } } },
  dragons   = { ["<id>"] = { species, level, growth?, habitat = "<id de bâtiment>" | nil,
                           nickname?,            -- surnom déjà filtré par TextService (visible par tous)
                           source, born } },     -- starter | shop | breeding | legacy ; heure serveur d'éclosion
  eggs      = { { id, species, readyAt, source } },  -- couveuse, 1 nid + nids achetés, 5 au plus (Config.HatcheryCapacityFor) ; id stable (le client désigne l'œuf par lui)
  book      = { ["<espèce>"] = { at, via, count } }, -- livre des dragons : découverte, origine, nombre éclos
  breeding  = { species, readyAt, a, b, startedAt?, idA?, idB?, levelA?, levelB? } | nil,  -- résultat tiré au lancement, révélé à la récupération (species jamais envoyé au client) ; a, b = espèces des parents ; champs « ? » absents des anciens croisements
  breedHistory = { { a, b, result, at, new } }, -- 10 derniers croisements récoltés (Config.BreedHistoryMax)
  favorite  = "<id de dragon>" | nil,             -- dragon mis en avant sur la fiche du joueur
  team      = { "<id de dragon>", ... },          -- équipe de combat (3 max + places achetées, ordre d'entrée) ; vide = les plus forts
  campaign  = { ["<id du combat>"] = heure },     -- combats gagnés : heure de la dernière récompense
  expansions = { ["<zone id>"] = true },
  gems      = 0,                                  -- 💎, gagnées en jouant seulement (quêtes, succès, niveaux)
  stats     = { ["<nom>"] = n },                  -- compteurs (Config.StatNames) : quêtes et succès
  quests    = { day, list = { { id, base, target, claimed } }, bonus },  -- day = Config.Today ; base = compteur au tirage
  achievements = { ["<id>"] = palier réclamé },
  slots     = { eggs = 0..4, team = 0..1 },        -- améliorations en gemmes (Config.SlotUpgrades) ; couveuse niveau = 1 + eggs
  settings  = { music = 0|0.5|1, sounds = 0|0.5|1 }, -- réglages du son (Config.SoundLevels)
  prismoraTries = 0..3,                          -- essais de la recette de Prismora depuis la dernière (jamais envoyé)
}
```

- **Verrou de session :** au chargement, le serveur écrit son identifiant de session dans `lock`, via `UpdateAsync`.
  - Si un autre serveur détient un verrou récent (moins de 330 s), on réessaie. Au bout de 3 essais (~12 s), on reprend la main.
  - Une sauvegarde n'est écrite que si le verrou appartient encore à ce serveur. Sinon, le joueur est expulsé avec un message, pour ne rien écraser.
  - Conséquence voulue d'un verrou repris : la dernière sauvegarde de l'ancien serveur est refusée, donc jusqu'à 2 min de jeu perdues. Deux serveurs n'écrivent jamais en même temps.
  - La sauvegarde de départ libère le verrou. En Studio, le verrou est repris tout de suite, car chaque test est un nouveau serveur.
- **Retour rapide sur le même serveur :** le verrou désigne le serveur, pas la connexion. Chaque arrivée reçoit donc un numéro (`Connect`, en mémoire seulement), vérifié dans les transformations de `Load` et `ReleaseLock` : un chargement ou une libération en retard ne touche à rien ; une connexion refusée ou partie pendant l'attente ne retire pas non plus le verrou de celle qui le tient. `Load` attend qu'une connexion précédente ait fini : sauvegarde de départ en cours, ou verrou encore tenu par un joueur pas encore retiré (30 s au plus, sinon le joueur est prié de revenir). Une sauvegarde automatique en retard n'écrit plus.
- **Sauvegarde plus récente que le serveur** (serveur resté ouvert après une mise à jour) : elle n'est jamais modifiée, et le joueur est expulsé avec un message qui le rassure et lui demande d'attendre quelques minutes (Roblox pourrait le renvoyer sur le même serveur).
- **Migrations :** `DataService` applique `Migrations[n]` jusqu'à `Config.DataVersion`.
- **Tout ajout de contenu enregistrable** (espèce, aliment, zone, niveau de bâtiment, combat, succès, quête, compteur, plafond…) doit monter `DataVersion` avec sa migration, même vide : un ancien serveur effacerait ce qu'il ne connaît pas. `MigrationTests` compare le contenu à un inventaire et échoue sinon. Il ne voit pas un nouveau champ ajouté à une entrée reconstruite par `Sanitize` (production, quête, historique) : la même règle s'applique.
  - v1 → v2 : les 8 emplacements deviennent des positions de grille, sans changer les identifiants (les dragons gardent leur habitat).
  - v2 → v3 (phase 3, passage à l'anglais) : espèces et éléments renommés (`Config.LegacySpecies`, `Config.LegacyElements`), livre des dragons rempli avec les espèces possédées.
  - v3 → v4 : couveuse à niveaux, `slots.eggs += 2` (les anciens joueurs gardent leurs places).
  - v4 → v5 (fermes à aliments) : `food` devient des Ember Berries (1 pour 1, les coûts étant ×10) ; culture en cours gardée ; anciennes fermes de niveau 2 et 3 ramenées au palier 1 et remboursées (300 ou 1 300 💰, `farmRefund`).
  - v5 → v6 : réglages du son et compteur de Prismora ajoutés, rien n'est retiré.
- **Stade de croissance et statistiques :** jamais enregistrés, ils se déduisent du niveau (`Config.Stage`, `Config.DragonStats`). Ajouter un stade = ajouter une ligne à `Config.Stages`.
- **Nettoyage (`DataService.Sanitize`) :** supprime ce qui ne correspond plus à la config (espèce ou élément inconnu, zone inconnue). Un dragon dont l'habitat a disparu, ne lui convient pas ou déborde de sa capacité est relogé dans un habitat compatible s'il y a de la place ; l'or d'un habitat est figé à l'heure du chargement avant d'en sortir ou d'y loger un dragon. Exception : un dragon d'espèce inconnue est supprimé sans figer, sa production ne pouvant plus être calculée. Un identifiant de dragon ou de bâtiment qui n'est pas un entier de 1 à 2^50 - 1 (sauvegarde abîmée) est renuméroté, avec l'habitat, l'équipe, le favori et les parents qui le désignent.
- **Production hors ligne :** chaque habitat garde `stored` et `since`. L'or courant vaut `stored + débit × (maintenant − since)`, plafonné selon le niveau. On le fige (`Settle`) avant tout changement des dragons de l'habitat et avant une amélioration.
- **Temps :** uniquement l'horloge serveur. Le client n'envoie jamais de date.
- **Sauvegardes :** au départ du joueur, toutes les 2 minutes (ce qui rafraîchit aussi le verrou) et à la fermeture du serveur. `BindToClose` attend aussi les sauvegardes lancées par le départ des joueurs. Dès le début de la fermeture, plus aucun verrou n'est pris (`DataService:Close`) ; les chargements en cours sont attendus (25 s au plus en tout), et un joueur encore en cours d'arrivée ne joue pas.
- **Si le chargement échoue** (magasin en panne, sauvegarde illisible) : le joueur joue avec des données neuves, mais `canSave = false`. Les vraies données ne sont donc jamais écrasées.
- **Magasin :** `DataService.New(deps)` reçoit le magasin ; seul Main ouvre le vrai (`DataService.OpenStore`). Charger le module n'ouvre rien.

## Visite d'îles (phase 7)

- `visit(userId)` et `goHome()` (`VisitService`) : le client n'envoie que l'identifiant, le serveur choisit la destination (`PlotService.GetSpawn`). Refus si le joueur n'est plus là, si le personnage est mort, ou à moins de 2 s du dernier voyage.
- `RequestStreamAroundAsync` charge l'île avant la téléportation (4 s au plus). Les conditions sont revérifiées ensuite, car l'hôte a pu partir.
- Attribut `DH_Island` du joueur, mis à jour 4 fois par seconde d'après sa position (`PlotService.OwnerAt`) : `UserId` du propriétaire, 0 sur une île libre, absent ailleurs. `VisitView` s'en sert pour la barre et la liste.
- « Invite friends » ouvre la fenêtre d'invitation de Roblox (`SocialService:PromptGameInvite`). Le bouton n'apparaît que si `CanSendGameInviteAsync` l'autorise. Rien ne passe par notre serveur, aucune récompense. La suite prévue : [PLAN_SOCIAL.md](PLAN_SOCIAL.md).
- Un visiteur ne peut rien faire chez l'hôte : ses invites sont cachées, et les actions ne touchent que les données de celui qui appelle.

## Profils (phase 7)

- `viewProfile(userId)` renvoie `ProfileService.Summary` : une liste fermée de champs publics. Jamais l'or, les gemmes, l'inventaire ni les données brutes. Pour montrer une information de plus, l'ajouter là et dans le test 02 de `ProfileTests`.
- Seulement pour les joueurs présents et chargés (`ProfileService.FindData`, fourni par Main).
- `setFavorite(dragon)` choisit le favori, ou l'enlève si c'était déjà lui. `Config.FavoriteDragon` donne le favori, sinon le plus fort. Relâcher le dragon l'enlève.
- Un surnom pas encore vérifié par le filtre Roblox est remplacé par le nom de l'espèce, comme sur l'île.

## Classements mondiaux (phase 7)

Trois classements communs à tous les serveurs, ouverts depuis le monument de l'île centrale. Les vrais scores ne sont lus et écrits qu'en jeu publié ; dans Studio, le menu montre des exemples annoncés comme tels.

**Magasins** (`Config.Leaderboards`, OrderedDataStore, clé `User_<UserId>`, un seul nombre entier par joueur)

| Classement | Magasin | Valeur enregistrée | Source |
|---|---|---|---|
| Player Level | `DragonHaven_PlayerLevel_v1` | XP totale (le niveau s'en déduit) | `data.xp` |
| Dragon Collection | `DragonHaven_DragonCollection_v1` | espèces × 1000 + niveau | `data.book` |
| Battle Victories | `DragonHaven_BattleVictories_v1` | victoires × 1000 + niveau | `data.stats.battlesWon` |

- Collection : espèces différentes déjà écloses et encore présentes dans `Config.Dragons`. Les doublons ne comptent pas ; vendre un dragon n'enlève rien.
- Victoires : chaque combat gagné compte, même rejoué. Défaites et abandons ne comptent pas. Sans victoire, le joueur n'est pas classé.
- Égalité : même place pour les deux (1, 2, 2, 4), puis ordre des `UserId`. Pour la 100e place, c'est Roblox qui départage.
- `leaderstats` n'est qu'un affichage : aucun score n'en vient.
- **Un score écrit ne baisse jamais.** Si la courbe de niveau (`Config.LevelFromXp`) devient plus dure ou si une espèce est retirée, il faut de nouveaux magasins en `_v2`, sinon les anciens scores restent devant. Retirer un tricheur demande de corriger d'abord sa sauvegarde, puis de supprimer sa clé à la main : sinon le même score est renvoyé à sa prochaine arrivée.

**Écriture** (`LeaderboardService`, `LeaderboardSync`)
- Les scores sont relevés juste avant la sauvegarde et envoyés seulement si elle a réussi ; une fois aussi à l'arrivée du joueur.
- File d'attente par classement et par joueur : une valeur plus récente remplace celle qui attend. Une écriture à la fois, à 1 s d'intervalle, si le quota Roblox le permet.
- Échec : nouvel essai après 2, 4, 8 puis 16 s, abandon au 5e. La sauvegarde suivante (2 min) renvoie le score.
- À la fermeture, les sauvegardes passent d'abord ; les scores partent dans le temps qui reste (25 s en tout). Un score perdu là est renvoyé à la prochaine arrivée du joueur.
- Rien n'est écrit si la sauvegarde n'a pas pu être chargée ou appartient à un autre serveur, pour un `UserId` nul ou négatif, ni dans Studio.

**Lecture** (`LeaderboardReads`, `LeaderboardNames`)
- Une seule liste des 100 premiers par classement, partagée par tous les joueurs du serveur et gardée 2 min. Périmée, elle reste affichée pendant qu'une nouvelle est lue.
- Panne : l'ancienne liste reste, avec sa vraie date et un avertissement ; nouvel essai après 30 s, puis de plus en plus tard (10 min au plus). Sans ancienne liste : message d'erreur et bouton « Retry ». Jamais de score inventé.
- Le serveur compte lui-même ses lectures (5 + 2 par joueur et par minute, la limite de Roblox) et attend une place libre au lieu d'échouer.
- Un appel à Roblox sans réponse est abandonné après 60 s (3 s à la fermeture), pour ne pas bloquer les suivants (`LeaderboardTimeout`).
- Noms : demandés pour la page affichée seulement, 200 par minute au plus. Un nom introuvable donne « Unknown player ».

**Sa propre place** (carte au-dessus de la liste, score du moment)
- Dans les 100 premiers : place exacte dans la liste gardée.
- De 101 à 1000 : place approchée, affichée « approx. », tirée d'une lecture plus longue gardée 15 min.
- Au-delà : « Below the top 1,000 ».
- La liste montre le dernier score écrit, la carte le score actuel : ils peuvent différer quelques minutes.

**Sécurité** : une seule action, `leaderboard(classement, page)`. Le client n'envoie ni score ni `UserId`. Le serveur vérifie que le classement existe et que la page est un entier de 1 à 5, et refuse plus de 12 demandes en 10 s. L'action ne modifie rien.

**Aperçu dans Studio** (`LeaderboardPreview`)
- Dans Studio, les vrais magasins ne sont jamais ouverts. 130 joueurs inventés, en mémoire, passent par le vrai code de lecture et de rang. Un bandeau « STUDIO PREVIEW — SAMPLE DATA » reste affiché et la carte dit « You (sample) ».
- L'attribut `DH_LeaderboardPreview` de `ServerStorage` montre les autres états. Il se change même pendant Play, côté serveur ; rouvrir ensuite le menu.

| Valeur | Ce que montre le menu |
|---|---|
| absent | la liste d'exemples |
| `empty` | classement vide |
| `error` | erreur et bouton « Retry » |
| `slow` | chargement long |
| `unranked` | joueur pas encore classé |
| `nosave` | sauvegarde du joueur non chargée |

- En jeu publié, cet attribut n'est pas lu et aucun exemple n'existe : un classement vide ou en panne s'affiche comme tel.

**Monument** : construit au démarrage du serveur par `BuildingBuilder.BuildLeaderboard`, donc visible en Edit seulement avec l'aperçu (« Outils de test »). S'il ne peut pas être construit, le jeu tourne sans lui. Son invite « View » est ouverte à tous. Ses trois écrans portent le nom des classements, pas de scores.

**Avant de publier**
1. Décider si la sauvegarde du développeur peut entrer au classement. Les parties jouées dans Studio (hors sauvegarde de test) et l'XP ajoutée par `DH_Debug` y comptent, et le score part dès la première arrivée en jeu publié.
2. Fait le 2026-12-27 : l'XP des récoltes d'or compte l'or total (voir Progression).
3. Régler la courbe de niveau et la liste des espèces **avant** les premiers vrais scores (voir `_v2` plus haut).
4. Sur le jeu publié, vérifier : écriture puis relecture d'un score, ordre, place, vrais noms et portraits, deux serveurs en même temps, fermeture d'un serveur, messages d'erreur dans la console.
5. Dans le Creator Hub (Data Stores Manager > RTBF Deletion), ajouter le modèle `User_{UserId}` pour la sauvegarde et pour les trois classements, afin que Roblox efface les données d'un joueur qui le demande.

## Outils de test (Studio uniquement)

`ServerStorage.DH_Debug` (BindableFunction, créée seulement si `RunService:IsStudio()`) :
- `Invoke(userId, "get")` renvoie une copie des données du joueur ;
- `Invoke(userId, "grant", or, xp, baies, gemmes)` lui en ajoute ;
- `Invoke(userId, "advanceFarms", secondes)` avance les productions des fermes.

Aucun remote n'y donne accès, et l'outil n'existe pas en jeu publié.

**Sauvegarde de test** : en Studio, Play charge et modifie la vraie sauvegarde du joueur. Pour essayer sans risque, mettre l'attribut `DH_TestSave = true` sur `ServerStorage` avant Play : le jeu travaille sur une copie en mémoire (la vraie est seulement lue) et l'écrit dans la console. Avec la valeur `"new"`, il démarre une partie neuve. L'enlever ensuite, sinon la progression n'est pas gardée.

**Décor de la place** : le monde vit dans la place, pas dans `src`. Deux scripts relançables en mode Edit le modifient et gardent d'abord une copie dans `ServerStorage.DH_Backup` : [optimize_world.luau](../tools/studio/optimize_world.luau) (ombres) et [polish_world.luau](../tools/studio/polish_world.luau) (île centrale, lanternes des allées). Enregistrer la place ensuite.

**Caméra** : pendant un combat ou la scène du sanctuaire, la caméra est en `Scriptable`. Si le personnage réapparaît à ce moment-là, le moteur ne la rattache pas au nouveau : `init.client` le fait à chaque `CharacterAdded`.

**Aperçu en mode Edit** : le serveur construit les bâtiments au démarrage. Pour les voir sans Play, lancer [edit_preview.luau](../tools/studio/edit_preview.luau) en mode Edit, puis le relancer après chaque changement de modèle. Il remplace le décor fixe des 6 îles et range le monument et les exemples dans `Workspace.DH_EditPreview`, que `PlotService` supprime au démarrage du serveur.

**Tests automatiques** : en Play, côté serveur, `return require(game.ServerStorage.DH_Tests.FarmTests)()`, avec le nom de la suite voulue. Les vrais services tournent avec un joueur, une horloge et des magasins factices (`StubDataStore`, `StubOrderedStore`), sans toucher à la partie en cours ni aux magasins Roblox. `RunAll` lance toutes les suites et renvoie le total et les échecs.

| Suite | Tests | Sujet |
|---|---|---|
| `FarmTests` | 19 | fermes, inventaire, nourrissage |
| `SanctuaryShopTests` | 14 | croisement, achats |
| `VisitTests` | 9 | visites |
| `ProfileTests` | 9 | profils |
| `BattleTests` | 8 | rythme des combats |
| `BuildingTests` | 7 | XP des améliorations |
| `LeaderboardTests` | 21 | scores, action du client |
| `LeaderboardSyncTests` | 29 | écriture des scores |
| `LeaderboardReadTests` | 49 | lecture, places, noms |
| `LeaderboardPreviewTests` | 11 | aperçu dans Studio |
| `SaveTests` | 25 | chargement, enregistrement, verrou de session |
| `MigrationTests` | 10 | migrations, nettoyage, inventaire du contenu enregistrable |
| `SessionTests` | 20 | arrivée, départ, sauvegarde, fermeture du serveur |
| `DispatcherTests` | 13 | répartiteur d'actions, boucles |
| `QuestTests` | 6 | quêtes, bonus, succès, minuit |
| `DragonTests` | 9 | œufs, relâcher, surnoms |
| `AnimationTests` | 17 | profils d'animation : continuité, pattes au sol, tours d'atterrissage ; ailes en deux segments : repli, éventail, battement, vol |
| `GoalsTests` | 11 | objectifs du nouveau joueur, dans l'ordre, sans retour en arrière |
| `EggHomeTests` | 7 | place d'un œuf avant l'achat, comparée à la règle du serveur |
| `BattleOddsTests` | 9 | chances de victoire, calcul par tranches |
| `ReadyNewsTests` | 5 | annonces, sans répétition |
| `EconomyTests` | 16 | réglages d'économie de la version 6, Prismora, quêtes faisables, réglages du son |
| `LayoutTests` | 68 | mise en page sur téléphone, tablette et ordinateur |
| `AudioTests` | 6 | règles du mélangeur et liste des sons |

**Plusieurs joueurs** : depuis Edit, `StudioTestService:ExecuteMultiplayerTestAsync(2, "")` ouvre un serveur et 2 joueurs simulés, chacun dans sa fenêtre et pilotable par MCP. `EndTest` côté serveur ferme tout.

## Sécurité

- Le serveur fait foi pour l'or, les aliments, les productions, les dragons, les niveaux, les résultats de croisement, les timers, les constructions et les positions.
- Toutes les entrées des remotes sont validées : type, entier dans les bornes, existence, appartenance.
- Le client cache les prompts des îles des autres joueurs. De toute façon, le serveur n'agit que sur les données du joueur qui appelle.
- Le client ne reçoit que ses propres données.
- Surnoms des dragons : filtrés côté serveur (`TextService:FilterStringAsync` puis `GetNonChatStringForBroadcastAsync`), un renommage par minute, 20 caractères max, filtrés à nouveau à chaque arrivée du joueur. Si le filtrage échoue ou ne répond pas en 10 s, rien n'est affiché.

## Limites connues

- **Tests :** les suites ci-dessus ne couvrent pas les menus, la construction (sauf l'XP des améliorations) ni les règles de combat (sauf le rythme). Main (branchement, boucles) n'a pas de test : seules les pièces qu'il appelle en ont. Le reste passe par le playtest MCP.
- **Classements :** jamais essayés avec les vrais magasins Roblox, qui demandent un jeu publié. Un script qui joue au rythme exact des animations peut encore enchaîner les victoires faciles (environ 1 950 par heure).
- **Interface :** la liste des joueurs de Roblox peut couvrir une partie des menus sur tablette ; une notification couvre un instant le bouton du dessous (elle laisse passer le toucher) ; un menu reste ouvert après une réinitialisation du personnage ; le bandeau « non sauvegardé » est caché pendant un combat. Boutons A et B de la manette et placement au doigt : à essayer sur un vrai appareil.
- **Bâtiments fixes :** la couveuse, le sanctuaire et la boutique ne se déplacent pas.
- **Améliorations instantanées :** pas de minuteur de construction ni d'amélioration.
