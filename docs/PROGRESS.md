# Avancement

Le grand polissage commencé le 2026-12-23 a son propre suivi : [AI_POLISH_STATE.md](AI_POLISH_STATE.md).

## 2026-12-27 : cinq dragons S8 en jeu, économie réglée, réglages du son enregistrés
- **Dragons** : Emberwing, Solarius, Thornback, Voltwing et Frostbite S8 importés par l'utilisateur, installés, vus dans Studio posés et en vol. Les vrais modèles ont révélé deux petits défauts que les mannequins ne montraient pas, corrigés : aile repliée d'Emberwing adulte 0,04 stud sous le sol, éventail de Solarius qui avançait par crans visibles.
- **Économie** : les neuf changements d'[ECONOMY_REPORT.md](ECONOMY_REPORT.md).
- **Sauvegarde version 6** : réglages du son et compteur de Prismora.
- **Île centrale refaite** : place pavée, chemins vers les six ponts, fleurs, lanternes, statue du dragon emblème. Allées des îles : lanternes de pierre au lieu des lampes noires. Avant : [centre](images/T08_centre_avant.jpg), [allée](images/T08_allee_avant.jpg) ; après : [centre](images/T08_centre_apres.jpg), [allée](images/T08_allee_apres.jpg).
- **Dragons d'un habitat plein** : chacun vole à sa hauteur, ils se traversent beaucoup moins.
- **Inviter un ami** : bouton dans le menu Visit.
- **Corrigé** : la caméra restait sur l'ancien personnage quand on mourait pendant un combat.
- **Tests** : 398/398 (24 suites). Bilan : [QA_REPORT.md](QA_REPORT.md), [RELEASE_READINESS.md](RELEASE_READINESS.md), [S8_REPORT.md](S8_REPORT.md).

## 2026-12-23 : Thornback, Voltwing et Frostbite refaits, ailes qui se replient (en jeu depuis le 2026-12-27)
Demande de l'utilisateur : trois nouveaux dragons au niveau de finition de Stonehorn, avec de vraies ailes latérales, et un museau de dragon plus classique pour Voltwing.

**Fait**
- **Modèles** `Thornback_S8`, `Voltwing_S8`, `Frostbite_S8` (Blender). Planche : [DragonStyles_S8_sheet.png](../assets/models/DragonStyles_S8_sheet.png).
- **Audit des ailes** des 17 espèces et standard commun : [DRAGON_WINGS.md](DRAGON_WINGS.md). Une aile se fait désormais en deux segments, bras et main, et se replie le long du corps.
- **Animation** : `DragonRig` et `DragonBuilder` savent plier une aile en deux segments. Profils des trois espèces écrits ; ils attendent leur modèle (`needs`), l'espèce garde d'ici là l'animation commune.
- **Mise en place** : `tools/studio/make_setup_dragons.py` génère le script Studio de n'importe quel lot (`setup_dragons_s8.luau` ici).

**Vérifié**
- Contrôle indépendant, deux passages : 12 corrections demandées au premier ; au second, les trois dragons validés avec limites.
- 270 poses calculées par le code du jeu, rejouées sur les vrais modèles dans Blender aux trois âges : aucune aile ne traverse le corps, la tête, la queue ni les pattes, hors attache de l'épaule.
- Dans Studio, `AnimationTests` 11/11 avec des mannequins aux dimensions exactes des trois dragons, et les 187 tests avec les modèles en place.

**Limites**
- **Rien n'est importé** : l'accord de l'utilisateur est attendu. Rendu, couleurs et animation des vrais modèles dans Roblox pas encore vus.
- Ailes rangées de Voltwing, et un peu de Frostbite : encore grandes et levées au-dessus du dos.

## 2026-12-23 : quatre dragons S7, animations d'Emberwing et d'Aquafin
- **Modèles plus lisses** pour Emberwing, Solarius, Stonehorn et Aquafin, avec dégradés peints dans le maillage. Importés par l'utilisateur, installés et testés en jeu ; anciens modèles dans `ServerStorage.DH_Backup`.
- **Emberwing et Aquafin** ont leur profil d'animation : vol, repos au sol, gestes, combat. Au sol, les ailes se ramènent le long du corps.
- **Habitat plein** : les dragons qui volent se posent chacun leur tour et s'écartent en vol.
- **Limites** : ailes d'Emberwing et de Solarius trop verticales (à refaire au standard) ; deux grands dragons d'un même habitat peuvent encore se toucher ; petit sursaut des ailes quand un coup tombe au pire moment du battement.

## 2026-12-22 : animation de Stonehorn et Solarius (S5)
Demande de l'utilisateur : animer les dragons déjà en S5.

**Fait**
- **Profils d'animation par espèce** (`DragonProfiles`), en code, sans squelette ni animation publiée. Les autres espèces gardent exactement leur animation.
- **Stonehorn** ne flotte plus : posé sur ses quatre pattes, respiration lourde, regard, queue, et de temps en temps coup de patte, ébrouement ou grognement tête levée.
- **Solarius** : vol en boucle à battements amples et lents (16 s), queue en retard sur les ailes, puis posé (10 s) avec un geste de fierté, ailes déployées et tête haute.
- **Combat** pour les deux : attaque, coup reçu, K.O., arrivée, victoire. Aucune durée changée.
- Dans les habitats, ces deux dragons se posent et volent un peu plus près du centre.

**Testé**
- Les 10 suites existantes : 176 réussis, 0 échec. Nouvelle suite `AnimationTests` : 8 réussis, 0 échec.
- En Play (sauvegarde de test en mémoire) : île, sanctuaire, deux combats gagnés, livre. Âges 1, 4 et 10 comparés côte à côte.
- Coût dans Studio : 25 à 45 µs par dragon et par image, comme avant.

**Limites**
- La pose de victoire est presque entièrement cachée par la fenêtre « Victory ».
- Un grand adulte frôle encore un décor : bout de queue de Solarius contre les colonnes, queue de Stonehorn contre les rochers du fond.
- Le bond d'arrivée de la scène de croisement n'a pas été regardé en jeu.
- Mouvements jugés sur des captures d'images, pas en vidéo.

## 2026-12-22 : bâtiments visibles en mode Edit
Demande de l'utilisateur : voir les bâtiments dans Studio sans lancer Play. Le serveur les construit par code au démarrage, donc la place enregistrée ne montrait que l'ancien décor.

- **Script** `tools/studio/edit_preview.luau`, à lancer en mode Edit : boutique, sanctuaire et couveuse actuels sur les 6 îles, monument des classements au centre, et des exemples d'habitats, de fermes et de dragons sur l'île 1.
- **Play et jeu publié** : inchangés. `PlotService` retire le monument et les exemples (`Workspace.DH_EditPreview`), puis reconstruit les bâtiments comme avant.
- **Ancien décor** gardé dans `ServerStorage.DH_Backup.Decor_PreEditPreview`.
- **Vérifié en Play** : aucun exemple restant, un seul monument, un bâtiment par emplacement sur les 6 îles, 176 tests sans échec.
- **Limite** : l'aperçu ne suit pas le code. Relancer le script après avoir changé un modèle.

## 2026-12-22 : classements mondiaux (phase 7)
Demande de l'utilisateur : trois classements mondiaux (niveau, collection, victoires), avec un monument sur l'île centrale. Chaque étape a été contrôlée par un second agent, indépendant du développement (« contrôle » ci-dessous).

**Fait**
- **Monument** sur l'île centrale, construit par code dans le style du sanctuaire et de la boutique. L'invite « View » ouvre le menu.
- **Menu** (`LeaderboardView`) : 3 onglets, les 100 premiers en 5 pages, portrait, nom, score, médailles pour les 3 premières places, et une carte avec sa propre place. Chargement, liste vide, panne et sauvegarde indisponible ont chacun leur message.
- **Règles choisies** : le niveau se départage à l'XP ; la collection compte les espèces différentes déjà écloses ; les combats rejoués comptent comme victoires.
- **Serveur** : les scores viennent des données sauvegardées, jamais du client, et partent après une sauvegarde réussie. Une panne des classements ne bloque ni le jeu ni les sauvegardes.
- **Aperçu dans Studio** : 130 joueurs inventés, sous un bandeau « STUDIO PREVIEW — SAMPLE DATA ». Rien n'est écrit dans les vrais classements depuis Studio.
- Règles détaillées : « Classements mondiaux » dans [ARCHITECTURE.md](ARCHITECTURE.md).

**Corrigé au passage**
- **Combats** : un script pouvait enchaîner les tours bien plus vite que les animations, et gonfler ses victoires. Le serveur impose maintenant la durée réelle de chaque tour.
- **XP des améliorations** : améliorer, vendre et refaire le même bâtiment redonnait de l'XP à chaque fois. Elle n'est plus donnée que si l'île dépasse son record d'améliorations. Remplacer un bâtiment amélioré ne rapporte donc pas d'XP tant que ce record n'est pas dépassé.
- **Titre des menus** : il rétrécit s'il ne tient pas en largeur (téléphone en portrait).

**Sauvegarde** : un champ ajouté, `maxUpgrades`, version inchangée (5). Le contrôle a chargé 4 000 sauvegardes, presque toutes abîmées exprès, avec l'ancien et le nouveau code : seul ce champ diffère.

**Testé**
- Les 10 suites automatiques : **176 réussis, 0 échec**, dont 125 nouveaux tests. Même résultat au développement et au contrôle.
- Dans les vrais menus, sur PC (développement et contrôle) : construction, amélioration, vente, fermes, œufs, croisement, combats, quêtes, profils, visites, classements. Aucune régression trouvée.
- Requêtes falsifiées sur les classements (développement et contrôle) : refusées, aucune donnée changée.
- 6 joueurs simulés pendant 20 min d'horloge simulée (développement) : les limites de Roblox prévues dans le code sont respectées.
- Serveur local avec 2 joueurs simulés (développement) : une seule lecture partagée, arrivée, départ, retour, visite.
- Fermeture du serveur dans Studio avec 6 joueurs factices et des magasins factices lents (contrôle) : 7,2 s, toutes les sauvegardes faites.
- Menu des classements sur iPhone 13 (portrait et paysage), iPad (paysage) et petit écran 640 × 480, tous simulés.

**Pas testé**
- Jeu publié, vrais magasins et vrais quotas de Roblox, plusieurs vrais serveurs, noms et portraits réels de joueurs absents.
- Vrai téléphone, manette, 6 vrais joueurs en même temps.
- Menus des fermes et des combats sur téléphone depuis ces changements.

**À décider avant de publier**
- La sauvegarde du développeur entrera au classement dès sa première partie en ligne, avec tout ce qui a été gagné dans Studio. La remettre à zéro, l'exclure ou l'accepter.
- Récolter l'or très souvent donne plus d'XP que récolter rarement (1 XP au moins par récolte). Règle non modifiée, à revoir avec l'économie.
- Un score enregistré ne baisse jamais : régler la courbe de niveau et la liste des espèces avant l'ouverture des classements.

## 2026-12-22 : profils des joueurs (phase 7)
Demande de l'utilisateur : après la visite d'îles, les profils.

**Fait**
- Fiche publique d'un joueur du serveur (`ProfileView`) : portrait, niveau, dragon favori en 3D, espèces découvertes, dragons, campagne, éclosions, croisements, victoires, et palier atteint de chaque succès.
- Accès : bouton « 👤 » dans la liste « Visit », clic sur le nom de l'île visitée, clic sur la barre de niveau pour sa propre fiche.
- Dragon favori : bouton « 🤍 Favorite » sur la fiche d'un dragon, cœur dans « My Dragons ». Sans choix, la fiche montre le plus fort.
- Sauvegarde : champ facultatif `favorite`, version inchangée (5).
- Règles détaillées : « Profils » dans [ARCHITECTURE.md](ARCHITECTURE.md).

**Testé**
- `tests/ProfileTests.luau` : **9 réussis, 0 échec**. `VisitTests` (9), `SanctuaryShopTests` (14) et `FarmTests` (19) relancés : 0 échec.
- iPhone 6 Plus simulé, paysage : sa propre fiche en entier, choix d'un favori, fiche mise à jour.
- Serveur local avec 2 joueurs simulés : fiche ouverte depuis la liste et depuis l'île, visite lancée depuis la fiche. La réponse du serveur ne contient que les champs publics ; joueur absent et dragon inconnu refusés.

