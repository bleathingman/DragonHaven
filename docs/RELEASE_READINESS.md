# Prêt pour une sortie ?

2026-12-27. **Non publié.** Rien ne sera publié sans la décision de l'utilisateur.

**En bref : le jeu est prêt pour un essai privé, pas encore pour une sortie publique.** Aucun défaut critique ou élevé connu. Il manque des essais impossibles dans Studio : vrai téléphone, plusieurs joueurs, vraies sauvegardes en ligne.

## Critères du polissage

| Critère | État |
|---|---|
| Systèmes audités, défauts critiques et élevés corrigés | oui |
| Tests existants et nouveaux | oui, 398 sur 398 |
| Interface cohérente, début de partie guidé | oui |
| Dragons au niveau voulu | **en partie** : 7 espèces sur 17 |
| Ailes correctes | **en partie** : 5 espèces refaites ; Skydancer garde un défaut majeur |
| Sons, musique, réglages | oui, acceptés par l'utilisateur |
| Monde cohérent | oui |
| Économie équilibrée | oui, par simulation ; la fin de partie manque de choses à acheter |
| Téléphone, tablette, manette | revu dans le simulateur, **jamais sur un vrai appareil** |
| Multijoueur | code relu, **jamais essayé à plusieurs** |
| Sauvegardes et autorité du serveur | oui, par tests et relecture |
| Documentation à jour | oui |
| Rien de publié | oui |

## Avant un essai privé

1. Commiter, pousser et fusionner la branche `feature/global-polish`.
2. Creator Dashboard : 6 joueurs au plus par serveur.
3. Creator Dashboard : déclarer la clé `User_{UserId}` pour les demandes d'effacement de données (la sauvegarde et les trois classements).
4. Garder l'expérience **privée**.

## Pendant l'essai privé

1. Le [plan de test](MOBILE_TEST_PLAN.md) : téléphone, tablette, manette.
2. À deux ou plus : visites, notes, classements, six îles occupées.
3. Quitter et revenir vite, changer de serveur, « Shut down all servers » : la partie doit revenir intacte.
4. Envoyer une vraie invitation à un ami.

## Avant une sortie publique

1. Décider si la sauvegarde du développeur reste dans les classements.
2. Retirer les anciennes copies de `ServerStorage.DH_Backup` et `DH_Import` : elles alourdissent la place. À faire après l'essai privé, avec l'accord de l'utilisateur.
3. Icône, images, description et questionnaire d'âge de l'expérience.

## Conseillé, pas obligatoire

- Refaire les dix autres dragons, Skydancer en premier ([plan](PLAN_DRAGONS_RESTANTS.md)).
- Ajouter du contenu de fin de partie : décorations, terrains, combats.
- Alléger les dragons, environ 25 000 triangles chacun, si le téléphone d'essai peine.

## À savoir

La sauvegarde passe en **version 6**. Dès qu'une partie est ouverte avec cette version, l'ancien code (branche `main` avant la fusion) refuse de la charger, sans l'abîmer. Il faut donc fusionner avant de rouvrir l'ancienne version.
