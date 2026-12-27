# Grand polissage : rapport final

2026-12-27, branche `feature/global-polish`. Rien n'est commité, fusionné ni publié : l'utilisateur s'en charge.

## Où en est le jeu

Dragon Haven se joue du premier œuf au vingtième combat : île à construire, 17 dragons à élever et croiser, fermes, boutique, combats, quêtes, visites, profils et classements. **Prêt pour un essai privé, pas encore pour une sortie publique** ([RELEASE_READINESS.md](RELEASE_READINESS.md)).

## Audit de départ

46 constats : aucun critique, 7 élevés, 21 moyens, 18 faibles ([PROJECT_AUDIT.md](PROJECT_AUDIT.md)). Les 7 élevés et 20 des 21 moyens sont corrigés. Ce qui reste est dans [QA_REPORT.md](QA_REPORT.md).

## Tâches

| Tâche | Résultat |
|---|---|
| T01 Sauvegardes et serveur | verrous plus sûrs, contenu protégé contre un ancien serveur, joueur jamais bloqué |
| T02 Ailes et dragons S8 | cinq dragons refaits et installés |
| T03 Interface | téléphone, tablette et manette ; script principal découpé en modules |
| T04 Début de partie | onze objectifs, flèche au sol, avertissements avant un achat inutile |
| T05 Économie | neuf réglages, acceptés par l'utilisateur |
| T06 Performances | 45 % de dessins d'ombre en moins, monde caché pendant un combat |
| T07 Sons | musique, ambiances, effets et réglages, acceptés par l'utilisateur |
| T08 Monde | île centrale refaite, allées des îles harmonisées |
| T09 Amis | bouton d'invitation |
| T10 Dix dragons restants | **plan seulement**, attend l'accord de l'utilisateur |
| T11 Sécurité et rapports | faite |

Aucune tâche bloquée.

## Les trois agents

Pour chaque tâche, un agent a réalisé, un deuxième a contrôlé sans se fier au premier, un troisième a regardé le jeu comme un joueur. Verdicts et défauts trouvés : [QA_REPORT.md](QA_REPORT.md). T08 et T09 ont été réalisées par l'orchestrateur, puis contrôlées par les deux autres.

## Dragons

Sept espèces au niveau voulu : Stonehorn et Aquafin (S7), Emberwing, Solarius, Thornback, Voltwing et Frostbite (S8), avec des ailes qui se replient et leurs propres animations. Dix gardent leur ancien modèle ; l'aile de Skydancer est la plus fautive. Détail : [S8_REPORT.md](S8_REPORT.md), [DRAGON_WINGS.md](DRAGON_WINGS.md).

## Interface

Tous les menus et l'écran de combat ont été revus sur cinq écrans simulés. Au doigt, plus aucun bouton de moins de 44 pixels. Un menu se parcourt à la manette. L'affichage sur ordinateur n'a pas changé.

## Jeu et équilibre

Début guidé, avis quand un œuf ou un croisement est prêt, quêtes du jour toujours faisables, deux derniers combats gagnables, croisement de Prismora rare mais garanti au quatrième essai, boucle d'or des croisements fermée. Reste : en fin de partie, il n'y a plus rien à acheter. Détail : [ECONOMY_REPORT.md](ECONOMY_REPORT.md).

## Performances

Mesuré dans Studio, sur ordinateur : 31 % de triangles d'ombre et 45 % de dessins d'ombre en moins. Aucun gain de temps d'image sur cet ordinateur. L'île centrale refaite ajoute environ 300 objets sur plus de 20 000 ; son effet n'a pas été mesuré. Risque principal : des dragons à environ 25 000 triangles sur un téléphone modeste. Détail : [PERFORMANCE_REPORT.md](PERFORMANCE_REPORT.md).

## Sécurité

Aucun moyen trouvé de fabriquer de l'or, un dragon ou un œuf. Cinq défauts corrigés. À confirmer en ligne : verrou entre deux vrais serveurs, magasin de données lent. Détail : [SECURITY_REPORT.md](SECURITY_REPORT.md).

## Tests

**398 sur 398**, 24 suites (187 sur 187 au départ). Aucun échec. Jamais essayés : vrai téléphone, vraie manette, plusieurs joueurs, vraies sauvegardes en ligne, fenêtre d'invitation.

## Reprise automatique

Aucun mécanisme ne garantit une reprise seule dans le panneau VS Code. Claude Code peut continuer une session **restée ouverte** après une limite d'usage, et une tâche planifiée ne part que si la session est ouverte. Si le travail s'arrête, une phrase suffit : « Reprends le polissage de Dragon Haven : lis docs/AI_POLISH_RESUME.md et continue. »

## Avant de publier

Un essai privé sur de vrais appareils et à plusieurs, puis les réglages du Creator Dashboard. La liste complète est dans [RELEASE_READINESS.md](RELEASE_READINESS.md).
