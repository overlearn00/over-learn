# ADR 0051 — L'avatar se redessine, les icônes s'embarquent en PDF vectoriel

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le plan iOS pose la question ainsi : « avatar asset format usable on iOS and
Android (SVG is not native in SwiftUI) : propose vector PDF or server-rendered
PNG, decide ». En lisant le code, la question change de forme, et il faut le
dire avant de décider.

**Il n'existe aucun fichier SVG d'avatar dans ce dépôt.**
`apps/web/components/avatar.tsx` (282 lignes) **dessine** les pièces : un
`<svg viewBox="0 0 120 120">` dont les formes sont écrites en JSX, et dont les
couleurs sont des variables de token, posées en **propriété CSS**
(`style={{ fill: … }}`) et non en attribut de présentation — un `fill="var(…)"`
n'est pas résolu par les navigateurs et la forme tombe en noir
([ADR 0038](0038-charte-v2-une-seule-palette.md)).

Le vocabulaire est petit et entièrement piloté par `avatar_items.shape_key`
([ADR 0020](0020-avatar-svg-tokenise.md)) :

- **teint** : `skin-1` … `skin-8` (huit nuances de la charte) ;
- **cheveux** : cinq formes (`court`, `long`, `boucle`, `tresses`, `foulard`) ×
  quatre nuances → `hair-long-t3` ;
- **tenue** : cinq palettes (`streetwear`, `gothique`, `classique`, `boheme`,
  `sportif`), **trois couleurs chacune** ;
- **accessoire** : `acc-lunettes`, `acc-casquette`, `acc-etoile`,
  `acc-medaille` ;
- **fond** : `bg-uni`, `bg-cercles`.

Il n'y a **pas d'avatar**, il y a une **composition** : jusqu'à cinq couches
superposées, dont les couleurs viennent du thème (donc changent en mode sombre)
et dont le teint est un axe indépendant. Et l'avatar est **sans visage**, par
décision.

La question n'est donc pas « convertir du SVG vers quoi », mais **« où vit la
géométrie, et qui applique la couleur »**.

## Les options, évaluées sur le vrai objet

### A. PDF vectoriel, une pièce par fichier

Le format recommandé par Apple pour un dessin vectoriel dans un catalogue
d'assets, et il s'adapte à toutes les échelles.

**Ce qui le disqualifie pour l'avatar** : un PDF porte **ses** couleurs. Un
catalogue d'assets ne sait teinter qu'une image **monochrome**
(`Template Image`, une seule couleur de tinte). Or une tenue a trois couleurs,
un avatar en a jusqu'à six, et toutes doivent suivre le mode clair / sombre. Il
faudrait donc un fichier par pièce **et par combinaison de couleurs** : les huit
teints, les quatre nuances de cheveux, les cinq tenues en deux modes. On
remplacerait un fichier de 282 lignes par plusieurs dizaines de binaires que
personne ne peut relire en revue de PR — et qu'il faudrait régénérer à chaque
retouche de la charte, sous peine que l'app et le web ne montrent pas le même
avatar.

### B. PNG rendu par le serveur

Une fonction qui compose l'avatar et rend une image.

**Ce qui le disqualifie** : l'avatar est affiché sur **presque tous** les écrans
de l'enfant — accueil, retour sur une réponse, fin de série, lecture,
progression, éditeur. Un appel réseau par affichage, avec des variantes par
taille d'écran, par mode et par densité, pour un dessin de six formes. Hors
ligne, l'enfant n'a plus d'avatar. Et un cache d'images à durée longue ferait
réapparaître un vieil avatar juste après que l'enfant l'a changé — c'est
exactement l'écran où il attend le contraire.

Ce serait, en plus, **du rendu de présentation déplacé sur le serveur**, alors
que le projet déplace la logique vers le serveur et garde la présentation au
client. Le mauvais sens.

### C. Redessiner les formes en SwiftUI, couleurs par tokens

Chaque clé de forme devient une `Shape` (ou une petite vue) qui lit ses couleurs
dans `OverLearnTheme`. Aucun fichier d'image, aucun réseau, aucune variante.

**Son coût, et il est réel** : la **géométrie** existe alors en deux langages
(trois avec Android). C'est de la duplication, et elle peut dériver : une
coiffure retouchée côté web ne suit pas.

## Décision

**Option C pour l'avatar**, et **option A pour les icônes**. Les deux objets
n'ont rien en commun, et les confondre est ce qui rendait la question difficile.

### 1. L'avatar : des formes redessinées, une géométrie décrite une fois

Les pièces sont redessinées en SwiftUI, et les couleurs viennent de
`OverLearnTheme` — donc du même `tokens.json` que le web, avec le même contrôle
de contraste en CI. Ce qui est dupliqué n'est **que** la géométrie, c'est-à-dire
de la présentation : `CLAUDE.md` interdit de dupliquer une **règle**, et
l'arrondi d'un chapeau n'en est pas une.

**Pour que la duplication ne dérive pas**, la géométrie cesse d'être écrite dans
du JSX et devient une **donnée partagée** :

```
packages/avatar/shapes.json     // { "hair-long": { "layers": [ { "d": "M…", "role": "hair" } ] }, … }
```

