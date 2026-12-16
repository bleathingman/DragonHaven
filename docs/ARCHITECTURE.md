# Architecture

## Fichiers → Studio (Rojo, voir `default.project.json`)

| Fichier | Devient dans Studio |
|---|---|
| `src/shared/*.luau` | `ReplicatedStorage.DragonHaven.*` (ModuleScripts) |
| `src/server/Main.server.luau` | `ServerScriptService.DragonHaven.Main` (Script) |
| `src/server/*.luau` (autres) | `ServerScriptService.DragonHaven.*` (ModuleScripts) |
| `src/client/init.client.luau` | `StarterPlayer.StarterPlayerScripts.DragonHavenClient` (LocalScript) |
| `src/client/*.luau` (autres) | ModuleScripts enfants de `DragonHavenClient` |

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

Les glyphes ✕, ✔, ↻, 🪨 et 🫐 s'affichent mal avec la police du jeu. Utiliser des lettres ou des emojis courants (X, ✅, 🔄, ⛰️, 🍇).

## Emplacement du code

```
ReplicatedStorage/DragonHaven/          (src/shared)
  Config           Données de jeu : éléments, raretés, dragons, cultures, coûts, timers,
                   niveaux des bâtiments, zones d'extension, formules.
  Grid             Grille de construction : emprise, rotation, zones, vérification de placement.
                   Utilisé par le client (aperçu) ET le serveur (validation).
  BuildingBuilder  Modèles des habitats (petite île ronde, décor propre à chaque élément), des fermes
                   et de la tour de la couveuse (BuildHatchery : un nid par niveau),
                   apparence selon le niveau.
  DragonBuilder    Modèles des dragons et des œufs.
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
  BuildingService  Actions : build, move, upgrade, sellBuilding, expand, collect, plant, harvest.
  DragonService    Actions : buyEgg, placeEgg, feed, sellDragon, breed, collectBreed.
  BattleService    Actions : setTeam, startBattle, battleMove, forfeitBattle. Le combat en cours
                   reste en mémoire (prof.battle), il n'est pas sauvegardé.
  QuestService     Quêtes du jour (Refresh, tirage à minuit UTC), compteurs (Track), succès.
                   Actions : claimQuest, claimDailyBonus, claimAchievement.
  GemService       Dépenses en gemmes. Actions : skipEgg, skipBreed, skipCrop, buyGemEgg, buyPack,
                   buySlot. Les prix sont toujours recalculés par le serveur.

StarterPlayer/StarterPlayerScripts/DragonHavenClient/   (src/client)
  (LocalScript)    HUD, menus, prompts, animation des dragons.
  UI               Thème et briques d'interface, ScreenGui, notifications.
  Placement        Mode placement : fantôme, quadrillage, commandes.
  EggIdle          Flottement et fissures des œufs posés sur les îles.
  IslandLabels     Textes et comptes à rebours des panneaux d'île, d'après leurs attributs.
  DecorSpin        Fait tourner les groupes de décor tagués DH_Spin (moulin, moulinets, cubes arcanes).
  Hatch            Animations d'éclosion et d'évolution.
  Arena            Arène de combat plein écran : dragons face à face, PV, coups, Auto, résultat.
  Sfx              Sons d'interface 2D (AudioPlayer → Wire → AudioDeviceOutput), sons sous licence Roblox.

Workspace/DragonHaven/
  Hub/        Île centrale : point d'apparition, statue
  Bridges/    Ponts
  Plots/PlotN Île N : Island, Sand, Origin, Spawn, OwnerSign, Hatchery, Sanctuary, Shop, Decor,
              Dynamic/ (créé par le serveur : Buildings, Zones, œufs)
```

Le monde (îles, ponts, décor) a été généré une fois avec un script lancé via MCP, puis enregistré dans la place. Il n'est pas recréé à chaque partie.
Les 6 îles font 220 studs de diamètre, à 300 studs du centre du hub (110 studs de diamètre) ; les ponts font 140 studs.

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

Actions disponibles : `sync`, puis celles de BuildingService, DragonService, BattleService, QuestService et GemService (listées plus haut). Main refuse au démarrage deux actions de même nom.

Réponse d'une action : `{ ok, message, data }`. Une action renvoie `ok, message, payload` ; `payload` part dans `data` (ex. l'état du combat). Les actions listées dans `Service.Quiet` (combat) n'envoient pas `State`, sauf si leur payload porte `dirty = true` (victoire récompensée) : sinon chaque tour renverrait toutes les données du joueur.

## Combat (phase 5)

- **Campagne** (`Config.Campaign`) : 20 combats contre l'ordinateur, débloqués un par un ; les 10e et 20e sont des boss (récompense ×1,5).
- **Équipe** : jusqu'à 3 dragons (`data.team`) ; vide = les plus forts (`Config.BattleTeam`, même calcul des deux côtés).
- **Tour** : le joueur choisit un coup (Strike, puissance 40, ou une capacité par élément, puissance 65, recharge 2 tours) ; l'ennemi prend le coup qui fait le plus de dégâts. Le plus rapide agit d'abord. Dégâts = puissance/40 × attaque × 30/(30 + défense) × efficacité (produit sur les éléments de la cible, entre 0,45 et 2,25) × aléa de ±10 %. Un dragon K.O. est remplacé en fin de tour. Au-delà de 30 tours, le combat est perdu.
- **Récompenses** : or et XP joueur seulement. Entières à la première victoire, puis 15 % au plus toutes les 10 min (`data.campaign[id]` = heure de la dernière récompense).
- **Anti-triche** : le serveur garde l'état et le tirage aléatoire, le client n'envoie que l'identifiant du coup ; 0,6 s minimum entre deux tours.

