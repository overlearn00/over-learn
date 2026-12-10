# `@over-learn/brand` — le logo, en fichiers

Le logo d'Over'learn, « **la bulle qui parle** » : une bulle de dialogue corail,
« OL » en encre d'indigo, un sourire dessous. Ce que le dessin veut dire, ses
zones de protection et ce qu'on n'a pas le droit d'en faire sont dans
[`docs/design/logo.md`](../../docs/design/logo.md). Ce fichier-ci dit comment le
paquet est fait et comment on le relance.

## La règle du paquet

**Aucun fichier de `generated/` ne s'édite à la main.** Ils sont écrits par
`scripts/build.mjs` à partir de deux sources, et de deux seulement :

| Source                               | Ce qu'elle décide              |
| ------------------------------------ | ------------------------------ |
| `geometrie.mjs`                      | les formes — et aucune couleur |
| `packages/design-tokens/tokens.json` | les couleurs — et aucune forme |

La barrière `scripts/check-logo-tokens.mjs` (dans `pnpm guards`) recalcule les
onze fichiers et échoue si l'un d'eux s'en écarte. Une retouche manuelle ne
survit donc pas à la CI, et c'est voulu.

## Relancer

```sh
node packages/brand/scripts/build.mjs    # les SVG et les XML Android (aucune dépendance)
node packages/brand/scripts/rendus.mjs   # les PNG, l'ICO et les planches de preuve (Chromium)
```

`rendus.mjs` emprunte le Chromium déjà installé pour Playwright. Il ne
télécharge rien et ne parle à aucun service : ni générateur d'image, ni police
sur un CDN.

## Les contours du « OL »

`contours-ol.json` porte les deux lettres de **Fraunces** converties en chemins
(poids 700, taille optique 9). C'est un fichier **source**, pas une sortie de
build : il a été extrait une fois par
`scripts/extraire-contours-fraunces.py`, qui demande `fonttools` et `brotli` —
volontairement hors des dépendances du dépôt, pour une extraction qui n'arrive
qu'au changement de police.

Fraunces est sous **SIL Open Font License 1.1**
(`apps/web/app/fonts/licences/Fraunces-OFL.txt`). L'OFL autorise l'usage, la
modification et l'incorporation des glyphes dans un produit, y compris
commercial ; sa seule restriction porte sur la redistribution de la POLICE sous
son nom réservé, ce que ce paquet ne fait pas.

## Ce que le paquet contient

```
generated/
  logo.svg                 marque seule, thème clair          (1000 × 1010)
  logo-sombre.svg          marque seule, thème sombre
  logo-mono.svg            une seule encre (currentColor), lettres découpées
  icone.svg                tuile carrée, coupe « icône »      (1024 × 1024)
  icone-sombre.svg         la même, thème sombre
  ios/AppIcon-1024.png     1024 × 1024, opaque, SANS canal alpha, angles vifs
  android/ic_launcher_{background,foreground}.{svg,xml}   108 dp, zone sûre 66 dp
  android/ic_launcher_monochrome.xml                      icône thématique Android 13
apps/web/public/
  favicon.svg  favicon.ico  apple-touch-icon.png  icon-192.png  icon-512.png
```
