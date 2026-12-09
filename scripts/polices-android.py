#!/usr/bin/env python3
"""Rend les TTF d'Android à partir des WOFF2 déjà dans le dépôt.

POURQUOI CE SCRIPT EXISTE.

Les polices de la charte (Fraunces, Lexend) sont dans `apps/web/app/fonts/` au
format WOFF2, parce que c'est ce que le web consomme. CoreText, sur iOS, lit le
WOFF2 ; le chargeur de polices d'Android ne lit que TTF et OTF. Il faut donc un
TTF — et il doit venir de CES fichiers-là, pas d'un téléchargement : même
fonte, même version, même licence, même provenance, aucun réseau.

Un WOFF2 n'est pas une simple archive : la table `glyf` y est TRANSFORMÉE. Le
décompresser en Brotli ne suffit pas, il faut reconstruire. `fontTools` le fait,
et rend le `sfnt` d'origine.

COMMENT LE RELANCER (rien à installer sur le système) :

    python3 -m venv /tmp/venv-polices
    /tmp/venv-polices/bin/pip install fonttools brotli
    /tmp/venv-polices/bin/python scripts/polices-android.py

Le script ÉCHOUE si une police ne couvre pas tout le corpus de `ui_strings` :
une police qui manque un caractère ne se voit pas en relisant du code, elle se
voit le jour où un parent lit un carré vide.

SOUS-ENSEMBLE `latin` ET PAS `latin-ext` : mesuré, pas supposé. Les 1116 textes
français de `fallback.fr.json` emploient 106 points de code distincts, tous dans
`latin` (œ et Œ compris, ils sont dans ce sous-ensemble). Les fichiers
`-latin-ext` de Google ne contiennent QUE les caractères étendus — pas même les
chiffres ni les lettres ASCII — et `fontTools` ne sait pas fusionner deux
polices VARIABLES (la table `VarStore` n'a pas de fusion). Un prénom d'enfant
qui porterait un ş ou un ł sort de `latin` : Android, dans ce cas, prend le
glyphe manquant dans la police système, caractère par caractère. Le mot reste
lisible, avec un glyphe d'une autre fonte — ce qui vaut mieux qu'un carré vide,
et c'est le comportement normal de la plate-forme, pas un contournement.
"""

import json
import pathlib
import sys

try:
    from fontTools.ttLib import TTFont
except ImportError:  # pragma: no cover - message à l'humain qui lance le script
    sys.exit("fontTools manque. Voir l'en-tête de ce fichier : un venv suffit.")

RACINE = pathlib.Path(__file__).resolve().parent.parent
SOURCE = RACINE / "apps/web/app/fonts"
CIBLE = RACINE / "apps/android/app/src/main/res/font"

# Le nom d'un fichier de `res/` ne tolère que [a-z0-9_].
POLICES = {
    "fraunces-400-700-latin": "overlearn_fraunces.ttf",
    "lexend-400-700-latin": "overlearn_lexend.ttf",
}


def points_du_corpus() -> set[int]:
    """Tout ce que l'application peut écrire à l'écran, d'après la base."""
    corpus = json.loads((RACINE / "packages/i18n/fallback.fr.json").read_text("utf-8"))
    points: set[int] = set()
    for valeur in corpus.values():
        points |= {ord(c) for c in str(valeur)}
    points |= {ord(c) for c in "Over’learn"}
    return points - {0x09, 0x0A, 0x0D}


def main() -> None:
    CIBLE.mkdir(parents=True, exist_ok=True)
    attendus = points_du_corpus()
    for nom, fichier in POLICES.items():
        police = TTFont(SOURCE / f"{nom}.woff2")
        police.flavor = None  # c'est ce seul réglage qui fait écrire un TTF
        destination = CIBLE / fichier
        police.save(destination)

        manquants = sorted(attendus - set(police.getBestCmap()))
        if manquants:
            details = " ".join(f"U+{c:04X}({chr(c)})" for c in manquants[:20])
            sys.exit(f"{nom} ne couvre pas le corpus : {len(manquants)} manquants — {details}")

        axes = {a.axisTag: (a.minValue, a.defaultValue, a.maxValue) for a in police["fvar"].axes}
        print(f"{fichier} : {destination.stat().st_size // 1024} Kio, "
              f"{len(police.getBestCmap())} caractères, axes {axes}")
    print("Corpus couvert en entier par les deux familles.")


if __name__ == "__main__":
    main()
