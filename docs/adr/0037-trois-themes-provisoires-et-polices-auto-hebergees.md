# ADR 0037 — Trois thèmes provisoires dans tokens.json, et polices auto-hébergées

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** design v0

## Contexte

Jusqu'ici, `CLAUDE.md` interdisait d'inventer une couleur de marque : le thème
était un gris neutre de remplacement, en attendant la charte graphique. Le
brief `docs/brief-design-v0.md` lève cette règle **pour un thème provisoire
seulement**, et demande trois directions complètes à comparer avant de choisir.

Toutes les autres règles tiennent : trois couches de tokens, rien en dur,
contraste AA vérifié par la CI, propriétés logiques, aucun traceur.

## Décision 1 — les trois thèmes vivent dans `tokens.json`, pas dans trois fichiers

`tokens.json` gagne une section `themes`. Chaque thème porte **ses primitives
de couleur** et **son remappage semantic** (clair et sombre). Tout le reste —
espaces, tailles, typographie, formes, durées, et la totalité des tokens de
composant — reste commun et hors des thèmes.

Pourquoi un seul fichier : la règle du projet dit « source unique :
`packages/design-tokens/tokens.json` ». Trois fichiers de palette auraient été
plus commodes à lire, et auraient fait de la règle une approximation. Surtout,
un thème qui ne contient que des couleurs ne **peut pas** déplacer une mise en
page : si l'écran bouge en changeant de thème, c'est un bug, pas un choix de
direction. C'est ce qui rend la comparaison honnête.

Le générateur refuse un thème dont les clés semantic diffèrent de celles du
thème par défaut. Sans ce contrôle, un token oublié dans un seul thème donnerait
une variable CSS non définie — donc un texte invisible — et personne ne le
verrait avant la capture d'écran.

### Le sélecteur CSS ne porte pas `:root`

Le CSS généré écrit `[data-design-theme='b']`, et non `:root[data-design-theme='b']`.
C'est ce qui permet à `/dev/themes` d'afficher les trois thèmes **côte à côte**
sur une même page, en clair et en sombre. Un thème n'est qu'un jeu de variables
de couleur ; rien n'exige qu'elles vivent sur le document.

### Le choix se fait dans un cookie non signé, derrière un drapeau

`OVERLEARN_DEV_THEMES=enabled` ouvre la page `/dev/themes` et la prise en compte
du cookie `ol_design_theme`. Fermé, l'application rend `meta.defaultTheme` et
l'attribut n'existe pas sur `<html>`.

Pas de signature de cookie, contrairement au verrou parental : signer sert à
empêcher un enfant de forcer un état qui lui donne un accès. Changer de couleur
ne donne accès à rien.

Le jour du choix, il restera un thème dans `tokens.json`, et le drapeau, le
cookie et la page disparaîtront.

## Décision 2 — Lexend en interface, trois polices de lecture au choix

La phase 0 avait tranché : Atkinson Hyperlegible partout, et **pas** de bascule
« police dys », au motif qu'un interrupteur qui ne change rien est une promesse
vide. Cette décision est révisée.

L'interface passe à **Lexend**, dessinée pour la vitesse de lecture.

Le confort de lecture devient un **choix** entre trois familles : Lexend
(défaut), Atkinson Hyperlegible (pensée pour la basse vision), OpenDyslexic. Le
réglage est enregistré dans `children.reading_preferences`, qui est un JSONB
libre : aucune migration de schéma, seulement des clés `ui_strings`.

Pourquoi revenir sur la phase 0 : le raisonnement d'alors était bon pour un
interrupteur à deux états dont l'un était déjà actif. Il ne tient plus dès qu'on
propose de vraies alternatives. Et la littérature ne montre pas qu'une police
« soigne » la dyslexie — y compris OpenDyslexic. Ce qui aide, c'est de pouvoir
essayer. On propose donc, sans promettre, et le défaut reste la police de
l'interface : changer de police est un acte volontaire.

## Décision 3 — les trois polices sont dans le dépôt

`next/font/local`, et non `next/font/google`. Les `.woff2` sont versionnés dans
`apps/web/app/fonts/`, avec leur provenance et leur licence dans
`app/fonts/LICENCES.md`.

Deux raisons, dans cet ordre :

1. **aucune adresse IP d'enfant ne part chez Google.** Le projet ne pose aucun
   traceur ; charger une police depuis `fonts.gstatic.com` à chaque page ferait
   exactement ce qu'on refuse par ailleurs.
2. le dépôt se reconstruit sans dépendre d'un tiers.

Les trois familles sont sous **SIL Open Font License 1.1**, qui autorise
l'usage, la redistribution et l'embarquement dans un produit commercial. Les
textes de licence sont dans `app/fonts/licences/`.

Les familles passent par `var(--ol-font-*)` dans `tokens.json` : `next/font`
pose ces variables sur `<html>`, et aucun composant ne nomme une police.

## Conséquences

- La CI vérifie désormais le contraste des **trois** thèmes, en clair et en
  sombre : 156 paires. Une palette qui ne passe pas AA ne peut pas être
  présentée au choix.
- Les stubs Swift et Kotlin exposent un enum par thème. L'export natif cassera
  ici, pas dans six mois.
- `isPlaceholderTheme` reste à `true` : ces palettes sont provisoires.
- Sous-ensembles embarqués : `latin` et `latin-ext`. **Aucune des trois familles
  ne couvre l'arabe** — à savoir avant de promettre le mode dys en arabe.
