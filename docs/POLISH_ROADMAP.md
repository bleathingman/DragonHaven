# Feuille de route du grand polissage

Ordre validé par les trois auditeurs le 2026-12-23. Les constats (H1, M4…) viennent de [PROJECT_AUDIT.md](PROJECT_AUDIT.md). Où on en est : [AI_POLISH_STATE.md](AI_POLISH_STATE.md). Règles et rôles des agents : [AI_POLISH_RESUME.md](AI_POLISH_RESUME.md).

## Ordre

| Tâche | Priorité | Constats | Dépend de | Fichiers | Agents A / B / C |
|---|---|---|---|---|---|
| **T01** Données et robustesse du serveur | 1 | H1, H5, M1, M20, L1 à L6 | – | `src/server`, `tests` | gameplay-serveur / relecteur-luau / fiabilité |
| **T02** Ailes d'Emberwing et de Solarius, étendue aux trois dragons S8 | 2 | M21 | – | `tools/blender`, `assets/models` | artiste-blender / QA 3D / animation et rendu |
| **T03** Interface : téléphone, tablette, manette | 3 | H2, M11 à M14, M17, M19, L8 à L10 | T01 | `src/client`, étiquettes de `PlotService` | ui-simulateur / relecteur-luau / ergonomie mobile |
| **T04** Parcours du nouveau joueur | 4 | H3, H4, M6 et M7 (indices), M10 | T03, puis T05 si l'accord est donné | `src/client`, un peu `src/server` | ui-simulateur / relecteur-luau / conception de jeu |
| **T05** Économie et progression | 4 | H6, H7, M2 à M6, M8, M9 | T01, accord de l'utilisateur | `Config`, `src/server`, `tests` | gameplay-serveur / relecteur-luau / conception de jeu |
| **T06** Performances | 5 | M18, L7, L11 | T03 | `src/client`, place Studio | gameplay-serveur / relecteur-luau / performance |
| **T07** Animations et sons | 6 | M15, M16, L12, L13 | T03 | `DragonProfiles`, `Sfx`, `src/client` | animation et son / relecteur-luau / expérience |
| **T08** Monde et ambiance | 6 | revue visuelle à faire | T06 | place Studio, `tools/studio` | décor / QA / direction artistique |
| **T09** Social | 7 | inviter un ami | T04 | `src/client`, `src/server` | gameplay-serveur / relecteur-luau / multijoueur |
| **T10** Dix espèces restantes | 2, en fond | standard des ailes et du style | T02 | `tools/blender`, `assets/models` | artiste-blender / QA 3D / animation et rendu |
| **T11** Rapports et préparation à la sortie | 8 | L14 à L17 | toutes | `docs` | rédaction / QA / sécurité |

**En parallèle** : T02 puis T10 (Blender seulement) avancent pendant les tâches de code. La proposition chiffrée de T05 se prépare pendant T01 ; elle ne touche à aucun fichier du jeu. Si l'utilisateur l'accepte, T05 passe avant T04, dont les objectifs dépendent des valeurs. Le reste se fait l'un après l'autre, car les fichiers sont les mêmes.

## Contenu et critères d'acceptation

Critères communs : tous les tests existants et nouveaux passent en Play avec une sauvegarde de test ; aucun défaut critique ou élevé ouvert ; documentation à jour ; copie datée à la fin.

