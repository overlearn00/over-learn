# ADR 0041 — Les points de rupture sont des tokens, et la navigation change de forme à 1024 px

Date : 2026-11-08 · Statut : accepté

## Contexte

Jusqu'ici, Over'Learn n'avait qu'une mise en page : celle des maquettes
d'Aïda, c'est-à-dire un téléphone. Les écrans fonctionnaient sur un grand
écran, mais sans en profiter — et surtout, trois choses manquaient pour
pouvoir construire les écrans du plan design v2 :

1. **Aucun point de rupture nommé.** Le plan parle de 375, 768, 1024 et
   1440 px. Sans endroit unique pour ces quatre largeurs, chaque écran aurait
   écrit la sienne, et le projet se serait retrouvé avec `@media (min-width:
1000px)` à côté de `@media (min-width: 1024px)` — deux mises en page qui
   divergent de 24 pixels, donc une qui est fausse.
2. **Aucune largeur de contenu.** `.ol-page` était bornée à 64 rem, valeur
   choisie pour un formulaire. Une page d'administration avec un tableau y
   était à l'étroit.
3. **Dix-huit liens d'administration en une ligne**, posés au milieu du
   contenu de chaque écran, répétés à l'identique vingt-huit fois.

## Décision 1 — les points de rupture vivent dans `tokens.json`

Quatre tokens, et une seule façon de les lire :

```json
"breakpoint": { "xs": "23.4375rem", "md": "48rem", "lg": "64rem", "xl": "90rem" }
```

Le générateur les émet dans le namespace Tailwind `--breakpoint-*`, et la
palette de points de rupture par défaut de Tailwind est **remplacée**
(`--breakpoint-*: initial`), comme l'est déjà celle des couleurs. `sm:` n'existe
donc plus : une classe responsive ne peut viser qu'une des quatre largeurs de
référence.

Le CSS écrit à la main les lit avec la fonction `theme()` de Tailwind :

```css
@media (width >= theme(--breakpoint-lg)) { … }
```

**Pourquoi `theme()` et non `var()`** : une media query ne peut pas lire une
variable CSS — `@media (min-width: var(--x))` ne s'évalue pas. `theme()` est
résolu à la compilation, et la sortie contient bien `@media (min-width: 64rem)`.
C'est la seule mécanique qui permette de garder les points de rupture avec le
reste des tokens plutôt que dans un fichier à part.

**Pourquoi des rem et non des px** : dans une media query, le `rem` se mesure
sur la taille de police **initiale** du navigateur, et non sur celle de la
racine. Le réglage « taille du texte » d'Over'Learn, qui agit sur
`html { font-size }`, ne déplace donc aucun point de rupture — alors qu'un `em`
le ferait, et qu'un `px` ignorerait la préférence de taille du navigateur.

`xs` (375 px) n'est pas un point de rupture mais la base : la largeur la plus
étroite tenue. Rien ne doit déborder en dessous, ce que la phase G vérifiera
à 320 px.

## Décision 2 — l'échelle de titres est fluide, les tailles de corps ne le sont pas

Les quatre tailles de titre passent en `clamp()` : borne basse tenant sur
375 px, borne haute lue sur les maquettes. Les tailles de **corps** restent
fixes — un texte courant qui rétrécit avec la fenêtre finirait sous les 16 px
du minimum dys de la charte.

Les deux bornes du `clamp()` sont en rem, donc elles suivent le réglage de
taille de texte ; seul le terme central est en `vw`. C'est ce qui conserve le
zoom à 200 % exigé par WCAG 1.4.4 : avec une borne haute en px, le titre
cesserait de grandir dès que l'utilisateur agrandit.

## Décision 3 — à 1024 px, la navigation change de forme, pas de contenu

Le seuil `lg` est celui des **coquilles** :

|                | sous 1024 px                 | à partir de 1024 px      |
| -------------- | ---------------------------- | ------------------------ |
| Mode enfant    | barre d'onglets fixée en bas | colonne indigo à gauche  |
| Espace parent  | bande horizontale qui défile | colonne latérale         |
| Administration | bande horizontale qui défile | colonne latérale groupée |

C'est **le même balisage** dans les deux cas : un `<nav>` avec ses liens, et
seul le CSS change. Il n'y a donc pas deux navigations à tenir à jour, ni une
version mobile qui prend du retard sur l'autre.

Deux conséquences de forme, qui sont en réalité des règles :

- **La navigation est écrite avant le contenu dans le document.** Sur grand
  écran, l'ordre de tabulation suit ainsi l'ordre visuel (WCAG 2.4.3) ; sur
  téléphone, la barre est posée en bas par `position: fixed`, et l'ordre du
  document n'y change rien. Le lien d'évitement reste la façon d'aller droit
  au contenu.
- **Aucune commande ne passe sous une barre fixe.** La barre d'onglets du mode
  enfant est posée par-dessus le contenu : l'action collante d'un écran
  (`.ol-sticky-action`) s'arrête donc au-dessus d'elle, et retrouve le bas de
  l'écran quand la barre devient colonne. C'est écrit une fois, dans
  `globals.css`, et non écran par écran.

## Décision 4 — les icônes viennent d'un registre fermé

`lucide-react` (licence ISC), mais importé dans **un seul fichier**,
`components/icon.tsx`, qui expose `<Icon name="…" />`. Deux raisons :

1. **Une icône par idée.** Si « matières » prend `Shapes`, elle le prend
   partout. Un import libre dans chaque écran finirait par donner trois
   pictogrammes au même concept — et l'élève apprend le pictogramme avant le
   mot.
2. **Une seule licence à suivre.** Ce fichier est le seul à dépendre du jeu
   d'icônes, donc le seul à relire le jour où l'on en change.

Le `<svg>` est `aria-hidden` **sans exception** : une icône accompagne toujours
un libellé venu de `ui_strings`. Une icône seule serait intraduisible et
muette au lecteur d'écran.

Et **aucune icône directionnelle** dans le registre (flèche, chevron latéral) :
en arabe elle devrait se retourner, et une icône qui ne se retourne pas dit
l'inverse de ce qu'elle montre. Le seul chevron admis pointe vers le bas, qui
n'a pas de miroir.

## Ce que cette décision ne fait pas

- **Les groupes de la colonne d'administration n'ont pas d'intitulé affiché.**
  Il faudrait cinq nouvelles clés `ui_strings`, donc une migration — et la
  politique de fusion du plan design v2 réserve toute migration à l'audit. Les
  groupes sont séparés visuellement ; leurs titres arrivent avec la phase F,
  qui passe par l'audit de toute façon.
- **Le filtre par rôle de la colonne n'est pas une sécurité.** La barrière est
  `is_staff()` en base, les politiques RLS, et `requireStaff(...)` à l'entrée de
  chaque page. La colonne ne fait que ne pas proposer une porte qui se
  refermerait.
