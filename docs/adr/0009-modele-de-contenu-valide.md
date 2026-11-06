# ADR 0009 — Contenu d'exercice en JSONB validé par schéma JSON

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Le premier modèle figeait trois colonnes (`prompt`, `choices`, `explanation`),
chacune en JSONB par langue. Deux faiblesses : le format des choix n'était
contrôlé que par un `jsonb_typeof` et un compte minimal, et un libellé pouvait
manquer dans une langue sans que rien ne le signale.

## Décision

Une seule colonne `content`, dont la forme est validée par un **schéma JSON
versionné** (`pg_jsonschema`), accompagnée de `schema_version`, `is_demo`,
`publish_at` et du statut `archived`. Le schéma vit dans
`packages/content-schema` et est **généré** en SQL.

## Pourquoi

- **La validation est en base**, donc elle s'applique aux trois clients et aux
  imports en masse, pas seulement à l'admin.
- **Le français reste obligatoire**, désormais exprimé par le schéma
  (`required: ["fr"]`) plutôt que par une contrainte écrite à la main.
- **Les libellés de choix sont traduisibles**, et une contrainte SQL
  supplémentaire vérifie que toutes les langues décrivent les mêmes
  identifiants de choix — ce qu'un schéma JSON ne peut pas exprimer, puisqu'il
  valide chaque langue isolément.
- **`schema_version` rend l'évolution explicite** : changer la forme du contenu
  veut dire nouvelle version et nouvelle migration, pas dérive silencieuse.

## Conséquences

- Une contrainte `CHECK` ne pouvant pas lire une table, le schéma est inscrit
  dans une fonction SQL `IMMUTABLE` générée depuis les fichiers JSON. La CI
  vérifie que le SQL généré correspond toujours aux schémas.
- `pg_jsonschema` devient une dépendance de la base. Elle est disponible sur
  Supabase ; l'extension est créée dans le schéma `extensions`.
- **`publish_at` est comparé à `now()`, pas à `app_now()`.** La publication est
  éditoriale et globale : si elle suivait l'heure d'un compte, un compte de
  test décalé de deux jours lirait un contenu non encore publié. Ce serait une
  fuite, pas une commodité de test.
