# ADR 0058 — Le saut d'une question retirée et le niveau d'une série passent en base

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** avant I3 (entraînement)

## Contexte

Le relevé de la phase I0 (`docs/ios/logique-a-deplacer.md`) a trouvé sept
morceaux de logique encore écrits en TypeScript. Deux d'entre eux sont dans le
chemin de l'entraînement, donc sur la route de la phase I3 :

- **S5** — `answerAction` appelle `record_attempt`, et **sur l'erreur OL012**
  rappelle la fonction avec `p_outcome = 'skipped'` pour que la série continue.
  C'est la règle de produit « si Aïda dépublie un exercice pendant qu'un enfant
  est dessus, la question est sautée et la série continue », écrite dans un
  fichier `.ts`.
- **S4** — `startSessionAction` lit `children.level_code` et le repasse en
  `p_level_code`. La base le sait déjà : elle reçoit `p_child_id`.

`CLAUDE.md` tranche le premier : « une règle écrite côté web ne serait appliquée
que sur un client sur trois ». iOS devrait réécrire l'enchaînement, **avec la
reconnaissance du code d'erreur**, et un oubli ne se verrait pas en relecture :
il se verrait le jour où un enfant perd sa série entière — exactement le défaut
bloquant n° 1 de la recette du 11 novembre 2026.

Le second est un défaut de sécurité, pas seulement un aller-retour de trop : le
client **peut mentir**. `start_attempt_session` vérifiait la filiation de
l'enfant, jamais l'accord entre l'enfant et le niveau annoncé. Un
`p_level_code` forgé ouvrait donc une série d'un autre niveau — et le niveau de
la série **choisit les exercices posés** (`app/enfant/serie/[id]/page.tsx` le
passe à `listExercises`). Un enfant de CE2 pouvait se retrouver devant du CM2,
par une requête que rien ne refusait.

## Décision

Une migration (`20261129110000_skip_unpublished_and_level_from_child.sql`), deux
fonctions existantes modifiées, et les deux actions serveur ramenées à de
simples appels.

### 1. `record_attempt` gagne `p_skip_if_unpublished boolean default false`

À `true`, un exercice dépublié n'est plus un refus : la fonction écrit
elle-même la tentative `skipped`, **dans la même transaction**, et son retour le
dit (`outcome = 'skipped'`, plus `auto_skipped = true` pour distinguer un saut
décidé par la base d'un saut demandé par l'enfant).

**Pourquoi un argument, et non un changement de comportement.** C'était le point
à trancher. `record_attempt` n'est pas appelée qu'à cet endroit : les tests
pgTAP de la phase 2 (92, 93, 96, B6) **éprouvent un refus** sur un exercice
dépublié. Faire du saut le comportement par défaut ferait passer ce refus pour
un succès : les tests resteraient verts en ayant cessé de vérifier quoi que ce
soit — la pire panne possible d'une barrière, celle qui ne se voit pas. Le
défaut reste donc `false`, et seuls les écrans de série (web aujourd'hui, iOS
et Android demain) lèvent le drapeau.

Le drapeau ne regarde **que la publication**. Il n'ouvre ni un identifiant
d'exercice inventé (OL012 reste levé), ni le plafond d'essais (OL013 reste
levé), et il n'écrit ni réponse, ni heure de réponse, ni justesse sur la
question retirée. Un saut ne compte toujours dans aucun chiffre :
`child_metrics` n'agrège que les réponses.

Le nombre d'arguments change, donc la signature change : `create or replace`
aurait créé une **seconde** fonction, et un appel à sept arguments serait
devenu ambigu entre les deux. D'où le `drop function` puis les privilèges
reposés — le motif de `20261111140000` et de `20261106140200`.

### 2. `start_attempt_session` lit le niveau de l'enfant, et refuse un désaccord

`p_level_code` à `null` (ou vide) → la fonction lit `public.children.level_code`
elle-même. Un `p_level_code` fourni et **différent** de celui de l'enfant →
exception avec un nouveau code **`OL069`**, et sa ligne `ui_strings` en français
et en anglais.

**Pourquoi un refus et non un remplacement silencieux.** Remplacer sans rien
dire ferait marcher un client qui se trompe, et le laisserait croire qu'il a
ouvert la série qu'il demandait. Le désaccord serait alors découvert plus tard,
par un parent qui se demande pourquoi l'écran ne propose pas ce qu'il attendait
— une question sans réponse lisible, à des mois du code qui l'a causée. Le bon
moment pour l'apprendre est le **premier appel**, et c'est aussi le seul moment
où un développeur iOS peut corriger son appel en trente secondes.

**L'ordre des deux refus est volontaire** : la filiation (OL010) est vérifiée
**avant** le niveau. Sinon l'écart entre les deux messages dirait à l'appelant
si le niveau annoncé était le bon — donc le niveau d'un enfant qui ne le
regarde pas. Un test pgTAP tient cet ordre.

La signature ne change pas (`p_level_code` était déjà `default null`, personne
ne s'en servait), donc `create or replace` suffit et les privilèges de
`20261106170200` restent valables.

### 3. Les deux actions serveur deviennent de simples appels

`answerAction` passe `p_skip_if_unpublished: true`, perd son second appel et sa
reconnaissance d'OL012 : elle lit `outcome` et choisit son message.
`startSessionAction` perd sa lecture de `children`.

Une seule chose est conservée côté web, et ce n'en est pas une règle : un refus
OL010 à l'ouverture d'une série renvoie à « qui joue ? ». La lecture retirée
servait aussi à cela — un profil supprimé sur un autre appareil laisse derrière
lui un cookie qui le désigne encore. C'est une **navigation**, pas une
décision : le refus, lui, est entier en base, et les trois clients le reçoivent.

## Conséquences

- iOS appelle `record_attempt` une fois par réponse, avec un drapeau, et n'a
  aucun code d'erreur à rattraper pour que la série continue.
- iOS n'envoie plus de niveau du tout : un argument de moins à se tromper, un
  aller-retour de moins au démarrage d'une série.
- Un client (actuel ou futur, honnête ou modifié) ne peut plus ouvrir une série
  d'un niveau qui n'est pas celui de l'enfant.
- Deux retours de `record_attempt` s'enrichissent (`auto_skipped`) : un client
  qui ne lit pas cette clé continue de fonctionner, et `outcome` suffit à ne
  jamais bloquer une série.
- La signature de `record_attempt` change : tout appelant positionnel à sept
  arguments continue de marcher (le huitième a un défaut), mais une
  réapplication de migrations dans le désordre échouerait — comme pour tout
  `drop function` du dépôt.

## Ce qui a été écarté

- **Changer le comportement par défaut de `record_attempt`** : des tests
  verts qui ne vérifient plus rien (voir plus haut).
- **Un nouveau nom de fonction** (`record_attempt_in_series`) : deux fonctions
  à faire vivre, dont une à oublier de corriger.
- **Remplacer en silence un niveau faux** : un client qui se trompe doit
  l'apprendre.
- **Retirer `p_level_code`** : la série de positionnement pourra un jour
  s'ouvrir sur un niveau choisi (« essayer le niveau suivant »), et l'argument
  est le bon endroit pour cela. Il reste, simplement il ne mène plus nulle part
  sans l'accord de l'enfant.

## Suites

- Le drapeau est levé par le web dans cette PR. iOS le lèvera en I3, et le
  document de parité (`docs/ios/parite.md`) décrit déjà l'écriture à faire.
- Il reste un déplacement dans le relevé I0 : **S1** (les préférences de
  lecture, PR A), à faire avant I4.
