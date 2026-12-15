# Dragon Haven : vue d'ensemble

Jeu Roblox de collection de dragons et de gestion d'île. Chaque joueur a son île flottante, y élève des dragons, fait pousser leur nourriture, croise les espèces pour en découvrir de nouvelles et développe son sanctuaire.

Le jeu s'inspire des mécaniques du genre (élevage, habitats par élément, croisement, éclosion), mais tout est original : nom, créatures, environnements, modèles et interface. Aucun asset, code, logo ni personnage d'un jeu existant n'est utilisé.

## État actuel

Les phases 0 et 1 sont terminées et testées en Studio. Certains éléments des phases 2 à 4 sont déjà jouables sous une forme simple. Le détail est dans [PROGRESS.md](PROGRESS.md).

Ce qui est jouable aujourd'hui :
- 6 îles joueurs reliées à une île centrale. Chaque joueur reçoit la sienne à l'arrivée et y apparaît directement.
- Interface avec l'or, la nourriture, le niveau et une barre d'XP, plus les menus Boutique et Dragons.
- 8 emplacements constructibles par île, pour des habitats (Feu, Eau, Terre, Plante) ou des fermes.
- Production d'or par les dragons, y compris hors ligne, plafonnée par habitat.
- Fermes : 3 cultures qui produisent de la nourriture.
- Œufs achetables, éclosoir de 3 places, placement du dragon éclos dans un habitat compatible.
- Nourrissage jusqu'au niveau 10. Le modèle du dragon grandit et la production augmente.
- Croisement asynchrone de 2 dragons niveau 3 ou plus, avec des résultats pondérés par rareté et calculés côté serveur.
- 11 espèces : 4 pures, 6 hybrides et 1 légendaire.
- Niveaux joueur avec récompense en or à chaque passage de niveau.
- Sauvegarde DataStore. Elle demande un réglage manuel en Studio, voir plus bas.

## Lancer le jeu

1. Ouvrir la place « Dragon Haven » dans Roblox Studio.
2. **Première fois seulement :** Home > Game Settings > Security > activer **Enable Studio Access to API Services**. Sans ce réglage, le jeu marche mais la progression n'est pas sauvegardée, et un message l'indique au joueur.
3. Cliquer sur **Play**.
4. **Avant de publier :** Game Settings > Places > **Max Players = 6**, car il y a 6 îles. Un 7e joueur serait expulsé avec un message.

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
