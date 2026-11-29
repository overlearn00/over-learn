# ADR 0052 — Les quatre polices peuvent être embarquées dans l'application

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0

## Contexte

Le plan iOS demande d'embarquer Fraunces, Lexend, OpenDyslexic et Atkinson
Hyperlegible, et de **vérifier que chaque licence autorise l'embarquement** avant
de l'écrire. Embarquer une police dans une application distribuée sur l'App
Store est une **redistribution** du logiciel de fonte : ce n'est pas la même
chose que la servir depuis notre serveur, et une licence peut autoriser l'un
sans l'autre.

Le web les auto-héberge déjà (`apps/web/app/fonts/`,
[ADR 0037](0037-trois-themes-provisoires-et-polices-auto-hebergees.md)), pour
qu'aucune adresse IP d'enfant ne parte chez Google. Les fichiers et leurs
licences sont donc dans le dépôt, et c'est là qu'il faut vérifier — avant toute
recherche sur le web.

## Ce que le dépôt dit, police par police

Vérifié dans `apps/web/app/fonts/licences/`, en lisant les textes :

| Famille                   | Licence     | Avis de droit d'auteur, tel qu'écrit dans le fichier                                        | Nom de fonte réservé      |
| ------------------------- | ----------- | ------------------------------------------------------------------------------------------- | ------------------------- |
| **Fraunces**              | SIL OFL 1.1 | « Copyright 2018 The Fraunces Project Authors (https://github.com/undercasetype/Fraunces) » | aucun                     |
| **Lexend**                | SIL OFL 1.1 | « Copyright 2018 The Lexend Project Authors (https://github.com/googlefonts/lexend) »       | **« RevReading Lexend »** |
| **Atkinson Hyperlegible** | SIL OFL 1.1 | « Copyright 2020 Braille Institute of America, Inc. »                                       | aucun                     |
| **OpenDyslexic**          | SIL OFL 1.1 | « Copyright (c) 2019-07-29, Abbie Gonzalez […] » et « Copyright (c) 12/2012 - 2019 »        | **« OpenDyslexic »**      |

Les quatre textes portent, mot pour mot, la clause qui répond à la question :

> « The fonts, including any derivative works, can be bundled, **embedded**,
> redistributed and/or sold with any software provided that any reserved names
> are not used by derivative works. »

et, dans le corps de la licence, l'autorisation 2 : « Original or Modified
Versions of the Font Software may be bundled, redistributed and/or sold with any
software, provided that each copy contains the above copyright notice and this
license. »

## Décision

**Les quatre familles sont embarquées dans l'application iOS**, sous SIL OFL
1.1, qui autorise explicitement l'embarquement dans un logiciel, y compris
commercial. Trois obligations en découlent, et elles sont la décision :

### 1. Chaque copie porte son avis et sa licence

L'OFL l'exige : « each copy contains the above copyright notice and this
license ». Concrètement, l'application embarque les **quatre textes de licence**
(les mêmes fichiers que `apps/web/app/fonts/licences/`) et un écran les rend
lisibles — avec l'avis ISC de lucide
([ADR 0051](0051-format-des-pieces-d-avatar-pour-le-natif.md)). Une ligne
« Polices » dans les mentions, pas un fichier caché dans le bundle que personne
n'atteint.

### 2. Les fichiers embarqués sont les fichiers **amont, non modifiés**

Sur iOS, on embarque les `.ttf` / `.otf` d'origine (variables pour Fraunces et
Lexend, statiques pour les deux autres), **sans sous-ensembles**.

**Pourquoi ce point mérite une décision.** L'OFL autorise la modification, mais
une version modifiée — et un **sous-ensemble en est une** — ne peut pas porter un
**nom de fonte réservé**. Deux de nos quatre familles en ont un : « OpenDyslexic »
et « RevReading Lexend ». Embarquer les fichiers amont intacts referme la
question : il n'y a pas de version modifiée, donc pas de nom à renommer.

Au passage : les `.woff2` du web **sont** des sous-ensembles (`latin`,
`latin-ext`), produits en amont par Google Fonts et Fontsource. Ce sont des
fichiers que ces projets distribuent eux-mêmes ; la question du nom réservé
leur revient, et non à nous qui les redistribuons telles qu'elles nous sont
données. Ce document la **relève** sans la trancher : ce n'est pas le sujet de
I0, et cela ne touche pas iOS, qui n'embarque pas de sous-ensemble. À rouvrir si
quelqu'un veut un jour sous-ensembler lui-même pour gagner des mégaoctets.

### 3. Le poids est assumé

Les quatre familles pèsent quelques mégaoctets de plus dans le binaire, surtout
OpenDyslexic (ses `.woff2` font déjà 115 et 120 ko, et un `.ttf` non
sous-ensemblé pèse davantage). C'est le prix de trois polices de **confort de
lecture** au choix, qui est une promesse du produit
([ADR 0037](0037-trois-themes-provisoires-et-polices-auto-hebergees.md),
décision 2) et non une option décorative. Un téléchargement à la demande serait
un appel réseau pour lire un texte : non.

## Ce qui n'est pas confirmé, et doit le rester jusqu'à I1

- **Les numéros de version exacts** que nous embarquerons. Le web a pris Fraunces
  v38, Lexend v26, Atkinson Hyperlegible v12 (Google Fonts) et OpenDyslexic par
  `@fontsource/opendyslexic@5.3.0`, et `apps/web/app/fonts/LICENCES.md` les
  note. Pour iOS, les fichiers amont seront récupérés et leur version notée **au
  même endroit**, dans le même tableau. Tant que ce n'est pas fait, ce document
  ne prétend pas savoir laquelle.
- **La couverture de l'arabe** : aucune des quatre ne couvre cette écriture, et
  Fraunces non plus. Déjà écrit dans `LICENCES.md` et dans
  [l'ADR 0037](0037-trois-themes-provisoires-et-polices-auto-hebergees.md) ; à
  savoir avant de promettre le mode dys en arabe sur mobile, comme sur le web.
- **Les axes variables de Fraunces** (`SOFT`, `WONK`, `opsz`) ne sont pas
  pilotés sur le web, et ne le seront pas sur iOS : un réglage de plus serait un
  réglage de plus à vérifier au contraste.

## Conséquences

- `Info.plist` déclare les polices embarquées (`UIAppFonts`), et les noms
  **PostScript** servent à les nommer en Swift. Un nom de famille au lieu d'un
  nom PostScript est l'erreur classique : la police ne charge pas, et SwiftUI
  retombe silencieusement sur la police système. Une vérification visuelle en
  I1, sur capture.
- Les quatre polices passent par des **tokens** (`semantic.typography.font.*`),
  jamais nommées dans une vue — même règle que sur le web, où aucun composant ne
  nomme une police.
- **Fraunces pour les titres et les moments clés uniquement, Lexend pour tout le
  reste** : la règle de la charte s'applique à l'identique, et la barrière
  « rien en dur » n'existe pas (encore) côté Swift pour la faire respecter. En
  attendant, c'est la relecture de PR qui la tient — à noter comme candidat
  pour une barrière iOS plus tard.
- Android embarquera les mêmes fichiers amont, sous la même licence, avec la
  même obligation d'afficher les avis. À redire dans l'ADR Android.
