# ADR 0044 — Le thème se choisit, et la charte n'a que trois teintes à distribuer

Date : 2026-11-25 · Statut : accepté

## Contexte

Retour de familles réelles, sur le site en ligne, iPhone, mode sombre : les
couleurs du bandeau vont, mais **à partir de la section des tarifs, « tout est
indigo »**. Deux causes, et elles n'ont rien à voir l'une avec l'autre.

**1. Le mode sombre n'était pas un choix.** L'application suivait
`prefers-color-scheme`, et rien d'autre. Un téléphone réglé en sombre affichait
donc l'application en sombre, sans recours — et c'est ce téléphone-là qui a
servi au retour. Personne ne pouvait comparer.

**2. L'alternance des bandes existait, entre deux indigos.** La page de vente
alternait bien une section sur deux : fond de page (`surface.page`) et bande
(`surface.sunken`). En mode clair, ce sont le papier chaud et la crème : l'écart
se voit. En mode sombre, ce sont `#1A1830` et `#2A2750` — deux indigos séparés
par un cheveu. Le rythme était écrit dans le code et absent de l'écran.

Et derrière les deux, une contrainte qu'il faut nommer une fois pour toutes :
**la charte v2 a quatre couleurs** — indigo, corail, lilas, or — et **le corail
est réservé au bouton qui fait avancer**, un par écran. Il en reste donc
**trois** pour distinguer des matières, des bandes de page et des accents.

## Décision

### Le thème est un réglage, et il est rendu par le serveur

Trois valeurs : `auto` (le défaut), `light`, `dark`. Posées dans un cookie de
première partie (`ol_theme`), lues dans `app/layout.tsx`, écrites en
`data-theme` sur `<html>`.

**Le serveur, et pas le navigateur.** Le HTML qui arrive porte déjà le mode,
donc le premier pixel peint est le bon. La seule autre voie — lire la
préférence en JavaScript après l'hydratation — repeint la page une fois, et
cela se voit. Le test `e2e/18-theme.spec.ts` ne le vérifie pas à l'oeil : il
demande le HTML brut au serveur et constate que l'attribut y est.

**Trois positions et non deux.** « Automatique » n'est pas « clair » : c'est
l'absence de choix. Un interrupteur à deux positions figerait un mode le jour
où l'on y touche une fois.

**Le mécanisme est celui de la charte**, déjà dans `tokens.css` : la media query
d'abord, l'attribut ensuite. Un seul changement au générateur — les deux blocs
forcés visent `[data-theme=…]` **sans** `:root`. Posés sur `<html>` ils font
exactement la même chose, mais sans `:root` ils marchent aussi sur un élément
quelconque : une page peut donc montrer les deux modes côte à côte, ce que fait
`/dev/couleurs`. Et le bloc « clair forcé » est désormais écrit en entier, au
lieu de reposer sur le seul `:not()` de la media query, qui ne sait neutraliser
la préférence système qu'à la racine.

**Le thème ne suit pas le compte parent, il suit l'appareil.** Un téléphone le
soir et un ordinateur en plein jour ne demandent pas la même chose ;
contrairement à la langue, qui est une propriété de la personne. Le thème de
l'**enfant**, lui, voyage avec ses préférences de lecture (`reading_preferences`,
un JSONB — donc aucune migration) : c'est son confort, et son frère garde le
sien sur la tablette partagée. Le cookie reste la source du rendu, parce que
`<html>` est posé avant qu'on sache quel enfant joue ; les deux se rejoignent
au moment où l'on entre en mode enfant.

### La couleur d'une matière suit son rang, jamais son nom

Trois teintes de composant — `subject.a` (indigo), `subject.b` (lilas),
`subject.c` (or) — attribuées par **l'ordre d'affichage** des matières
(`subjects.sort_order`), et non par une table « maths = or » écrite dans le
code. Les matières sont des données qu'Aïda crée et renomme : une table figée
dans le CSS n'aurait pas donné de couleur à la quatrième.

Conséquences assumées : au-delà de trois matières, le cycle recommence, et
réordonner les matières redistribue les couleurs. Dans les deux cas **le nom
reste écrit dans la pastille** — la couleur aide à retrouver, elle ne porte
jamais l'information seule.

### Ce que le contraste interdit, et qui a décidé de la forme

Les chiffres, calculés sur les primitives de la charte par
`packages/design-tokens/scripts/check-contrast.mjs` :

| rôle envisagé                                      | mode clair | verdict            |
| -------------------------------------------------- | ---------- | ------------------ |
| lilas en **texte** sur une carte                   | 4,32:1     | refusé (4,5 exigé) |
| or en **texte** ou en **trait** sur une carte      | 1,57:1     | refusé             |
| or en **remplissage** sur la piste crème           | 1,05:1     | refusé (3 exigé)   |
| or **en aplat**, glyphe indigo dessus              | 9,94:1     | accepté            |
| lilas en remplissage sur une piste **lilas clair** | 3,27:1     | accepté            |
| or en remplissage sur une piste **indigo**         | 9,94:1     | accepté            |

D'où trois formes, et elles ne sont pas décoratives :

- les icônes des bénéfices et les coches des formules sont des **disques en
  aplat** avec un glyphe sombre — le même procédé que le numéro des trois
  étapes ;
- une barre d'avancement teintée change **sa piste** et pas seulement son
  remplissage ;
- le lilas habille des **fonds** (la bande de la section des tarifs) et des
  **filets** (le panneau des mentions secondaires, posé SUR cette bande, où un
  aplat de la même teinte disparaissait), jamais des lettres.

### Ce qui n'est pas livré, et attend Aïda

`/dev/couleurs`, fermée par défaut (`OVERLEARN_COLOUR_PREVIEW`), hors de toute
navigation, montre les deux modes côte à côte et pose trois questions qui
demandent chacune **une couleur qui n'est pas dans la charte** :

1. l'or porte une matière **et** la réussite (séries, badges) — faut-il une
   quatrième couleur ?
2. en mode sombre, la charte n'a **qu'une** surface teintée (`#322C4D`), très
   proche du panneau sombre : la bande lilas y reste discrète, et c'est
   exactement ce que les familles ont signalé ;
3. un lilas légèrement plus foncé passerait la barre des 4,5:1 et pourrait
   devenir une couleur de texte.

Une couleur ne s'invente pas dans le code. Ces trois-là se décident avec Aïda,
puis s'ajoutent dans `tokens.json`.

## Conséquences

- Les primitives sont **inchangées** : seuls trois tokens semantic
  (`track.bg-alt`, `track.fill-alt`, `border.accent`) et vingt-cinq tokens de
  composant sont ajoutés, et quatre paires de plus sont contrôlées par la
  barrière de contraste de la CI.
- `color-scheme` suit le même mécanisme, sinon les listes déroulantes et les
  ascenseurs — ceux dont nous ne dessinons pas l'intérieur — restaient clairs
  sur fond sombre.
- En mode sombre, l'écart entre les deux bandes reste faible. Ce n'est pas un
  oubli : c'est la question 2 ci-dessus, et elle appartient à la charte.
