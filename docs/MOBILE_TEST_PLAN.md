# Plan de test : téléphone, tablette et manette

**État au 23 décembre 2026 : aucun appareil réel n'a été essayé.** Tout ce qui est noté « simulé » a été vu dans le simulateur de Studio, sur un ordinateur. Ce plan est à dérouler à la main avant toute sortie.

## Ce que ce plan demande

- Un vrai téléphone ne peut ouvrir que la version du jeu enregistrée chez Roblox et rendue jouable, au moins pour toi seul (expérience **privée**). C'est ta décision : rien n'est publié tant que tu ne le fais pas toi-même.
- Un téléphone modeste et un récent, si possible. Une tablette. Une manette Xbox ou PlayStation branchée à l'ordinateur.
- Compter 45 minutes par téléphone, 20 minutes pour la tablette, 30 minutes pour la manette.
- Noter pour chaque ligne : **oui**, **non**, et une capture d'écran quand c'est non.

## Déjà simulé

| Écran simulé | Résultat |
|---|---|
| Samsung Galaxy A06, paysage et portrait | aucun bouton de moins de 44 px, texte de 12 px au moins |
| iPhone 17, paysage et portrait | idem |
| iPad 10, paysage | idem, aucun bouton dans la zone du joystick |
| Ordinateur 1920 × 1080 et 1280 × 720 | inchangé par rapport à avant |
| Manette | sélection de départ, déplacement dans les menus et retour, en partie seulement : le bouton B, le bouton A et l'arrêt du personnage sous un menu ne se simulent pas |

## 1. Téléphone

### Démarrage et confort
| # | Faire | Attendu |
|---|---|---|
| 1 | Lancer le jeu, chronométrer jusqu'à pouvoir bouger | moins de 20 s en Wi-Fi |
| 2 | Regarder l'écran sans rien toucher | compteurs en haut à gauche, menus en haut à droite, rien sous le joystick ni sous le bouton de saut |
| 3 | Lire chaque compteur et chaque bouton à bout de bras | tout se lit sans plisser les yeux |
| 4 | Encoche, coins arrondis, barre du bas | rien n'est coupé, dans les deux sens de rotation |
| 5 | Tourner le téléphone, menu ouvert puis fermé | l'écran se replace, le menu reste ouvert, rien ne se superpose |
| 6 | Jouer 15 minutes | pas de surchauffe gênante, pas de fermeture, images fluides |

### Se déplacer
| # | Faire | Attendu |
|---|---|---|
| 7 | Marcher, sauter, tourner la caméra en même temps | aucun bouton du jeu ne se déclenche par erreur |
| 8 | Traverser un pont jusqu'à une autre île | le nom de l'île change, « 🏠 Home » apparaît |
| 9 | Regarder l'île de loin puis de près | les panneaux des bâtiments apparaissent en approchant, sans couvrir tout l'écran |

### Jouer
| # | Faire | Attendu |
|---|---|---|
| 10 | Récolter l'or d'un habitat | le compteur monte, un signe clair apparaît |
| 11 | Construire un bâtiment : choisir, déplacer au doigt, tourner, poser | le bâtiment suit le doigt, la caméra reste contrôlable, l'emplacement interdit se voit |
| 12 | Annuler une pose | l'or n'est pas dépensé |
| 13 | Planter puis récolter à la ferme, nourrir un dragon | l'action est faisable au pouce, le niveau change |
| 14 | Acheter un œuf, le faire éclore | l'animation reste fluide, le texte est lisible |
| 15 | Lancer un croisement au sanctuaire | les deux parents se choisissent sans erreur de toucher |
| 16 | Faire un combat entier à trois dragons | cartes de coup faciles à toucher, dégâts lisibles, bouton RUN demande confirmation |
| 17 | Gagner, puis perdre un combat | l'écran de résultat tient dans l'écran et se ferme |
| 18 | Réclamer une quête et le bonus du jour | la récompense est visible |
| 19 | Changer le surnom d'un dragon avec le clavier du téléphone | le clavier ne cache pas le champ, le nom est enregistré |
| 20 | Faire défiler la liste avec beaucoup de dragons, le livre, les classements | défilement souple, aucun bouton touché par erreur en glissant |
| 21 | Visiter l'île d'un autre joueur, mettre une note, revenir | le bouton de retour est toujours là |

### Coupures
| # | Faire | Attendu |
|---|---|---|
| 22 | Recevoir un appel ou passer à une autre application 30 s | le jeu reprend au même endroit |
| 23 | Couper le Wi-Fi 10 s | message de Roblox, puis reprise ou reconnexion sans perte |
| 24 | Fermer brutalement l'application juste après un achat, revenir | l'achat est là, l'or n'a pas été perdu en double |

## 2. Tablette

| # | Faire | Attendu |
|---|---|---|
| 25 | Ouvrir chaque menu une fois | rien ne passe sous la liste des joueurs de Roblox, en haut à droite |
| 26 | Marcher en tenant la tablette à deux mains | les menus en haut à droite restent accessibles au pouce |
| 27 | Refaire les lignes 11, 16 et 20 | même résultat |

## 3. Manette, sur ordinateur

| # | Faire | Attendu |
|---|---|---|
| 28 | Ouvrir un menu depuis le jeu | la sélection est visible tout de suite, avec un contour net |
| 29 | Parcourir chaque menu au stick et à la croix | chaque bouton est atteignable, la liste suit la sélection |
| 30 | Bouton B dans une fiche, puis dans une liste | retour à l'écran précédent, puis fermeture du menu |
| 31 | Stick et bouton A, un menu ouvert | le personnage ne bouge pas et ne saute pas |
| 32 | Poser un bâtiment | déplacement, rotation, pose et annulation possibles sans souris |
| 33 | Combat entier | la sélection revient sur une carte de coup à chaque tour |
| 34 | Interagir avec un panneau du monde | la touche affichée est celle de la manette |
| 35 | Débrancher la manette, menu ouvert | la souris reprend la main |

## 4. Mesures à noter

- Images par seconde et mémoire : menu Roblox du jeu, réglages, « Performance Stats ». À relever sur son île, puis au centre du monde, puis pendant un combat.
- Qualité graphique choisie automatiquement par le téléphone.
- Repères : 30 images par seconde au moins sur le téléphone modeste, 60 sur le récent.

## Quand une ligne échoue

Noter l'appareil, le sens de l'écran, la ligne, ce qui s'est passé et la capture. Une ligne ratée parmi 11, 16, 19, 24 ou 30 bloque la sortie : ce sont les gestes de base.
