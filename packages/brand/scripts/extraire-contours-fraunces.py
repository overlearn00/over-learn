#!/usr/bin/env python3
"""
LES CONTOURS DU « OL », EXTRAITS DE FRAUNCES — une fois, puis versionnés.

POURQUOI DES CONTOURS ET PAS DU TEXTE. Un `<text>` dans un SVG se rend avec la
police que la machine a sous la main. Sur un poste sans Fraunces, le logo
sortirait en Times — et personne ne le verrait, parce que ce serait toujours
« OL ». Un logo ne se négocie pas avec l'environnement : les lettres sont des
chemins, point.

LA LICENCE. Fraunces est sous SIL Open Font License 1.1
(`apps/web/app/fonts/licences/Fraunces-OFL.txt`, provenance dans
`apps/web/app/fonts/LICENCES.md`). L'OFL autorise expressément l'usage, la
modification et l'incorporation des glyphes dans un document ou un produit, y
compris commercial, et un logo vectorisé est exactement cela. La seule
restriction de l'OFL porte sur la REDISTRIBUTION DE LA POLICE sous son nom
réservé — ce qui n'est pas ce que fait ce fichier : il n'y a ici ni fichier de
police, ni nom de police redistribué, seulement deux contours de lettres. La
licence est recopiée à côté des contours pour qu'elle voyage avec eux.

POURQUOI UN SCRIPT PYTHON À PART, ET LANCÉ À LA MAIN. fontTools est le seul
outil qui sait lire un `.woff2` variable, l'instancier à un poids et rendre la
géométrie. L'installer dans la CI pour une extraction qui n'arrive qu'une fois
coûterait plus cher que de versionner son résultat. `contours-ol.json` est donc
un fichier SOURCE, pas une sortie de build : la barrière du logo ne le
régénère pas, elle vérifie ce qui en est fait.

POURQUOI `opsz = 9` ET PAS `144`. Fraunces est une police à taille optique :
l'axe `opsz` rend les déliés de plus en plus fins à mesure qu'on monte. Un
logo doit tenir à 16 px, où un délié fin disparaît purement et simplement.
L'instance la plus basse (`opsz = 9`, le dessin prévu pour le petit texte) est
donc la plus robuste — c'est un choix de lisibilité, assumé, et il s'écarte
légèrement de la planche, rendue au navigateur avec `font-optical-sizing: auto`.

Prérequis : `pip install fonttools brotli` (hors dépôt, voir le README du paquet).
Usage : python3 packages/brand/scripts/extraire-contours-fraunces.py
"""

import json
import os
import subprocess
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

RACINE = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
POLICE = os.path.join(RACINE, "apps/web/app/fonts/fraunces-400-700-latin.woff2")
SORTIE = os.path.join(RACINE, "packages/brand/contours-ol.json")

# Le poids des titres du produit (`--ol-weight-bold`), et la taille optique la
# plus robuste. Les deux sont des décisions, pas des valeurs par défaut.
POIDS = 700
TAILLE_OPTIQUE = 9


def empreinte(chemin: str) -> str:
    """L'empreinte du fichier de police dont ces contours sortent.

    Elle n'est pas décorative : elle dit à qui relira ce JSON de QUEL fichier il
    vient. Une mise à jour de Fraunces changera l'empreinte sans changer les
    contours déjà versionnés — et c'est l'écart qui se verra."""
    return subprocess.run(
        ["shasum", "-a", "256", chemin], capture_output=True, text=True, check=True
    ).stdout.split()[0]


def main() -> None:
    police = TTFont(POLICE)
    upem = police["head"].unitsPerEm
    hauteur_capitale = police["OS/2"].sCapHeight
    instance = instantiateVariableFont(
        police, {"wght": POIDS, "opsz": TAILLE_OPTIQUE}, inplace=True
    )
    glyphes = instance.getGlyphSet()

    lettres = {}
    for lettre in ("O", "L"):
        # y vers le BAS, comme en SVG, et la ligne de base à y = 0.
        plume = SVGPathPen(glyphes, ntos=lambda v: f"{v:.1f}")
        glyphes[lettre].draw(TransformPen(plume, (1, 0, 0, -1, 0, 0)))
        bornes = BoundsPen(glyphes)
        glyphes[lettre].draw(bornes)
        x0, y0, x1, y1 = bornes.bounds
        lettres[lettre] = {
            "d": plume.getCommands(),
            "chasse": instance["hmtx"][lettre][0],
            # Les bornes sont converties dans le même repère que le chemin :
            # y vers le bas, donc le haut de la lettre est négatif.
            "bornes": {"x0": x0, "x1": x1, "haut": -y1, "bas": -y0},
        }

    with open(SORTIE, "w", encoding="utf-8") as f:
        json.dump(
            {
                "$commentaire": (
                    "GÉNÉRÉ par packages/brand/scripts/extraire-contours-fraunces.py. "
                    "Contours des lettres O et L de Fraunces, instanciée au poids "
                    f"{POIDS} et à la taille optique {TAILLE_OPTIQUE}. Repère : "
                    "ligne de base à y = 0, y vers le BAS (repère SVG), unités de "
                    "la police. Licence SIL OFL 1.1 — voir l'en-tête du script."
                ),
                "police": {
                    "nom": "Fraunces",
                    "fichier": "apps/web/app/fonts/fraunces-400-700-latin.woff2",
                    "empreinteSha256": empreinte(POLICE),
                    "licence": "SIL Open Font License 1.1",
                    "poids": POIDS,
                    "tailleOptique": TAILLE_OPTIQUE,
                    "unitesParEm": upem,
                    "hauteurCapitale": hauteur_capitale,
                },
                "lettres": lettres,
            },
            f,
            ensure_ascii=False,
            indent=2,
        )
        f.write("\n")
    print(f"contours-ol.json écrit ({len(lettres)} lettres, upem {upem}, cap {hauteur_capitale})")


if __name__ == "__main__":
    main()
