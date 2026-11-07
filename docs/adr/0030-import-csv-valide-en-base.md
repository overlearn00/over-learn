# ADR 0030 — L'import en masse est validé en base, ligne par ligne

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3d

## Contexte

Saisir deux cents exercices un par un dans un formulaire web n'est pas un
travail. Aïda prépare son contenu dans un tableur — c'est là qu'elle relit,
trie et corrige.

## Décision

### La validation vit en Postgres

`validate_content_import(kind, rows)` rend un rapport **ligne par ligne** sans
rien écrire. `import_content(kind, rows)` écrit les lignes valides.

Même règle que partout : iOS et Android importeront un jour, et une validation
écrite en TypeScript ne serait appliquée que sur un client sur trois.
L'application découpe le fichier et envoie des lignes JSON ; la base dit
lesquelles sont bonnes.

La validation est **rejouée** à l'import. Ce n'est pas de la méfiance envers
l'écran : entre le rapport et l'écriture, un thème a pu être supprimé ou un
identifiant pris par quelqu'un d'autre. Le rapport est une photographie,
l'écriture est un acte.

### Les messages sont des phrases françaises

« ligne 42 : le niveau cm5 n'existe pas » se lit ; `invalid_level_code` se
traduit. Même choix que le motif de non-publication de la phase 3a.

Les numéros de ligne sont ceux du **tableur** : la première ligne de données
est la 2, après l'en-tête. Un index de tableau obligerait à faire le calcul de
tête.

### Tout entre en brouillon

Sans exception. Importer n'est pas publier : deux cents lignes mises en ligne
d'un coup sans relecture seraient le contraire de ce que la phase 3a a mis en
place.

### Une fonction, donc une transaction

Si la dernière ligne échoue pour une raison qu'aucune validation n'avait vue,
rien n'est entré. Mieux vaut un import à refaire qu'un import à moitié fait.

### Le modèle et l'export partagent les colonnes de l'import

`content_import_columns(kind)` sert au modèle téléchargeable **et** à la
validation : ils ne peuvent pas diverger. L'export produit exactement ces
colonnes, donc on peut exporter, corriger dans un tableur et réimporter.

### L'écran d'import est le seul à exiger JavaScript

Lire un fichier, montrer un rapport, puis confirmer : trois étapes qui doivent
partager un état. Sans JavaScript, une action serveur se termine par une
redirection et ne peut pas afficher de rapport ; faire voyager le fichier deux
fois obligerait à le resélectionner, ce que le navigateur ne permet pas de
pré-remplir. Toutes les solutions sans JavaScript revenaient à inventer un
dépôt temporaire pour contourner une limite d'interface.

Ce qui ne change pas : **aucune règle n'est appliquée dans le navigateur.** Il
découpe le CSV et montre la réponse de Postgres.

## Conséquences

- Le CSV est lu et écrit à la main (soixante lignes) plutôt qu'avec une
  dépendance. Deux détails qui ne se devinent pas : la **marque d'ordre des
  octets** en tête, sans laquelle Excel lit en Latin-1 et affiche
  « Ã©lÃ¨ve » ; et le **point-virgule** à l'écriture, seul séparateur qu'Excel
  en français ouvre correctement. La lecture accepte les deux, plus la
  tabulation.
- La colonne `correct` est **vide à l'export** : depuis l'audit de la phase 2,
  `correct_choice_id` n'est pas lisible dans la table, même par un éditeur. La
  remplir demanderait un appel de fonction par ligne. L'écran le dit.
- Les propositions vides sont retirées à l'import et les identifiants
  recalculés par position — et **la bonne réponse suit le décalage**. Un
  exercice dont la proposition 2 est vide et la 3 remplie voit sa bonne réponse
  passer de `c` à `b`. Sans cela, elle désignerait une proposition disparue.
- **Un défaut trouvé par un test de bout en bout** : `createBrowserClient()`
  du paquet `db` lit `process.env[nom]`, un accès _dynamique_. Next.js ne
  remplace que les accès écrits en dur lors de la construction du bundle
  navigateur ; dans un composant client, `process.env` est donc vide et la
  fabrique lève « variable d'environnement manquante ». D'où
  `createBrowserClientWith(url, key)`, dont la page passe les deux valeurs.
