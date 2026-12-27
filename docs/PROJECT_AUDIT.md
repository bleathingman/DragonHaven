# Audit complet de Dragon Haven

2026-12-23, avant toute modification du grand polissage. Trois agents indépendants : **A** jeu, économie, architecture ; **B** sécurité, sauvegardes, tests (lecture seule) ; **C** interface, mobile, performances (dans Studio). Constats relus et regroupés par l'orchestrateur, puis **validés par les trois auditeurs** (classement et ordre des travaux). La suite est dans [POLISH_ROADMAP.md](POLISH_ROADMAP.md).

- **Tests au départ** : 187 sur 187 (11 suites), lancés en Play avec une sauvegarde de test.
- **Conditions de C** : PC de développement, 1 joueur, 22 dragons, simulateur iPhone 13 et iPad 10. Aucun vrai téléphone ni vraie manette.
- **« Accord »** : la correction change l'économie, une fonction ou le format des sauvegardes. Elle attend l'utilisateur.

## Critique

Aucun défaut critique trouvé. Aucune action du client ne permet de fabriquer de l'or, un dragon ou un œuf.

## Élevé

| N° | Constat | Preuve | Correction | Accord |
|---|---|---|---|---|
| H1 | **Contenu effacé par un ancien serveur.** Après une mise à jour qui ajoute une espèce, un aliment ou une zone, un ancien serveur encore ouvert supprime ce qu'il ne connaît pas, puis enregistre. Rien ne protège tant que `DataVersion` n'a pas monté. | `DataService.Sanitize` et `Load` | Règle : tout ajout enregistrable monte `DataVersion` ; un test l'impose. Message clair au joueur au lieu d'une île vide. | non |
| H2 | **Menus trop petits sur téléphone en paysage** : panneau réduit à 0,6 ; boutons de 42 × 26 px, textes de 8 à 10 px, boutons de la fiche dragon cachés sous la pliure. Même défaut dans l'arène : textes de 8 à 9 px, bouton RUN de 82 × 35 px. | `init.client.luau`, `fitScreen` ; `Arena.luau:144` | Ne plus réduire autant au doigt, panneau presque plein écran, 44 px au moins | non |
| H3 | **Aucun guide pour un nouveau joueur** : ni accueil, ni objectif, ni flèche. | aucun texte d'accueil dans `src` | Suite courte d'objectifs, déduite des compteurs déjà enregistrés | non |
| H4 | **Œuf acheté sans habitat pour lui**, sans avertissement : 300 or au départ, œuf Aquafin 200, habitat Eau 150. | `ShopView`, `DragonService.buyEgg` | Avertir sur la fiche, avec le prix de l'habitat | non |
| H5 | **Joueur bloqué pour toujours** s'il relâche son dernier dragon sans or, ni œuf, ni gemmes. | `DragonService.sellDragon` | Refuser de relâcher le dernier dragon | non |
| H6 | **XP des petites récoltes** : au moins 1 XP par récolte, même pour 1 pièce, contre 1 XP pour 25 pièces. Jusqu'à 25 fois trop ; niveau 13 en 49 min au lieu de 291 en simulation. Cet XP compte au classement. | `BuildingService.collect` | XP selon l'or total récolté (`stats.goldCollected`, déjà enregistré) | **oui** |
| H7 | **Production hors ligne presque nulle** : un habitat est souvent plein en quelques minutes (de 1 min à 5 h 30 selon les dragons et son niveau). | `Config.HabitatLevels` | Plafond compté en heures de production | **oui** |

## Moyen

