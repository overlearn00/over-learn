# ADR 0031 — Images : seau privé, métadonnées retirées, description obligatoire

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3d

## Contexte

La table `media` était reportée depuis la phase 2 parce qu'aucun écran
n'affichait d'image : l'avatar est en SVG tokenisé et les exercices sont
textuels. Elle arrive maintenant parce qu'un texte de lecture gagne à être
illustré.

## Décision

### Le seau est privé, les clients lisent par URL signée

Un seau public rendrait lisible par le monde entier tout ce qui y est déposé, y
compris une image en brouillon : le statut ne servirait alors à rien.

Le seau est privé, et la politique de lecture n'ouvre que les fichiers **dont
la fiche est publiée** :

```sql
exists (select 1 from public.media m
         where m.path = storage.objects.name and m.status = 'published')
```

Les écrans demandent une URL signée **avec la session du visiteur**, donc la
RLS s'applique. Conséquence voulue : les adresses expirent au bout d'une heure,
et une image ne circule pas hors du produit.

L'administration passe par le **même** chemin : s'il n'y a pas d'aperçu dans
l'admin, il n'y en aura pas côté enfant, et c'est l'information qu'on veut voir
tout de suite.

### Les types et la taille sont dans le seau

`allowed_mime_types` et `file_size_limit` sur le seau, en plus des contraintes
de la table. Un contrôle côté application se contourne en appelant l'API de
stockage directement.

### Les métadonnées sont retirées AVANT le dépôt

Une photo prise au téléphone porte la position GPS, la date, le modèle de
l'appareil, parfois le nom du propriétaire, et une vignette qui peut montrer
l'image **avant recadrage**. Publier une illustration pour un texte d'enfants
ne doit pas publier le jardin de celui qui l'a prise.

Le retrait vit dans l'application, parce qu'il faut lire les octets du fichier.
Sans dépendance : JPEG (segments APP1–APP15 et COM retirés, APP0/JFIF
conservé), PNG (`tEXt`, `zTXt`, `iTXt`, `eXIf`, `tIME`, `dSIG`), WebP (`EXIF`,
`XMP `, avec réécriture de la taille RIFF). Les pixels ne sont pas touchés : on
retire des segments et on recopie le reste.

**Avant** le dépôt, et c'est tout l'intérêt : une image déposée puis nettoyée
aurait existé, ne serait-ce qu'un instant, avec sa position GPS dans un
stockage dont on fabrique des adresses signées.

Un fichier dont la structure ne correspond pas à son type annoncé n'est **pas**
déposé. Laisser passer un fichier qu'on ne sait pas nettoyer reviendrait à
promettre un nettoyage qu'on n'a pas fait.

### La description est obligatoire pour publier

Une image sans texte de remplacement n'existe pas pour un enfant qui utilise un
lecteur d'écran, et l'accessibilité est une règle non négociable du projet. Le
contrôle de publication la refuse, et le motif est affiché avant le clic.

Un **texte** ne se publie pas non plus si son image est encore en brouillon :
il resterait un trou à la place de l'illustration.

### Le nom du fichier n'est pas repris

« Photo de Léa (2).JPG » contient une majuscule, des espaces, des parenthèses,
un accent — et un prénom. Les trois premiers cassent une adresse ; le quatrième
est une donnée personnelle qui n'a rien à faire dans un chemin.

## Conséquences

- Supprimer une image supprime la **fiche d'abord**, le fichier ensuite. Si la
  fiche échoue, le fichier est toujours là et rien n'est perdu ; l'inverse
  laisserait une fiche pointant un fichier disparu, c'est-à-dire une image
  cassée dans un texte publié.
- Si la création de la fiche échoue après le dépôt, le fichier est retiré :
  sans cela le seau se remplirait d'images sans fiche, invisibles dans
  l'administration.
- `img` et non `next/image` : l'adresse est signée et expire, donc
  l'optimiseur ne peut ni la mettre en cache ni la reconstruire, et il
  faudrait déclarer le domaine du stockage — qui change avec le projet.
- Le test de bout en bout vérifie le retrait **sur les octets déposés**, en
  cherchant une chaîne placée dans un segment APP1 fabriqué pour l'occasion.
  Avec une vraie photo, l'absence d'EXIF ne se prouverait qu'en relisant le
  code — c'est-à-dire pas du tout.
