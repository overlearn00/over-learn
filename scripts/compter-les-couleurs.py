#!/usr/bin/env python3
"""COMBIEN DE COULEURS DISTINCTES DANS UN RECTANGLE D'UNE CAPTURE.

POURQUOI CET OUTIL EXISTE. Une capture d'écran prouve qu'un fichier a été
écrit, pas qu'un écran montrait quelque chose. Sur ce dépôt, une capture
montrant une ROUE DE CHARGEMENT sur fond vide a passé la recette, le commit et
la revue (2026-12-09) ; deux captures d'écrans différents se sont révélées
identiques à l'octet près le même jour. Les deux défauts ont la même cause : la
preuve portait sur l'existence du fichier, jamais sur ses pixels.

CE QU'IL MESURE : le nombre de couleurs DISTINCTES d'un rectangle. C'est la
mesure qui distingue les trois états d'un avatar sur une carte, et aucun oeil
n'est nécessaire pour la lire :

  * un portrait composé en peint beaucoup — teint, cheveux, étoffe, col,
    accent, contour, fond, et l'anticrénelage de chaque bord ;
  * le rond d'un enfant qui n'a rien composé en peint deux, plus son bord ;
  * un écran vide, un aplat gris ou une roue de chargement en peignent une ou
    deux.

C'est le même procédé que le lot K côté iOS, porté au format d'ici : là-bas la
suite XCUITest recadre elle-même la capture, ici la recette lit les bornes de
l'élément dans la hiérarchie d'UiAutomator et les passe en arguments.

AUCUNE DÉPENDANCE, ET C'EST VOULU. Le PNG est décodé avec `zlib` seul, de la
bibliothèque standard : un outil de preuve qui exigerait Pillow ou ImageMagick
serait un outil qu'on saute le jour où il n'est pas installé — c'est-à-dire le
jour où il servirait.

Usage :
    python3 scripts/compter-les-couleurs.py capture.png
    python3 scripts/compter-les-couleurs.py capture.png x y largeur hauteur

Sort une seule ligne : le nombre de couleurs, puis le rectangle mesuré.
Code de sortie 1 si l'image ne peut pas être lue, 0 sinon.
"""

from __future__ import annotations

import struct
import sys
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"


def morceaux(octets: bytes):
    """Les chunks d'un PNG, dans l'ordre : (type, données)."""
    if not octets.startswith(SIGNATURE):
        raise ValueError("ce fichier ne commence pas par la signature PNG")
    position = len(SIGNATURE)
    while position < len(octets):
        (taille,) = struct.unpack(">I", octets[position : position + 4])
        genre = octets[position + 4 : position + 8]
        debut = position + 8
        yield genre, octets[debut : debut + taille]
        # 4 octets de taille, 4 de type, les données, 4 de CRC.
        position = debut + taille + 4


def defiltrer(brut: bytes, largeur: int, hauteur: int, octets_par_pixel: int) -> bytearray:
    """LES CINQ FILTRES DE LA NORME PNG, appliqués à l'envers, ligne par ligne.

    Chaque ligne du flux décompressé commence par son numéro de filtre. Sans ce
    passage, les octets ne sont pas des couleurs : ce sont des différences avec
    le voisin de gauche ou du dessus, et les compter donnerait un nombre qui ne
    veut rien dire.
    """
    pas = largeur * octets_par_pixel
    sortie = bytearray(pas * hauteur)
    precedente = bytearray(pas)
    lu = 0
    for ligne in range(hauteur):
        filtre = brut[lu]
        lu += 1
        courante = bytearray(brut[lu : lu + pas])
        lu += pas
        if filtre == 1:  # Sub — le voisin de gauche
            for i in range(octets_par_pixel, pas):
                courante[i] = (courante[i] + courante[i - octets_par_pixel]) & 0xFF
        elif filtre == 2:  # Up — le voisin du dessus
            for i in range(pas):
                courante[i] = (courante[i] + precedente[i]) & 0xFF
        elif filtre == 3:  # Average
            for i in range(pas):
                gauche = courante[i - octets_par_pixel] if i >= octets_par_pixel else 0
                courante[i] = (courante[i] + ((gauche + precedente[i]) >> 1)) & 0xFF
        elif filtre == 4:  # Paeth
            for i in range(pas):
                gauche = courante[i - octets_par_pixel] if i >= octets_par_pixel else 0
                haut = precedente[i]
                coin = precedente[i - octets_par_pixel] if i >= octets_par_pixel else 0
                p = gauche + haut - coin
                pa, pb, pc = abs(p - gauche), abs(p - haut), abs(p - coin)
                if pa <= pb and pa <= pc:
                    predit = gauche
                elif pb <= pc:
                    predit = haut
                else:
                    predit = coin
                courante[i] = (courante[i] + predit) & 0xFF
        elif filtre != 0:
            raise ValueError(f"filtre PNG inconnu : {filtre}")
        sortie[ligne * pas : (ligne + 1) * pas] = courante
        precedente = courante
    return sortie


