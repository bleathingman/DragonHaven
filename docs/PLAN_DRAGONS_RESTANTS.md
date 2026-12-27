# Plan : les dix dragons restants

**Un plan, pas une décision.** Les dessins définitifs demandent l'accord de l'utilisateur, lot par lot. Rien n'est commencé.

Sept espèces sont au niveau voulu : Stonehorn et Aquafin (S7), Emberwing, Solarius, Thornback, Voltwing et Frostbite (S8). Les dix autres gardent leur ancien modèle, qui marche dans le jeu mais jure à côté des nouveaux. Leurs idées de départ sont dans [DRAGON_STYLES.md](DRAGON_STYLES.md).

## Ordre proposé

| Lot | Espèces | Pourquoi ensemble |
|---|---|---|
| 1 | Skydancer, Nightfang, Arcanis | trois espèces de base, vues le plus tôt ; elles ont des ailes, la recette S8 sert telle quelle |
| 2 | Vaporis, Magmor, Cinderbloom | les trois hybrides du feu ; Vaporis est le premier croisement du parcours |
| 3 | Mirescale, Lilyfin, Mossboulder | eau et terre, corps bas ou ronds, peu ou pas d'ailes |
| 4 | Prismora | le plus rare et le dernier adversaire : seul, avec plus de soin |

## Pour chaque lot

1. **Silhouettes** : les espèces du lot en formes simples, sur une image, en vue du menu et en petite vignette. **Accord de l'utilisateur.**
2. **Modèles** : volumes lisses, dégradés, ailes selon [DRAGON_WINGS.md](DRAGON_WINGS.md), trois âges, export.
3. **Contrôle indépendant** : silhouette, regard, raccords, ailes repliées et en vol, traversées.
4. **Planche** avant / après. **Accord de l'utilisateur.**
5. **Import** à la main par l'utilisateur, installation par script, ancien modèle gardé dans `ServerStorage.DH_Backup`.
6. **Animation** : un profil par espèce dans `DragonProfiles`, puis `AnimationTests` sur les **vrais** modèles (les mannequins ont laissé passer deux défauts des S8).

## Critères

- Une silhouette reconnaissable en ombre chinoise parmi les dix-sept.
- Un vrai museau de dragon, des ailes qui partent du haut du dos vers les côtés, jamais une créature existante.
- 26 000 triangles au plus. Les dragons sont le premier poids du rendu ([PERFORMANCE_REPORT.md](PERFORMANCE_REPORT.md)) : viser 18 000 serait mieux.
- Le bébé d'abord : c'est lui que le joueur voit en premier.
