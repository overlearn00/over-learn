# Recette I3 — l'entraînement de l'enfant sur iOS, 9 décembre 2026

Les cinq écrans de la phase I3 joués **sur la base de Recette**, avec des
**comptes éphémères** créés et effacés par `scripts/recette-ios.sh`, sur une
compilation **signée « Sign to Run Locally »** (sans quoi le trousseau est
inutilisable et la connexion automatique ne s'arme pas).

- Appareil : simulateur `iPhone 17 Pro` (`C09D4DD3-9536-4DC8-9912-9FBFD9766E96`).
- Projet : `rpqlcqtzoeqyaajoxlrz` (recette), vérifié par le script avant le
  moindre appel.
- Aucune écriture hors du compte éphémère : pas de migration, pas de `db push`,
  pas d'éditeur SQL (ADR 0064).

| Compte | Identifiant                            | Enfant         | Ce qu'il a servi                                              | Fin de vie                       |
| ------ | -------------------------------------- | -------------- | ------------------------------------------------------------- | -------------------------------- |
| A      | `66b3a4a8-237a-4e27-8b82-3e8262040b4d` | Lina, CM1      | gestes 1 à 5 : les états **vides**, l'aide, la porte du code  | effacé par le script, en cascade |
| B      | `76ceba2b-7648-4cb9-91fe-4f299752d605` | Noa, Quatrième | gestes 6 à 11 : la série entière et le test de positionnement | effacé par le script, en cascade |

**Pourquoi deux comptes et deux niveaux.** Le contenu de démonstration de la
Recette est publié en **Quatrième** et en Troisième ; il n'y a rien en CM1. Un
seul compte n'aurait donc montré que la moitié des écrans — et le niveau d'un
enfant ne se change que depuis l'espace parent, dont le code est tiré au hasard
par le script et n'est connu de personne. Les deux niveaux se complètent : le
premier prouve les états vides, le second les états pleins.

## Les onze gestes

### 1 — Créer le premier enfant, puis entrer en mode enfant

- **Attendu** : le prénom et le niveau suffisent ; « qui joue ? » montre la carte de l'enfant, et la toucher ouvre l'accueil enfant sans demander de code.
- **Observé** : conforme. « Profil enregistré. », puis « Salut Lina / Niveau : CM1 ».

### 2 — L'exercice du jour quand rien n'est publié pour le niveau

- **Attendu** : la carte du jour n'invente pas une série : elle dit qu'il n'y a rien, et ne propose pas « Commencer ».
- **Observé** : conforme. « Exercice du jour — Rien de nouveau aujourd'hui. Tu peux relire un cours. » C'est `daily_exercise` qui le dit, pas un calcul local.

### 3 — « Mes matières », puis une matière vide

- **Attendu** : les trois matières sont là ; toucher « Français » ouvre le choix **déjà filtré** sur cette matière, et la matière publiée mais vide pour ce niveau est **affichée** avec sa phrase, sans bouton.
- **Observé** : conforme. « S'entraîner / Niveau : CM1 / Choisis une matière », carte « Français — Il n'y a pas encore d'exercice pour ton niveau dans cette matière. » Aucun test de positionnement proposé : il n'y en a pas de publié en CM1, et l'écran ne l'invente pas.

### 4 — L'aide, depuis l'accueil, sans condition

- **Attendu** : un geste depuis l'accueil, aucun code, aucune confirmation, les trois numéros lisibles et appelables, et la phrase qui dit que l'application ne prévient personne.
- **Observé** : conforme. « Besoin d'aide ? », 119 / 3114 / 15 dans cet ordre, chacun avec ce qu'il est, puis « Over'learn ne lit pas ce que tu écris et ne prévient personne à ta place ».
- **Non vérifiable ici** : le simulateur n'a pas d'application Téléphone, donc toucher un numéro n'ouvre rien. Le lien `tel:` ne se vérifie que sur un appareil réel ; le geste a été fait, l'application n'a ni planté ni affiché d'erreur.

### 5 — Sortir du mode enfant

- **Attendu** : la sortie passe par le **code parental**, même si l'adulte vient de l'ouvrir, et l'écran dit pourquoi il le demande.
- **Observé** : conforme. Porte du code, « Vous ouvrez l'espace parent. Le mode enfant a été ouvert sur cet appareil : le code confirme qu'un adulte est revenu. », avec « Code oublié » et « Revenir au mode enfant ».
- **Arrêté là volontairement** : le code du compte éphémère est tiré au hasard par le script et **n'est connu de personne**, agent compris. Les deux issues de cette porte (code faux refusé, bon code ramenant à « qui joue ? » et non à l'espace parent) sont tenues par le test `testSortirDuModeEnfantRefuseUnCodeFauxPuisRamèneAuChoixDeProfil`, rejoué vert.