## Progression (phase 6)

- **Gemmes 💎** : gagnées seulement en jouant : quêtes du jour (10 à 15), bonus des 3 quêtes (20), paliers de succès (15, 30, 60, 100), montée de niveau (10 par niveau, avec 100 💰 × niveau). Pas de Robux pour l'instant (phase 8).
- **Dépenses** : finir un minuteur (œuf, croisement, culture) pour 1 💎 par tranche de 30 s restantes (20 💎 au plus) ; Œuf mystique (120 💎, hybride au hasard, chances affichées : `Config.GemEgg`) ; échanges contre or ou nourriture, montant × niveau (`Config.GemPacks`) ; places en plus : éclosoir 3 → 4 → 5 (100, 250 💎), équipe 3 → 4 (300 💎).
- **Quêtes du jour** : 3 tirées dans `Config.QuestPool` à minuit UTC (`Config.Today`). Chaque quête retient la valeur du compteur au tirage (`base`) : la progression est `stats[stat] - base`. Main les renouvelle chaque seconde si le jour a changé, puis prévient le joueur.
- **Succès** (`Config.Achievements`) : paliers permanents, d'après un compteur ou une valeur calculée (nombre de dragons, espèces, niveau, combats de campagne). On réclame un palier à la fois.
- **Compteurs** (`data.stats`, `QuestService.Track`) : appelés par les actions après leur réussite (nourrir, récolter, planter, éclore, acheter un œuf, croiser, gagner un combat, or collecté).

## Données joueur (DataStore `DragonHaven_v1`, clé `User_<UserId>`)

Enregistrement : `{ data = <données>, lock = { session, time } | nil }` (la v1 stockait les données à la racine).

```lua
data = {
  version = 4,
  gold, food, xp, nextId, nextBuildingId, nextEggId, maxBuildings,
  buildings = { ["<id>"] = { kind = "habitat", element, x, z, rot, level, stored, since }
                         | { kind = "farm", x, z, rot, level, crop?, readyAt? } },
  dragons   = { ["<id>"] = { species, level, habitat = "<id de bâtiment>" | nil,
                           nickname?,            -- surnom déjà filtré par TextService (visible par tous)
                           source, born } },     -- starter | shop | breeding | legacy ; heure serveur d'éclosion
  eggs      = { { id, species, readyAt, source } },  -- éclosoir, 3 max + places achetées (Config.HatcheryCapacityFor) ; id stable (le client désigne l'œuf par lui)
  book      = { ["<espèce>"] = { at, via, count } }, -- livre des dragons : découverte, origine, nombre éclos
  breeding  = { species, readyAt, a, b } | nil,  -- résultat tiré au lancement, révélé à la récupération (species jamais envoyé au client) ; a, b = espèces des parents
  breedHistory = { { a, b, result, at, new } }, -- 10 derniers croisements récoltés (Config.BreedHistoryMax)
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
- **Stade de croissance et statistiques :** jamais enregistrés, ils se déduisent du niveau (`Config.Stage`, `Config.DragonStats`). Ajouter un stade = ajouter une ligne à `Config.Stages`.
- **Nettoyage (`DataService.Sanitize`) :** supprime ce qui ne correspond plus à la config (espèce ou élément inconnu, zone inconnue). Un dragon dont l'habitat a disparu, ne lui convient pas ou déborde de sa capacité est relogé dans un habitat compatible s'il y a de la place ; l'or de cet habitat est d'abord figé à l'heure du chargement.
- **Production hors ligne :** chaque habitat garde `stored` et `since`. L'or courant vaut `stored + débit × (maintenant − since)`, plafonné selon le niveau. On le fige (`Settle`) avant tout changement des dragons de l'habitat et avant une amélioration.
- **Temps :** uniquement l'horloge serveur. Le client n'envoie jamais de date.
- **Sauvegardes :** au départ du joueur, toutes les 2 minutes (ce qui rafraîchit aussi le verrou) et à la fermeture du serveur. `BindToClose` attend aussi les sauvegardes lancées par le départ des joueurs.
- **Si le chargement échoue :** le joueur joue avec des données neuves, mais `canSave = false`. Les vraies données ne sont donc jamais écrasées.

## Outils de test (Studio uniquement)

`ServerStorage.DH_Debug` (BindableFunction, créée seulement si `RunService:IsStudio()`) :
- `Invoke(userId, "get")` renvoie une copie des données du joueur ;
- `Invoke(userId, "grant", or, xp, nourriture, gemmes)` lui en ajoute.

Aucun remote n'y donne accès, et l'outil n'existe pas en jeu publié.

## Sécurité

- Le serveur fait foi pour l'or, la nourriture, les dragons, les niveaux, les résultats de croisement, les timers, les constructions et les positions.
- Toutes les entrées des remotes sont validées : type, entier dans les bornes, existence, appartenance.
- Le client cache les prompts des îles des autres joueurs. De toute façon, le serveur n'agit que sur les données du joueur qui appelle.
- Le client ne reçoit que ses propres données.
- Surnoms des dragons : filtrés côté serveur (`TextService:FilterStringAsync` puis `GetNonChatStringForBroadcastAsync`), un renommage par minute, 20 caractères max, filtrés à nouveau à chaque arrivée du joueur. Si le filtrage échoue, rien n'est affiché.

## Limites connues

- **Tests manuels :** les tests passent par le playtest MCP. Pas encore de tests unitaires automatisés (Grid et Config s'y prêteraient bien).
- **Bâtiments fixes :** l'éclosoir, le sanctuaire et la boutique ne se déplacent pas et ne s'améliorent pas.
- **Améliorations instantanées :** pas de minuteur de construction ni d'amélioration.
