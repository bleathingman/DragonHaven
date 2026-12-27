# Reprendre le grand polissage

Pour continuer après une coupure (limite d'usage, fenêtre fermée, nouvelle conversation), envoyer à Claude Code, depuis le dossier du projet :

> **Reprends le polissage de Dragon Haven : lis docs/AI_POLISH_RESUME.md et continue.**

## Ce que fait la session qui reprend

1. Lire [AI_POLISH_STATE.md](AI_POLISH_STATE.md) (où on en est, prochaine action exacte), puis la fin de [AI_POLISH_LOG.md](AI_POLISH_LOG.md).
2. `git status` et `git log -3` sur la branche `feature/global-polish`, dans la copie de travail `.claude/worktrees/agent-aab3994aa834f6abd`. Le travail n'est **pas** commité : les fichiers modifiés et nouveaux sont normaux.
3. En cas de doute, comparer avec la dernière copie datée de `C:\Users\mathe\Desktop\Projects\DragonHaven_sauvegardes\`.
4. Relancer Rojo s'il est arrêté : `rojo serve` sur le `default.project.json` de la copie de travail, puis reconnecter le plugin dans Studio. **Avant d'accepter la synchronisation, vérifier que les changements vont des fichiers vers Studio.**
5. Continuer à la « prochaine action exacte », avec trois agents par tâche importante.

**Ne pas refaire une tâche terminée**, sauf preuve nouvelle (test qui échoue, défaut constaté) : la noter alors dans le journal avant de la rouvrir. Ne pas refaire l'audit : il est dans [PROJECT_AUDIT.md](PROJECT_AUDIT.md), l'ordre des travaux dans [POLISH_ROADMAP.md](POLISH_ROADMAP.md).

La demande complète de l'utilisateur est dans [AI_POLISH_PROMPT.md](AI_POLISH_PROMPT.md).

## Règles de l'utilisateur

- **Aucun commit, push ni fusion** : l'utilisateur les fera lui-même à la toute fin. À la place, après chaque étape finie : `sh /c/Users/mathe/Desktop/Projects/DragonHaven_sauvegardes/sauvegarder.sh <nom-etape>`.
- **Ne jamais publier** le jeu, ni pousser l'utilisateur à le faire.
- Demander son accord **avant** : remplacer un dragon approuvé, changer nettement l'économie, retirer une fonction, toucher au format des sauvegardes, changer l'identité d'une espèce, ajouter de l'argent réel, toute action irréversible.
- Lui parler en français, simplement. Textes du jeu en anglais ; code commenté et documentation en français.
- Ne jamais inventer un résultat de test, un identifiant d'asset Roblox ou un son. Dire ce qui n'a pas été vérifié.
- Ne jamais supprimer ni affaiblir un test pour le faire passer.

## Règles pour chaque agent

Trois rôles par tâche importante, tenus par trois agents différents :

| Rôle | Fait | Ne fait pas |
|---|---|---|
| **A, réalisateur** | analyse, code, tests, documentation, liste des fichiers modifiés | n'approuve pas son propre travail |
| **B, contrôle qualité indépendant** | lit les vrais fichiers, cherche bugs, régressions et failles, demande des corrections précises | ne modifie rien, ne se fie pas au résumé de A |
| **C, optimisation et expérience** | performance, lisibilité, mobile, cohérence visuelle, cas oubliés | ne modifie rien, ne répète pas les constats de B |

Une tâche finit en **APPROUVÉE**, **APPROUVÉE AVEC LIMITES DOCUMENTÉES** ou **REFUSÉE**. Pas d'approbation tant qu'il reste un défaut critique ou élevé.

**Fichiers**
- Ne modifier que les fichiers attribués. Un seul agent écrit dans un fichier à la fois.
- `src/` et `tests/` partent tout de suite dans Studio par Rojo : pas de fichier temporaire ni de code cassé dedans. Les fichiers temporaires vont dans le dossier de travail de la session.
- Interdit : `git commit`, `push`, `stash`, `reset`, `checkout`, `clean`, et supprimer ou écraser un fichier qu'on n'a pas créé. Les fichiers S2 à S6 non suivis par Git (essais de dragons) ne se touchent pas.
- Python seulement par Blender (`blender.exe -b --factory-startup -P script.py`).
- Les commandes lentes se découpent et se lancent en parallèle, pour finir en une minute environ, sans surcharger l'ordinateur.

**Studio** (un seul agent à la fois, désigné par l'orchestrateur)
- Identifiant : `list_roblox_studios`. Lire les guides Roblox utiles (`list_roblox_skills`, `get_best_practices`) avant d'écrire du code Roblox.
- Vérifier que Studio est en mode Edit. Une partie Play qu'on n'a pas lancée ne se touche pas.
- **Avant chaque Play** : en Edit, `game.ServerStorage:SetAttribute("DH_TestSave", true)`, lancer Play, puis vérifier dans la console la ligne « Sauvegarde de test en mémoire : la vraie n'est pas modifiée ». Si elle manque, arrêter tout de suite. Remettre ensuite l'attribut à `nil` en Edit.
- Jamais d'écriture dans un DataStore par les outils. Jamais de publication. L'enregistrement de la place est fait par l'orchestrateur.
- Ne pas modifier un script dans Studio : Rojo l'écraserait. Le monde (`Workspace.DragonHaven`) vit dans la place : en garder une copie dans `ServerStorage.DH_Backup` avant de le changer.
- À la fin : arrêter son Play, retirer ses objets temporaires.

**Tests** : `require(game.ServerStorage.DH_Tests.<Suite>)()` côté serveur, en Play. Les suites longues se lancent dans `task.spawn`, résultat dans un attribut de `ServerStorage`. Un test se compte seulement s'il a vraiment tourné.

## Reprise automatique : ce qui existe vraiment

Voir la partie « Reprise après une coupure » d'[AI_POLISH_STATE.md](AI_POLISH_STATE.md).