### 6 — L'exercice du jour quand il existe

- **Attendu** : la carte annonce la série, son compte de questions et sa durée, et porte le seul accent corail de l'écran.
- **Observé** : conforme. « Questions de Français — 2 questions · environ 3 min », bouton « Commencer ».

### 7 — Une réponse fausse, et ce qui reste

- **Attendu** : le serveur refuse, l'écran garde la question, dit combien d'essais restent, et **ne montre pas** l'explication.
- **Observé** : conforme. « Il te reste 1 essai. Relis la question, tu y es presque. » Le plafond vient de `max_tries` en base, la réponse choisie reste cochée, aucune explication n'est révélée.

### 8 — La bonne réponse, le verdict et l'explication

- **Attendu** : le verdict vient de `record_attempt`, l'explication s'affiche, la réponse est figée.
- **Observé** : conforme. « Bien vu ! / La bonne réponse : Je dois trouver deux idées qui se contredisent. / Pourquoi : … » puis « Question suivante ».

### 9 — La question suivante et la fin de série

- **Attendu** : « Question 2 sur 2 », la barre de progression avance, et l'écran de fin donne le score **de la base**.
- **Observé** : conforme. Fin : « Série terminée — Tout juste, du début à la fin. Bravo ! Tu as réussi 2 questions sur 2. »
- **À noter** : l'essai raté du geste 7 n'empêche pas le « tout juste ». C'est la règle du serveur (`child_metrics` compare les questions **résolues** aux questions **tentées**, pas les essais), et le web dit la même chose. Ce n'est pas un défaut : c'est une décision qui mérite d'être écrite, parce qu'un lecteur pressé la prendrait pour une erreur.

### 10 — L'accueil après la série

- **Attendu** : l'accueil ne repropose pas la série du jour comme si rien n'avait eu lieu.
- **Observé** : conforme. Pastille « Fait aujourd'hui », titre « Encore une série ? », « Cette fois en Français. », bouton « Faire une autre série ».

### 11 — Le test de positionnement

- **Attendu** : il apparaît dès qu'un exercice `positioning` est publié pour le niveau, il prend **toutes** les matières, et sa fin dit ce qui **ne change pas**.
- **Observé** : conforme, et c'est le geste qui prouve la séparation des types. Dans « Mathématiques », la carte du test est proposée (un `positioning` de maths est publié en Quatrième) **et** la matière Mathématiques annonce qu'elle n'a pas d'exercice d'entraînement : la question de positionnement ne tombe pas dans une série ordinaire. Le test pose « 15 % de 240, c'est combien ? », rend son explication, et la fin affiche « Tu as réussi 1 question sur 1. Ton niveau reste celui que ton parent a choisi. Ce test sert à savoir où tu en es, pas à te changer de classe. »

## Ce que cette recette ne couvre pas, et pourquoi

- **L'appel réel d'un numéro d'aide** : impossible sur simulateur (pas
  d'application Téléphone). À vérifier sur un appareil réel au lot I7.
- **Le mur d'accès** (abonnement expiré) : la Recette ne porte pas de compte au
  statut `canceled`, et en fabriquer un demanderait d'écrire dans la base hors
  du compte éphémère — donc hors du chemin autorisé. L'écran est tenu par le
  test `accessComesFromTheBase` et par la capture `abonnement-lecture-seule`.
- **La question sautée** (`OL012` / `skipped`) : aucun exercice n'a été dépublié
  pendant la série. Le chemin est tenu par les tests du kit.
- **Le second essai perdant** (plafond atteint sans trouver) : le contenu de
  démonstration n'a que deux essais, et la série aurait été close ; couvert par
  les tests du kit, pas par un geste.

## Nettoyage

Les deux comptes éphémères ont été effacés par le script, en cascade, à la fin
de chaque session. Le simulateur a été éteint. Aucun fichier temporaire n'a été
laissé dans le dépôt, aucun identifiant n'a été écrit où que ce soit : le mot de
passe et le code parental sont tirés au hasard par le script, employés dans son
propre processus, et perdus avec lui.
