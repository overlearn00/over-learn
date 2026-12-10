# Le logo d'Over'learn — « la bulle qui parle »

> Piste **C** de la planche des trois pistes, **choisie par Ibrahima et Aïda**.
> Les pistes A (monogramme OL) et B (logotype à visage) sont écartées, pas en
> attente. Le brief de reproduction est dans
> [`docs/brief-o1-logo.md`](../brief-o1-logo.md).

## Ce qu'il veut dire

Une **bulle de dialogue**, au fond corail, la pointe en bas à gauche. Dedans,
**OL** en encre d'indigo et, dessous, **un sourire**.

La bulle n'est pas un décor. Le geste central d'Over'learn est la
**reformulation** — « dis-le autrement » —, et une bulle de dialogue est
exactement ce qu'on dessine quand on parle de dire autrement. Le sourire, lui,
dit le **tuteur qui guide** : quelqu'un accompagne, personne ne corrige d'en
haut. Un enfant de CP ne lit pas cette phrase ; il voit une bouche qui sourit,
et c'est le même message.

**Un logo qui perd sa bulle ou son sourire a perdu la piste.** C'est la seule
chose que ce document interdit absolument.

## Les fichiers

Tous sont **générés** par `packages/brand/scripts/build.mjs` à partir de
`packages/brand/geometrie.mjs` (les formes) et de
`packages/design-tokens/tokens.json` (les couleurs). Aucun ne s'édite à la main :
la barrière `scripts/check-logo-tokens.mjs`, dans `pnpm guards`, les recalcule et
échoue sur le premier écart.

| Fichier                                                                        | À quoi il sert                                                   |
| ------------------------------------------------------------------------------ | ---------------------------------------------------------------- |
| `packages/brand/generated/logo.svg`                                            | la marque seule, thème clair — site, documents, impression       |
| `packages/brand/generated/logo-sombre.svg`                                     | la même, mode sombre (bulle en corail clair)                     |
| `packages/brand/generated/logo-mono.svg`                                       | une seule encre, prise sur le texte autour (`currentColor`)      |
| `packages/brand/generated/icone.svg`                                           | la tuile carrée d'icône, coupe « icône », thème clair            |
| `packages/brand/generated/icone-sombre.svg`                                    | la même, sur le fond sombre                                      |
| `packages/brand/generated/ios/AppIcon-1024.png`                                | iOS — 1024 × 1024, opaque, **sans canal alpha**, **angles vifs** |
| `packages/brand/generated/android/ic_launcher_*`                               | Android — icône adaptative (fond + premier plan + thématique)    |
| `apps/web/public/favicon.svg` · `.ico` · `icon-*.png` · `apple-touch-icon.png` | le site                                                          |

### Les deux coupes, et pourquoi il y en a deux

Une icône d'application **n'est pas le logo réduit**. À 32 px, un trait de
34 millièmes fait un pixel d'anticrénelage, et le sourire devient une tache
grise ; à 16 px, les deux lettres se touchent.

La coupe **« icône »** change donc deux choses, et seulement deux :

- le **sourire** passe de 34 à **50 millièmes** d'épaisseur ;
- le bloc **« OL + sourire »** est agrandi de **12 %** dans la bulle.

La bulle, la pointe, les lettres et leurs proportions ne bougent pas. La
différence se voit sur la planche de contrôle, section 4.

**Où le logo cesse d'être lisible** (preuve :
[`preuves/planche-controle.png`](preuves/planche-controle.png)) :

| Taille  | Ce qu'on voit encore                                             |
| ------- | ---------------------------------------------------------------- |
| ≥ 64 px | tout : bulle, pointe, « OL », sourire                            |
| 32 px   | la bulle et le « OL » ; le sourire ne tient que en coupe icône   |
| 16 px   | une bulle corail avec une marque sombre dedans — **plus de mot** |

