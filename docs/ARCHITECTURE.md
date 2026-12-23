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

Toute nouvelle interface doit suivre ces règles. Les briques sont dans `src/client/UI.luau` : `makeButton`, `label`, `outline`, `shade`, `bounce`, `viewport`, `showToast`. `addRow`, `addButtons` et `confirmButton` sont dans le script principal du client.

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
  Battle           Moteur de combat (tour par tour, 3 contre 3) : coups, efficacité, dégâts, IA.
                   Joué par le serveur ; le client s'en sert pour afficher les coups et le mode Auto.
  Remotes/         Créé par le serveur (Net) : Action, State, Notify.

ServerScriptService/DragonHaven/        (src/server)
  Main             Point d'entrée : relie les remotes aux actions, arrivée/départ des joueurs,
                   boucle (attributs des panneaux chaque seconde, sauvegarde toutes les 2 min).
  Net              Création des remotes, envoi des notifications.
  DataService      Chargement / sauvegarde, verrou de session, migrations, nettoyage des données.
  Progression      XP, récompenses de niveau, leaderstats.
  PlotService      Attribution des îles et rendu (bâtiments, dragons, œufs, zones verrouillées).
                   Panneaux d'île : attributs seulement (DH_LiveLabel), le texte est fait par le client.
  BuildingService  Actions : build, move, upgrade, sellBuilding, expand, collect.
  FarmService      Productions des fermes. Actions : startFood, collectFood, harvest, skipFood.
  InventoryService Seul module qui modifie l'inventaire d'aliments : Add, Take, PayValue.
  DragonService    Actions : buyEgg, placeEgg, feed, sellDragon, breed, collectBreed.
  BattleService    Actions : setTeam, startBattle, battleMove, forfeitBattle. Le combat en cours
                   reste en mémoire (prof.battle), il n'est pas sauvegardé.
  QuestService     Quêtes du jour (Refresh, tirage à minuit UTC), compteurs (Track), succès.
                   Actions : claimQuest, claimDailyBonus, claimAchievement.
  GemService       Dépenses en gemmes. Actions : skipEgg, skipBreed, buyGemEgg, buyPack,
                   buySlot. Les prix sont toujours recalculés par le serveur.
  VisitService     Voyages entre îles et position des joueurs. Actions : visit, goHome.
  ProfileService   Fiche publique d'un joueur, dragon favori. Actions : viewProfile, setFavorite.
  LeaderboardService   Classements mondiaux : relie les modules ci-dessous. Action : leaderboard.
  LeaderboardScores    Calcul et contrôle des scores, clés des joueurs.
  LeaderboardSync      File d'écriture des scores.
  LeaderboardReads     Lecture et cache des listes, calcul des places.
  LeaderboardNames     Noms des joueurs classés.
  LeaderboardTimeout   Durée limite d'un appel à Roblox.
  LeaderboardPreview   Joueurs d'exemple, dans Studio seulement.
  LeaderboardMonument  Pose le monument sur l'île centrale.

StarterPlayer/StarterPlayerScripts/DragonHavenClient/   (src/client)
  (LocalScript)    HUD, menus, prompts, animation des dragons.
  UI               Thème et briques d'interface, ScreenGui, notifications.
  FarmView         Menus de la ferme, de l'inventaire et du nourrissage (briques fournies par le script principal).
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
  Sfx              Sons d'interface 2D (AudioPlayer → Wire → AudioDeviceOutput), sons sous licence Roblox.

Workspace/DragonHaven/
  Hub/        Île centrale : point d'apparition, statue, monument des classements (posé par le serveur)
  Bridges/    Ponts
  Plots/PlotN Île N : Island, Sand, Origin, Spawn, OwnerSign, Hatchery, Sanctuary, Shop, Decor,
              Dynamic/ (créé par le serveur : Buildings, Zones, œufs)
