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
- ⬜ Minuteurs de construction et d'amélioration (reporté)

## Phase 3 : collection (🟡 en cours)
- ✅ Tout le jeu en anglais, sauvegardes migrées (v3)
- ✅ 10 éléments (table d'efficacité prête pour le combat), 6 raretés, 10 espèces de base + 7 hybrides conservés
- ✅ Inventaire des dragons et fiche détaillée : stats, description, stade, origine, date d'éclosion
- ✅ Surnoms filtrés par Roblox, libération (vente)
- ✅ Livre des dragons : espèces découvertes et silhouettes, progression, fiche par espèce avec les 3 stades
- ✅ Nourrissage, niveaux 1 à 10, stades bébé / juvénile / adulte (proportions du modèle), animation d'évolution
- ✅ Habitats des 6 nouveaux éléments (déblocage par niveau joueur)
- ⬜ Modèles Blender par espèce, en pièces séparées (corps, tête, ailes, queue…), un FBX par espèce
- ⬜ Animations procédurales par pièce : battement d'ailes, idle, vol, et plus tard marche et attaque

## Phase 4 : croisement et œufs
- ✅ Sanctuaire, choix des parents, probabilités, timers serveur
- ✅ Éclosoir et timers d'incubation
- 🟡 Animation d'éclosion : œuf fissuré, secousses, ouverture, apparition du dragon (le son reste à faire)
- ⬜ Historique des croisements, coût du croisement

## Phase 5 : combat
- ⬜ Équipes de 3, tour par tour, table d'efficacité des éléments, capacités, PNJ

## Phase 6 : progression et contenu
- 🟡 Niveaux joueur et récompenses
- ⬜ Quêtes, succès, déblocages par niveau, gemmes
- ⬜ Nouvelles îles : volcanique, glacée…

## Phase 7 : social
- ⬜ Visite d'îles. Les îles sont déjà visibles par tous, mais il n'y a pas de téléport.
- ⬜ Profils, classements, amis

## Phase 8 : finition et sortie
- ⬜ Sons, tutoriel, optimisation mobile, audit sécurité, tests de persistance en jeu publié

## Prochaine étape recommandée
1. Phase 3, suite : Emberwing modélisé dans Blender comme référence (comme l'Ember Egg), à valider, puis les 9 autres espèces.
2. Animations procédurales des pièces (ailes, queue, tête) dans le client.
