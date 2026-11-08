# Polices embarquées — origine et licence

Les quatre familles sont **hébergées par nous** (`next/font/local`). Aucune
requête n'est faite vers `fonts.googleapis.com` ni `fonts.gstatic.com` au
chargement d'une page : l'adresse IP d'un enfant ne part donc chez personne.
C'est la raison de l'auto-hébergement, pas une préférence de confort.

Les quatre sont sous **SIL Open Font License 1.1**, qui autorise l'usage, la
redistribution et l'embarquement dans un produit commercial. Le texte complet
de chaque licence est dans `licences/`.

| Famille               | Fichiers                                                                                       | Version récupérée                | Source                                          | Licence                                           |
| --------------------- | ---------------------------------------------------------------------------------------------- | -------------------------------- | ----------------------------------------------- | ------------------------------------------------- |
| Fraunces              | `fraunces-400-700-latin.woff2`, `fraunces-400-700-latin-ext.woff2` (variable, poids 400 à 700) | v38 (Google Fonts)               | `fonts.gstatic.com/s/fraunces/v38/`             | OFL 1.1 — `licences/Fraunces-OFL.txt`             |
| Lexend                | `lexend-400-700-latin.woff2`, `lexend-400-700-latin-ext.woff2` (variable, poids 400 à 700)     | v26 (Google Fonts)               | `fonts.gstatic.com/s/lexend/v26/`               | OFL 1.1 — `licences/Lexend-OFL.txt`               |
| Atkinson Hyperlegible | `atkinson-hyperlegible-{400,700}-latin{,-ext}.woff2`                                           | v12 (Google Fonts)               | `fonts.gstatic.com/s/atkinsonhyperlegible/v12/` | OFL 1.1 — `licences/AtkinsonHyperlegible-OFL.txt` |
| OpenDyslexic          | `opendyslexic-{400,700}-latin.woff2`                                                           | `@fontsource/opendyslexic@5.3.0` | `cdn.jsdelivr.net` (paquet npm, OFL-1.1)        | OFL 1.1 — `licences/OpenDyslexic-OFL.txt`         |

## Qui sert à quoi

- **Fraunces** : titres et moments clés **uniquement** (charte v2). Jamais un
  texte courant. Le fichier est l'instance variable, axe de poids seul : les
  axes `SOFT`, `WONK` et `opsz` de Fraunces ne sont pas pilotés, parce qu'un
  réglage de plus serait un réglage de plus à vérifier au contraste.
- **Lexend** : toute l'interface, et police de lecture par défaut.
- **Atkinson Hyperlegible** et **OpenDyslexic** : alternatives de confort de
  lecture, proposées dans les réglages de lecture. Aucune des deux n'est
  présentée comme un remède — il n'existe pas de police qui soigne la
  dyslexie. Ce qui aide, c'est de pouvoir essayer (ADR 0034).

Sous-ensembles retenus : `latin` et `latin-ext`. Le français a besoin des deux
(œ, ÿ, les capitales accentuées vivent dans `latin-ext`). OpenDyslexic n'est
distribué qu'en `latin` par Fontsource : acceptable, c'est une police de
confort de lecture, pas la police d'interface.

Le jour où l'arabe arrive, il faudra une famille arabe : aucune des quatre ne
couvre cette écriture. Fraunces non plus — c'est à savoir avant de promettre
des titres en arabe.
