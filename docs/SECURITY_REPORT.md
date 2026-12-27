# Sécurité et sauvegardes

Relecture complète du serveur le 2026-12-23 par un agent indépendant, en lecture seule. Corrections et tests le 2026-12-27. **Verdict : approuvé avec limites.**

Aucune façon trouvée de dupliquer de l'or, des dragons ou des œufs, ni d'envoyer un montant, une date ou un score que le serveur croirait. Cette conclusion vient de la lecture du code et de tests avec de faux magasins, pas d'une attaque sur un serveur en ligne.

## Comment le jeu se protège

- **Une seule porte d'entrée.** Toutes les demandes passent par `Dispatcher` : profil chargé, nom d'action connu, 0,1 s entre deux demandes, erreur attrapée. Les deux autres remotes (`State`, `Notify`) n'écoutent rien côté serveur.
- **Le client demande, le serveur calcule.** Prix, durées, tirages, combats et récompenses viennent du serveur et de `Config`. Les données touchées sont toujours celles du joueur qui demande.
- **Rien n'attend entre la vérification et le paiement**, dans aucune action qui touche à l'économie.
- **Sauvegardes** : verrou de session relu à chaque écriture ; sauvegarde écrite par une version plus récente jamais modifiée ; chargement ou migration en échec, le joueur joue sans rien écraser ; fermeture qui attend les écritures.
- **Classements** : écrits seulement après une sauvegarde réussie, jamais abaissés.
- **Surnoms** : filtrés à la saisie et à chaque arrivée, masqués si le filtre échoue.
- **Outils de test** (`DH_TestSave`, `DH_Debug`) : actifs dans Studio seulement. Aucun secret ni requête HTTP dans `src`.

## Rythme des actions

| Actions | Écart minimal |
|---|---|
| Achats (`buyEgg`, `buyGemEgg`, `buyPack`, `buySlot`, `expand`) | 0,4 s après un achat accepté |
| `move` | 0,4 s après un déplacement accepté |
| `visit`, `goHome` | 2 s |
| `renameDragon` | 60 s |
| `leaderboard` | 12 demandes par 10 s |
| `battleMove` | durée de l'animation |
| `setSettings` | 0,4 s, trois valeurs acceptées |
| Toutes les autres | 0,1 s |

## Défauts trouvés

| Gravité | Défaut | État |
|---|---|---|
| Important | `collect` donne au moins 1 XP, même pour une pièce : un script peut gagner des niveaux, donc des gemmes et une place dans le classement. | **Corrigé** le 2026-12-27 : 1 XP pour 25 or au total, changement n° 1 d'[ECONOMY_REPORT.md](ECONOMY_REPORT.md). |
| Important | `move` est gratuit et reconstruisait le bâtiment et ses dragons pour tous, dix fois par seconde. | **Corrigé** : 0,4 s entre deux, rien à refaire si la place ne change pas. |
| Mineur | Une action restait acceptée après le départ de la sauvegarde finale : le joueur voyait « réussi », rien n'était gardé. | **Corrigé** dans `Dispatcher`. |
| Mineur | Une sauvegarde abîmée à la main (pas une table) passait pour celle d'un nouveau joueur, puis était écrasée. | **Corrigé** : laissée telle quelle, le joueur joue sans enregistrer. |
| Mineur | Verrou gardé environ 12 s quand une partie non enregistrée se termine pendant qu'un retour attend. | **Corrigé** dans `ReleaseLock`. |

Tests ajoutés dans `DispatcherTests`, `SaveTests` et `BuildingTests`.

## Limites acceptées

- Un verrou repris de force (serveur qui ne répond plus) peut faire perdre jusqu'à 2 minutes de jeu.
- La durée d'un croisement laisse deviner son résultat, sauf quand Prismora est possible : la durée est alors la même pour tous.
- Rejouer les combats gagnés rapporte au plus 1 124 XP par heure (3 372 avant), une récompense par combat toutes les 30 min. Un script peut encore enchaîner les victoires faciles pour le compteur de victoires.
- Dans une sauvegarde par ailleurs lisible, un champ du mauvais type (par exemple `dragons` remplacé par du texte) reprend sa valeur de départ. Le jeu ne produit jamais ce cas : seulement une retouche à la main.

## À vérifier dans une vraie partie en ligne

Rien de ceci ne peut l'être dans Studio :
- le verrou entre deux vrais serveurs, un DataStore lent ou en panne, les budgets de requêtes ;
- la sauvegarde pendant « Shut down all servers » ;
- le filtre de texte réel, les vrais classements ;
- la charge avec six joueurs.

Avant la mise en ligne, déclarer aussi dans le Creator Dashboard le modèle de clé `User_{UserId}` pour les demandes d'effacement de données (sauvegarde et trois classements).