```

Le monde (îles, ponts, décor) a été généré une fois avec un script lancé via MCP, puis enregistré dans la place. Il n'est pas recréé à chaque partie.
Les 6 îles font 220 studs de diamètre, à 300 studs du centre du hub (110 studs de diamètre) ; les ponts font 140 studs.

## Animation des dragons

Les dragons n'ont pas de squelette : le client fait tourner les groupes de pièces (`Body`, `Head`, `WingL`, `LegFL`, `Tail1`…) autour des attachments `Hinge_<Groupe>`. Rien n'est publié sur Roblox.

- **Sans profil** : `DragonRig.Pose(rig, pivot, t, mode)`, animation commune (`fly` ou `idle`).
- **Avec profil** (`DragonProfiles.<Espèce>`, choisi par l'attribut `Species` que pose `DragonBuilder`) : une pose est une table de canaux (tête, ailes, pattes, queue, corps) remplie par de petites fonctions continues du temps. Profils actuels : Stonehorn et Solarius.
  - `DragonRig.Island(rig, place, placeAuSol, t)` : Stonehorn reste au sol (respiration, regard, coup de patte, ébrouement, grognement) ; Solarius vole 16 s en boucle puis se pose 10 s et parade.
  - `DragonRig.Battle(...)` : attaque, coup reçu, K.O., arrivée et victoire. Les durées restent celles d'`Arena` et de `Config.BattleTimings`.
  - `DragonRig.Pose` (sanctuaire) : même appel qu'avant, avec un passage doux entre posé et en l'air.
- **Place au sol** : `PlotService` pose l'attribut `GroundSpot` sur chaque dragon d'habitat (`BuildingBuilder.GroundSpots`, plus près du centre que les places de vol, à l'écart des décors).
- **Pattes au sol** : la hauteur vient des pièces réelles du modèle, à tous les âges. Rien ne dépend de la forme des pièces.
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
2. Le serveur vérifie le profil chargé, l'anti-spam (0,1 s), les types et les bornes des arguments, l'appartenance, les ressources et les règles.
3. Le serveur modifie les données, met à jour le rendu de l'île, puis envoie `State` au joueur.
4. Le client redessine le HUD et le menu ouvert. Les comptes à rebours sont calculés localement avec `workspace:GetServerTimeNow()`, sans échange réseau.

Actions disponibles : `sync`, puis celles de BuildingService, FarmService, DragonService, BattleService, QuestService, GemService, VisitService, ProfileService et LeaderboardService (listées plus haut). Main refuse au démarrage deux actions de même nom.

Réponse d'une action : `{ ok, message, data }`. Une action renvoie `ok, message, payload` ; `payload` part dans `data` (ex. l'état du combat). Les actions listées dans `Service.Quiet` (combat, classements) n'envoient pas `State`, sauf si leur payload porte `dirty = true` (victoire récompensée) : sinon chaque tour renverrait toutes les données du joueur.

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
| Dragon Fruits | 3 | 75 | 2 000 | 30 min | 320 | 60 |
| Astral Fruits | 3 | 100 | 3 500 | 1 h | 440 | 120 |
| Ancient Truffles | 3 | 125 | 5 000 | 2 h | 520 | 220 |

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
- Le client reçoit une copie de `breeding` **sans `species`** : le résultat n'est connu qu'à la récolte.
- `collectBreed` retire le croisement avant d'ajouter l'œuf. Couveuse pleine : l'œuf attend au sanctuaire.
- `Config.BreedingParents(data)` donne les dragons occupés. Pendant le croisement, ils quittent leur habitat à l'écran seulement : ils y restent dans les données et produisent toujours de l'or.
- Rendu : le serveur pose l'attribut `BreedReadyAt` sur le bâtiment (tag `DH_Sanctuary`) et les parents (tag `DH_SanctuaryDragon`). `SanctuaryFx` en déduit runes, faisceaux et animations, sans échange réseau.

**Boutique**
- `ShopView` ne fait qu'afficher `Config`. Chaque achat passe par une action existante (`buyEgg`, `buyGemEgg`, `buyPack`, `buySlot`, `expand`, ou `build` par le mode placement), et le serveur recalcule le prix.
- Double achat : bouton bloqué pendant la réponse côté client, et 0,4 s minimum après un achat accepté côté serveur (`PURCHASES` dans Main).
- Ajouter un article : une entrée dans la fonction du rayon concerné, reliée à une vraie action.

## Combat (phase 5)

- **Campagne** (`Config.Campaign`) : 20 combats contre l'ordinateur, débloqués un par un ; les 10e et 20e sont des boss (récompense ×1,5).
- **Équipe** : jusqu'à 3 dragons (`data.team`) ; vide = les plus forts (`Config.BattleTeam`, même calcul des deux côtés).
- **Tour** : le joueur choisit un coup (Strike, puissance 40, ou une capacité par élément, puissance 65, recharge 2 tours) ; l'ennemi prend le coup qui fait le plus de dégâts. Le plus rapide agit d'abord. Dégâts = puissance/40 × attaque × 30/(30 + défense) × efficacité (produit sur les éléments de la cible, entre 0,45 et 2,25) × aléa de ±10 %. Un dragon K.O. est remplacé en fin de tour. Au-delà de 30 tours, le combat est perdu.
- **Récompenses** : or et XP joueur seulement. Entières à la première victoire, puis 15 % au plus toutes les 10 min (`data.campaign[id]` = heure de la dernière récompense).
- **Anti-triche** : le serveur garde l'état et le tirage aléatoire, le client n'envoie que l'identifiant du coup.
- **Rythme** : le serveur calcule la durée d'animation du tour (`Battle.PlayTime`, durées dans `Config.BattleTimings`, communes au client et au serveur) et refuse le coup suivant avant la fin, à 0,1 s près. Un coup refusé ne change rien et peut être renvoyé. Recommencer ou abandonner un combat n'efface pas l'attente. Il faut donc au moins 1,84 s entre deux victoires. Le mode Auto réessaie après un refus et s'arrête au 3e de suite. Toute attente ajoutée dans `Arena` doit l'être aussi dans `Config.BattleTimings`.

## Progression (phase 6)

- **XP des améliorations** : améliorer un bâtiment donne 15 XP × son nouveau niveau, seulement si l'île dépasse son record d'améliorations (`Config.UpgradeCount` comparé à `data.maxUpgrades`). Avant, vendre et refaire le même bâtiment redonnait l'XP à chaque fois. Conséquence : remplacer un bâtiment amélioré ne donne pas d'XP tant que l'ancien record n'est pas dépassé.
- **Gemmes 💎** : gagnées seulement en jouant : quêtes du jour (10 à 15), bonus des 3 quêtes (20), paliers de succès (15, 30, 60, 100), montée de niveau (10 par niveau, avec 100 💰 × niveau). Pas de Robux pour l'instant (phase 8).
- **Dépenses** : finir un minuteur (œuf, croisement, production de ferme) pour 1 💎 par tranche de 30 s restantes (20 💎 au plus) ; Œuf mystique (120 💎, hybride au hasard, chances affichées : `Config.GemEgg`) ; échanges contre or ou nourriture, montant × niveau (`Config.GemPacks`) ; places en plus : éclosoir 3 → 4 → 5 (100, 250 💎), équipe 3 → 4 (300 💎).
- **Quêtes du jour** : 3 tirées dans `Config.QuestPool` à minuit UTC (`Config.Today`). Chaque quête retient la valeur du compteur au tirage (`base`) : la progression est `stats[stat] - base`. Main les renouvelle chaque seconde si le jour a changé, puis prévient le joueur.
- **Succès** (`Config.Achievements`) : paliers permanents, d'après un compteur ou une valeur calculée (nombre de dragons, espèces, niveau, combats de campagne). On réclame un palier à la fois.
- **Compteurs** (`data.stats`, `QuestService.Track`) : appelés par les actions après leur réussite (nourrir, récolter, planter, éclore, acheter un œuf, croiser, gagner un combat, or collecté).

## Données joueur (DataStore `DragonHaven_v1`, clé `User_<UserId>`)

Enregistrement : `{ data = <données>, lock = { session, time } | nil }` (la v1 stockait les données à la racine).

```lua
data = {
  version = 5,
  gold, xp, nextId, nextBuildingId, nextEggId, maxBuildings,
  maxUpgrades = 0,                                -- record d'améliorations présentes en même temps sur l'île ; absent = celles de l'île au chargement
  inventory = { ["<aliment>"] = n },               -- entiers positifs, aliments de Config.Foods seulement
  buildings = { ["<id>"] = { kind = "habitat", element, x, z, rot, level, stored, since }
                         | { kind = "farm", x, z, rot, level, free?,
                             jobs = { ["<emplacement>"] = { food, qty, startedAt, readyAt } } } },
  dragons   = { ["<id>"] = { species, level, growth?, habitat = "<id de bâtiment>" | nil,
                           nickname?,            -- surnom déjà filtré par TextService (visible par tous)
                           source, born } },     -- starter | shop | breeding | legacy ; heure serveur d'éclosion
  eggs      = { { id, species, readyAt, source } },  -- éclosoir, 3 max + places achetées (Config.HatcheryCapacityFor) ; id stable (le client désigne l'œuf par lui)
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
}
```

- **Verrou de session :** au chargement, le serveur écrit son identifiant de session dans `lock`, via `UpdateAsync`.
  - Si un autre serveur détient un verrou récent (moins de 330 s), on réessaie. Au bout de 3 essais (~12 s), on reprend la main.
  - Une sauvegarde n'est écrite que si le verrou appartient encore à ce serveur. Sinon, le joueur est expulsé avec un message, pour ne rien écraser.
  - La sauvegarde de départ libère le verrou. En Studio, le verrou est repris tout de suite, car chaque test est un nouveau serveur.
- **Migrations :** `DataService` applique `Migrations[n]` jusqu'à `Config.DataVersion`. Une sauvegarde plus récente que le serveur est chargée sans être réécrite.
  - v1 → v2 : les 8 emplacements deviennent des positions de grille, sans changer les identifiants (les dragons gardent leur habitat).
  - v2 → v3 (phase 3, passage à l'anglais) : espèces et éléments renommés (`Config.LegacySpecies`, `Config.LegacyElements`), livre des dragons rempli avec les espèces possédées.
  - v3 → v4 : couveuse à niveaux, `slots.eggs += 2` (les anciens joueurs gardent leurs places).
  - v4 → v5 (fermes à aliments) : `food` devient des Ember Berries (1 pour 1, les coûts étant ×10) ; culture en cours gardée ; anciennes fermes de niveau 2 et 3 ramenées au palier 1 et remboursées (300 ou 1 300 💰, `farmRefund`).
- **Stade de croissance et statistiques :** jamais enregistrés, ils se déduisent du niveau (`Config.Stage`, `Config.DragonStats`). Ajouter un stade = ajouter une ligne à `Config.Stages`.
- **Nettoyage (`DataService.Sanitize`) :** supprime ce qui ne correspond plus à la config (espèce ou élément inconnu, zone inconnue). Un dragon dont l'habitat a disparu, ne lui convient pas ou déborde de sa capacité est relogé dans un habitat compatible s'il y a de la place ; l'or de cet habitat est d'abord figé à l'heure du chargement.
- **Production hors ligne :** chaque habitat garde `stored` et `since`. L'or courant vaut `stored + débit × (maintenant − since)`, plafonné selon le niveau. On le fige (`Settle`) avant tout changement des dragons de l'habitat et avant une amélioration.
- **Temps :** uniquement l'horloge serveur. Le client n'envoie jamais de date.
- **Sauvegardes :** au départ du joueur, toutes les 2 minutes (ce qui rafraîchit aussi le verrou) et à la fermeture du serveur. `BindToClose` attend aussi les sauvegardes lancées par le départ des joueurs.
- **Si le chargement échoue :** le joueur joue avec des données neuves, mais `canSave = false`. Les vraies données ne sont donc jamais écrasées.

## Visite d'îles (phase 7)

- `visit(userId)` et `goHome()` (`VisitService`) : le client n'envoie que l'identifiant, le serveur choisit la destination (`PlotService.GetSpawn`). Refus si le joueur n'est plus là, si le personnage est mort, ou à moins de 2 s du dernier voyage.
- `RequestStreamAroundAsync` charge l'île avant la téléportation (4 s au plus). Les conditions sont revérifiées ensuite, car l'hôte a pu partir.
- Attribut `DH_Island` du joueur, mis à jour 4 fois par seconde d'après sa position (`PlotService.OwnerAt`) : `UserId` du propriétaire, 0 sur une île libre, absent ailleurs. `VisitView` s'en sert pour la barre et la liste.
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
2. Décider de l'XP des petites récoltes d'or : `collect` donne au moins 1 XP, même pour 1 pièce, contre 1 XP pour 25 pièces normalement. Récolter sans arrêt rapporte donc plus. Règle laissée telle quelle, à voir avec le réglage de l'économie.
3. Régler la courbe de niveau et la liste des espèces **avant** les premiers vrais scores (voir `_v2` plus haut).
4. Sur le jeu publié, vérifier : écriture puis relecture d'un score, ordre, place, vrais noms et portraits, deux serveurs en même temps, fermeture d'un serveur, messages d'erreur dans la console.
5. Dans le Creator Hub (Data Stores Manager > RTBF Deletion), ajouter le modèle `User_{UserId}` pour la sauvegarde et pour les trois classements, afin que Roblox efface les données d'un joueur qui le demande.

## Outils de test (Studio uniquement)

`ServerStorage.DH_Debug` (BindableFunction, créée seulement si `RunService:IsStudio()`) :
- `Invoke(userId, "get")` renvoie une copie des données du joueur ;
- `Invoke(userId, "grant", or, xp, baies, gemmes)` lui en ajoute ;
- `Invoke(userId, "advanceFarms", secondes)` avance les productions des fermes.

Aucun remote n'y donne accès, et l'outil n'existe pas en jeu publié.

**Sauvegarde de test** : en Studio, Play charge et modifie la vraie sauvegarde du joueur. Pour essayer sans risque, mettre l'attribut `DH_TestSave = true` sur `ServerStorage` avant Play : le jeu travaille sur une copie en mémoire (la vraie est seulement lue) et l'écrit dans la console. L'enlever ensuite, sinon la progression n'est pas gardée.

**Aperçu en mode Edit** : le serveur construit les bâtiments au démarrage. Pour les voir sans Play, lancer [edit_preview.luau](../tools/studio/edit_preview.luau) en mode Edit, puis le relancer après chaque changement de modèle. Il remplace le décor fixe des 6 îles et range le monument et les exemples dans `Workspace.DH_EditPreview`, que `PlotService` supprime au démarrage du serveur.

**Tests automatiques** : en Play, côté serveur, `return require(game.ServerStorage.DH_Tests.FarmTests)()`, avec le nom de la suite voulue. Les vrais services tournent avec un joueur, une horloge et des magasins factices (`StubOrderedStore`), sans toucher à la partie en cours ni aux magasins Roblox.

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
| `AnimationTests` | 8 | profils d'animation : continuité, pattes au sol, espèce sans profil inchangée |

**Plusieurs joueurs** : depuis Edit, `StudioTestService:ExecuteMultiplayerTestAsync(2, "")` ouvre un serveur et 2 joueurs simulés, chacun dans sa fenêtre et pilotable par MCP. `EndTest` côté serveur ferme tout.

## Sécurité

- Le serveur fait foi pour l'or, les aliments, les productions, les dragons, les niveaux, les résultats de croisement, les timers, les constructions et les positions.
- Toutes les entrées des remotes sont validées : type, entier dans les bornes, existence, appartenance.
- Le client cache les prompts des îles des autres joueurs. De toute façon, le serveur n'agit que sur les données du joueur qui appelle.
- Le client ne reçoit que ses propres données.
- Surnoms des dragons : filtrés côté serveur (`TextService:FilterStringAsync` puis `GetNonChatStringForBroadcastAsync`), un renommage par minute, 20 caractères max, filtrés à nouveau à chaque arrivée du joueur. Si le filtrage échoue, rien n'est affiché.

## Limites connues

- **Tests :** les suites ci-dessus ne couvrent pas les menus, la construction (sauf l'XP des améliorations), les quêtes ni les règles de combat (sauf le rythme). Le reste passe par le playtest MCP.
- **Classements :** jamais essayés avec les vrais magasins Roblox, qui demandent un jeu publié. Un script qui joue au rythme exact des animations peut encore enchaîner les victoires faciles (environ 1 950 par heure).
- **Bâtiments fixes :** la couveuse, le sanctuaire et la boutique ne se déplacent pas.
- **Améliorations instantanées :** pas de minuteur de construction ni d'amélioration.
