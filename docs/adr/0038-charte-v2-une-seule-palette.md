# ADR 0038 — La charte v2 remplace les trois thèmes provisoires

Date : 2026-11-08 · Statut : accepté

## Contexte

La design v0 faisait coexister **trois palettes** dans `tokens.json`, choisies
sur une page `/dev/themes` derrière un drapeau d'environnement. C'était un
dispositif d'attente : la charte graphique n'existait pas, et inventer une
direction unique aurait coûté son remplacement complet.

Aïda a livré la **charte graphique v2** : palette, typographie, direction
d'avatar, règles d'accessibilité dys, ton de voix. Le choix est fait.

## Décision

**Une seule palette**, celle de la charte, et plus aucun mécanisme de choix.

Concrètement :

- `tokens.json` perd sa section `themes`. Les primitives de couleur
  redeviennent une table unique ; la couche `semantic.color` porte les deux
  **modes** (clair, sombre), qui ne sont pas un choix de direction mais une
  préférence système ;
- `/dev/themes`, `lib/design-theme.ts`, le cookie `ol_design_theme` et le
  drapeau `OVERLEARN_DEV_THEMES` sont supprimés ;
- `meta.isPlaceholderTheme` passe à `false`.

Les **trois couches** ne bougent pas : primitives → sémantiques → composants.
C'était l'enjeu de l'ADR 0003, et il n'a pas changé — la charte a remplacé des
valeurs, pas une architecture. C'est précisément ce que la design v0 cherchait
à rendre possible.

## Deux conséquences techniques qui ont coûté cher à trouver

**1. `@theme static`.** Tailwind v4 n'émet que les variables de thème qu'il
voit utilisées par une classe utilitaire. Les huit teints de peau de l'avatar,
lus uniquement par un attribut de composant, disparaissaient du CSS servi — et
la forme tombait en **noir**. Le bloc généré est donc `@theme static` : un
token déclaré existe à l'exécution, sans condition.

**2. `var()` en propriété CSS, jamais en attribut de présentation.** Un
`fill="var(--color-…)"` sur une forme SVG n'est pas résolu par les
navigateurs : la forme tombe en noir, elle aussi. L'avatar passe donc par
`style={{ fill: … }}`. Le défaut existait depuis la phase 2b sans que personne
ne le voie, parce que l'avatar de démonstration n'était jamais regardé de près.

## Ce que cela change pour la suite

Changer une couleur veut dire : modifier `tokens.json`, lancer
`pnpm tokens:build`, et vérifier que `pnpm tokens:check` reste vert. Rien
d'autre, nulle part. Les exports Swift et Kotlin suivent, et le jour où la
charte évolue (tests avec de vrais élèves, nouvelle version), c'est encore le
seul fichier à toucher.

Ce qui n'est **pas** décidé ici : le logotype définitif, la baseline et la
taille minimale du logo, que la charte laisse ouverts. Le logotype actuel est
le wordmark Fraunces avec l'apostrophe corail, et le nom vient de `ui_strings`
— en cas de changement de nom, « seuls le logotype et les textes sont à
modifier », comme le dit la charte.
