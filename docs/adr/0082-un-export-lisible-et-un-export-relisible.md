# ADR 0082 — Deux formats d'export : un fichier lisible par Aïda, un fichier relisible par la base

**Date :** 2026-12-10 · **Statut :** accepté · **Phase :** N1 (web, administration)

## Le problème

L'export de l'administration ne produisait qu'un CSV, et un CSV ne porte rien
de ce qu'il faudrait pour l'ouvrir. Trois choses se devinent à l'ouverture, et
Excel en français en devine trois mal :

| ce qui manque au fichier | ce que le tableur en fait                               | ce que ça coûte à Aïda                         |
| ------------------------ | ------------------------------------------------------- | ---------------------------------------------- |
| le séparateur            | la virgule attendue n'est pas celle du fichier          | une seule colonne de texte, tout à recommencer |
| l'encodage               | sans marque d'ordre des octets, « élève » → « Ã©lÃ¨ve » | une demi-heure de remplacements à la main      |
| le TYPE des colonnes     | `00123` → `123`, `001234567890123456` → `1,23457E+15`   | des codes faux, et personne ne le voit         |

`lib/csv.ts` traite déjà les deux premières : il écrit une marque d'ordre des
octets et un point-virgule. La troisième est **hors de portée d'un CSV** : le
format n'a pas d'endroit où dire « cette colonne est du texte ». Il faut aussi
y défigurer les cellules qui commencent par `=`, `+`, `-` ou `@` en leur collant
une apostrophe, sans quoi le tableur les EXÉCUTE.

Un `.xlsx` porte tout cela dans le fichier : l'encodage (XML en UTF-8), le type
de chaque cellule, et aucune chaîne n'y est jamais évaluée.

## La décision

**Deux formats, un seul chemin de données, et deux publics assumés.**

- `GET /admin/export/<genre>` — inchangé, octet pour octet : le CSV.
- `GET /admin/export/<genre>?format=xlsx` — un vrai classeur.

Les lignes sont construites **une seule fois**, en valeurs typées
(`ExportValue = string | number | Date | null`), et chaque format les met en
forme à sa façon (`apps/web/lib/export-sheet.ts`). Deux constructions auraient
dérivé au premier ajout de colonne.

### Les en-têtes ne sont pas les mêmes dans les deux fichiers, et c'est le cœur de la décision

| fichier  | lecteur     | en-tête                            | pourquoi                                                     |
| -------- | ----------- | ---------------------------------- | ------------------------------------------------------------ |
| CSV      | une MACHINE | `section_heading_fr`               | c'est `validate_content_import` qui le relit : c'est une clé |
| classeur | AÏDA        | « Titre de la section (français) » | c'est un texte d'interface : il vit dans `ui_strings`        |

L'alternative — un seul en-tête pour les deux — obligeait à choisir entre
« Aïda lit `section_heading_fr` » et « le réimport ne reconnaît plus rien ».
Les deux sont de mauvais échanges, et ils ne se compensent pas.

**Conséquence qu'il faut dire** : un classeur enregistré en CSV depuis le
tableur et redéposé dans `/admin/import` serait refusé **ligne par ligne**, avec
le rapport habituel — pas en silence. L'écran d'import le dit avant le clic
(`admin.export.formats`) : le CSV est celui qui se réimporte.

### Les types sont portés par les cellules, et le format est laissé au tableur

Un nombre est un nombre (`<v>3</v>`), un texte est une chaîne partagée
(`t="s"`), une date est un numéro de jour avec la mise en forme intégrée
**14** — le format court du tableur, rendu dans la langue du système : le
10 décembre 2026 s'affiche `10/12/2026` sur un Mac en français.

C'est l'application littérale de la règle « jamais de format écrit à la main ».
Écrire `dd/mm/yyyy` dans le fichier donnerait une date qui ment une fois sur
deux selon qui l'ouvre. Pour un fichier qu'on ne rend pas soi-même, le tableur
de la personne qui l'ouvre EST l'`Intl` de l'endroit.

Et dans le CSV, les valeurs restent sous leur forme de machine : `Intl` y
écrirait « 1 234 » avec une espace fine insécable, et `to_number` ne saurait
plus la relire.

### Écrit à la main, sans dépendance

Le besoin est d'ÉCRIRE un classeur à une feuille : pas de formule, pas de
graphique, aucune lecture. Les bibliothèques du marché pèsent de quelques
centaines de kilo-octets à plusieurs mégaoctets parce qu'elles savent aussi
**relire** des classeurs vieux de vingt ans, c'est-à-dire analyser des fichiers
binaires venus de l'extérieur — dans un produit pour enfants, c'est une surface
d'attaque qu'on ajoute pour une fonction dont on n'a pas besoin. Un fichier de
code, aucune dépendance ajoutée, aucun `pnpm-lock.yaml` touché. C'est la même
décision que pour `lib/csv.ts`, et pour les mêmes raisons.

## Comment on sait que ça marche

Pas « les tests passent » :

- un classeur d'épreuve est écrit par `scripts/preuve-xlsx.mjs` et relu par
  `scripts/lire-xlsx.py`, qui n'emprunte **rien** à ce dépôt (`zipfile` et
  `ElementTree` de la bibliothèque standard de Python) et dit le type réel de
  chaque cellule ;
- `apps/web/lib/export-sheet.test.ts` construit la feuille avec un dictionnaire
  **vide** et vérifie qu'il n'en sort aucun français. Un en-tête écrit en dur
  fait tomber ce test — ce qui a été vérifié en l'écrivant en dur exprès avant
  de le remettre en place, comme l'exige l'ADR 0078.

## Ce que ça n'empêche pas

- **L'import reste CSV.** Lire un classeur demanderait d'analyser une archive
  ZIP envoyée par un navigateur, ce que ce lot refuse justement d'ajouter.
- **Aucune colonne de date dans les trois exports d'aujourd'hui** : le modèle
  d'import n'en a pas. Le type est écrit et éprouvé ; il attend sa colonne.
