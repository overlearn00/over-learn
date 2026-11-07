# ADR 0034 — Une image déposée est réencodée, pas nettoyée segment par segment

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 4
**Remplace :** la partie « retrait des métadonnées » de l'ADR 0031

## Contexte

La phase 3d retirait les métadonnées à la main : lecture de la structure du
JPEG, du PNG ou du WebP, puis recopie de tous les segments sauf ceux qui portent
la position GPS, l'appareil, la date et la vignette d'avant recadrage. Cent
lignes, sans dépendance, et le test prouvait que la chaîne cachée dans l'EXIF
n'était plus dans le fichier déposé.

Le code marchait. Il avait pourtant un défaut de principe, relevé à l'audit :
**il décidait, segment par segment, ce qui est une métadonnée.** Un format
évolue, un segment inconnu apparaît, et la liste devient fausse sans que rien ne
le signale. La liste était juste le jour où elle a été écrite ; rien ne garantit
qu'elle le reste.

## Décision

Le dépôt **réencode** l'image avec `sharp` (libvips) : les pixels sont décodés,
puis un fichier neuf est écrit.

La charge de la preuve est renversée. On ne retire plus ce qu'on a reconnu : on
garde ce qui est un pixel, et tout le reste disparaît par construction — y
compris ce qu'on n'avait pas prévu.

### Ce que cela apporte en plus du nettoyage

- **L'orientation.** Une photo prise de côté porte son orientation dans l'EXIF.
  L'ancien code retirait l'EXIF, donc l'image s'affichait couchée : on
  supprimait la donnée ET l'information utile. `rotate()` applique l'orientation
  aux pixels avant de la jeter.
- **Le type réel.** Le format enregistré est celui que le DÉCODEUR a reconnu,
  pas celui que le navigateur a annoncé. Un PNG renommé en `.jpg` est stocké
  comme un PNG : la fiche ne peut plus contredire le fichier.
- **Les bombes de décompression.** `limitInputPixels` refuse une image de trente
  mille pixels de côté AVANT d'allouer la mémoire qu'elle demanderait.

### Ce que cela coûte, et qui est assumé

- Une dépendance NATIVE de plus à surveiller. `sharp` est déjà dans l'arbre de
  dépendances de Next ; elle devient explicite.
- Une recompression : le fichier n'est plus octet pour octet celui qu'on a
  déposé. Pour des illustrations de textes d'enfants, c'est sans conséquence ;
  pour un produit photo, ce serait inacceptable.
- Un fichier qui ne se décode pas n'est plus déposé. C'est une amélioration, pas
  une perte : laisser passer ce qu'on ne sait pas nettoyer reviendrait à
  promettre un nettoyage qui n'a pas eu lieu.

## Conséquences

- Le test de bout en bout ne peut plus utiliser un squelette de JPEG fabriqué à
  la main : il n'est pas décodable, et serait refusé avec raison. Il construit
  donc une VRAIE image, avec `sharp`, et y écrit une chaîne reconnaissable dans
  l'EXIF. Le test vérifie ensuite deux choses : la chaîne n'est plus là, et il
  n'y a plus d'EXIF du tout.
- `apps/web/lib/image-metadata.ts` est supprimé. Son raisonnement, lui, reste
  lisible : il est dans l'ADR 0031 et dans l'historique.
- Le réglage de taille maximale (deux mégaoctets) ne change pas.
