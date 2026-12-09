# Polices embarquées dans l'APK — origine et licence

Quatre familles voyagent dans l'application Android, dans `app/src/main/res/font/`.
Les quatre sont sous **SIL Open Font License 1.1**, qui autorise l'usage, la
redistribution, la modification et l'embarquement dans un produit commercial.

**Pourquoi ce fichier existe, et pourquoi il ne suffit pas.** L'OFL demande que
le texte de la licence accompagne la fonte **là où elle est distribuée** —
« in each copy ». Un APK est une copie ; un fichier Markdown dans le dépôt ne
voyage pas avec lui. Les quatre textes sont donc **embarqués dans
l'application** (`app/src/main/res/raw/licence_*.txt`) et **affichés** par
l'écran « Licences des polices » de l'espace parent (`LicencesEcran`, ouvert
depuis les réglages). C'est la solution d'iOS, reprise telle quelle. Ce fichier
n'est que le relevé pour qui lit le dépôt : origine, version, provenance.

**D'où viennent les `.ttf`.** Aucun n'a été téléchargé. Ils sont **dérivés**
des WOFF2 que le web sert déjà (`apps/web/app/fonts/`) par
`scripts/polices-android.py`, qui reconstruit le `sfnt` d'origine avec
`fontTools` — le chargeur de polices d'Android ne lit ni WOFF ni WOFF2. Même
fonte, même version, même provenance, **même licence**, et aucun appel réseau :
c'est l'adresse IP d'un enfant qui serait partie sinon.

| Famille               | Fichier(s) `res/font`                                           | Version                          | Source d'origine                                | Licence                                                            |
| --------------------- | --------------------------------------------------------------- | -------------------------------- | ----------------------------------------------- | ------------------------------------------------------------------ |
| Fraunces              | `overlearn_fraunces.ttf` (variable, `opsz` + `wght`)            | v38 (Google Fonts)               | `fonts.gstatic.com/s/fraunces/v38/`             | OFL 1.1 — `../web/app/fonts/licences/Fraunces-OFL.txt`             |
| Lexend                | `overlearn_lexend.ttf` (variable, `wght`)                       | v26 (Google Fonts)               | `fonts.gstatic.com/s/lexend/v26/`               | OFL 1.1 — `../web/app/fonts/licences/Lexend-OFL.txt`               |
| Atkinson Hyperlegible | `overlearn_atkinson.ttf`, `overlearn_atkinson_bold.ttf`         | v12 (Google Fonts)               | `fonts.gstatic.com/s/atkinsonhyperlegible/v12/` | OFL 1.1 — `../web/app/fonts/licences/AtkinsonHyperlegible-OFL.txt` |
| OpenDyslexic          | `overlearn_opendyslexic.ttf`, `overlearn_opendyslexic_bold.ttf` | `@fontsource/opendyslexic@5.3.0` | `cdn.jsdelivr.net` (paquet npm, OFL-1.1)        | OFL 1.1 — `../web/app/fonts/licences/OpenDyslexic-OFL.txt`         |

## Qui sert à quoi

- **Fraunces** : titres et moments clés **uniquement** (charte v2), jamais un
  texte courant. L'axe optique suit la taille réellement affichée, sinon un
  titre de 32 sp et un titre de carte de 20 sp partageraient le même dessin et
  l'un des deux serait faux.
- **Lexend** : toute l'interface, et police de lecture par défaut.
- **Atkinson Hyperlegible** et **OpenDyslexic** : alternatives de confort de
  lecture, proposées dans les réglages de lecture (ADR 0034). Aucune des deux
  n'est présentée comme un remède — il n'existe pas de police qui soigne la
  dyslexie. Ce qui aide, c'est de pouvoir essayer.

## Ce que le sous-ensemble embarqué ne couvre pas

Android embarque le sous-ensemble `latin` : mesuré, pas supposé — les 1116
textes français de `ui_strings` emploient 106 points de code distincts, tous
dans `latin`. Les fichiers `-latin-ext` de Google ne contiennent QUE les
caractères étendus, sans l'ASCII, et deux polices **variables** ne se
fusionnent pas (la table `VarStore` n'a pas de fusion).

`scripts/polices-android.py` échoue si une police d'**interface** manque un
signe du corpus, et **écrit** les signes qu'une police de **lecture** n'a pas :
Atkinson n'a ni `Ÿ` ni espace fine insécable (U+202F), OpenDyslexic n'a pas
l'insécable ordinaire (U+00A0). Android prend alors le glyphe dans la police
système, caractère par caractère : le mot reste lisible, d'un dessin un peu
différent, jamais un carré vide. C'est le comportement normal de la
plate-forme, pas un contournement — et refuser une police entière pour deux
signes priverait un enfant dys d'un réglage qui l'aide beaucoup plus que ces
deux signes ne le gênent.

## Les icônes : lucide, sous ISC (depuis A5)

| ce qui est embarqué                               | version             | licence | provenance                       |
| ------------------------------------------------- | ------------------- | ------- | -------------------------------- |
| 7 icônes de badge (`res/drawable/ic_badge_*.xml`) | lucide-react 1.70.0 | ISC     | `res/raw/licence_lucide_isc.txt` |

Jusqu'à A5, Android n'embarquait aucune icône, et ce document disait de ne pas
annoncer une licence pour des fichiers absents. A5 en embarque sept : les
badges ont une icône, et `badges.icon_name` est une donnée qu'Aïda remplit.

Elles ne sont **pas redessinées** : `scripts/icones-android.mjs` lit la
géométrie dans le paquet lucide installé — le même que le web et qu'iOS — et
écrit des `VectorDrawable`. Le script recopie la licence dans `res/raw` au
passage, et refuse une balise SVG qu'il ne sait pas convertir plutôt que de
laisser un dessin incomplet.

L'ISC demande une seule chose : que son texte accompagne les copies. L'écran de
licences de l'espace parent l'affiche à côté des quatre polices.

## La dette est fermée

L'écran de licences existe depuis le lot A4, celui qui embarque les polices de
confort : quatre fichiers au lieu de deux font de la mention une condition de
distribution, pas un confort à remettre à A7. Les libellés viennent de
`ui_strings` (`licences.menu`, `licences.title`, `licences.intro`, déjà en
base) ; le **texte des licences n'est pas traduit** — une licence est un
document juridique, et sa version opposable est celle de son auteur.
`LicencesTest` échoue si l'un des **cinq** fichiers manque ou est vide, si une
licence de police n'est pas le texte de l'OFL 1.1, ou si celle de lucide n'est
pas l'ISC.

Le jour où l'arabe arrive, il faudra une famille arabe : aucune des quatre ne
couvre cette écriture, Fraunces non plus.