**Pas testé**
- Favori relu depuis le DataStore en ligne (aller-retour de sauvegarde testé en mémoire), portrait, vrai téléphone, départ du joueur pendant que sa fiche est ouverte.

**À savoir** : éclosions, croisements et victoires comptent depuis l'ajout des compteurs (phase 6). Un ancien joueur peut donc avoir plus de dragons que d'éclosions.

## 2026-12-22 : visite d'îles (phase 7)
Demande de l'utilisateur : commencer la phase 7 par la visite d'îles.

**Fait**
- Bouton « 🧭 Visit » sous la barre de niveau : liste des joueurs du serveur (portrait, niveau, dragons), amis Roblox en premier.
- Voyage avec un court fondu : l'île est chargée avant l'arrivée, l'hôte est prévenu (une fois par minute au plus par visiteur).
- La barre indique chez qui on se trouve, même en venant à pied par les ponts, avec un bouton « 🏠 Home » dès qu'on n'est plus chez soi.
- Construire ou déplacer un bâtiment depuis ailleurs ramène d'abord chez soi.
- Règles détaillées : « Visite d'îles » dans [ARCHITECTURE.md](ARCHITECTURE.md). Aucune donnée enregistrée, version de sauvegarde inchangée.

**Corrigé au passage** : sur PC, dans une fenêtre de moins de 600 px de haut, le menu passait en haut à droite, sous la liste des joueurs de Roblox, et ses boutons ne répondaient pas. Cette disposition est maintenant réservée au tactile.

**Testé**
- `tests/VisitTests.luau` : **9 réussis, 0 échec**. `SanctuaryShopTests` (14) et `FarmTests` (19) relancés : 0 échec.
- Serveur local avec 2 joueurs simulés (PC) : visite depuis la liste, annonce chez l'hôte, invites de l'hôte cachées au visiteur, retour automatique pour construire, départ de l'hôte pendant la visite (l'île devient « Free Island »).
- Chute dans le vide : retour chez soi. Position reconnue sur l'île, l'île bonus, une île libre et le hub.
- iPhone 6 Plus simulé, paysage : barre, retour chez soi au doigt, liste vide.

**Pas testé**
- Badge et tri des amis (les joueurs simulés n'ont pas d'amis), serveur en ligne, vrai téléphone, portrait, 6 joueurs.

**Limite** : on ne visite que les joueurs présents sur le même serveur, pas les îles des absents ni celles d'un autre serveur.

## 2026-12-22 : sanctuaire de croisement et boutique refaits
Demande de l'utilisateur : refaire l'architecture et l'interface des deux bâtiments sans casser l'existant. Règles détaillées : « Sanctuaire et boutique » dans [ARCHITECTURE.md](ARCHITECTURE.md).

**Fait**
- **Sanctuaire** (`SanctuaryBuilder`, 382 pièces) : plateforme ronde en pierre, colonnade, deux statues de dragon, cristaux, œufs exposés, runes, deux socles de parents et un socle central pour l'œuf.
- **Boutique** (`ShopBuilder`, 339 pièces) : maison de marchand au toit turquoise, grande enseigne, dragon doré, vitrines, étal, tonneaux et caisses. Les deux partagent `FantasyKit` (palette, statues, lanternes, fleurs). Aucun import ni identifiant d'asset.
- **Croisement** : menu refait (`SanctuaryView`) avec deux emplacements, état de chaque dragon, résultats possibles avec leurs chances, barre de progression, récolte, historique. Les parents sont visibles sur leurs socles pendant le croisement.
- **Scène de croisement** (`SanctuaryFx`) : environ 4 s, passable d'un clic ou d'un appui, absente si le joueur a réduit les animations.
- **Boutique** : menu refait (`ShopView`) en 4 rayons (Dragons, Resources, Build, Special). Fiche avec prix, solde, reste après achat et raison d'un refus. Uniquement des articles déjà présents dans le jeu, aux mêmes prix, sans Robux.
- **Serveur** : `data.breeding` retient aussi le début, les identifiants et les niveaux des parents. Champs facultatifs : version de sauvegarde inchangée (5), anciens croisements gardés. 0,4 s minimum entre deux achats acceptés.
- **Ancien décor** retiré au démarrage du serveur seulement : la place enregistrée n'est pas modifiée et l'affiche encore en Edit.

