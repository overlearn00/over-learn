# Les deux polices embarquées

> Ce fichier est ici, et non dans `app/src/main/res/font/`, parce qu'AAPT
> refuse tout ce qui n'est ni `.xml`, ni `.ttf`, ni `.ttc`, ni `.otf` dans un
> dossier de ressources — un `.md` y fait échouer `mergeDebugResources`.

Elles ne s'éditent pas ici : `scripts/polices-android.py` les rend à partir des
**WOFF2 du dépôt** (`apps/web/app/fonts/`), ceux que le site sert déjà. Même
fonte, même version, même licence, aucun téléchargement.

| Fichier                  | Famille  | Axes variables       | Sous-ensemble | Licence                                                  |
| ------------------------ | -------- | -------------------- | ------------- | -------------------------------------------------------- |
| `overlearn_fraunces.ttf` | Fraunces | `opsz` 9–144, `wght` | `latin`       | OFL 1.1 — `apps/web/app/fonts/licences/Fraunces-OFL.txt` |
| `overlearn_lexend.ttf`   | Lexend   | `wght` 100–900       | `latin`       | OFL 1.1 — `apps/web/app/fonts/licences/Lexend-OFL.txt`   |

La SIL Open Font License autorise l'embarquement dans un produit commercial et
demande que **son texte accompagne la fonte** : les deux fichiers de licence
sont dans le dépôt, à l'adresse ci-dessus. **Il reste à les montrer DANS
l'application**, dans un écran « À propos » — c'est à faire en A7, avec les
mentions légales, et c'est écrit dans `TACHES.md` pour que ça ne se perde pas.

Les valeurs par défaut de Fraunces sont `wght = 900` et `opsz = 9` : une police
chargée sans réglage d'axes donne du très gras dessiné pour du 9 points. Les
axes sont donc écrits explicitement dans `ui/theme/Polices.kt`, et l'axe
optique suit la taille affichée.