def lire(chemin: str):
    """(largeur, hauteur, octets_par_pixel, pixels) d'un PNG 8 bits RGB ou RGBA.

    `adb exec-out screencap -p` rend exactement cela. Les PNG palettisés,
    entrelacés ou en 16 bits par canal ne sont pas lus : les refuser dit la
    vérité, alors que les lire de travers rendrait un nombre crédible et faux.
    """
    with open(chemin, "rb") as fichier:
        octets = fichier.read()

    largeur = hauteur = profondeur = genre_de_couleur = None
    comprime = bytearray()
    for genre, donnees in morceaux(octets):
        if genre == b"IHDR":
            largeur, hauteur, profondeur, genre_de_couleur, _, _, entrelace = struct.unpack(
                ">IIBBBBB", donnees
            )
            if profondeur != 8:
                raise ValueError(f"{profondeur} bits par canal : seul 8 est lu")
            if genre_de_couleur not in (2, 6):
                raise ValueError(f"type de couleur {genre_de_couleur} : seuls RGB et RGBA sont lus")
            if entrelace:
                raise ValueError("image entrelacée : non lue")
        elif genre == b"IDAT":
            comprime += donnees
        elif genre == b"IEND":
            break

    if largeur is None:
        raise ValueError("aucun en-tête IHDR")
    octets_par_pixel = 3 if genre_de_couleur == 2 else 4
    pixels = defiltrer(zlib.decompress(bytes(comprime)), largeur, hauteur, octets_par_pixel)
    return largeur, hauteur, octets_par_pixel, pixels


def compter(chemin: str, rectangle=None) -> tuple[int, tuple[int, int, int, int]]:
    largeur, hauteur, opp, pixels = lire(chemin)
    if rectangle is None:
        x0, y0, w, h = 0, 0, largeur, hauteur
    else:
        x0, y0, w, h = rectangle
    # LE RECTANGLE EST RAMENÉ DANS L'IMAGE, et jamais deviné : des bornes lues
    # dans une hiérarchie peuvent dépasser l'écran d'un pixel (barre d'état,
    # arrondi de densité), et refuser pour cela ferait échouer une recette
    # juste.
    x0 = max(0, min(x0, largeur - 1))
    y0 = max(0, min(y0, hauteur - 1))
    w = max(1, min(w, largeur - x0))
    h = max(1, min(h, hauteur - y0))

    vues = set()
    for y in range(y0, y0 + h):
        base = y * largeur * opp
        for x in range(x0, x0 + w):
            debut = base + x * opp
            vues.add(bytes(pixels[debut : debut + opp]))
    return len(vues), (x0, y0, w, h)


def main(argv: list[str]) -> int:
    if len(argv) not in (2, 6):
        print(__doc__, file=sys.stderr)
        return 1
    chemin = argv[1]
    rectangle = None
    if len(argv) == 6:
        try:
            rectangle = tuple(int(valeur) for valeur in argv[2:6])
        except ValueError:
            print("Les quatre bornes doivent être des entiers : x y largeur hauteur", file=sys.stderr)
            return 1
    try:
        nombre, (x0, y0, w, h) = compter(chemin, rectangle)
    except (OSError, ValueError, zlib.error) as souci:
        print(f"{chemin} : {souci}", file=sys.stderr)
        return 1
    print(f"{nombre} couleurs dans {w}x{h} à ({x0},{y0}) de {chemin}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
