# Plan des assets

## Statut des modèles actuels

Ce tableau date des premières phases, sauf les lignes « Fait ». Les dragons et les œufs ont depuis des modèles Blender : voir [PROGRESS.md](PROGRESS.md). Aucun asset ID externe.

| Asset | Construction | Statut |
|---|---|---|
| Dragons | `DragonBuilder.Build` : corps ellipsoïdal, tête, museau, yeux, cornes, ailes, pattes, queue, épines. Couleurs selon l'élément. La taille augmente avec le niveau. Couronne néon et lumière pour les légendaires. | Prototype. Toutes les espèces partagent la même silhouette, seule la couleur change. |
| Œufs | Ellipsoïde avec taches aux couleurs de l'espèce. Œuf mystère blanc et violet pendant un croisement. | Prototype |
| Habitats | Socle 22×22, clôture, décor selon l'élément : lave, bassin, rochers ou arbres. | Prototype |
| Fermes | `FarmBuilder`, 3 modèles distincts de même emprise (20 × 20 studs, pivot au centre du sol). Basic : toit rouge, moulin, remise, potager clôturé (161 pièces). Advanced : pierre et toit bleu, tour, serre en dôme, cristaux, 2 potagers (213). Dragon : donjon violet et or, grand cristal, serre dorée, 3 potagers (environ 280). | Fait |
| Aliments | `FoodBuilder` : 9 aliments à la silhouette propre, utilisés pour les icônes 3D et l'animation de récolte, et leurs plants en 3 stades (pousse, jeune, prêt). | Fait |
| Sanctuaire | `SanctuaryBuilder` : plateforme ronde, colonnade, 2 statues, cristaux, œufs exposés, runes, 3 socles (382 pièces, 3 lumières). | Fait |
| Boutique | `ShopBuilder` : maison au toit turquoise, enseigne, dragon doré, vitrines, étal, tonneaux (339 pièces, 3 lumières). | Fait |
| Monument des classements | `LeaderboardBuilder` : 3 stèles à cadre doré avec écran, dragon doré au sommet, colonnes à cristaux, runes, dragons de pierre (239 pièces, 2 lumières). Posé sur l'île centrale au démarrage du serveur. | Fait |
| Îles, ponts, arbres, torches, éclosoir | Pièces Roblox, matériaux natifs | Prototype |

## Animation

- Les dragons volent en cercle et oscillent. C'est fait côté client, sans échange réseau, et seulement pour ceux à moins de 250 studs de la caméra.
- Pas encore d'animation de battement d'ailes, d'attaque, d'éclosion ni d'évolution.

## Cible (cahier des charges, phase 3)

Silhouette propre à chaque espèce. La forme du corps, la tête, les ailes et la queue deviennent des paramètres de `DragonBuilder`, chaque espèce ayant son « gabarit » dans `Config`.

Roster de base demandé :

| Espèce | Élément | Idée de silhouette |
|---|---|---|
| Emberwing | Feu | Svelte, grandes ailes en flammes, queue à braise |
| Aquafin | Eau | Sans pattes arrière, nageoires à la place des ailes |
| Thornback | Nature | Trapu, rangée d'épines-feuilles sur le dos |
| Stonehorn | Terre | Massif, corne frontale, sans ailes |
| Voltwing | Électrique | Fin, ailes en éclair, crête lumineuse |
| Frostbite | Glace | Cristaux sur les épaules, souffle visible |
| Skydancer | Vent | Long serpent ailé, très léger |
| Solarius | Lumière | Halo, plumes dorées |
| Nightfang | Ombre | Crocs, yeux néon, ailes déchirées |
| Arcanis | Arcane | Runes flottantes, cristaux en orbite |

## Options pour aller au-delà des pièces

1. **Pièces paramétrées (choix par défaut) :** rapide, aucun asset externe. Qualité « mignon stylisé ».
2. **Meshes générés dans Studio** (outils de génération de Roblox Studio) : plus beaux. Nécessitent de publier des assets sur ton compte.
3. **Modèles faits dans Blender et importés :** meilleure qualité, mais travail d'artiste. La procédure d'import est à documenter le moment venu.

Aucun asset ID ne sera inventé. Tout asset externe sera listé ici avec sa provenance.

## Direction artistique des œufs (validée le 2026-12-15)

Base : la planche de concept fournie par l'utilisateur, avec 10 œufs posés sur des socles de pierre et une étiquette par élément. Pour chaque élément, un motif sculpté sur la coquille, des pièces lumineuses (Neon dans Roblox) et des éléments décoratifs autour de l'œuf.

| Élément | Coquille | Motif / pièces lumineuses | Décor autour |
|---|---|---|---|
| Feu | rouge brun | cellules hexagonales séparées par des joints de lave orange | flammes en pétales autour de la base |
| Eau | bleu | volutes de vagues en relief, bleu clair | gouttes et éclaboussures |
| Nature (Plante) | brun bois | feuilles qui enveloppent l'œuf | 2 fleurs blanches |
| Terre | ocre | plaques de roche anguleuses | petits rochers en lévitation |
| Électrique | noir | fissures en éclair jaune vif | étincelles |
| Glace | cyan translucide | cristaux de glace en pétales | flocons |
| Vent | blanc bleuté | rubans de vent en spirale | — |
| Lumière | blanc nacré | étoile dorée au centre | ailes dorées, auréole au-dessus |
| Ombre | violet très sombre | fissures violettes | volutes d'ombre |
| Arcane | indigo | spirale magique lumineuse | cristaux flottants, anneau |

Règles :
- Chaque œuf est 1 modèle FBX en plusieurs pièces : `Shell`, `Glow` (Neon), `Decor`. Moins de 10 000 triangles.
- Socle hexagonal commun (`EggPedestal`), réutilisé dans l'éclosoir et la boutique.
- Rareté : Commun = l'œuf seul ; Rare = bande métallique ; Légendaire = couronne de cristaux et halo.
- Génération par scripts Blender dans `tools/blender/`, un par élément, avec des fonctions partagées (coquille, motif en relief, pièces lumineuses).
- Ordre de production : Feu, Eau, Nature, Terre (les 4 éléments déjà en jeu), puis les 6 autres avec la phase 3.

### Noms des œufs et consignes (fournis par l'utilisateur, 2026-12-15)

| Élément | Œuf | Apparence |
|---|---|---|
| Feu | Ember Egg | roche volcanique et lave |
| Eau | Aqua Egg | coque bleue et tourbillons |
| Nature | Verdant Egg | feuilles et fleurs |
| Terre | Terra Egg | pierres et cristaux |
| Électrique | Volt Egg | éclairs jaunes |
| Glace | Frost Egg | cristaux glacés |
| Vent | Zephyr Egg | spirales aériennes |
| Lumière | Solstice Egg | halo et lumière dorée |
| Ombre | Umbral Egg | énergie sombre violette |
| Arcane | Astral Egg | runes et cristaux magiques |

À conserver :
- œufs légèrement stylisés, formes arrondies ;
- une silhouette identifiable par élément ;
- effets lumineux subtils (Neon discret, pas d'œuf entièrement lumineux) ;
- matériaux Roblox (SmoothPlastic, Glass, Neon, Rock…), pas de textures complexes ;
- animation d'attente côté client : flottement lent + particules propres à l'élément ;
- version fissurée de chaque œuf (pièce `Cracks` + coquille en 2 moitiés) pour l'animation d'éclosion.

Question ouverte : les noms des œufs sont en anglais alors que l'interface est en français. À trancher, par exemple « Ember Egg » ou « Œuf Braise ».