À 16 px, la marque fonctionne comme **signal de couleur et de forme**, pas comme
lettres. C'est acceptable pour un onglet de navigateur ; ce n'est pas une taille
à laquelle on imprime le logo.

## Les couleurs

Trois tokens, et aucun autre. La chaîne complète, sans raccourci :

| Rôle                   | Token de composant | Token sémantique  | Clair     | Sombre    |
| ---------------------- | ------------------ | ----------------- | --------- | --------- |
| la bulle               | `logo.bubble`      | `brand.accent`    | `#E8735A` | `#F5A38F` |
| l'encre (OL + sourire) | `logo.on-bubble`   | `brand.on-accent` | `#1D2140` | `#1D2140` |
| la tuile d'icône       | `logo.tile`        | `surface.page`    | `#FAF7F2` | `#1A1830` |

### Le contraste, mesuré

Mesuré avec l'outil du projet (`packages/design-tokens/scripts/lib.mjs`, la même
fonction que `pnpm tokens:check`), pas estimé à l'œil.

| Paire                                                   | Rapport      | Seuil WCAG AA                          |
| ------------------------------------------------------- | ------------ | -------------------------------------- |
| **« OL » sur la bulle, clair** (`on-accent` / `accent`) | **5,23 : 1** | 4,5 (texte) — **passe**                |
| « OL » sur la bulle, sombre                             | 7,83 : 1     | 4,5 — passe                            |
| la bulle sur le papier chaud                            | 2,79 : 1     | 3 (objet graphique) — **ne passe pas** |
| la bulle sur le blanc pur                               | 2,99 : 1     | 3 — limite                             |
| la bulle sur l'indigo (`surface.inverse`)               | 4,03 : 1     | 3 — passe                              |
| la bulle sur le fond sombre                             | 8,64 : 1     | 3 — passe                              |

Trois choses à savoir, et la troisième est pour Aïda :

1. **L'encre du « OL » est `brand.on-accent` (indigo-deep `#1D2140`), pas
   `brand.primary` (indigo `#2E3457`).** La planche semblait porter l'indigo ;
   mesuré sur le corail, l'indigo donne **4,03 : 1**, sous le seuil de 4,5. Le
   système a déjà une réponse à « qu'est-ce qui se pose sur du corail » —
   `brand.on-accent` — et c'est la seule des deux qui passe AA. Aucune couleur
   n'a été inventée : les deux existaient, on a pris celle que la règle désigne.
2. **La bulle sur le papier chaud est à 2,79 : 1.** WCAG exempte explicitement
   les logotypes de toute exigence de contraste, donc rien n'est « non
   conforme » — mais la silhouette est _douce_ sur le papier, et c'est un fait,
   pas une impression. La tuile sombre (`icone-sombre.svg`) la rend franche.
   **C'est à Aïda de trancher** si la tuile d'icône doit rester le papier chaud
   ou passer sur un fond foncé ; les deux fichiers existent.
3. Aucune paire du logo n'a été ajoutée à `a11yPairs` : `brand.on-accent` sur
   `brand.accent` y est **déjà**, et c'est exactement la paire du logo.

## Où le logo s'emploie sur le web

Tranché par le lot O3 le 2026-12-10, raisonnement complet dans
[`docs/adr/0085`](../adr/0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md),
tenu par la barrière `scripts/check-logo-accent.mjs` (dans `pnpm guards`).

### La règle, en une phrase

**Dans l'interface, le symbole est MONOCHROME, et il vit dans la coquille, pas
dans le contenu.**

Monochrome ne veut pas dire gris : le contour prend `currentColor`, donc l'encre
du mot à côté de lui — indigo sur le papier, papier sur l'indigo. Le symbole et
le logotype sont toujours de la même encre.

La bulle **en couleur** continue de vivre là où rien ne lui dispute l'œil : la
favicon, les icônes d'application, les documents, l'impression.

### Où il apparaît, et où il n'apparaît pas

