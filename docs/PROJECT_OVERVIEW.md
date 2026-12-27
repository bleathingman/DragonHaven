# Dragon Haven : vue d'ensemble

Jeu Roblox de collection de dragons et de gestion d'île. Chaque joueur a son île flottante, y élève des dragons, fait pousser leur nourriture, croise les espèces pour en découvrir de nouvelles et développe son sanctuaire.

Le jeu s'inspire des mécaniques du genre (élevage, habitats par élément, croisement, éclosion), mais tout est original : nom, créatures, environnements, modèles et interface. Aucun asset, code, logo ni personnage d'un jeu existant n'est utilisé.

## État actuel

Les phases 0 à 5 sont terminées, les phases 6 (progression et contenu) et 7 (social) sont bien avancées, et le grand polissage de décembre 2026 est fait ([bilan](POLISH_FINAL_REPORT.md)). Le détail est dans [PROGRESS.md](PROGRESS.md).

Ce qui est jouable aujourd'hui :
- 6 îles joueurs reliées à une île centrale. Chaque joueur reçoit la sienne à l'arrivée et y apparaît directement.
- Interface avec l'or, la nourriture, le niveau et une barre d'XP, plus les menus Boutique et Dragons.
- Construction libre sur une grille : habitats des 10 éléments et fermes. Terrains et îles bonus (Volcanic, Frozen) à débloquer.
- Production d'or par les dragons, y compris hors ligne, plafonnée par habitat.
- Fermes à aliments : 3 paliers, 9 aliments, jusqu'à 3 productions en même temps, y compris hors ligne.
- Œufs achetables, couveuse de 1 à 5 nids, placement du dragon éclos dans un habitat compatible.
- Nourrissage jusqu'au niveau 10 avec les aliments de l'inventaire ; chaque stade a ses aliments préférés. Le modèle du dragon grandit et la production augmente.
- Croisement asynchrone de 2 dragons niveau 3 ou plus, avec des résultats pondérés par rareté et calculés côté serveur, dans un sanctuaire où l'on voit les parents et l'œuf.
- Boutique en 4 rayons : œufs, ressources, bâtiments et terrains, œuf mystique. Tout se paie avec les monnaies du jeu.
- 17 espèces : 10 de base et 7 hybrides.
- Combats contre l'ordinateur, quêtes du jour, succès et gemmes.
- Visite des îles des autres joueurs du serveur, et fiche publique de chaque joueur avec son dragon favori.
- Monument des classements sur l'île centrale : niveau, collection, victoires. Dans Studio, il montre des joueurs d'exemple ; les vrais classements demandent un jeu publié.
- Niveaux joueur avec récompense en or à chaque passage de niveau.
- Sauvegarde DataStore. Elle demande un réglage manuel en Studio, voir plus bas.

## Lancer le jeu

1. Ouvrir la place « Dragon Haven » dans Roblox Studio.
2. **Première fois seulement :** Home > Game Settings > Security > activer **Enable Studio Access to API Services**. Sans ce réglage, le jeu marche mais la progression n'est pas sauvegardée, et un message l'indique au joueur.
3. Cliquer sur **Play**.
4. **Avant de publier :** Game Settings > Places > **Max Players = 6**, car il y a 6 îles. Un 7e joueur serait expulsé avec un message. Voir aussi « Avant de publier » dans la partie « Classements mondiaux » d'[ARCHITECTURE.md](ARCHITECTURE.md).

## Outils de développement

| Outil | Disponible | Usage |
|---|---|---|
| Roblox Studio | Oui | Moteur. Contient le monde (îles, décor) et reçoit le code via Rojo. |
| Serveur MCP Roblox Studio | Oui, configuré dans `.mcp.json` | Claude lance les playtests, simule les entrées, prend des captures et construit le monde. |
| Rojo 7.7.1 | Oui, via Rokit (`rokit.toml`) + plugin Studio | **Les fichiers de `src/` sont la source de vérité du code.** Rojo les pousse dans Studio. |
| Git | Oui (2.56) | Versionne `src/`, `docs/` et la config Rojo. |

### Travailler avec Rojo
1. Dans un terminal ouvert dans `DragonHaven/` : `rojo serve`.
2. Dans Studio : onglet Plugins > **Rojo** > **Connect**.
3. On modifie le code dans `src/`, jamais directement dans Studio : Rojo écraserait les changements faits dans Studio.

Les règles d'interface (style « simulateur » Roblox) sont décrites dans ARCHITECTURE.md.

## Documents

- [ARCHITECTURE.md](ARCHITECTURE.md) : organisation du code, données, sécurité.
- [ROADMAP.md](ROADMAP.md) : phases et priorités.
- [ASSET_PLAN.md](ASSET_PLAN.md) : dragons, bâtiments, état des modèles.
- [PROGRESS.md](PROGRESS.md) : ce qui est fait, testé, et ce qui reste.
- [RELEASE_READINESS.md](RELEASE_READINESS.md) : ce qui manque avant une sortie.
- [QA_REPORT.md](QA_REPORT.md) : tests et contrôles.
