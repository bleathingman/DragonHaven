# Plan : jouer avec ses amis

## Dans le jeu
- Visiter l'île des joueurs du serveur, voir leur fiche, amis en tête de liste.
- Bouton « Invite friends » dans le menu Visit : la fenêtre d'invitation est celle de Roblox (`SocialService:PromptGameInvite`). Il n'apparaît que si Roblox autorise ce joueur, sur cet appareil. Aucune récompense.

## Plus tard : un plan seulement, rien n'est codé

| Idée | Ce qu'il faut | Risque principal | Avis |
|---|---|---|---|
| **Arriver sur l'île de l'ami qui invite** | l'identifiant de l'hôte dans l'invitation (`LaunchData`), relu et vérifié par le serveur | l'ami a pu partir : retomber sur sa propre île | à faire en premier, petit |
| **Rejoindre un ami sur un autre serveur** | sa place et son serveur, puis `TeleportService:TeleportAsync` | la sauvegarde doit être écrite avant le départ ; serveur plein ; jeu publié pour essayer | ensuite |
| **Visiter l'île d'un joueur absent** | lire sa sauvegarde sans prendre son verrou, et n'en montrer que la partie publique | coût en requêtes, données privées, ancienne version de sauvegarde | utile, mais lourd |
| **Cadeaux ou échanges** | transaction sur deux sauvegardes, historique, limites par jour | duplication et arnaques : le plus dangereux de la liste | pas avant une longue période en ligne |
| **Combat entre joueurs** | le calcul est déjà sur le serveur ; il manque l'invitation, le temps limite et l'abandon | équilibre : Prismora et les hauts niveaux écrasent le reste | amical, sans récompense, pour commencer |

Règles pour toutes : le serveur décide, rien ne dépend d'une valeur envoyée par le joueur, et une fonction ne sort que finie.
