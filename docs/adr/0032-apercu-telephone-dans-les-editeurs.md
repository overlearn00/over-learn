# ADR 0032 — Un aperçu à la taille d'un téléphone dans les éditeurs

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3d

## Contexte

Aïda écrit sur un ordinateur, dans un champ large. Les enfants lisent sur un
téléphone. Un paragraphe qui tient en quatre lignes à l'écran d'édition en fait
quatorze sur un écran de trois cent soixante-quinze pixels, et une consigne qui
semblait courte devient un mur.

Sans aperçu, la seule façon de le découvrir est de publier.

## Décision

### L'aperçu s'accroche au formulaire, il ne le remplace pas

Le formulaire reste rendu côté serveur et continue de marcher sans JavaScript.
Le composant d'aperçu s'accroche à lui par son identifiant et écoute l'événement
`input` : il ne contrôle aucun champ, ne remplace aucune valeur, et son absence
ne change rien à l'enregistrement.

C'est ce qui le rend acceptable : **l'aperçu est un bonus, pas une
dépendance.** Transformer l'éditeur en composant client pour obtenir un aperçu
aurait échangé une aide contre une fragilité.

### Il applique les réglages de confort de lecture

Taille, interligne, espacement des lettres — les mêmes quatre crans que l'enfant
peut choisir. C'est là que se voit le vrai risque : un texte lisible au réglage
par défaut peut devenir illisible au plus grand, et ce sont justement les
enfants dys qui l'utilisent.

### La largeur est un jeton

`preview.width`, dérivé d'une primitive `phoneWidth`. Les pixels écrits à la
main sont refusés par les barrières du projet, et c'est tant mieux : la largeur
de référence d'un téléphone est une décision de conception, pas une constante
perdue dans un fichier.

## Conséquences

- Les boutons de confort sont **hors** du formulaire : placés dedans, ils
  seraient envoyés avec l'exercice, et le réglage d'aperçu deviendrait une
  donnée du contenu.
- Les libellés sont passés en **texte** et non sous forme de traducteur : une
  fonction ne traverse pas la frontière serveur → client, React refuse de la
  sérialiser. Bonne contrainte — elle oblige à décider côté serveur quels
  textes ce composant a besoin de connaître, au lieu de lui donner accès à
  tous. Le même problème s'est posé pour le panneau d'import.
- L'aperçu montre les propositions remplies seulement : une proposition vide
  n'apparaît pas, comme chez l'enfant.