**Testé**
- `tests/SanctuaryShopTests.luau` : **14 réussis, 0 échec**. `tests/FarmTests.luau` relancé : **19 réussis, 0 échec**. Premier passage de la nouvelle suite : 13 sur 14, un défaut sur les anciens croisements sans parents, corrigé (`Config.BreedingParents`).
- En jeu sur PC : croisements lancés, scène entière, fin en gemmes, récolte, retour des parents. Triple clic sur Acheter = un seul achat ; 5 achats de pack en 0,6 s = 2 acceptés, soldes exacts ; requêtes falsifiées refusées sans effet.
- iPhone 6 Plus simulé, paysage : les 4 rayons, pose d'un habitat depuis la boutique (−100 💰), croisement complet jusqu'à la récolte, scène passée d'un appui.
- iPhone 6 Plus simulé, portrait : liste de la boutique, choix des parents, cadrage de la scène.
- iPad 10 simulé, paysage : menu du sanctuaire, achat d'une parcelle au double clic (−5 000 💰, une seule fois).
- Console propre (hors l'asset 203785492 connu).

**Pas testé**
- Vrai téléphone, manette, plusieurs joueurs en même temps.
- Appui sur l'invite d'interaction (« Open ») en simulation : elle n'apparaît pas sur les captures, même devant la couveuse, qui n'a pas changé. Les menus ont été ouverts avec E ou depuis le HUD.
- Affichage du menu quand la couveuse est pleine (la règle serveur, elle, est testée).
- Reconnexion réelle avec le DataStore en ligne pendant un croisement (testée en mémoire).
- Mesure des performances : seulement un comptage de pièces, environ 720 par île pour les deux bâtiments, soit 4 300 pour 6 îles. À mesurer sur un téléphone modeste.

**À surveiller** : le temps restant d'un croisement permet de deviner l'espèce, car presque chaque durée est unique. C'était déjà le cas avant.

## 2026-12-22 : fermes à aliments (Food Farm)
Demande de l'utilisateur : système complet de fermes à 3 paliers, 9 aliments, production, inventaire, nourrissage, interface, modèles, sécurité et tests (image de référence fournie). Règles détaillées : « Fermes à aliments » dans [ARCHITECTURE.md](ARCHITECTURE.md).

**Fait**
- **Configuration** : `Config.FarmTiers` (3 paliers) et `Config.Foods` (9 aliments), seul endroit où changer prix, temps, quantités et niveaux.
- **Serveur** : `FarmService` (planter, récolter, finir en 💎) et `InventoryService` (ajouter, retirer, payer en valeur). Anciennes actions `plant`, `harvest` de BuildingService et `skipCrop` de GemService retirées : un seul système.
- **Nourrissage** : `feed(dragon, aliment, quantité)`, jauge de croissance gardée entre deux repas, plafond au niveau 10. Bonus de 20 % quand l'aliment est du palier préféré du stade (bébé : Basic, juvénile : Advanced, adulte : Premium), pour que chaque palier reste utile.
- **Interface** (`FarmView`) : ferme, inventaire (clic sur le compteur 🍖), nourrissage. Icônes 3D, contenu verrouillé visible, animation des récoltes (`HarvestFx`).
- **Modèles** en pièces Roblox, sans import ni identifiant d'asset : 3 fermes (`FarmBuilder`), 9 aliments et leurs plants en 3 stades (`FoodBuilder`).
- **Migration v4 → v5** : 1 ancienne nourriture = 1 Ember Berry (les coûts de croissance sont ×10, la valeur d'une baie) ; culture en cours gardée ; anciennes fermes de niveau 2 et 3 ramenées au palier 1 avec remboursement intégral (300 ou 1 300 💰), annoncé à l'arrivée.
- **Petits écrans** : l'interface était à taille fixe, prévue pour PC. Sur téléphone, l'or, Battle et Quests sortaient de l'écran. HUD, fenêtre et messages s'adaptent maintenant (`fitScreen`) ; en paysage, le menu passe en haut à droite pour dégager le joystick.
- **Sauvegarde de test** : attribut `DH_TestSave` (Studio seulement), voir ARCHITECTURE.

**Écarts avec les chiffres du cahier des charges** (ils étaient à valider contre l'économie) :
- Sun Apples 85 💰 / 60 (au lieu de 100 / 40), Sweet Roots 120 / 65 (au lieu de 150 / 35) ;
- quantités des paliers 2 et 3 augmentées. Sinon, les aliments chers donnaient environ 4 fois moins de croissance par pièce d'or que les Ember Berries, et personne ne les aurait plantés.

**Testé**

19 tests automatiques, `tests/FarmTests.luau`, lancés en Play côté serveur : **19 réussis, 0 échec**.

| # | Test demandé | Résultat |
|---|---|---|
| 1 | Nouveau joueur : palier 1 | ✅ auto |
| 2 | Palier 2 au bon niveau | ✅ auto + clic en jeu |
| 3 | Palier 3 au bon niveau | ✅ auto + clic en jeu |
| 4 | 3 aliments par palier | ✅ auto + vu en jeu |
| 5 | Coûts retirés exactement | ✅ auto + vu en jeu |
| 6 | Minuteurs | ✅ auto + vu en jeu |
| 7 | Emplacements indépendants | ✅ auto + vu en jeu (2 et 3 en parallèle) |
| 8 | Production hors ligne | ✅ auto (heure simulée) ; cultures de la vraie sauvegarde prêtes après 6 jours |
| 9 | Récolte unique | ✅ auto |
| 10 | Inventaire gardé après reconnexion | ✅ auto + `Save` puis `Load` sur magasin en mémoire, données identiques |
| 11 | Le bon aliment est consommé | ✅ auto + clic en jeu (15 Dragon Roots) |
| 12 | Croissance du dragon exacte | ✅ auto + en jeu (niveau 4 → 7, animation d'évolution) |
| 13 | Requêtes invalides refusées | ✅ auto + 18 appels falsifiés depuis le client, tous refusés sans effet |
| 14 | Interface mobile utilisable | ✅ à la main : Galaxy A06 simulé, paysage et portrait, récolte au doigt |
| 15 | L'amélioration garde les productions | ✅ auto + vu en jeu |

- Migration essayée sur une copie de la vraie sauvegarde (21 dragons, 4 fermes de niveau 3) : 5 205 Ember Berries, +5 200 💰, cultures et dragons gardés.
- Boutique, Livre, Quêtes, Construire et Combat s'ouvrent ; croisement payé en aliments (500 de valeur) ; console propre (hors l'asset 203785492 connu).

**Incident pendant les tests** : un premier lancement a chargé la vraie sauvegarde au lieu de la copie prévue. Le serveur a été coupé avant tout enregistrement ; données relues ensuite, inchangées (version 4) : seul le verrou de session habituel a été ajouté. D'où `DH_TestSave`.

**Pas testé**
- Reconnexion réelle avec le DataStore en ligne pour les nouvelles données (testée en mémoire seulement).
- Plusieurs joueurs en même temps ; vrai téléphone ; manette.
- Combat complet et fiches du Livre avec l'Emberwing V4.

**À surveiller** : le niveau 20 demande environ 42 000 XP, la Dragon Food Farm est un objectif long. Une ferme de plus coûte 60 💰, mais chaque amélioration se paie par ferme.

## 2026-12-22 : travail de l'ancien PC récupéré
Studio contenait du code jamais enregistré dans Git (12 fichiers). Il a été recopié sur le disque et vérifié ligne à ligne avant les fermes :
- îles bonus Volcanic et Frozen, avec leur hauteur (`Config.Islands`, `Grid.HeightAt`) et +25 % d'or pour leur élément ;
- style d'œuf choisi par espèce, effets d'œufs V3 (`EggEffects`) ;
- fleurs et décor des terrains (`Flowers`, `BuildWildLand`), décor tournant hors des bâtiments ;
- chances de croisement triées.

**Manque encore** : `tools/studio/islands.luau` et les scripts `make_<nom>_egg_v3.py`, cités par ce code, sont absents du dépôt. Ils sont sans doute restés sur l'ancien PC. Le jeu n'en a pas besoin pour tourner.

## 2026-12-22 : Emberwing V4
Demande de l'utilisateur : améliorer l'Emberwing avec les nouveaux skills Blender (`.claude/skills`).
- `make_emberwing.py` retravaillé ; `dragon_common.py` ne change pas. La V3 reste dans `assets/models/Ember_Baby_V3.blend`.
- Ce qui change :
  - tête : museau plus court et plus haut, mâchoire épaisse et fermée, crocs visibles, pupilles et reflets plus grands ;
  - corps : cou et taille plus fins, écailles de magma de la gorge au ventre, crête dorsale en lames ;
  - pattes : coude, genou et jarret, trois orteils ;
  - ailes : plus grandes (envergure 2,5 au lieu de 2,0), membrane creusée entre les doigts, petites flammes au bout des doigts ;
  - armure : moins de plaques, mais plus grandes ;
  - flamme de queue à deux tons, cœur jaune visible de tous les côtés.
- 9 922 triangles, 51 pièces : les 49 de la V3, plus `WingL_Flame` et `WingR_Flame` (Neon, 255, 96, 18). Les 10 charnières et la palette de la V3 ne changent pas.
- **Testé dans Blender** : réimport du FBX (51 pièces, noms corrects, aucune face dégénérée), poses extrêmes de `DragonRig` simulées (ailes, pattes, tête, queue).
- Mise en place dans Studio : échelle 3 studs par unité, tournée de 180°, Model neuf (`GetScale()` = 1), couleurs et matériaux repris de la V3, charnières placées depuis le nouveau `Emberwing_rig.json`. La V3 est gardée dans `ServerStorage.DH_Backup.Emberwing_V3`.
- **Testé dans Studio** :
  - les 10 charnières sont dans leur pièce ; stades 1, 4 et 7 affichés en Edit ;
  - adulte niveau 10 : 17,3 studs d'envergure, comme Voltwing et Arcanis (17,6) ;
  - en Play, les 5 Emberwing de l'habitat Feu sont rendus et animés (ailes, tête, queue) ; un habitat plein est chargé visuellement, mais l'adulte ne déborde pas plus que les autres espèces ;
  - console propre (hors l'asset 203785492 connu).
- Pas testé : combat et fiches du Livre avec le nouveau modèle.

## 2026-12-16 : couveuse à niveaux et vente d'œufs
Demande de l'utilisateur :
- pouvoir vendre un œuf quand il n'y a pas de place, contre 50 % de son prix d'achat de base ;
- une couveuse à niveaux, de 1 à 5 nids, améliorée avec des gemmes ;
- un nouveau modèle inspiré de ses images : tour de pierre et nids qui s'ajoutent. Ces images viennent d'un jeu existant : on garde l'idée, avec un design à nous.

**Vente d'œufs**
- Action `sellEgg` (DragonService).
- `Config.EggSellValue` rapporte la moitié de `Config.EggBasePrice` : le prix en boutique, ou pour un hybride 2 × `sellBase` de sa rareté, soit autant que relâcher le dragon au niveau 1.
- Dans le menu de la couveuse, le bouton « Sell » (double clic) apparaît sur un œuf quand aucun habitat compatible n'a de place.
- Les messages « couveuse pleine » proposent de vendre un œuf ou d'ajouter un nid.

**Niveaux de couveuse**
- Niveau = 1 + `slots.eggs`, un nid par niveau, jusqu'à 5 (`Config.HatcheryMaxLevel`).
- Prix des nids en 💎 : 15 / 40 / 100 / 250 (`Config.SlotUpgrades.eggs`).
- Amélioration depuis le menu de la couveuse, ou depuis la boutique de gemmes.
- Les nouveaux joueurs commencent avec 1 nid.

**Migration v3 → v4**
- `slots.eggs += 2` : les anciens joueurs gardent leurs 3 à 5 places.

**Modèle de la couveuse** (`BuildingBuilder.BuildHatchery(level)`)
- Cour pavée ronde avec muret ouvert devant et lanternes.
- Tour en pierre claire à deux étages : porte en bois, fenêtres éclairées, escalier qui s'enroule, lierre, toit conique rouge et drapeau.
- Nids :
  - niveaux 1 et 2 : deux socles devant la tour ;
  - niveau 3 : un balcon au premier étage ;
  - niveaux 4 et 5 : deux balcons au second étage ;
  - le niveau 5 ajoute une couronne dorée, des étincelles et un drapeau doré.
- Le serveur (`PlotService`) retire l'ancien décor fixe, rend le socle invisible et construit la tour (niveau 1 sur les îles libres). Il la reconstruit quand le niveau change, et pose les œufs dans les nids.
- L'étiquette affiche « Hatchery Lv N » au-dessus du toit.
- Dans la place, l'ancien décor est remplacé par la tour de niveau 1 ; la copie est gardée dans `ServerStorage.DH_Backup.Hatchery_V1`.
- Creator Store regardé pour les nids : les modèles gratuits trouvés étaient trop lourds (209 pièces) ou trop simples. Les nids sont donc faits en pièces.

**Testé**
- Aperçu des 5 niveaux en Edit.
- En Play :
  - migration (le joueur de test passe au niveau 5) ;
  - tours de niveau 1 sur les îles libres ;
  - œufs dans les nids ;
  - vente d'un œuf Aquafin : +100 💰 ;
  - amélioration au maximum refusée ;
  - menu de la couveuse affiché, avec le niveau et les boutons « Sell » ;
  - console propre (hors l'asset 203785492 connu).
- Pas testé en réel : le passage d'un niveau au suivant (le joueur de test est déjà au maximum). La reconstruction utilise le même chemin que le premier rendu.

## 2026-12-16 : Emberwing V3
Demande de l'utilisateur, en deux cahiers des charges :
- 1re passe : plus proche de `idees/dragon_ember_model_colors.png`. Moins de violet, plaques volcaniques, magma plus visible, flamme de queue bien visible.
- 2e passe : une vraie tête de dragon. Museau et mâchoires, narines, petites dents, cornes épaisses courbées vers l'arrière (pas des oreilles), yeux en amande plus petits à pupille fendue, arcades sombres.

Résultat et mise en place :
- `make_emberwing.py` modifié. `dragon_common.py` : seulement des ajouts (`lp_vein`, `lp_surface_walk`, `lp_crack_walk`, `lp_shard`, `lp_rim_arc`, `lp_box`, `lp_almond_eye`). Le projet Blender est enregistré dans `assets/models/Ember_Baby_V3.blend` (copie identique : `Emberwing.blend`).
- Environ 9 600 triangles, 49 pièces. Nouvelles matières : `Belly` (poitrail), `Tooth` ; nouvelles pièces `WingL_Plates` / `WingR_Plates` (os des ailes). Les 10 charnières ne changent pas.
- **`Skin` et `Plates` sont inversés par rapport à la V2** : `Skin` est maintenant le cramoisi et `Plates` la roche sombre.
- Palette dans Studio :

| Matière | RGB | Matériau |
|---|---|---|
| Skin | 150, 26, 30 | SmoothPlastic |
| Plates | 44, 38, 38 | SmoothPlastic |
| Horn | 24, 19, 19 | SmoothPlastic |
| Belly | 235, 120, 32 | SmoothPlastic |
| Tooth | 232, 214, 186 | SmoothPlastic |
| Membrane | 105, 20, 24 | SmoothPlastic |
| Eye | 255, 165, 30 | SmoothPlastic |
| Pupil | 14, 10, 10 | SmoothPlastic |
| Glow | 255, 128, 24 | Neon |
| Flame | 255, 96, 18 | Neon |
| FlameCore | 255, 214, 90 | Neon |
| Shine | 255, 255, 255 | Neon |

- Mise en place dans Studio : même méthode que la V2. Les charnières sont placées par `WorldPosition` = centre de `Body_Skin` + (dx, dz, -dy) × 3, d'après le nouveau `Emberwing_rig.json`. La V2 est gardée dans `ServerStorage.DH_Backup.Emberwing_V2`.
- **Testé** :
  - en Edit, chaque charnière est dans sa pièce, et l'aperçu des stades 1, 4 et 7 donne des tailles d'environ 5,1 / 8,1 / 12,5 studs ;
  - en Play, les 4 Emberwing de l'habitat Feu sont rendus et animés ;
  - console propre (hors l'asset 203785492 connu).

## 2026-12-16 : décor qui tourne dans les habitats
- `BuildingBuilder` : nouvelle fonction `spinner` qui crée un sous-modèle tagué `DH_Spin`.
  - Son pivot est une petite pièce invisible `SpinCore`.
  - Ses attributs `SpinAxis` et `SpinSpeed` donnent l'axe et la vitesse.
  - Groupes créés : les ailes du moulin (Vent), les 3 moulinets (Vent, niveau 2 et plus) et les cubes autour du cristal (Arcane).
- Nouveau module client `DecorSpin` :
  - il fait tourner ces groupes autour de leur position de repos, gardée par rapport au bâtiment, pour qu'ils suivent aussi le fantôme du mode placement ;
  - au-delà de 250 studs de la caméra, rien ne tourne.
- **Testé en Play** :
  - les 5 groupes de l'île de test tournent sans que leur centre bouge ;
  - un habitat Vent déplacé puis tourné garde ses ailes au bon endroit ;
  - console propre (hors l'asset 203785492 connu).

## 2026-12-16 : îles agrandies
Demande de l'utilisateur : plus de place sur les îles.
- Dans la place (pas dans Rojo), par un script lancé via MCP :
  - les 6 îles passent de 156 à 220 studs de diamètre et s'éloignent du hub (centre à 300 studs au lieu de 240) ;
  - les dessous rocheux sont agrandis dans les mêmes proportions ;
  - les ponts passent de 112 à 140 studs ;
  - écloserie, sanctuaire, boutique, entrée et arbres du bord sont repoussés vers l'extérieur.
  - L'ancien monde est gardé dans `ServerStorage.DH_Backup.World_V1`.
- `Config.Zones` : chaque zone contient l'ancienne, donc les bâtiments existants restent valides.
  - Centre : 20 × 14 cases, au lieu de 20 × 12.
  - Prairie : 20 × 12, au lieu de 20 × 6.
  - Côtes : 12 × 18 chacune, au lieu de 6 × 14.
  - Au total : 1 040 cases au lieu de 528.
- **Testé** :
  - aucun décor ne chevauche les zones, et tous les coins des zones sont à au moins 6 studs du bord ;
  - `Grid.CanPlace` accepte les derniers emplacements de chaque zone et refuse le suivant ;
  - en Play, l'île de test s'affiche avec ses bâtiments ; console propre (hors l'asset 203785492 connu).

## 2026-12-16 : Emberwing V2
Demande de l'utilisateur : refaire le modèle de l'Emberwing d'après l'image de `idees/` (un dragon de feu d'un artiste ArtStation, voir `idees/info.txt`). On reprend le style général (petit dragon trapu, facettes, plaques rouges, fissures de lave), sans copier le modèle.
- `tools/blender/make_emberwing.py` réécrit ; `dragon_common.py` reçoit des fonctions `lp_*` en option (formes à facettes), les autres dragons n'en dépendent pas.
- Résultat : environ 8 300 triangles et 45 pièces (les 43 noms de la V1, plus `Tail1_Plates` et `Tail1_Glow`). Les 10 charnières sont les mêmes, donc `DragonRig` fonctionne sans changement.
- Couleurs dans Studio : peau anthracite, plaques rouges, membranes rouge sombre, yeux ambre ; en Neon : fissures, flamme de la queue et reflets.
- Mise en place dans Studio : échelle 3 studs par unité, tourné de 180°, `PrimaryPart` = `Body_Skin`, pivot neutre, charnières `Hinge_*` calculées depuis `Emberwing_rig.json`.
  - **Piège** : après un `ScaleTo(0.03)`, le modèle garde ce facteur d'échelle, et `DragonBuilder` multiplie alors toutes les tailles par 33. Il faut déplacer les pièces dans un Model neuf pour que `GetScale()` revienne à 1.
- La V1 est gardée dans `ServerStorage.DH_Backup.Emberwing_V1`.
- **Testé** : aperçu des stades 1, 4 et 7 en Edit (tailles d'environ 4,5 / 7,8 / 12,5 studs, un peu plus petit que la V1). En Play, les Emberwing de l'habitat Feu sont rendus et animés (ailes, tête, queue) ; console propre (hors l'asset 203785492 connu).
- À faire plus tard : passer les autres dragons dans le même style pour que l'ensemble reste cohérent.

## 2026-12-16 : nouveaux habitats
Demande de l'utilisateur : refaire les habitats en s'inspirant des images de `idees/` (habitats.jpg, habitats2.jpg). On en reprend l'idée générale (petit décor rond, une grande pièce maîtresse par élément), avec des compositions propres au jeu.
- `BuildingBuilder` : chaque habitat est une petite île ronde et épaisse (terre, sol dans la matière de l'élément, bord décoré), grand décor au fond, dragons au centre. Construit en pièces dans le code : rien à importer.
  - Feu : volcan avec cratère et coulées de lave, bassin de lave, orgues de basalte, fissures lumineuses.
  - Eau : bassin entouré de galets, falaise moussue et cascade ; nénuphars et roseaux, puis coraux et écume.
  - Nature : grand arbre, buissons, souche ; fleurs et champignons, puis second arbre et lucioles.
  - Terre : mesas à strates de grès ; cristaux d'ambre, puis rocher en équilibre et poussière.
  - Électrique : deux grandes bobines, générateur, batteries, pistes lumineuses, rambarde jaune et noire ; paratonnerre, puis arc électrique et étincelles.
  - Glace : neige, mare gelée, bouquet de cristaux lumineux, éclats de glace au bord ; sapins enneigés, puis chute de neige.
  - Vent : moulin à vent, tourbillon de pierre, bord en nuages ; moulinets, puis îlots flottants et souffle.
  - Lumière : colonnes de marbre en arc, soleil doré au sol ; chapiteaux dorés, puis auréole et éclats de lumière.
  - Ombre : croissant de lune sur un socle d'obsidienne, aiguilles, failles violettes ; orbes sombres, puis volutes.
  - Arcane : cercle de runes, cristal flottant entouré de cubes, piliers à cristaux ; second cercle et obélisques, puis étincelles.
  - Niveau 2 : décors en plus et bordure de la couleur de l'élément ; niveau 3 : pièce maîtresse agrandie, bordure lumineuse, particules.
  - Un tirage fixe par élément : le serveur et l'aperçu de placement montrent le même habitat. 50 à 80 pièces par habitat, une seule lumière.
  - Le socle (`Base`) est maintenant invisible : il sert de pivot et porte les invites, comme avant. Les places des dragons montent de 0,7 (sol plus haut).
- Placement : le fantôme n'émet ni particules ni lumière.
- **Testé** : aperçu des 10 éléments × 3 niveaux généré en Edit (puis supprimé) ; en Play, l'île de test avec ses 10 habitats et leurs dragons, invite « Manage » ✅ ; console propre (hors l'asset 203785492 connu).

## 2026-12-16 : phase 6, quêtes, succès et gemmes
Choix de l'utilisateur : quêtes du jour + succès ; gemmes dépensées pour finir les minuteurs, un œuf exclusif, des échanges or / nourriture et des places en plus ; pas de Robux pour l'instant ; nouvelles îles plus tard.
- **Données** : `gems`, `stats`, `quests`, `achievements`, `slots` (remplis et nettoyés par `Sanitize`, pas de changement de version).
- **Serveur** :
  - `QuestService` : 3 quêtes tirées chaque jour (minuit UTC), compteurs (`Track`) appelés par les actions, notification quand une quête est finie ; `claimQuest` (💎 + 💰 selon le niveau), `claimDailyBonus` (+20 💎), `claimAchievement` (15 / 30 / 60 / 100 💎 par palier).
  - `GemService` : `skipEgg`, `skipBreed`, `skipCrop` (1 💎 / 30 s), `buyGemEgg` (Œuf mystique, 120 💎), `buyPack` (montant × niveau), `buySlot` (éclosoir 4 puis 5 nids, équipe de 4).
  - Montée de niveau : +100 💰 × niveau, +10 💎, et la liste de ce qui se débloque.
  - Éclosoir : les nids 4 et 5 apparaissent quand on achète les places.
  - `DH_Debug` « grant » accepte un 4e montant : les gemmes.
- **Client** :
  - HUD : compteur 💎 (un clic ouvre l'onglet Gems de la boutique), bouton 📜 Quests avec pastille rouge du nombre de récompenses à réclamer.
  - Vue Quêtes : 3 quêtes avec barre de progression et CLAIM, bonus du jour, compte à rebours avant les prochaines ; succès avec étoiles des paliers, ceux à réclamer en premier (tuile cerclée de vert).
  - Boutique à onglets « 🥚 Eggs » / « 💎 Gems » : carte vedette de l'Œuf mystique (chances en pastilles), échanges, places en plus.
  - Bouton « 💎 N » sur les œufs, le croisement et les cultures en cours ; le prix baisse avec le temps restant.
- **Testé en Play** : vue Quêtes, 5 paliers de succès réclamés ✅ ; onglet Gems par le compteur, Œuf mystique acheté (Magmor), « Hatchery full » ✅ ; skip d'un œuf (3 💎), d'une culture (20 💎) puis récolte, d'un croisement ✅ ; montée au niveau 15 en nourrissant (« ⭐ Level 15! +1500 💰 +10 💎 ») ✅ ; places : 5 nids visibles, maximum refusé, manque de gemmes refusé, équipe de 4 cartes dans le menu Battle ✅ ; quêtes « Buy 2 eggs », « Plant 3 crops », « Win 2 battles » terminées (notification), réclamées, bonus du jour réclamé une seule fois ✅ ; échanges ✅ ; gemmes gardées après un redémarrage ✅ ; console propre (hors l'asset 203785492 connu).
- **Save de test** : niveau 15, 287 💎, éclosoir 5/5 (achats de test), équipe de 4, un croisement prêt à récupérer.

## 2026-12-16 : phase 5, combat contre l'ordinateur
Choix de l'utilisateur : PvE d'abord ; le joueur choisit ses coups (avec un bouton Auto) ; arène plein écran comme l'éclosion ; récompenses en or et XP joueur seulement.
- **Moteur** `src/shared/Battle.luau` : Strike + une capacité par élément (`Config.ElementSkills`), efficacité multipliée sur les éléments de la cible, dégâts selon attaque/défense, le plus rapide d'abord, remplacement des K.O., 30 tours au plus. L'ennemi joue le coup le plus fort (même fonction que le mode Auto).
- **Serveur** `BattleService` : `setTeam`, `startBattle`, `battleMove` (0,6 s minimum), `forfeitBattle`. Main renvoie maintenant un `payload` dans `data` ; les tours n'envoient pas `State` (seule la victoire récompensée le fait). `Sanitize` nettoie `team` et `campaign` ; relâcher un dragon le retire de l'équipe.
- **Client** : bouton ⚔️ Battle ; menu équipe (ordre, retrait, ajout, « Strongest ») et campagne (combats gagnés ✅, récompense ou délai restant, prochain combat verrouillé) ; `Arena.luau` : plateforme, dragons animés (`DragonRig` marche dans un `WorldModel`), élan, boule d'énergie de l'élément, flash rouge, dégâts et efficacité, K.O., entrée du suivant, cartes de PV, coups avec dégâts estimés (▲ / ▼) et recharge, Auto, abandon confirmé, écran de victoire ou défaite (jingle).
- **Testé en Play** : les 20 combats simulés côté serveur avec l'équipe automatique de la save de test (Voltwing 10, Arcanis 7, Skydancer 7) : 15 victoires (le 14e en 30 tours tout juste), défaites à partir du 16e ; coups invalides, doublons, équipe de 4, combat inconnu refusés ✅. Arène : combat 1 gagné en mode Auto, +90 💰 +35 XP ✅ ; combat 2 lancé depuis le menu, abandonné, le serveur n'a plus le combat (`gone`) ✅ ; `setTeam` puis retour à l'automatique ✅ ; console propre (hors l'asset 203785492 connu) ✅. Save de test : combat 1 gagné.
- **Note test** : une capture d'écran MCP semble cliquer au centre de l'écran (elle a validé « Continue »).
- **Sons du combat** (polish) : vrais sons d'impact, tous sous licence Roblox (ProSoundEffects / APM), trouvés avec `AssetService:SearchAudio` en ne gardant que l'artiste « Pro Sound Effects » ou la mention « Courtesy of APM Music » :
  - élan du Strike : Wood Whoosh Slicing Air Quick Swings 1 (9120972444) ;
  - souffle d'une capacité : Flame Licks 8 (9114463219) ;
  - coup : Punch Kit Beefy Hit 2, 3 et 4 (9117969687, 9117969717, 9117969878), une variante au hasard, hauteur ±8 % ;
  - impact d'une capacité : le coup + Mortar Explosion 3 (9116973611) ;
  - « Super effective! » : Magic Glows Soft Clusters Of Chiming Hits 1 (9116394545) ;
  - K.O. : Body Falls 4 (9113479620) ; défaite : Loser Sting 1 (APM, 1839846554) ; victoire : le jingle de l'éclosion.
  - Testé en Play : les 9 sons se chargent ; combat perdu exprès (un Emberwing niveau 1 contre le combat 2) : souffle → coup + explosion (+ cristallin si super efficace), élan → coup, K.O., jingle de défaite, dans l'ordre ✅. Corrigé au passage : la défaite « Out of time! » lisait le nombre de tours avant le dernier tour.
- **Interface de l'arène** (polish, d'après `idees/UI 2.png` et `UI3.png`, style « boutique de simulateur ») :
  - nouvelles briques dans `UI.luau` : palette `UI.D` (fenêtres bleu nuit, en-tête violet, or, vert pomme), `gradient`, `stripes` (rayures diagonales), `rays` (rayons de soleil), `pill` (pastille sombre), `badge` (dégradé, `UI.RAINBOW`), `bigButton` (gros bouton vert à reflet) ;
  - fond : ciel en dégradé, grands rayons qui tournent lentement, nuages qui défilent ; mise en page à l'échelle de l'écran (hauteur de référence 820 px) ;
  - en-tête violet à rayures avec le nom du combat (doré pour un boss), badge « BATTLE N » ou « 👑 BOSS BATTLE N » arc-en-ciel, pastille « Turn x / 30 » ;
  - fenêtres d'équipe bleu nuit : pastille de titre, tuiles avec pastille d'élément en dégradé, « Lv N », barre de PV vert → jaune → rouge en dégradé ; dragon actif cerclé d'or, dragon K.O. voilé avec 💀 ;
  - scène 3D : île flottante (herbe, bord de terre, dessous rocheux), rochers et cristaux néon de la couleur de l'élément du boss, socles de pierre avec un anneau lumineux de la couleur du dragon posé dessus (pulse doucement) ; « VS » au début du combat ;
  - coups en cartes de boutique (dégradé de l'élément, rayures, icône dans un cercle clair, pastille « ≈N dmg », badge « SUPER EFFECTIVE » ou « WEAK », voile « ⏳ N » en recharge) ; carte Auto (verte quand active) ; gros bouton rouge 🏃 RUN à confirmer (« SURE? ») ;
  - dégâts en gros chiffres (dorés si super efficace) avec badge d'efficacité ;
  - fin : fenêtre à en-tête violet (victoire) ou rouge (défaite), carte vedette à rayons tournants avec le dragon, « VICTORY! » doré, tuiles 💰 / ⭐ (ou ⏳ délai), badge « FIRST WIN! », conseil en cas de défaite, gros bouton CONTINUE.
  - Testé en Play : combat 1 gagné en Auto (rematch, puis récompense en attente), combat 2 perdu exprès avec un Emberwing niveau 1, fermeture par CONTINUE et retour au menu ✅ ; console propre. Corrigé pendant le test : un `UIGradient` posé sur un `CanvasGroup` teinte tout son contenu (rayons invisibles, titre orangé) ; le dégradé est passé sur un fond à part.
  - **Note test MCP** : les clics se font aux coordonnées `AbsolutePosition` ; la capture d'écran inclut la barre du haut (environ 58 px plus bas) et est réduite d'environ 1,69×.
- **Menu Battle** (polish, même style) :
  - `openView(title, color, view, dark)` : avec `dark`, la fenêtre passe en bleu nuit et l'en-tête en dégradé. Les autres menus gardent leur style clair.
  - **Next Battle** : carte vedette du prochain combat (rayons qui tournent, dragon le plus fort en grand, badge « BATTLE N » ou « 👑 BOSS N », nom doré, pastilles des adversaires, récompense, gros bouton vert « ⚔️ FIGHT! » avec badge arc-en-ciel « NEW! »), puis le nombre de combats encore verrouillés. Quand la campagne est finie, un message 🏆 la remplace.
  - **Your Team** : 3 cartes à rayures dans la couleur de l'élément (numéro d'entrée, dragon sur cercle clair, nom, « Lv N », stats, boutons ◀ et ✖), places libres cliquables (« + Empty slot » ouvre l'ajout), gros boutons « ✏️ Change Team » / « ✅ Done » et « ⭐ Strongest ».
  - **Add a Dragon** et **Completed** (du plus récent au plus ancien) : tuiles sombres avec pastille d'élément, récompense prête ou délai, boutons ADD / REPLAY.
  - Testé en Play : affichage, mode édition, retrait d'un dragon (place libre + « Strongest »), retour à l'équipe automatique, FIGHT! depuis la carte vedette puis abandon et retour au menu, boutique toujours en style clair ✅ ; console propre. Corrigé pendant le test : un `UIGradient` posé sur le parent d'un `ViewportFrame` masque le dragon ; le dégradé est passé sur un fond à part.
- **Tous les menus dans le même style** (polish) :
  - la fenêtre commune est toujours bleu nuit, avec un en-tête à rayures en dégradé de la couleur du menu et un X rouge en dégradé ; `openView` n'a plus d'option `dark` ;
  - `UI.makeButton` : dégradé de la couleur, contour sombre, reflet en haut (donc tous les boutons du jeu, y compris « Awesome! » de l'éclosion et la barre de placement) ;
  - `addRow` : tuile sombre, pastille ronde en dégradé avec le modèle ou l'icône (`iconBadge`), titre contouré ; sélection = tuile plus claire cerclée d'or ;
  - textes clairs (`TEXT`, `MUTED`) ; titres de section en pastille (`sectionTitle`) : « Dragons 4/5 », « Eggs 2/3 », « Building · Lv x/y », « 📜 Recent Breedings » ;
  - fiche d'un dragon : grand aperçu en carte vedette à rayons tournants ; champ du surnom sombre ;
  - Livre : barre de progression violette avec pourcentage, cartes à rayures dans la couleur de l'espèce (rareté en pastille), espèces inconnues en tuile sombre ; page d'une espèce : 3 cartes à rayures avec le stade en pastille ;
  - HUD : boutons de menu à rayures en dégradé, icônes de monnaie en dégradé ; barre de placement bleu nuit.
  - Testé en Play : Shop, My Dragons, fiche d'un dragon, Dragon Book et page d'une espèce, Build, habitat (touche F), Breeding (touche E, sélection cerclée d'or puis retirée), barre de placement ouverte puis annulée (Q) ✅ ; console propre.

## 2026-12-16 : phases 3 et 4 terminées
- **Phase 3 close :** les 17 espèces ont leur modèle Blender animé (ailes, tête, pattes, queue, orbite d'Arcanis). Marche et attaque viendront avec le combat.
- **Sons d'éclosion et d'évolution** (`src/client/Sfx.luau`, API Audio : AudioPlayer → Wire → AudioDeviceOutput) :
  - craquement à chaque rafale de secousses, de plus en plus aigu (« Crack Egg Crunchy 11 », ProSoundEffects) ;
  - scintillement à l'ouverture de l'œuf et au changement de stade (« Pixie Dust Twinkles 2 », ProSoundEffects) ;
  - jingle à l'apparition du dragon (« Spinning Around (b) », APM Music, 5,4 s) ;
  - sons gratuits des partenaires sous licence Roblox ; les envois de particuliers, souvent copiés d'autres jeux, sont écartés.
- **Historique des croisements :** les parents sont gardés dans `breeding` (`a`, `b`, visibles par le client, le résultat reste caché) ; à la récolte, une entrée `{ a, b, result, at, new }` s'ajoute à `breedHistory` (10 au plus, `Config.BreedHistoryMax`). Le sanctuaire affiche « 📜 Recent breedings » et les parents de l'œuf en cours.
- Message de récolte : « It's an Emberwing egg » (article corrigé).
- **Testé en Play :** les 3 sons se chargent (1,0 s, 4,6 s, 5,4 s) et partent aux bons moments de l'animation ; croisement Emberwing × Emberwing (le client ne voit pas l'espèce), récolte, historique affiché dans le sanctuaire ✅. Save de test : un œuf d'Emberwing de plus dans la couveuse (2/3) ; l'habitat Feu est plein.

## 2026-12-15 (soir) : îles flottantes, relecture du code, croisement payant
- **Îles flottantes** (dans la place, sauvegardée par l'utilisateur) :
  - l'océan et le sable du terrain sont supprimés, ainsi que les plages `Sand` des îles ;
  - `Workspace.DragonHaven.Undersides` : un dessous rocheux `FloatingIsland` sous chacune des 6 îles et sous le hub (roche, terre, racines, cristaux d'une couleur par île) ;
  - le gabarit `FloatingIsland` est rangé dans `ServerStorage` ;
  - `Workspace.DragonHaven.CloudSea` : mer de nuages vers Y = -230 ; Lighting et Atmosphere éclaircis ;
  - le serveur ramène sur son île un joueur qui tombe sous Y = -60.
- **Relecture du code** (agent relecteur-luau) : aucun problème critique. Les 7 problèmes importants sont corrigés sur la branche `fix/relecture-luau` :
  - XP de construction donnée seulement au-delà du record de bâtiments (`maxBuildings`) : fin de la boucle construire/vendre une ferme ;
  - sauvegarde de départ réessayée 4 fois ;
  - sauvegarde illisible : le joueur joue sans enregistrement au lieu de rester bloqué ;
  - `Sanitize` complété (types, nombres, cultures inconnues, `nextId`, œufs limités à la couveuse) ;
  - verrou de session libéré si le joueur part pendant le chargement ;
  - surnoms filtrés en parallèle, gardés mais masqués si le filtre est en panne ;
  - **le croisement coûte 50 🍖** (`Config.BreedFoodCost`), affiché sur le bouton.
- **Tests en Play** sur la vraie sauvegarde : chargement sans erreur, `maxBuildings` initialisé à 14 ✅ ; ferme construite (+10 XP), vendue, reconstruite (+0 XP) ✅ ; croisement Thornback × Thornback : nourriture 3 555 → 3 505 ✅ ; « Pebble » conservé ✅ ; console sans erreur de script ✅.
- **Save de test :** un croisement Thornback × Thornback est en cours.
- **Points mineurs de la relecture** (2026-12-16, branche `phase3/dragons-blender`) : 16 sur 18 corrigés.
  - Serveur : `sync` soumis à l'anti-spam ; l'état n'est renvoyé que si l'action réussit ; renommage limité à 200 octets bruts, délai rendu si le filtre est en panne ; message de vente d'habitat corrigé (« Release the dragons… ») ; espèce du croisement jamais envoyée au client ; retour rapide sur le même serveur (île libérée tout de suite, chargement qui attend la sauvegarde de départ).
  - Œufs : identifiant stable `id` (`data.nextEggId`, ajouté par `Sanitize` aux anciennes sauvegardes) ; `placeEgg` prend cet identifiant au lieu de la position dans la liste.
  - `Sanitize` : dragon dans un habitat incompatible ou trop plein relogé ; l'or de l'habitat d'accueil est figé avant (pas de production rétroactive).
  - Performance : les panneaux d'île ne reçoivent plus que des attributs, le texte et les comptes à rebours sont calculés par le client (`src/client/IslandLabels.luau`) ; un changement de dragon ne reconstruit que ce dragon (`PlotService.RenderDragons`) ; les menus réutilisent leurs modèles 3D quand ils se redessinent ; `DragonRig.Pose` réutilise ses tables ; œufs non animés au-delà de 250 studs ; `PreRender` partout.
  - Style : panneaux d'île en FredokaOne avec contour `UIStroke` ; confirmation de vente d'une ferme plantée : « crop lost? ».
  - **Non corrigés, volontairement :** `SpecialMesh` du prototype gardé (une `Ball` Roblox est toujours une sphère parfaite, les ellipsoïdes seraient déformés) ; DataStore séparé en Studio laissé à décider (la sauvegarde de test ne serait plus visible en Studio).
  - Testé en Play : 16 panneaux corrects, or qui monte côté client ; `sync` ×2 → ok puis refus ; œuf acheté avec id 2, `placeEgg(999)` refusé, `placeEgg(2)` éclot sans reconstruire l'habitat ; nourrissage : seul le dragon nourri est reconstruit ; action refusée : aucun état renvoyé ; Livre redessiné en réutilisant ses 17 modèles ; console propre ✅. Save de test : un Emberwing de plus (niveau 2), +4 000 💰 collectés.
- **Premiers dragons Blender en jeu : Emberwing et Aquafin** (branche `phase3/dragons-blender`) :
  - l'Aquafin est modélisé (`tools/blender/make_aquafin.py`) : 36 pièces, nageoires à la place des ailes (groupes WingL/WingR), pas de pattes arrière ni de flamme ;
  - les deux modèles sont rangés dans `ReplicatedStorage.DragonHavenAssets.Dragons` (place sauvegardée par l'utilisateur) : retournés vers -Z, 3 studs par unité Blender (environ 10 studs de long, comme le prototype), colorés, articulations `Hinge_<Groupe>` placées d'après `<espèce>_rig.json` (repère Roblox = (x, z, -y) par rapport au centre de Body_Skin) ;
  - testé en Play : les 3 stades dans leurs habitats, ailes et nageoires animées et attachées, console propre ✅ ;
  - finition gardée à environ 20 000 triangles par dragon (choix de l'utilisateur) ;
  - pour les 8 espèces suivantes : même pipeline (script Blender, import FBX par l'utilisateur, mise en place automatique dans Studio).
- **Les 10 espèces de base ont leur modèle Blender** (2026-12-16) : Thornback, Stonehorn (sans ailes), Voltwing, Frostbite, Skydancer (serpent), Solarius (halo), Nightfang et Arcanis (runes et cristaux flottants dans `Body_Rune` / `Body_Orbit`, articulation `Orbit` : ils tournent autour du corps en vol, un tour en 7 s environ, via `DragonRig`).
  - Mis en place dans `DragonHavenAssets.Dragons` avec la même méthode ; testé en Play : tous les dragons de la sauvegarde de test utilisent les modèles Blender, aucun prototype, console propre ✅.
  - Le Skydancer adulte était le plus large (environ 20 studs d'envergure) : ses ailes sont réduites (`WING_SPAN` dans `DragonBuilder`, ×0,75), il fait 15,5 studs au niveau 7.
  - Images d'aperçu Emberwing et Aquafin corrigées (yeux décalés : `rotation_mode = "XYZ"` ajouté avant la pose des rendus ; FBX inchangés).
- **Les 7 hybrides ont leur modèle Blender** (2026-12-16) : Vaporis, Magmor, Cinderbloom, Mirescale, Lilyfin, Mossboulder et Prismora (ailes en vitrail de gemmes, sans `WingX_Skin`, articulation `TailTip` en plus). **Les 17 espèces du jeu sont modélisées.**
  - Mis en place dans `DragonHavenAssets.Dragons` avec la même méthode ; aperçus aux niveaux 1 et 7 vérifiés (orientation, couleurs, croissance). Testé en Play (les 7 hybrides aux niveaux 1 et 7, posés à part sans toucher à la sauvegarde) : tête, pattes, ailes et queue animées chez tous, membres attachés, console sans erreur de script ✅.
  - La Prismora adulte faisait aussi environ 20 studs : ailes ×0,75 via `WING_SPAN`, 15,9 studs au niveau 7 (Voltwing et Arcanis : 16,4). Vérifié en Play : ailes animées et attachées, console propre ✅.
- **À vérifier :** `Hub.Part` (4×1×2) flotte sous le premier pont, sans utilité apparente ; message console `rbxassetid://203785492` (asset de mauvais type), qui ne vient pas du code.

## 2026-12-15 : phase 3, première partie (anglais, 10 éléments, livre, stades)
Décisions de l'utilisateur, prises au lancement de la phase 3 :
- tout le jeu passe en anglais ;
- les dragons seront modélisés dans Blender en pièces séparées et animés en code, sans squelette ;
- les hybrides sont conservés.

- **Langue :** tous les textes affichés au joueur sont en anglais :
  - menus, toasts et messages du serveur ;
  - panneaux et prompts des îles ;
  - le leaderstat `Niveau` devient `Level` ;
  - les 18 textes posés dans la place : « Egg Shop » et « Free Island ».

  Les commentaires du code restent en français.
- **`Config` :**
  - **10 éléments** (Fire, Water, Nature, Earth, Electric, Ice, Wind, Light, Shadow, Arcane). Chacun a :
    - un emoji et ses couleurs ;
    - un prix d'habitat ;
    - un niveau joueur requis : 1 pour les 4 premiers, puis 4, 5, 7, 9, 11 et 13 ;
    - son œuf 3D ;
    - une liste `strong` pour la table d'efficacité : `Config.Effectiveness(attaquant, cible)` renvoie ×1,5, ×0,67 ou ×1, pour le combat de la phase 5.
  - **6 raretés** (Common → Mythic), avec poids de croisement, valeur de vente et multiplicateur de stats. Aucune espèce n'est Mythic pour l'instant.
  - **10 espèces de base :**
    - Emberwing, Aquafin, Thornback, Stonehorn ;
    - Voltwing, Frostbite, Skydancer (Uncommon) ;
    - Solarius, Nightfang (Rare) ;
    - Arcanis (Epic).
    
    Chacune a son prix d'œuf, son temps d'éclosion, ses stats de base et sa description.
  - **7 hybrides conservés et renommés :** Vaporis, Magmor, Cinderbloom, Mirescale, Lilyfin, Mossboulder et Prismora (Legendary).
  - **Stades de croissance** dans `Config.Stages` : Baby (Lv 1), Juvenile (Lv 4), Adult (Lv 7). Chacun a son échelle et son bonus de stats. Ajouter un stade = ajouter une ligne.
  - **`Config.DragonStats`** calcule les stats : base × rareté × stade × niveau.
- **Sauvegarde v3 :**
  - migration v2 → v3 : espèces et éléments renommés, livre rempli avec les dragons possédés ;
  - nouveaux champs des dragons : `nickname`, `source` et `born` ;
  - `book` : pour chaque espèce, la date de découverte, l'origine et le nombre d'éclosions.
- **Serveur :**
  - **Œufs et habitats** verrouillés par niveau joueur.
  - **Livre des dragons** rempli à chaque éclosion, avec le message « New species in your Dragon Book 📖 ».
  - **Message d'évolution** quand un dragon change de stade.
  - **Surnoms :** action `renameDragon`.
    - Le texte est filtré par `TextService` puis `GetNonChatStringForBroadcastAsync`.
    - Un renommage par minute, 20 caractères au maximum.
    - Les surnoms sont filtrés à nouveau à chaque arrivée du joueur.
    - Le surnom s'affiche au-dessus du dragon sur l'île.
- **Client :**
  - **Bouton 📖 Book :**
    - progression X/17 ;
    - cartes des espèces découvertes, silhouettes noires avec un indice (« Egg shop · Lv 7 », « Breeding ») pour les autres ;
    - fiche par espèce : les 3 stades côte à côte, description, stats de base, découverte.
  - **Fiche d'un dragon** (bouton Info) :
    - grand aperçu ;
    - stade et prochain palier ;
    - stats, description, date et origine ;
    - boutons Feed et Release, champ Rename.
  - **Animation d'évolution** (`Hatch.Evolve`) : l'ancien stade tourne et clignote, flash, puis le nouveau stade avec rayons, confettis et « X grew into a Juvenile! ». Le panneau se ferme pendant l'animation, puis la fiche revient.
  - **Boutique et Construire :** les 10 éléments sont affichés ; ceux qui sont verrouillés montrent « ⭐ Lv X ».
- **Modèles (prototype en pièces, en attendant Blender) :**
  - les stades changent les proportions : un bébé a une tête plus grosse, des ailes, des cornes et une queue plus petites ;
  - les 6 nouveaux habitats ont chacun leur décor :
    - Electric : pylônes et éclairs ;
    - Ice : glace et cristaux ;
    - Wind : éoliennes ;
    - Light : colonnes et soleil ;
    - Shadow : flèches de pierre et brume violette ;
    - Arcane : cercle et cristaux.
- **Tests en Play** sur la vraie sauvegarde, par les vrais boutons et le vrai remote :
  - migration v2 → v3 : 11 dragons conservés et renommés, 4 habitats traduits, œuf traduit, livre à 4 espèces ✅ ;
  - livre : 4/17, cartes et silhouettes, fiche Emberwing avec les 3 stades ✅ ;
  - fiche de Stonehorn : renommé « Pebble » en tapant au clavier. Texte filtré, enregistré, affiché au-dessus du dragon dans le monde, et toujours là après redémarrage ✅ ;
  - protections ✅ :
    - nouveau renommage refusé (« Wait 53s ») ;
    - nom de 30 caractères refusé ;
    - Arcanis refusé (« Reach level 13 ») ;
    - Voltwing accepté au niveau 12 ;
  - évolution ✅ :
    - Stonehorn passe niveau 4 et devient Juvenile ;
    - Emberwing passe de 5 à 7 et devient Adult : animation, toast, puis la fiche revient au niveau 7 ;
  - habitat Electric construit par le remote, avec son décor ✅. Les 5 autres décors ont été vérifiés visuellement en Edit ✅ ;
  - Voltwing éclos dans l'habitat Electric : « New species in your Dragon Book 📖 », livre à 5 espèces ✅ ;
  - console : aucune nouvelle erreur ✅.
- **Corrigé pendant les tests :**
  - le panneau masquait l'animation d'évolution ;
  - « a Adult » devient « an Adult » ;
  - les pièces tournées des décors perdaient leur rotation.
- **Reste à faire pour la phase 3 :**
  - les modèles Blender des 10 espèces : silhouette propre à chacune, pièces séparées ;
  - les animations par pièce (ailes, queue, tête).

  Pour l'instant, toutes les espèces partagent encore la silhouette prototype : seule la couleur change.
- **Save de test :**
  - environ 20 000 pièces d'or et 1 600 de nourriture, ajoutées par l'outil de debug ;
  - un habitat Electric et un Voltwing ;
  - Stonehorn s'appelle « Pebble ».

## 2026-12-15 : œuf fissuré et animation d'éclosion
- Blender, `tools/blender/make_egg_crack_kit.py` → `assets/models/EggCrackKit.fbx` (environ 8,5k triangles). Un seul kit sert aux 10 œufs, recoloré en jeu :
  - `Cracks` : fissures en zigzag avec ramifications, légèrement au-dessus de la coque ;
  - `TopShell` et `BottomShell` : les deux demi-coquilles, découpées en dents de scie.
- `EggEffects` :
  - `CrackColor(kind)` : couleur Glow de l'œuf ;
  - `AddCracks(model)` : fissures en Neon, mises à l'échelle du corps de l'œuf ;
  - `BuildHalves(model)` : demi-coquilles dans la couleur et la matière de la coque.
- `PlotService.RenderHatchery` pose l'attribut `ReadyAt`, l'heure serveur de fin d'incubation.
- `EggIdle` (client) : une fois `ReadyAt` passé, l'œuf se fissure et tremble toutes les 2,2 s en basculant sur sa base.
- `src/client/Hatch.luau`, `Hatch.Play(species)`, lancé quand l'action serveur `placeEgg` réussit. C'est purement visuel : le serveur a déjà validé l'éclosion. Déroulé :
  - fond assombri ;
  - l'œuf secoué de plus en plus fort, puis fissuré ;
  - flash blanc, la coquille s'ouvre ;
  - le dragon grandit avec un rebond, entouré de rayons tournants et de confettis ;
  - « Braise est né ! » avec la rareté en couleur ;
  - bouton « Super ! », fermeture automatique après environ 9 s.
- Test en Play, en appelant `Hatch.Play` directement :
  - Braise : dragon, nom, rareté et bouton affichés ✅ ;
  - Ondine : œuf Aqua au centre pendant les secousses ✅ ;
  - un nouvel appel ferme proprement l'animation en cours ✅ ;
  - console : aucune nouvelle erreur ✅.
- Kit importé et préparé dans `ReplicatedStorage.DragonHavenAssets.EggCrackKit` (hors Rojo, à enregistrer avec Ctrl+S) :
  - à l'import, le kit arrive debout, à environ 100 fois la taille voulue ;
  - centré sur l'origine, pivot à l'identité, sans PrimaryPart ;
  - mis à 2,87 studs de haut, la hauteur de la coque Ember, pour que les deux moitiés recouvrent exactement l'œuf ;
  - pièces ancrées, sans collision, sans touch, query ni ombre.
- Retouches après le premier test :
  - le panneau Éclosoir se ferme pendant l'animation, puis revient s'il reste des œufs (`Hatch.Play(species, onDone)`) ;
  - la caméra cadre d'abord l'œuf en gros plan, puis recule à l'ouverture pour montrer le dragon ;
  - fond plus sombre.
- Test complet en Play, par le vrai parcours : touche E sur la couveuse, « Placer », puis « Choisir » :
  - Edit : fissures posées sur Ember, Aqua, Terra, Verdant et Astral, chacune dans la couleur de son œuf ; les moitiés de coquille recouvrent bien l'œuf ✅ ;
  - couveuse : les 3 œufs prêts sont fissurés côté client (or, cyan, vert) et tremblent ✅ ;
  - Braise puis Ondine éclos par le vrai remote (toast « … a éclos ! », couveuse passée de 3 à 2 puis 1 œuf) ✅ ;
  - chronologie relevée par un script client : fissures à environ 1,3 s, moitiés de coquille à environ 2,7 s, effacées vers 3,6 s, dragon qui grandit avec un rebond (0,87, puis 0,92, puis 0,88), panneau caché pendant l'animation et revenu ensuite ✅ ;
  - captures : œuf fissuré en gros plan pendant les secousses, puis dragon, nom, rareté et bouton ✅. L'ouverture de la coquille dure moins d'une seconde, aucune capture ne l'a saisie ; seul le relevé du script la confirme ;
  - console : aucune nouvelle erreur ✅.
- Save de test : Braise et Ondine placés en habitat ; il reste 1 œuf (Fougère) dans la couveuse.

## 2026-12-15 : œufs 3D branchés dans la boutique, la couveuse et le sanctuaire
- Les 10 modèles sont rangés dans `ReplicatedStorage.DragonHavenAssets.Eggs` (`Ember`, `Aqua`…). Ce dossier est hors Rojo : `$ignoreUnknownInstances` le protège, mais il ne vit que dans la place, il faut donc l'enregistrer.
- Préparation des modèles :
  - redressés : l'import les avait couchés sur l'axe Z, sommet vers -Z ;
  - ornements tournés vers -Z, l'avant du modèle ;
  - corps de l'œuf de 2,6 studs, soit environ 2,9 studs avec les détails, la taille de l'ancien œuf ;
  - pivot au centre du corps, sans PrimaryPart ;
  - pièces ancrées, sans collision, sans touch ni query ;
  - styles appliqués par `EggEffects`.
- `Config` :
  - `ElementEggs` : Feu → Ember, Eau → Aqua, Terre → Terra, Plante → Verdant ;
  - `MysteryEgg` = Astral, pour l'œuf de croisement ;
  - `EggKind(species)` : un dragon pond l'œuf de son premier élément.
- `DragonBuilder.BuildEgg` clone le modèle du bon élément. Si les modèles ne sont pas dans la place, il reprend l'ancien œuf en pièces simples.
- `PlotService` : les œufs de la couveuse et du sanctuaire sont tagués `DH_IdleEgg`, ils flottent donc côté client.
- Comptoir des boutiques, sur les 6 plots : les 3 œufs décoratifs en pièces sont remplacés par des Ember, Aqua et Terra à demi-taille, qui flottent. 18 œufs au total.
- La vitrine provisoire posée sur l'île du Plot6 est retirée : les modèles ont été déplacés dans ReplicatedStorage.
- Test en Play :
  - achat de Braise, Ondine et Fougère par le vrai remote : couveuse avec Ember, Aqua et Verdant, effets actifs et tag ✅ ;
  - capture : les œufs sont debout dans les nids ✅ ;
  - menu Boutique ouvert par un vrai clic : les vignettes montrent Ember, Aqua, Terra et Verdant ✅ ;
  - aucune nouvelle erreur dans la console ✅.
- Limites :
  - les particules ne s'affichent pas dans les ViewportFrame (limite Roblox) ;
  - dans sa vignette, Aqua ressort surtout en cyan, à cause du Neon ;
  - version fissurée : voir l'entrée « œuf fissuré » au-dessus ;
  - les éléments sans dragon en jeu (Volt, Frost, Zephyr, Solstice, Umbral) attendent la phase 3.
- Le save de test a maintenant 3 œufs dans la couveuse et environ 1 357 pièces d'or.

## 2026-12-15 : les 9 autres œufs refaits au niveau de l'Ember V2
- Chaque œuf a une structure de coque différente, avec le cœur lumineux visible à travers :

  | Œuf | Coque | Ornements | Détails réguliers |
  |---|---|---|---|
  | Aqua | bandes ondulées | crêtes de vague | perles |
  | Verdant | écailles en losange | bouquets de feuilles | fleurs |
  | Terra | grosses plaques de pierre | grappes de cristaux ambre | galets |
  | Volt | segments en zigzag | éclairs | rivets en cuivre |
  | Frost | facettes de glace plates | flocons | éclats de glace |
  | Zephyr | bandes en spirale | tourbillons | plumes |
  | Solstice | appareillage décalé | gerbes de rayons et halo | gemmes |
  | Umbral | côtes ondulées | croissants | pointes |
  | Astral | 3 bandes, dont des tablettes gravées de runes | cristaux et anneau en orbite | étoiles |

- Points communs repris de l'Ember :
  - silhouette légèrement bosselée (`make_bumps`) ;
  - coque épaisse et biseautée, avec du relief ;
  - 2 ornements près du sommet (`emblem_pair`) ;
  - détails en disposition régulière, 6 en bas et 3 plus haut (`studs`).
- `egg_common.py` gagne `patch_shell` : une coque faite de morceaux aux bords nets, définis par une fonction (theta, z). Il gagne aussi `tongue`, `fan`, `glow_core`, `surf`, `smooth_angle` et l'option `dome` de `plate_shell`.
- Triangles :
  - Terra : ~2 200 ;
  - Frost : ~4 000 ;
  - Astral : ~7 500 ;
  - les 6 autres œufs : ~10 900 à 12 700.
  - Le budget « < 10 k » passe à « ~13 k par œuf ». Chaque pièce est une MeshPart séparée, bien sous la limite Roblox de 20 k triangles par maillage.
- `EggEffects` : couleurs et matériaux mis à jour pour les nouvelles pièces des 10 œufs.
- Vérifié sur les aperçus Blender (planche des 10 : `assets/models/AllEggs_preview.png`).
- Les 10 œufs ont été importés dans Studio par l'utilisateur. Claude les a mis à la même taille (cœur de 2 studs, œuf d'environ 2,2 studs) et alignés dans `Workspace` (x de 88 à 120, z = -171,6, sur l'île du Plot6, en vitrine provisoire). Il leur a aussi appliqué `EggEffects.Apply` et le tag `DH_IdleEgg`.
- Test en Play : les 10 œufs flottent (amplitude de 0,19 à 0,29 stud) et leurs émetteurs sont actifs ✅. Aucune nouvelle erreur dans la console ✅.
- Plot6 supprimé par erreur dans Studio, puis reconstruit :
  - copie du Plot5, tournée de -60° autour du centre ;
  - `PlotIndex` = 6 ;
  - Origin en (120, 4, -207,8), tourné vers le hub ✅ ;
  - 131 descendants, comme les autres plots ✅.

## 2026-12-15 : Ember Egg v2
- Refait d'après la fiche « FIRE — EMBER EGG » de l'utilisateur. Script : `tools/blender/make_ember_egg.py`. Sortie : `assets/models/EmberEgg.fbx` (~5 200 triangles) et l'aperçu.
- Le modèle a 4 pièces :
  - `Shell` : coque volcanique cramoisi sombre, faite de plaques irrégulières (les cellules sont décalées puis fusionnées deux à deux) avec une silhouette légèrement bosselée.
  - `Glow` : magma orange sous les fissures, en Neon.
  - `Spikes` : 7 petites pointes d'obsidienne courbées.
  - `Flames` : 2 ornements en flamme à 3 langues près du sommet.
- Il n'y a plus de couronne de flammes à la base, puisque la fiche demande un œuf sans socle.
- `egg_common.plate_shell` gagne trois options : `irregular`, `merge` et `deform`.
- `EggEffects` : le style Ember est mis à jour pour les nouvelles pièces. Les braises montent de la coque et de petites flammes sortent des ornements.
- Vérifié sur l'aperçu Blender. La nouvelle version n'est pas encore importée : il faut d'abord remplacer l'ancien `EmberEgg` dans Studio.
- Retouches après avis (note 8,5/10, « à conserver comme référence V2 ») :
  - fissures : nouvelle pièce `LavaEdge`, faite des mêmes cellules en plus fin et un peu sous la coque. Le magma est maintenant doré au centre et bordé d'orange. Fissures un peu plus larges (gap 0,03).
  - ornements : vraies petites flammes, avec une base ronde et une pointe en S. Les langues latérales s'enroulent dans le sens opposé.
  - pointes : disposition régulière, 6 en couronne basse et 3 plus haut, toutes courbées vers le haut.
  - résultat : environ 8 000 triangles, 5 pièces (Shell, LavaEdge, Glow, Spikes, Flames).
- **Décision :** l'Ember Egg V2 sert de référence artistique pour les 9 autres œufs. Ils doivent avoir la même finition, la même forme générale et la même stylisation, et pas seulement d'autres couleurs.

## 2026-12-15 : les 10 œufs modélisés, effets et flottement
- 6 nouveaux œufs, designs originaux. Scripts `tools/blender/make_<nom>_egg.py`. Sorties : `assets/models/<Nom>Egg.fbx` et `_preview.png`.
  - Volt (~3 600 triangles) : coque bleu nuit, éclairs jaunes en zigzag, ceinture et bornes en cuivre.
  - Frost (~3 500) : coque bleu glacier, calotte de neige avec stalactites, éclats de glace.
  - Zephyr (~9 100) : coque menthe, courants d'air en spirale qui finissent en boucle, plumes.
  - Solstice (~5 800) : coque ivoire, ceinture et rayons dorés, halo flottant, soleil.
  - Umbral (~8 600) : coque noire violacée, veines violettes, pointes sombres.
  - Astral (~3 800) : coque indigo, runes lumineuses, anneau en orbite, cristaux roses.
- `egg_common.py` gagne des briques communes : cristal, tore, chemin sur la coque, tube anguleux.
- `src/shared/EggEffects.luau` (nouveau) : `EggEffects.Apply(model, kind)` applique à un œuf importé son style complet. Le style des 10 éléments est défini :
  - matériau et couleur de chaque pièce ;
  - une PointLight ;
  - des ParticleEmitter avec les textures livrées avec Roblox (`rbxasset://textures/particles/...`, aucun ID d'asset inventé).
  - La fonction passe aussi le modèle en `ModelStreamingMode.Atomic`.
- Effets par élément :

  | Œuf | Effets |
  |---|---|
  | Ember | braises qui montent, flammes à la base |
  | Aqua | bulles |
  | Verdant | pollen |
  | Terra | poussière et reflets sur les cristaux |
  | Volt | crépitements |
  | Frost | flocons et brume froide |
  | Zephyr | filets d'air et rotation plus rapide |
  | Solstice | paillettes dorées |
  | Umbral | fumée sombre et étincelles violettes |
  | Astral | scintillements cyan et rose |

- `src/client/EggIdle.luau` (nouveau, chargé par `init.client.luau`) : les Models tagués `DH_IdleEgg` flottent et tournent sur eux-mêmes, côté client uniquement.
- Bug corrigé : avec le streaming, le client recevait le modèle avant ses pièces, et la hauteur de flottement calculée valait 0. Corrigé par le mode Atomic et un nouveau calcul de cette hauteur.
- Test en Play :
  - Ember, Aqua, Verdant et Terra flottent (amplitude de 0,16 à 0,25 stud) et tournent (environ 20°/s) ✅ ;
  - leurs émetteurs sont actifs ✅ ;
  - aucune nouvelle erreur dans la console ✅.
- Pas encore fait :
  - import des 6 nouveaux œufs dans Studio, puis `EggEffects.Apply` ;
  - utilisation de ces modèles dans la couveuse et la boutique (aujourd'hui, `DragonBuilder.BuildEgg` y fait encore des œufs en pièces simples) ;
  - version fissurée pour l'éclosion ;
  - socle.

## 2026-12-15 : Aqua, Verdant et Terra Egg, premières versions
- Base commune pour les œufs : `tools/blender/egg_common.py`. Scripts : `make_aqua_egg.py`, `make_verdant_egg.py`, `make_terra_egg.py`. Les sorties sont dans `assets/models/` (un `.fbx` et un `_preview.png` par œuf).
- Aqua (environ 8 500 triangles) :
  - `Shell` : coque bleue lisse.
  - `Glow` : 3 tourbillons qui montent autour de la coque, en Neon dans Roblox.
  - `Decor` : crêtes de vagues à la base et quelques bulles.
- Verdant (environ 8 900 triangles) :
  - `Shell` : coque vert tendre.
  - `Decor` : grandes feuilles à la base et une liane en spirale avec des petites feuilles.
  - `Petals` : pétales roses des fleurs.
  - `Glow` : cœurs jaunes des fleurs.
- Terra (environ 2 100 triangles) :
  - `Shell` : grosses plaques de pierre bombées.
  - `Core` : fond sombre visible entre les plaques.
  - `Glow` : grappes de cristaux ambre.
  - `Decor` : cercle de rochers à la base.
- Importés dans Studio par l'utilisateur. Claude les a mis à la taille de l'Ember (environ 2 studs), alignés à côté de lui et colorés. Résultat vérifié par capture d'écran :
  - Aqua : coque SmoothPlastic bleue, tourbillons Neon cyan, une PointLight ;
  - Verdant : coque vert clair, feuilles vert foncé, pétales roses, cœurs Neon jaunes ;
  - Terra : plaques Sandstone, fond Slate, cristaux Glass ambre, rochers Slate gris, une PointLight.

## 2026-12-15 : Ember Egg, couleurs dans Studio
- L'utilisateur a importé l'Ember Egg dans Studio. Couleurs appliquées et vérifiées par capture d'écran :
  - Shell : Basalt (62, 34, 30) ;
  - Glow : Neon (255, 105, 20) ;
  - Decor : Neon (255, 150, 45) ;
  - PointLight de portée 8 dans Glow.

## 2026-12-15 : Ember Egg (Feu), première version
- Fait d'après la planche de concept du projet (10 œufs élémentaires). Script : `tools/blender/make_ember_egg.py`. Sortie : `assets/models/EmberEgg.fbx` (environ 7 720 triangles) et l'aperçu `EmberEgg_preview.png`.
- Le modèle a 3 pièces :
  - `Shell` : plaques de roche volcanique hexagonales, arrondies et épaissies.
  - `Glow` : cœur de lave qu'on voit entre les plaques. Dans Roblox, il passera en matériau Neon.
  - `Decor` : couronne de 9 flammes autour de la base.
- Vérifié uniquement sur l'aperçu Blender. Pas encore importé ni testé dans Studio.
- Reste à faire :
  - la version fissurée pour l'éclosion ;
  - le socle en pierre ;
  - l'import dans Studio ;
  - le flottement au repos et les particules côté client ;
  - les œufs suivants : Aqua, Verdant, Terra, puis les 6 autres.

## 2026-12-15 : premiers modèles Blender (prototype)
- Les œufs sont générés par des scripts Python lancés avec Blender 5.3 en arrière-plan (`blender --background --python ...`), puis exportés en FBX dans `assets/models/`.
- `DragonEgg.fbx` : œuf générique, en 2 pièces colorables (`EggShell`, `EggSpots`).
- `DragonEgg_Feu.fbx` : œuf Feu Commun, design original avec une coquille braise et des fissures de lave (`EggCracks`, à passer en Neon dans Roblox).
  - Défauts du rendu : les fissures paraissent plates et pâles, et le haut de l'œuf n'en a pas. À reprendre : partir du sommet, creuser les fissures.
- Gamme prévue (design original, pas de copie de Dragon City) : un motif par élément (Feu fissures, Eau vagues, Terre plaques de roche, Plante liane) et un ornement selon la rareté (Rare : bande métallique, Légendaire : couronne de cristaux et halo).
- Pas encore importé dans Studio : File → Import 3D, puis brancher le modèle dans `DragonBuilder.BuildEgg`.
- Scripts Blender : `tools/blender/make_egg.py` et `make_egg_fire.py`.

## 2026-12-15 : phase 2 terminée

### Fait
- **Grille libre** : cases de 4 studs, bâtiments 5×5 cases, rotation par quarts de tour. Le module partagé `src/shared/Grid.luau` sert à la fois au client (aperçu) et au serveur (validation).
- **Zones** dans `Config.Zones` : Centre (gratuit), Prairie (750 💰, niv. 3), Côte Ouest et Côte Est (2000 💰, niv. 5). Les zones verrouillées s'affichent sur l'île avec un prompt « Agrandir ».
- **Bâtiments** de niveau 1 à 3 (`Config.HabitatLevels` / `FarmLevels`), avec une apparence qui évolue :
  - niveau 2 : boules dorées ;
  - niveau 3 : bannière et gemme.
- Les bâtiments peuvent être revendus pour 50 % de l'or investi.
- **Mode placement** côté client (`src/client/Placement.luau`) :
  - fantôme vert ou rouge et grille affichée ;
  - commandes via l'Input Action System : clic, R, Q, manette A/Y/B et boutons tactiles.
- **Sauvegarde** (`src/server/DataService.luau`) :
  - verrou de session : le serveur qui écrit doit détenir le verrou, et reprend la main après ~12 s ou dès qu'un verrou a plus de 330 s ;
  - migrations versionnées. La v1→v2 convertit les 8 emplacements en positions de grille.
- **Découpage du code** :
  - serveur : Main (démarrage), Net, Progression, DataService, PlotService, BuildingService, DragonService ;
  - client : `init.client.luau`, `UI.luau`, `Placement.luau` ;
  - partagé : `BuildingBuilder.luau` (modèles des bâtiments).
- **Monde** : une pièce « Origin » par île (repère de la grille). Les 8 anciens emplacements (Slots) ont été supprimés et les arbres des côtés écartés. ⚠️ Ces changements sont dans la place : il faut l'enregistrer (Ctrl+S).

### Tests (playtest Studio via MCP)
| Test | Résultat |
|---|---|
| Migration d'une vraie sauvegarde v1 → v2 : or, XP, œuf et dragon conservés, bâtiments placés sur la grille | ✅ |
| Zones verrouillées affichées avec prix et niveau requis | ✅ (capture) |
| Menu Construire → Habitat Eau → fantôme rouge hors terrain, vert sur une case libre → clic → construit, 150 💰 débités, +10 XP | ✅ (vrais clics) |
| Refus serveur : chevauchement, zone verrouillée, hors île, coordonnée non entière, rotation invalide, élément inconnu, or insuffisant, déplacement sur case occupée, bâtiment inexistant, amélioration sans le niveau requis, vente d'un habitat occupé, agrandissement sans le niveau requis, zone inconnue ou gratuite, ancienne action `sell` | ✅ (16 cas) |
| Déplacement + rotation d'un bâtiment par le serveur | ✅ |
| Avec 20 000 💰 et 3 000 XP donnés par `DH_Debug` : habitat niv. 1 → 2 → 3, refus au-delà ; ferme niv. 2 ; Prairie et Côte Ouest débloquées (refus du 2e achat) ; ferme construite dans la Prairie ; habitat tourné construit sur la Côte Ouest ; habitat vide revendu (+75 = 50 % de 150). Or final exact : 15 239 | ✅ |
| Rendu : terrains débloqués sans plaque, Côte Est encore verrouillée, boules dorées et bannière du niveau 3 | ✅ (capture) |
| Fenêtre d'un habitat (touche F) : or 170/4000, dragons 2/5, « niveau maximum », boutons Déplacer et Vendre | ✅ (capture) |
| Bouton Déplacer : fantôme niv. 3, original et dragons masqués, quadrillage sur 3 terrains ; Q annule et réaffiche l'original | ✅ (vrais clics) |
| Menu Agrandir de la Côte Est (touche E) : taille, niveau requis, prix | ✅ (capture) |
| Console sans erreur de script | ✅ |

### Corrigé pendant les tests
- `shared` n'est pas partagé avec la barre de commande MCP. L'accès de test est remplacé par `ServerStorage.DH_Debug` (Studio uniquement).
- Est et Ouest étaient inversés vu depuis l'entrée.
- Le fantôme est plus coloré (`FillTransparency` 0.35) et les panneaux des terrains verrouillés ne s'affichent qu'à 110 studs, pour ne plus se chevaucher au loin.
- Message « Ferme construit(e) » remplacé par « Ferme construite ».

### Non testé
- Placement au tactile et à la manette (le code est en place, il faudrait tester avec l'émulateur de Studio).
- Reprise du verrou entre deux vrais serveurs : impossible en Studio, où le verrou est repris tout de suite.

### Remarque
- La sauvegarde de test du développeur a été modifiée par les tests (niveau 11, 15 239 💰, terrains débloqués).

## 2026-12-14 (suite) : Rojo, Git, nouvelle interface

### Fait
- Rokit 1.2.0 et Rojo 7.7.1 installés. Le plugin Rojo 7.7.1 est copié dans `%LOCALAPPDATA%\Roblox\Plugins`, car `rojo plugin install` ne trouvait pas Studio dans le registre.
- Code exporté de Studio vers `src/`. Les tailles en octets sont identiques à Studio pour Config, DragonBuilder, Main et PlotService.
- Interface réécrite dans le style « simulateur » Roblox (voir ARCHITECTURE.md), avec aperçus 3D des dragons et des œufs.
- Dépôt Git initialisé.

### Décisions
- Noms des dragons : **on garde les noms français** (Braise, Ondine…).
- Interface : style Roblox classique.
- Modèles futurs : faits dans Blender, connecté plus tard, puis importés dans Roblox.

### Tests (playtest Studio via MCP, après connexion de Rojo)
| Test | Résultat |
|---|---|
| Rojo pousse les 5 scripts dans Studio (tailles vérifiées), monde intact | ✅ |
| Une modification de fichier arrive dans Studio en moins d'1 s | ✅ |
| Nouveau HUD : étoile de niveau, barre d'XP, monnaies, boutons de menu | ✅ (capture) |
| Boutique : en-tête coloré, œufs en 3D, achat par un vrai clic, notification, boutons grisés si pas assez d'or | ✅ |
| Menu Dragons : aperçu 3D du dragon, boutons Nourrir et Vendre | ✅ |
| **Sauvegarde puis rechargement** (accès API activé) : récolte + achat d'un œuf → or 201, XP 1, 1 œuf ; arrêt du test ; nouveau test → or 201, XP 1, 1 dragon, 1 œuf retrouvés. Aucune erreur DataStore dans la console | ✅ |

### Corrigé
- L'aperçu 3D des dragons était trop petit : cadrage resserré.
- À l'apparition, la caméra se retrouvait derrière l'arche d'entrée : apparition 10 studs plus à l'intérieur de l'île.

### Non testé visuellement
- Les menus Construire, Ferme, Éclosoir/Placer et Croisement dans le nouveau style. Leur logique est la même que la version testée, seule l'apparence a changé.

## 2026-12-14 : phases 0 et 1

### Fait
- Connexion de Claude Code au serveur MCP de Roblox Studio (`Projets/.mcp.json`).
- Monde généré : mer (terrain), île centrale avec statue, 6 îles joueurs, ponts, décor (650 pièces).
- Code (voir ARCHITECTURE.md) : `Config`, `DragonBuilder`, `PlotService`, `Main`, `DragonHavenClient`.

### Tests effectués (playtest Studio via MCP, 1 joueur)

| Test | Résultat |
|---|---|
| Arrivée : île attribuée, apparition dessus, panneau « Île de <nom> » | ✅ |
| HUD : or, nourriture, niveau affichés | ✅ |
| Dragon de départ visible et animé dans l'habitat Feu | ✅ (capture) |
| Récolte d'or | ✅ |
| Planter puis récolter (20 s), stades de culture visibles | ✅ |
| Construire un habitat et une ferme | ✅ |
| Acheter un œuf, l'éclosion (15 s), placer le dragon | ✅ |
| Nourrir jusqu'au niveau 3, refus si pas assez de nourriture | ✅ |
| Croisement : refus si niveau < 3, si même dragon, si un croisement est déjà en cours ; récupération après le timer | ✅ |
| Passage de niveau joueur et récompense en or | ✅ |
| Requêtes invalides (emplacement 99, dragon inexistant, œuf non achetable, œuf pas prêt) refusées | ✅ |
| Boutique ouverte par le prompt (touche E), achat par un vrai clic | ✅ |
| Menu Dragons ouvert par le bouton | ✅ |
| Console sans erreur de script | ✅ |
| **Sauvegarde puis rechargement** | ⚠️ Non testé ce jour-là, car l'accès API était désactivé. Le jeu basculait bien en mode sans sauvegarde et le signalait au joueur. Testé ✅ ensuite (voir l'entrée « suite »). |

### Bugs corrigés pendant les tests
- La barre de niveau du HUD s'étirait sur toute la largeur de l'écran.
- Des caractères non pris en charge par la police (✕, 🪨, 🫐) s'affichaient en carré vide.
- Le serveur faisait 3 tentatives inutiles de chargement DataStore quand l'accès API est désactivé.

### Problèmes connus
- Pas de verrou de session DataStore (voir ARCHITECTURE).
- Toutes les espèces ont la même silhouette.
- Pas de menus Livre, Quêtes ni Combat : ils ne sont pas affichés, donc pas de bouton mort.
- La place n'a pas encore été enregistrée par Claude : un enregistrement crée une version dans l'historique de la place.

### Actions manuelles pour toi
1. ~~Experience Settings > Security > **Enable Studio Access to API Services**~~ : fait.
2. Experience Settings > Places > **Max Players = 6** avant de publier.
3. Enregistrer la place (Ctrl+S), ou demande-moi de le faire.

### Décisions à valider
1. **Rojo + Git :** recommandé avant la phase 2, pour versionner le code. Il faut installer Rojo (CLI + plugin Studio). Sans Rojo, le code vit seulement dans la place.
2. **Langue :** l'interface est en français. Pour les noms des espèces, on garde les noms français actuels (Braise, Ondine…) ou on passe aux noms du cahier des charges (Emberwing, Aquafin…) ?
3. **Écart avec le cahier des charges :** le prototype a 4 éléments, 3 raretés et 11 espèces. La cible est de 10 éléments, 6 raretés et 10 espèces de base. Tout est piloté par `Config`, la migration est prévue en phase 3.
