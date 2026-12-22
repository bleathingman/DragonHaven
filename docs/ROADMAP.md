# Roadmap

Légende : ✅ fait et testé · 🟡 partiel · ⬜ à faire

## Phase 0 : audit et plan ✅
- ✅ Audit de l'environnement : Studio, MCP, Git présents. Rojo absent.
- ✅ Documentation : PROJECT_OVERVIEW, ARCHITECTURE, ROADMAP, ASSET_PLAN, PROGRESS.

## Phase 1 : base jouable ✅
- ✅ Monde : île centrale, 6 îles joueurs, ponts, mer, éclairage.
- ✅ Attribution d'une île à chaque joueur et apparition dessus.
- ✅ HUD : or, nourriture, niveau, XP.
- ✅ Données joueur et sauvegarde DataStore. La persistance en Studio dépend d'un réglage manuel.
- ✅ Habitat, ferme et premier dragon.
- ✅ Interaction (prompts) et récolte des ressources.
- ⬜ Caméra de gestion dédiée. Pour l'instant, c'est la caméra Roblox standard (zoom max 100).

## Phase 2 : gestion de l'île
- ✅ Boutique de bâtiments (menu 🔨 Construire)
- ✅ Placement libre sur grille, avec aperçu, rotation, déplacement et vente
- ✅ Amélioration des bâtiments (niveaux 1 à 3) : capacité, plafond d'or, récoltes, apparence
- ✅ Capacité des habitats et affectation des dragons
- ✅ Extensions d'île (3 terrains à débloquer)
- ✅ Production hors ligne
- ✅ Verrou de session DataStore et migrations de version
- ✅ Découpage en services, Rojo + Git
- ✅ Fermes à aliments : 3 paliers, 9 aliments, productions en parallèle et hors ligne, inventaire, nourrissage avec aliments préférés
- ⬜ Minuteurs de construction et d'amélioration (reporté)

## Phase 3 : collection ✅
- ✅ Tout le jeu en anglais, sauvegardes migrées (v3)
- ✅ 10 éléments (table d'efficacité prête pour le combat), 6 raretés, 10 espèces de base + 7 hybrides conservés
- ✅ Inventaire des dragons et fiche détaillée : stats, description, stade, origine, date d'éclosion
- ✅ Surnoms filtrés par Roblox, libération (vente)
- ✅ Livre des dragons : espèces découvertes et silhouettes, progression, fiche par espèce avec les 3 stades
- ✅ Nourrissage, niveaux 1 à 10, stades bébé / juvénile / adulte (proportions du modèle), animation d'évolution
- ✅ Habitats des 6 nouveaux éléments (déblocage par niveau joueur)
- ✅ Modèles Blender des 17 espèces, en pièces séparées (corps, tête, ailes, queue…), un FBX par espèce
- ✅ Animations procédurales par pièce : battement d'ailes, tête, pattes, queue, vol sur place, éléments en orbite (Arcanis). Marche et attaque : avec le combat (phase 5)

## Phase 4 : croisement et œufs ✅
- ✅ Sanctuaire, choix des parents, probabilités, timers serveur
- ✅ Sanctuaire et boutique refaits : bâtiments, menus, scène de croisement, fiches d'achat
- ✅ Éclosoir et timers d'incubation
- ✅ Animation d'éclosion : œuf fissuré, secousses, ouverture, apparition du dragon, sons (craquements, scintillement, jingle)
- ✅ Historique des 10 derniers croisements (parents, résultat, date, nouvelle espèce) ; coût du croisement : 500 de valeur en aliments

## Phase 5 : combat ✅ (contre l'ordinateur)
- ✅ Équipes de 3 (choisies ou automatiques), tour par tour, table d'efficacité des éléments, une capacité par élément avec recharge
- ✅ Campagne de 20 combats (2 boss), récompenses or + XP joueur (entières la 1re fois, 15 % ensuite toutes les 10 min)
- ✅ Arène plein écran : dragons animés face à face, attaques, dégâts, K.O., mode Auto, abandon, écran de victoire / défaite
- ⬜ Combats entre joueurs (PvP) : plus tard

## Phase 6 : progression et contenu 🟡
- ✅ Récompenses de niveau : or, 💎, liste des déblocages
- ✅ 3 quêtes du jour + bonus, 10 succès à paliers
- ✅ Gemmes 💎 (gagnées en jouant) : finir un minuteur, Œuf mystique, échanges or / nourriture, places en plus (éclosoir 5, équipe 4)
- 🟡 Îles bonus Volcanic et Frozen : code récupéré de l'ancien PC, affichées en jeu ; achat d'une parcelle Frozen retesté depuis la boutique
- ⬜ Achat de gemmes en Robux : phase 8

## Phase 7 : social 🟡
- ✅ Visite des îles des joueurs du même serveur : liste, voyage, retour chez soi
- ⬜ Visite des îles de joueurs absents ou d'un autre serveur
- ✅ Profils : fiche publique, dragon favori, succès
- 🟡 Amis : en tête de la liste des îles. Rejoindre ou inviter un ami : à faire
- 🟡 Classements mondiaux (niveau, collection, victoires) : monument, menu et serveur faits, testés dans Studio avec des données factices. À vérifier avec les vrais magasins Roblox, en jeu publié

## Phase 8 : finition et sortie
- ⬜ Sons, tutoriel, optimisation mobile (l'interface s'adapte déjà aux téléphones), audit sécurité, tests de persistance en jeu publié
- ⬜ Classements, avant de publier : décider du sort de la sauvegarde du développeur et de l'XP des petites récoltes d'or, fixer la courbe de niveau et la liste des espèces (un score enregistré ne baisse jamais)
- ⬜ Classements, une fois publié : vérifier écriture, lecture, places, noms et portraits, avec deux serveurs (liste dans ARCHITECTURE.md)

## Prochaine étape recommandée
1. Jouer quelques jours pour régler l'économie des fermes et des gemmes (tout est dans `Config`), y compris l'XP des récoltes, qui compte au classement.
2. Phase 8 : sons, tutoriel, essais sur de vrais téléphones, puis la liste avant publication.