| Endroit                                           | Symbole | Pourquoi                                                                   |
| ------------------------------------------------- | ------- | -------------------------------------------------------------------------- |
| En-tête du site public (`site-shell.tsx`)         | **oui** | la porte d'entrée, en haut de page, une fois                               |
| Barre du haut de l'application (`top-bar.tsx`)    | **oui** | la seule ancre permanente de l'application, présente à toutes les largeurs |
| Pied de page du site public (`site-shell.tsx`)    | non     | l'en-tête de la MÊME page le porte déjà                                    |
| Panneau de marque de connexion (`auth-panel.tsx`) | non     | la barre du haut le porte ; et sous 1 024 px ce panneau n'existe pas       |
| Favicon, icônes iOS / Android                     | couleur | aucun bouton ne leur dispute l'accent                                      |

Chaque « non » est **déclaré avec sa raison** dans la liste `SANS_SYMBOLE` de
`scripts/check-logo-accent.mjs` : une absence non déclarée se lit comme un
oubli, et le lot suivant la comble.

### Comment le web lit le dessin

`apps/web/components/logo.tsx` importe
**`@over-learn/brand/web/marque`** — un module TypeScript **généré** par
`packages/brand/scripts/build.mjs`, au même titre que les SVG, et recalculé par
`scripts/check-logo-tokens.mjs`. Il n'expose que de la géométrie
(`MARQUE_VIEWBOX`, `MARQUE_TRACE`) : aucune couleur, puisque l'encre vient de la
page.

Pourquoi un module et non `<img src="logo-mono.svg">` : le symbole doit porter
`aria-hidden`, et une image ne laisse pas la page en décider. **Un seul nom
accessible** — c'est le MOT qui porte le nom du produit, lu depuis `ui_strings`
(`app.name`) ; le symbole est muet. Sans cela un lecteur d'écran annoncerait le
nom deux fois sur chaque en-tête.

### Le contraste du symbole, mesuré

Un symbole est un **objet graphique** (WCAG 1.4.11) : seuil 3 : 1. Mesuré avec
`packages/design-tokens/scripts/lib.mjs`.

| Fond                                      | Clair         | Sombre       |
| ----------------------------------------- | ------------- | ------------ |
| en-tête et barre du haut (`surface.card`) | **12,03 : 1** | **8,50 : 1** |
| page (`surface.page`)                     | 11,26 : 1     | 9,59 : 1     |
| indigo (`nav.bg`)                         | 11,26 : 1     | 14,62 : 1    |

Pour comparaison, la bulle **corail** au même endroit aurait donné **2,99 : 1**
en clair sur l'en-tête — sous le seuil.

### Les captures

[`docs/screens/logo-o3/`](../screens/logo-o3/) : l'accueil et la connexion, en
clair et en sombre, à 1 280 et 375 px, le verrou grossi dans la barre, et le
même au plus gros réglage de taille de texte du site (`--ol-text-scale` = 1,5).

## Les zones de protection

### Autour du logo

La charte v2 dit : **un espace au moins égal à la hauteur du « O »** tout autour.
Dans le repère du fichier (`0 0 1000 1010`), la hauteur du « O » vaut **284** —
soit **28 % de la largeur de la bulle** de marge franche sur les quatre côtés.
Rien ne s'y pose, pas même un trait de cadre.

### Android — l'icône adaptative

L'icône fait **108 dp**. Le système n'en montre jamais plus que les **72 dp**
centraux, et ses masques (cercle, carré arrondi, goutte) tiennent tous dans un
**cercle de 66 dp**.

La marque **entière, pointe comprise**, est donc **inscrite dans ce cercle de
66 dp** : sa diagonale vaut 66, exactement. Ce n'est pas une marge prise au
juger — c'est le calcul qui empêche la pointe de la bulle d'être rognée sur un
téléphone qui masque en cercle.

