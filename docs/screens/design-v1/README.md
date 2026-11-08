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

Les deux comparaisons portent sur les **deux écrans maquettés** par Aïda :
l'accueil de l'élève et la consultation d'une ressource. C'est la seule preuve
qui compte : « ça ressemble » ne se vérifie pas, deux images alignées oui.

Les maquettes de référence (`docs/sources/design/wireframe-*.html`) sont le
balisage livré par Aïda, extrait de son fichier, avec **deux modifications et
aucune sur la mise en page** : les polices viennent du dépôt au lieu d'un CDN,
et le corps de page est centré pour que la capture ne porte que l'écran.
