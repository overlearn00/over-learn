# ADR 0077 — La parité des pièces d'avatar se tient à trois clients, par la même barrière

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A5 (Android)

## Le problème

L'[ADR 0051](0051-format-des-pieces-d-avatar-pour-le-natif.md) a décidé que
l'avatar n'est pas une image : c'est une composition de **formes**, désignées par
une clé (`avatar_items.shape_key`) qu'Aïda publie **en base**, et que chaque
client redessine dans sa technologie. Le web dessine en SVG, iOS en `Path`
SwiftUI, Android — depuis A5 — en `Path` Compose.

Le défaut que cela crée est silencieux, et c'est le pire genre : une pièce
publiée s'affiche sur un client et laisse un **trou** sur un autre. Aucune
erreur, aucun test qui tombe. Un enfant voit sa coiffure disparaître en passant
du téléphone de sa mère à la tablette de la maison.

La barrière `avatar-vocabulaire` (`scripts/check-avatar-shapes.mjs`) tenait ce
risque pour **deux** clients. A5 en ajoute un troisième. Laisser la barrière à
deux aurait voulu dire : le jour où Aïda publie une coiffure, la CI dit « web et
iOS d'accord » pendant qu'Android affiche un trou — et la barrière serait alors
pire que rien, parce qu'elle rassure.

## La décision

**La barrière est étendue au Kotlin, et le web reste la référence.** Elle lit
désormais trois vocabulaires et compare chaque client natif au web :

| ce qui est comparé                    | web                            | iOS                  | Android                                   |
| ------------------------------------- | ------------------------------ | -------------------- | ----------------------------------------- |
| coiffures, tenues, accessoires, fonds | `components/avatar.tsx`        | `AvatarShapes.swift` | `core/.../FormesDAvatar.kt`               |
| bornes des teints et des nuances      | expression régulière de la clé | `(1...8).contains`   | constantes `TEINTS`, `NUANCES_DE_CHEVEUX` |
| icônes de badge                       | `badge-icon.tsx`               | `BadgeViews.swift`   | `ui/enfant/ProgresEcran.kt`               |

Comparer les deux natifs **au web** plutôt qu'entre eux n'est pas un détail :
une pièce ajoutée sur iOS et sur Android mais pas sur le web resterait invisible
pour la famille qui ouvre le site, et c'est le client que tout le monde a. Un
écart entre iOS et Android se voit quand même, puisque chacun est comparé à la
même référence.

Trois conséquences pratiques :

1. **Le vocabulaire Kotlin est dans `:core`, pas dans l'écran.** Une clé de
   forme est un petit langage (`hair-long-t2` = une forme et une nuance), et un
   langage se teste sans appareil. Le dessin, lui, est de la présentation
   (`ui/enfant/AvatarDessin.kt`).
2. **Les bornes sont des constantes nommées** côté Kotlin (`TEINTS = 8`,
   `NUANCES_DE_CHEVEUX = 4`). La barrière les lit par leur nom : une borne
   écrite en chiffre au milieu d'une condition aurait obligé à reconnaître une
   expression, et une barrière qui devine finit par se tromper.
3. **Les icônes de badge sont converties depuis lucide, jamais recopiées**
   (`scripts/icones-android.mjs` lit le paquet installé et écrit des
   `VectorDrawable`). C'est la même règle que `ios-icones.mjs` : la géométrie ne
   peut pas diverger de celle du web, parce que personne ne la retape.

## Ce que la barrière ne voit PAS, et qui est écrit plutôt que caché

Elle compare des **noms**, pas des **tracés**. Les trois fichiers de dessin
portent les mêmes nombres dans le même repère de 120 × 120 — c'est la condition
pour qu'une retouche se compare ligne à ligne —, mais rien ne vérifie
automatiquement qu'un `quadraticTo` Compose dit la même courbe que le `Q` du
SVG. Un tracé retouché d'un seul côté passerait.

Elle ne lit pas non plus **la base** : la liste publiée vit dans Postgres, et une
barrière de CI sans base ne peut pas l'interroger. Une clé publiée sans dessin
reste donc à vérifier à la main avec Aïda.

## Pourquoi pas une donnée partagée tout de suite

C'est ce que l'ADR 0051 décide à terme : `packages/avatar/shapes.json`, lu par
les trois clients, et la recopie disparaît. Ce n'est pas fait ici parce que le
format demanderait un petit interpréteur de chemins dans chaque technologie
(SVG, SwiftUI, Compose), c'est-à-dire trois fois plus de code à écrire **et** à
tester que la barrière, pour un lot qui livrait trois écrans. La dette est donc
tenue, pas payée — et elle est nommée dans les trois fichiers de dessin.

## Conséquences

- `pnpm guards` échoue si un client gagne ou perd une pièce, une icône de badge
  ou une borne. Vérifié en retirant une coiffure, en ajoutant un accessoire et
  en changeant une borne côté Kotlin : les trois écarts sont signalés, avec le
  fichier à ouvrir.
- Ajouter une pièce demande désormais **trois** dessins et une régénération
  d'icônes, ou rien. C'est le coût assumé de l'option C, et il reste inférieur à
  celui d'un enfant qui perd sa coiffure sans que personne ne le sache.