Preuve, les trois masques sur la même paire de calques :
[`preuves/android-masques.png`](preuves/android-masques.png).

### iOS

`AppIcon-1024.png` est livré **sans angles arrondis** et **sans canal alpha** :
iOS pose son propre masque, et une icône qui porte un canal alpha est refusée à
la soumission. Le fichier est vérifié à la génération (type de couleur PNG = 2,
RVB sans alpha) — ce n'est pas une promesse, c'est un contrôle.

## Ce qu'on n'a pas le droit d'en faire

- **Éditer un fichier de `packages/brand/generated/`.** Il sera écrasé, et la CI
  le dira avant.
- **Changer une couleur ailleurs que dans `tokens.json`.** Une teinte qui manque
  se décide avec Aïda, s'ajoute aux tokens, puis se régénère. Jamais l'inverse.
- **Retirer la pointe, ou le sourire.** Sans la pointe ce n'est plus une bulle ;
  sans le sourire ce n'est plus un tuteur. C'est tout ce qui fait la piste C.
- **Arrondir les angles d'une tuile d'icône.** iOS et Android posent les leurs,
  et le nôtre apparaîtrait dessous.
- **Déformer, incliner, mettre en dégradé, poser une ombre portée.** Le logo est
  plat, d'aplomb, en deux encres.
- **Recomposer le « OL » avec une police installée.** Les lettres sont des
  contours ; un `<text>` sortirait en Times sur une machine sans Fraunces.
- **Poser le logo en couleur sur un fond qui n'est pas dans le tableau de
  contraste ci-dessus.** Pour tout autre fond, c'est `logo-mono.svg`.

## Les lettres

« OL » est **Fraunces**, poids 700, taille optique 9, converti en contours
(`packages/brand/contours-ol.json`). Fraunces est sous **SIL Open Font
License 1.1** : l'OFL autorise l'usage, la modification et l'incorporation des
glyphes dans un produit commercial ; sa seule restriction porte sur la
redistribution de la police sous son nom réservé, ce que nous ne faisons pas.

**Pourquoi la taille optique 9 et non 144.** Fraunces affine ses déliés à mesure
que l'axe `opsz` monte. Un logo doit tenir à 16 px, où un délié fin disparaît :
l'instance la plus basse est la plus robuste. C'est un choix de lisibilité
assumé, qui s'écarte légèrement de la planche — rendue dans un navigateur avec
`font-optical-sizing: auto`, donc à une taille optique haute.

## D'où viennent les proportions

De la planche des trois pistes, mesurée au pixel (la bulle de la piste C y fait
102 px de large). Ramené à 1000 :

| Élément                       | Valeur relevée (repère 1000)   |
| ----------------------------- | ------------------------------ |
| corps de la bulle             | 1000 × 820                     |
| rayon des angles              | 216                            |
| base de la pointe             | de x = 240 à x = 450           |
| sommet de la pointe           | (196 ; 1010)                   |
| hauteur de capitale du « OL » | 284, ligne de base à y = 529   |
| sourire                       | corde 230, flèche 34, trait 34 |

Le sourire est un **arc de cercle** (centre 500 ; 457,5 — rayon 211,5) et non
une courbe de Bézier : le contour d'un arc épaissi est exactement deux arcs
concentriques et deux demi-cercles, ce qui permet à la variante monochrome de
le **découper** dans la bulle sans aucune approximation, avec le même tracé que
les variantes en couleur.

## Ce qui reste ouvert

- **La baseline** et la **taille minimale d'impression** : la charte les laisse
  ouvertes, et ce lot ne les tranche pas.
- **Le nom lui-même** reste à valider (INPI, domaine, stores). Il n'est écrit
  nulle part dans le code : il vient de `ui_strings` (clé `app.name`).
- **La couleur de la tuile d'icône** (papier chaud ou fond foncé) — voir le
  point 2 du contraste, ci-dessus.
