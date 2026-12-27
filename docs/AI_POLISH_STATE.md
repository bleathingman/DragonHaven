# État du grand polissage

Fichier de référence pour reprendre le travail. Mode d'emploi : [AI_POLISH_RESUME.md](AI_POLISH_RESUME.md). Historique : [AI_POLISH_LOG.md](AI_POLISH_LOG.md).

- **Mis à jour** : 2026-12-27, 15 h 40
- **Phase** : **toutes les tâches sont terminées**. T10 est un plan, comme demandé.
- **Branche** : `feature/global-polish`, partie de `a975d12`, rien de commité (l'utilisateur le fera à la fin)
- **Dernière copie datée** : la plus récente (dossier `DragonHaven_sauvegardes`, à côté du projet)
- **Derniers tests** : **398/398** (24 suites), lancés par l'orchestrateur le 2026-12-27 vers 15 h 35, sur tout le code présent dans `src` et `tests`. Avant le polissage : 187/187 (11 suites).

## Prochaine action exacte

Place enregistrée (version 202, pas publiée). Aucun agent en cours.

Il ne reste rien à faire sans l'utilisateur :
1. Il commite, pousse et fusionne lui-même la branche.
2. Il décide des dix dragons restants ([PLAN_DRAGONS_RESTANTS.md](PLAN_DRAGONS_RESTANTS.md)).
3. Il décide d'un essai privé ([RELEASE_READINESS.md](RELEASE_READINESS.md)).

Rapport final : [POLISH_FINAL_REPORT.md](POLISH_FINAL_REPORT.md).

## Tâches

Contenu et critères : [POLISH_ROADMAP.md](POLISH_ROADMAP.md).

| Tâche | État | Agents | Résultat |
|---|---|---|---|
| P0 Audit complet | **terminée** | A, B, C | [PROJECT_AUDIT.md](PROJECT_AUDIT.md) : aucun critique, 7 élevés, 21 moyens, 18 faibles. Priorités validées par les trois. |
| T01 Données et robustesse du serveur | **approuvée, limites documentées** | A gameplay-serveur, B relecteur-luau, C fiabilité | H1, H5, M1, M20, L1 à L5 corrigés, L6 accepté. 268/268 (17 suites), relancés par l'orchestrateur ; protections retirées une par une : les tests tombent. 1 requête au magasin par arrivée, sauvegarde ou départ. Format et `DataVersion` inchangés. Limites : voir plus bas. |
| T02 Ailes d'Emberwing et de Solarius (étendue aux trois S8) | **approuvée, limites documentées** ; **en jeu le 2026-12-27** | A artiste-blender puis orchestrateur, C animation et rendu, B QA 3D et relecteur | Dessin du S7 retrouvé (32° / 31°, corps inchangé), pose ouverte qui se voit dans les menus : part de voile visible 0,36 → 0,69 (Emberwing). Aile repliée « drapée » sur le dos et le flanc, 3e version : les cinq dragons approuvés par la QA 3D. K.O. d'Emberwing et de Solarius : ailes étalées au sol. Aucun saut de plus de 0,22 hauteur de hanches par image en combat (limite 0,25). Modèles reconstruits depuis leurs scripts : identiques au sommet près. Limites : [DRAGON_WINGS.md](DRAGON_WINGS.md). Installés le 2026-12-27, 398/398 ; deux défauts vus sur les vrais modèles et corrigés. |
| T03 Interface, étape 1 (rangement du code) | **approuvée** | A ui-simulateur, B relecteur-luau, orchestrateur | Script principal 2 575 → 723 lignes, sept modules. 18 menus et HUD identiques avant et après (empreinte des propriétés). Réclamations de quêtes, bonus du jour et fiche d'un dragon disparu rejoués par l'orchestrateur avec de vrais clics. |
| T03 Interface, étape 2 (téléphone, tablette, manette) | **approuvée, limites documentées** | A ui-simulateur, B relecteur-luau, C expérience | Plus aucun bouton de moins de 44 px au doigt sur cinq écrans, ordinateur inchangé, `Layout` et `MenuNav`, 66 tests de mise en page. Points de B et de C corrigés par l'orchestrateur. Pas testés par C : manette, iPad, combat complet sur ordinateur. |
| T05 Économie | **approuvée, limites documentées** | A économie, B calculs, C plaisir de jeu | [ECONOMY_REPORT.md](ECONOMY_REPORT.md) : 9 changements, tous acceptés. Les réglages du son enregistrés sont faits avec (une seule migration, version 5 → 6). |
| T04 Parcours du nouveau joueur | **approuvée, limites documentées** (B et C) | A logique, B relecteur-luau, A ui-simulateur | `Goals`, `EggHome`, `BattleOdds`, `ReadyNews` et 32 tests. Moins de 0,4 ms par combat simulé sur l'ordinateur. |
| T07 Sons | **approuvée, limites documentées** | recherche, A, B, orchestrateur | Sons des partenaires sous licence de Roblox : les 70 identifiants (choix et seconds choix) se chargent, force et durée mesurées, volumes recalés, combat complet joué sans erreur. K.O. visibles en entier. L12 non traité. Écoutés et acceptés par l'utilisateur le 2026-12-27. |
| T11 Sécurité et rapports | **approuvée, limites documentées** | B relecteur-luau, orchestrateur | [SECURITY_REPORT.md](SECURITY_REPORT.md) : aucune duplication trouvée, quatre défauts corrigés, un attend la décision sur l'économie. |
| T06 Performances | **approuvée, limites documentées** | A, B | [PERFORMANCE_REPORT.md](PERFORMANCE_REPORT.md) : -31 % de triangles et -45 % de dessins d'ombre ; monde plus dessiné derrière un combat. Aucun gain de temps d'image sur ce PC, rien de vérifié sur téléphone. 382/382 (agent A). |
| T08 Monde | **approuvée, limites documentées** | orchestrateur, B, C | Île centrale refaite, lanternes des allées, hauteurs de vol dans les habitats. Scripts et copies : `tools/studio/polish_world.luau`, `DH_Backup`. |
| T09 Inviter un ami | **approuvée, limites documentées** | orchestrateur, B, C | Bouton du menu Visit. Fenêtre de Roblox jamais essayée avec un vrai ami. |
| T10 Dix dragons restants | **plan écrit** | orchestrateur | [PLAN_DRAGONS_RESTANTS.md](PLAN_DRAGONS_RESTANTS.md). Attend l'accord de l'utilisateur. |

## Défauts ouverts

Liste à jour : [QA_REPORT.md](QA_REPORT.md).

Limites de T01, toutes faibles, sans perte de données :
- Verrou laissé environ 12 s dans deux cas rares : un magasin qui ne répond pas pendant les 25 s de la fermeture ; un joueur sans enregistrement dont le retour a été refusé. Le second est corrigé depuis le 2026-12-27.
- Jamais vérifié en réel : DataStore, `BindToClose`, messages d'exclusion à l'écran, deux serveurs, plusieurs joueurs.

## En attente de l'utilisateur

- Sort de la sauvegarde du développeur dans les classements, avant publication.

## Reprise après une coupure

Vérifié le 2026-12-23 dans la documentation officielle de Claude Code.

| Mécanisme | Ce qu'il fait vraiment | Ici |
|---|---|---|
| Reprise automatique à la limite d'usage (`autoContinueAtUsageLimit`) | La session **restée ouverte** attend la remise à zéro et continue seule, trois fois de suite au plus. Activée par défaut avec un abonnement claude.ai. | Réglage par défaut. Documentée pour le terminal et l'application de bureau ; **rien ne confirme qu'elle marche dans le panneau VS Code**. |
| Tâche planifiée dans la session | Envoie un message à l'heure dite, seulement si la session est ouverte et au repos. | Celle de 20 h 17 a bien fonctionné le 2026-12-23. Celle du 24 à 1 h 17 n'a pas pu partir : la session était fermée. Reprise à la main le 27. |
| Rouvrir la conversation | Historique des sessions du panneau VS Code, ou `claude --resume` dans un terminal, depuis le dossier du projet. | Toujours possible. |
| Tâches planifiées dans le cloud | Travaillent sur une copie du dépôt, sans accès à l'ordinateur, ni à Studio, ni à Blender. | Inutilisable pour ce projet. |

**Si rien ne repart tout seul**, une phrase suffit : « Reprends le polissage de Dragon Haven : lis docs/AI_POLISH_RESUME.md et continue. »