| N° | Constat | Correction | Accord |
|---|---|---|---|
| M1 | Un essai de chargement raté, un départ pendant l'attente, puis un retour sur le même serveur : l'ancien chargement retire le verrou de la nouvelle session. Le joueur est expulsé et perd sa progression depuis le retour (rare). | Numéroter les connexions d'un même joueur : un chargement périmé ne prend et ne libère plus rien | non |
| M2 | Croiser puis vendre l'œuf rapporte beaucoup pour 50 or de baies : +100 or en 90 s (Vaporis), +750 or en 5 min (Prismora). | Prix de vente d'un œuf croisé, ou coût du croisement | **oui** |
| M3 | Courbe de niveau : ×1,35 par niveau. Niveau 20 = 41 693 XP, niveau 30 = 840 548 (succès quasi impossible). | Adoucir après le niveau 10, avant les vrais classements | **oui** |
| M4 | Quêtes du jour parfois infaisables : « Collect 400 gold » demande 100 min au niveau 1 ; croisement ou combat tirés sans pouvoir les faire. | Tirer seulement des quêtes faisables, objectif selon la production | **oui** (objectifs) |
| M5 | Tous les hybrides sont certains par croisement (Vaporis × Mossboulder = Prismora à 100 %). L'Œuf mystique (120 💎, 5 % Prismora) perd son intérêt. | Décision de conception | **oui** |
| M6 | Dernier combat impossible sans Prismora : 0 victoire sur 4 096 équipes de niveau 10 en mode Auto, vérifié avec le vrai moteur. Avec Prismora, certaines équipes gagnent. Rien ne le dit. | Indice, ou boss allégé | indice : non ; boss : **oui** |
| M7 | Combat 1 perdu une fois sur quatre au niveau 1 ; combat 2 impossible seul avant le niveau 4. | Indice « nourris ton dragon d'abord » | non |
| M8 | Combats rejoués : 569 XP et 1 507 or toutes les 10 min si les 20 sont gagnés, loin devant tout le reste. | À régler avec H6 et M3 | **oui** |
| M9 | Aliments du palier 3 moins productifs que ceux du palier 2 (542 à 800 de valeur par minute contre 900). | Revoir les quantités | **oui** |
| M10 | Aucun avis quand un œuf ou un croisement est prêt. | Message et pastille | non |
| M11 | Étiquettes du monde en pixels fixes : elles se chevauchent sur téléphone. | Taille selon l'écran, distance réduite | non |
| M12 | Tablette : la grille de menus est dans la zone du joystick. | Menus en haut à droite sur tout écran tactile | non |
| M13 | Portrait : 19 textes coupés dans la liste des dragons, boutons de 35 à 40 px. | Lignes sur deux niveaux | non |
| M14 | Manette : rien n'est sélectionné à l'ouverture d'un menu, B ne le ferme pas. | Sélection de départ, B = retour | non |
| M15 | Ni musique, ni ambiance, ni réglage du son. | Musique, ambiance, deux interrupteurs | enregistrer le réglage : **oui** |
| M16 | Clic, or récolté, construction, quête, niveau, erreur : sans son. | Sons sous licence Roblox | non |
| M17 | Gemmes dépensées en un seul toucher pour accélérer ou agrandir la couveuse. | Même confirmation que la boutique | non |
| M18 | Monde lourd pour un téléphone : 16 115 pièces avec ombre, 5 088 avec détection de contact (rarement utile), 226 lumières, tout est chargé (rayon 1 024). | Alléger le petit décor et le rayon de chargement | non (copie avant) |
| M19 | Script client de 2 575 lignes, une vue de 409 lignes, aucun test des menus. | Sortir les vues en modules, comme `FarmView` | non |
| M20 | Tests : 110 sur 187 portent sur les classements. Rien sur le chargement, l'enregistrement, le verrou, les migrations 1 à 3, le répartiteur d'actions, les quêtes, la construction, les règles de combat. | Nouvelles suites, dans cet ordre | non |
| M21 | Ailes d'Emberwing et de Solarius trop verticales : 71°, contre 15 à 35° au standard ([DRAGON_WINGS.md](DRAGON_WINGS.md)). | Ailes refaites en deux segments | **oui**, avant de remplacer les modèles |

## Faible