### T01 Données et robustesse du serveur
- Un ancien serveur n'écrase jamais une sauvegarde plus récente ; le joueur lit un message clair. Un test échoue si du contenu enregistrable change sans monter `DataVersion`.
- Le dernier dragon et un parent en croisement ne peuvent pas être relâchés.
- Un départ et retour rapide ne retire pas le verrou de la nouvelle session.
- L1 à L4 corrigés.
- Nouvelles suites : chargement, enregistrement et verrou ; migrations 1 à 4 (jusqu'à la version 5) ; répartiteur d'actions ; quêtes, bonus et minuit ; dragons et œufs.
- Format des sauvegardes inchangé.

### T02 Ailes d'Emberwing et de Solarius, étendue à Thornback, Voltwing et Frostbite
- Voile bien visible de face et dans la caméra des menus, pas seulement de dessus.
- Ailes conformes à [DRAGON_WINGS.md](DRAGON_WINGS.md), ouvertes, rangées et en vol, aux trois âges.
- Corps, tête et couleurs identiques aux modèles approuvés. Nouveaux fichiers `_S8`, rien n'est écrasé.
- Planche montrée à l'utilisateur. **Son accord avant l'import.**

### T03 Interface : téléphone, tablette, manette
- D'abord, sortir des vues du script client dans des modules, sans rien changer à l'écran : il utilise 167 des 200 variables locales permises par Luau. Ordre : combat, quêtes, livre, puis les briques d'interface. À contrôler ensuite : les comptes à rebours et chaque bouton de retour.
- Au simulateur (petit et grand téléphone, tablette, deux sens) : boutons de 44 px au moins, aucun texte coupé ni illisible, actions principales visibles sans défiler, rien sous le joystick.
- À la manette : chaque menu s'ouvre, se parcourt et se ferme.
- Confirmation avant toute dépense de gemmes. Bandeau permanent si la partie n'est pas enregistrée.

### T04 Parcours du nouveau joueur
- Objectifs courts et visibles, du premier or au premier combat, déduits des compteurs existants.
- Avertissement avant un achat inutilisable. Avis quand un œuf ou un croisement est prêt.
- Indices sur les éléments et le niveau avant un combat trop dur.
- Parcours complet joué avec une sauvegarde neuve.

### T05 Économie et progression
- Proposition chiffrée par simulation, avant et après, pour chaque constat, tous les changements simulés ensemble. **Rien ne change sans accord.**
- À surveiller : gros versement d'or à la première connexion avec le nouveau plafond ; niveaux 2 à 5 toujours rapides ; niveaux gagnés par un simple changement de courbe.
- Après accord : valeurs dans `Config`, tests d'équilibre, [ECONOMY_REPORT.md](ECONOMY_REPORT.md) et [ARCHITECTURE.md](ARCHITECTURE.md) à jour.

### T06 Performances
- Mesures avant et après, dans les mêmes conditions, avec six îles remplies.
- Moins de pièces avec ombre ou contact inutile, moins de monde chargé d'un coup ; aucun changement visible à distance normale.

### T07 Animations et sons
- Plus de sursaut des ailes S7. Transitions sans saut.
- Un retour sonore pour chaque action importante, musique et ambiance discrètes, réglages du son. Uniquement des sons sous licence ; ceux qui manquent sont listés.

### T08 Monde et ambiance
- Revue des îles, des ponts, des habitats et de la lumière, captures avant et après. Copie du monde dans `ServerStorage.DH_Backup` avant tout changement.

### T09 Social
- Inviter un ami dans son serveur. Les autres fonctions (autre serveur, joueur absent, joueur contre joueur) reçoivent un plan, pas une version à moitié faite.

### T10 Dix espèces restantes
- Skydancer, Nightfang, Arcanis, Vaporis, Magmor, Cinderbloom, Mirescale, Lilyfin, Mossboulder, Prismora, par lots de trois ou quatre, selon [DRAGON_STYLES.md](DRAGON_STYLES.md). Planche et accord avant chaque import.

### T11 Rapports et préparation à la sortie
- `QA_REPORT`, `PERFORMANCE_REPORT`, `SECURITY_REPORT`, `MOBILE_TEST_PLAN`, `RELEASE_READINESS`. Le jeu reste non publié.

## Ce qui attend l'utilisateur

1. Import de Thornback, Voltwing et Frostbite, avec leurs nouvelles ailes, après les nouvelles planches.
2. Import des nouvelles ailes d'Emberwing et de Solarius, après leur planche.
3. Changements d'économie de T05.
4. Enregistrer les réglages du son dans la sauvegarde (T07).
5. Sort de la sauvegarde du développeur dans les classements, avant publication.