- une clé de forme → une liste de couches, chacune avec son chemin
  (`d`, syntaxe de chemin SVG, qui n'est pas propre au web) et son **rôle**
  (`skin`, `hair`, `outfit-1/2/3`, `line`, `bg`) ;
- le **rôle** décide de la couleur, lue dans les tokens par chaque plateforme.
  Aucune couleur dans le fichier : c'est ce qui permet au mode sombre et aux huit
  teints d'exister sans multiplier les fichiers ;
- le web lit ce fichier pour produire son `<svg>` ; iOS le lit pour construire
  ses `Path` ; Android fera de même.

**Ce n'est pas livré par I0, et ce n'est pas I1.** C'est un lot de la phase
**I5** (avatar et récompenses), avec une PR côté web qui remplace le JSX par une
lecture du fichier — à géométrie **inchangée**, captures avant/après à l'appui.
Jusque-là, I5 transcrit les formes à la main : c'est acceptable pour une
vingtaine de chemins, à condition que la PR qui le fait ouvre aussitôt le lot
« une géométrie, un fichier ».

**Une barrière à ajouter en I5** : un test qui vérifie que les clés de
`shapes.json` couvrent **toutes** les valeurs de `avatar_items.shape_key`
publiées en base. Aujourd'hui, une clé inconnue « ne dessine rien » — un trou
silencieux, acceptable sur le web, invisible en recette.

### 2. Les icônes : PDF vectoriel en image de gabarit

Les icônes d'interface (`components/icon.tsx`) et les icônes de badge
(`components/badge-icon.tsx`) ne sont **pas** dessinées par nous : elles viennent
de **lucide-react** (version 1.70.0, licence **ISC**, texte dans
`node_modules/.pnpm/lucide-react@1.70.0…/lucide-react/LICENSE`), qui autorise
l'usage, la copie, la modification et la distribution à la seule condition de
reproduire l'avis de droit d'auteur.

Celles-là sont **monochromes, sur une seule couche**. C'est le cas d'usage exact
du PDF vectoriel en image de gabarit : un fichier par icône dans le catalogue
d'assets, `Render As: Template Image`, teinté à l'exécution par un token. Les
SVG amont de lucide se convertissent en PDF sans perte.

**Pourquoi pas SF Symbols**, qui serait plus natif : les noms de badges sont des
**données** (`badges.icon_name`, choisies par Aïda depuis l'administration). Une
correspondance vers SF Symbols serait une seconde table à tenir, et un badge
créé demain avec un nom lucide n'aurait pas de symbole. Avec lucide embarqué,
les deux plateformes affichent la même icône pour le même nom — et le repli reste
le même qu'aujourd'hui : une médaille générique pour un nom inconnu, parce qu'un
badge s'affiche toujours avec une image.

La liste d'icônes embarquées doit donc couvrir au moins celles de
`BADGE_ICONS` (`sprout`, `target`, `compass`, `flame`, `book`, `medal`) plus le
repli (`award`), et celles de `components/icon.tsx` employées par les écrans de
la famille.

## Ce que cela change pour l'ADR 0020

[L'ADR 0020](0020-avatar-svg-tokenise.md) n'est **pas** révisée dans son fond :
« une pièce d'avatar est une clé de forme, dessinée à partir des design tokens ;
pas de fichier image » reste vrai, et sur trois plateformes. Elle gagne une
précision :

> La clé de forme reste une donnée en base ; **la géométrie derrière la clé
> devient une donnée du dépôt** (`packages/avatar/shapes.json`) au lieu d'être
> écrite dans un composant React. Le jour où un illustrateur livre, les dessins
> se branchent toujours sur les mêmes clés — et désormais au même endroit pour
> les trois plateformes.

La phrase de l'ADR 0020 « ajouter une pièce demande une clé de forme côté client
**et** une ligne en base » devient : « une entrée dans `shapes.json` et une
ligne en base ». C'est une amélioration franche : aujourd'hui, ajouter une pièce
demanderait **trois** modifications de code.

## Ce que cela change pour l'éditeur d'avatar de l'administration

**Rien de structurel, et c'était à vérifier.** `/admin/avatar` ne dessine pas :
il **liste et publie** (nom montré à l'enfant, ordre, badge qui débloque,
statut). Le dessin vient du composant, et ajouter une pièce demande déjà du
code — c'est écrit dans le fichier et c'est une limite connue, listée dans
`TACHES.md`.

Deux conséquences tout de même, et la première est un gain :

1. avec `shapes.json`, l'aperçu de l'administration, le mode enfant et l'app iOS
   lisent **la même** géométrie. Aujourd'hui, l'aperçu d'Aïda et une future app
   pourraient différer sans que personne ne le remarque ;
2. le rendu du simulateur (`/admin/simulation/enfant/[id]`, qui lit déjà
   `avatar_items.shape_key`) suit sans modification.

## Conséquences

- **I5 porte deux lots** : l'avatar natif (transcription), puis « une géométrie,
  un fichier » (web **et** iOS lisent `shapes.json`). Le second est une PR de
  refonte sans changement visuel, donc relisible sur captures.
- **I1 porte les icônes** : les PDF de gabarit et la table de correspondance des
  noms, puisque les premiers écrans en ont besoin.
- La licence **ISC** de lucide exige la reproduction de son avis de droit
  d'auteur : il rejoint les quatre licences de polices dans l'écran de mentions
  de l'app ([ADR 0052](0052-licences-des-polices-pour-l-embarquement.md)).
- Toujours **aucun visage** et **aucune image générée** : la décision de
  l'[ADR 0020](0020-avatar-svg-tokenise.md) tient, et un dessin natif ne la
  rouvre pas.
- Les pièces verrouillées restent **affichées et désactivées**, avec le badge
  qui les ouvre. Sur iOS, cela veut dire un état désactivé accessible à VoiceOver
  — « verrouillé, s'ouvre avec le badge X » — et non une pièce grisée muette.