| N° | Constat |
|---|---|
| L1 | Réclamation juste après minuit : l'écran garde les anciennes quêtes. |
| L2 | Une erreur pour un joueur dans la boucle du serveur arrêterait la sauvegarde automatique de tous. Aucun cas connu. |
| L3 | L'arrivée attend le filtrage des surnoms sans durée limite. |
| L4 | `Sanitize` sort des dragons d'un habitat sans figer son or. |
| L5 | On peut relâcher un parent pendant son croisement. |
| L6 | La durée d'un croisement laisse deviner le résultat (300 s = Prismora). Accepté : la documentation le dira. |
| L7 | Petit à-coup (29 ms) quand le menu des dragons est reconstruit. |
| L8 | Une notification peut couvrir le bouton Visit. |
| L9 | Menus vides sans bouton vers la boutique. |
| L10 | Compteurs du HUD petits au doigt et peu reconnaissables comme boutons. |
| L11 | Le monde reste dessiné derrière l'arène plein écran. |
| L12 | Sursaut des ailes S7 quand un coup tombe au pire moment du battement. |
| L13 | Deux grands dragons d'un même habitat peuvent se toucher. |
| L14 | Doublons (`TEXT`, `MUTED`, `count`, paiement en gemmes), données jamais lues (`RarityOrder`, `LegacyRarities`, `BreedOrderBonus`). |
| L15 | Documentation en retard : prix d'un minuteur sans plafond, nids de couveuse, actions `sellEgg` et `renameDragon`, sons. |
| L16 | `assets/` pèse 165 Mo, avec des essais S2 à S6 non suivis par Git. Rien n'est effacé sans accord. |
| L17 | Console : `rbxassetid://203785492` refusé trois fois au démarrage. Absent du code et de la place. |
| L18 | Un verrou repris après 12 s fait refuser la dernière sauvegarde de l'ancien serveur : jusqu'à 2 min perdues. Choix voulu : deux serveurs n'écrivent jamais en même temps. |

## Mesures de départ

| Mesure | Valeur (PC) |
|---|---|
| Images par seconde, au départ et avec 150 dragons | 60 (plafond) |
| Temps par image avec 22 dragons | CPU 3,4 ms, GPU 7,0 ms |
| Temps par image avec 150 dragons | CPU 5,7 ms, GPU 8,9 ms, 6,04 M triangles |
| Animation de 22 dragons | 0,53 ms par image |
| Pièces dans le monde | 21 207, dont 5 512 sur l'île du joueur et environ 2 600 par île vide |
| Envoi complet des données d'un joueur | 5,7 Ko ; aucun envoi au repos |
| Six joueurs (estimation) | environ 35 000 pièces et 130 dragons |

Ces chiffres ne disent rien d'un vrai téléphone.

## Temps par niveau (simulation, sans marche ni menus)

| Niveau | 2 | 3 | 5 | 10 | 13 | 20 |
|---|---|---|---|---|---|---|
| Tournée toutes les 2 min, combats rejoués | 0,5 min | 1,5 | 3,3 | 16 | 85 | 20 h |
| Sans rejouer les combats | 0,5 min | 1,5 | 3,3 | 19 | 291 | pas atteint en 60 h |
| Tournée toutes les 10 min, sans rejouer | 0,5 min | 1,5 | 3,3 | 26 | 310 | pas atteint |

## Ce qui est solide

- **Serveur** : types, bornes, appartenance et prix vérifiés partout ; récompenses retirées avant d'être données ; combat entièrement joué par le serveur.
- **Sauvegarde** : verrou vérifié à chaque écriture, pas d'écrasement après un chargement raté, fermeture qui attend les écritures.
- **Vie privée** : données envoyées au seul propriétaire, fiche publique en liste fermée, surnoms filtrés.
- **Interface** : boutique avec fiche et confirmation, vente et libération en deux clics, mise en page de l'arène et du placement correcte sur téléphone en paysage.
- **Réseau et mémoire** : aucun envoi inutile au repos, pas de fuite vue.

## Fonctions sociales manquantes

| Fonction | Ce que l'architecture permet | Coût |
|---|---|---|
| Inviter un ami | `SocialService`, vérifiable seulement en jeu publié | petit |
| Rejoindre un ami sur un autre serveur | téléportation et `MemoryStore` à ajouter | moyen à grand |
| Visiter un joueur absent | rendu d'île lié à l'objet `Player`, à passer par `UserId` | moyen à grand |
| Combat entre joueurs | moteur prêt des deux côtés, mais il faut deux choix par tour, des délais, l'abandon et des récompenses sans triche | grand |

## Pas vérifié

Vrais DataStores et classements (jeu publié), filtre de texte en panne, vrai téléphone, vraie manette, six joueurs réels, écoute des sons, parcours complet d'un nouveau joueur. Éclosion, évolution, croisement complet et inventaire n'ont pas été rejoués pendant cet audit.
