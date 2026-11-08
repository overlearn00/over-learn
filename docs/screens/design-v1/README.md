# Captures de la design v1

Régénérées par `pnpm screens` (après `pnpm db:reset`, pour que le contenu de
démonstration soit en place).

| Fichier                 | Ce que c'est                                                    |
| ----------------------- | --------------------------------------------------------------- |
| `NN-<écran>-375.png`    | Un écran sur téléphone (375 px), page entière                   |
| `NN-<écran>-1280.png`   | Le même sur ordinateur (1280 px), page entière                  |
| `ecran-<écran>-375.png` | Le même, à la **taille de l'écran** — comparable à une maquette |
| `maquette-*.png`        | La maquette d'Aïda, rendue depuis `docs/sources/design/`        |
| `comparaison-N-*.png`   | Maquette et écran construit **côte à côte**, à 390 px           |
| `comparaison-N-*.html`  | Le gabarit qui assemble les deux images (jetable, regénéré)     |

Les quatre comparaisons portent sur les **quatre écrans maquettés** par Aïda :
l'accueil de l'élève, la consultation d'une ressource, et les deux écrans de
l'espace professeur. C'est la seule preuve qui compte : « ça ressemble » ne se
vérifie pas, deux images alignées oui.

## D'où viennent les images de maquette

Les pages **1 et 2** sont rendues par Playwright depuis le balisage d'Aïda
(`docs/sources/design/wireframe-*.html`), à chaque exécution.

Les pages **3 et 4** (espace professeur) n'existent qu'en PDF. Leurs images de
référence sont exportées **une fois** et versionnées, parce qu'un PDF ne se rend
pas dans un navigateur :

```bash
pdftoppm -png -r 150 -f 3 -l 4 "docs/sources/design/Wireframes MVP — Accueil élève et consultation d'une ressource.pdf" /tmp/wf-page
```

puis mises à l'échelle sur 390 px de large (la largeur des maquettes) et
enregistrées sous `maquette-espace-professeur.png` et
`maquette-mes-disponibilites.png`. `pdftoppm` vient de poppler
(`brew install poppler`) et n'est **pas** une dépendance du projet : il ne sert
qu'à ce travail ponctuel.

## L'espace professeur

Les captures `ecran-espace-professeur-390.png` et
`ecran-mes-disponibilites-390.png` viennent de `/dev/espace-professeur`, une
page de chantier fermée par défaut (`OVERLEARN_TUTOR_PREVIEW=enabled`). **Rien
n'est branché derrière** : le tutorat est une fonction de la V2.

Les maquettes de référence (`docs/sources/design/wireframe-*.html`) sont le
balisage livré par Aïda, extrait de son fichier, avec **deux modifications et
aucune sur la mise en page** : les polices viennent du dépôt au lieu d'un CDN,
et le corps de page est centré pour que la capture ne porte que l'écran.
