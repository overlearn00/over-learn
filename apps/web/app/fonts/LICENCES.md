# Polices embarquées — origine et licence

Les trois familles sont **hébergées par nous** (`next/font/local`). Aucune
requête n'est faite vers `fonts.googleapis.com` ni `fonts.gstatic.com` au
chargement d'une page : l'adresse IP d'un enfant ne part donc chez personne.
C'est la raison de l'auto-hébergement, pas une préférence de confort.

Les trois sont sous **SIL Open Font License 1.1**, qui autorise l'usage, la
redistribution et l'embarquement dans un produit commercial. Le texte complet
de chaque licence est dans `licences/`.

| Famille               | Fichiers                                                                                   | Version récupérée                | Source                                          | Licence                                           |
| --------------------- | ------------------------------------------------------------------------------------------ | -------------------------------- | ----------------------------------------------- | ------------------------------------------------- |
| Lexend                | `lexend-400-700-latin.woff2`, `lexend-400-700-latin-ext.woff2` (variable, poids 400 à 700) | v26 (Google Fonts)               | `fonts.gstatic.com/s/lexend/v26/`               | OFL 1.1 — `licences/Lexend-OFL.txt`               |
| Atkinson Hyperlegible | `atkinson-hyperlegible-{400,700}-latin{,-ext}.woff2`                                       | v12 (Google Fonts)               | `fonts.gstatic.com/s/atkinsonhyperlegible/v12/` | OFL 1.1 — `licences/AtkinsonHyperlegible-OFL.txt` |
| OpenDyslexic          | `opendyslexic-{400,700}-latin.woff2`                                                       | `@fontsource/opendyslexic@5.3.0` | `cdn.jsdelivr.net` (paquet npm, OFL-1.1)        | OFL 1.1 — `licences/OpenDyslexic-OFL.txt`         |

Sous-ensembles retenus : `latin` et `latin-ext`. Le français a besoin des deux
(œ, ÿ, les capitales accentuées vivent dans `latin-ext`). OpenDyslexic n'est
distribué qu'en `latin` par Fontsource : acceptable, c'est une police de
confort de lecture, pas la police d'interface.

Le jour où l'arabe arrive, il faudra une famille arabe : aucune des trois ne
couvre cette écriture. OpenDyslexic non plus — c'est à savoir avant de
promettre le mode dys en arabe.
