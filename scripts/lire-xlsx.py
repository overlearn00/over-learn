#!/usr/bin/env python3
"""Relit un .xlsx et dit le TYPE RÉEL de chaque cellule.

    python3 scripts/lire-xlsx.py fichier.xlsx

Rien de ce dépôt n'est utilisé : `zipfile` et `xml.etree` viennent de la
bibliothèque standard de Python. C'est le point de la vérification — un fichier
que seul notre propre code sait relire ne prouve pas qu'un tableur l'ouvrira.

Ce que le script affiche, colonne par colonne :

  texte    la cellule porte `t="s"` : un numéro de chaîne partagée. Un
           identifiant tout en chiffres reste donc du texte, et aucun tableur
           ne le convertira en notation scientifique.
  nombre   aucun `t` : un nombre.
  DATE     un nombre ET une mise en forme de date (numFmtId 14 à 22, ou 45 à
           47). La date reconstituée est affichée pour qu'on la lise.

L'origine des dates d'un classeur est le 30 décembre 1899 (le format compte
1900 comme bissextile ; décaler l'origine d'un jour est la façon normale de
contourner ce bogue d'origine).
"""

import datetime
import sys
import xml.etree.ElementTree as ET
import zipfile

MAIN = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
EPOCH = datetime.date(1899, 12, 30)
DATE_FORMATS = set(range(14, 23)) | set(range(45, 48))


def date_styles(book):
    """Les mises en forme (`cellXfs`) qui affichent une date."""
    styles = ET.fromstring(book.read("xl/styles.xml"))
    out = set()
    xfs = styles.find(f"{MAIN}cellXfs")
    for index, xf in enumerate(xfs if xfs is not None else []):
        if int(xf.get("numFmtId", "0")) in DATE_FORMATS:
            out.add(index)
    return out


def shared_strings(book):
    if "xl/sharedStrings.xml" not in book.namelist():
        return []
    sst = ET.fromstring(book.read("xl/sharedStrings.xml"))
    return ["".join(t.text or "" for t in si.iter(f"{MAIN}t")) for si in sst]


def main(path):
    with zipfile.ZipFile(path) as book:
        bad = book.testzip()
        print(f"archive ZIP valide : {bad is None} (sommes de controle CRC32)")
        print(f"parties : {len(book.namelist())}")
        for name in sorted(book.namelist()):
            print(f"  - {name}")

        sheet_names = [
            s.get("name")
            for s in ET.fromstring(book.read("xl/workbook.xml")).iter(f"{MAIN}sheet")
        ]
        print(f"onglets : {sheet_names}")

        strings = shared_strings(book)
        dates = date_styles(book)
        sheet = ET.fromstring(book.read("xl/worksheets/sheet1.xml"))

        print()
        for row in sheet.iter(f"{MAIN}row"):
            for cell in row.iter(f"{MAIN}c"):
                ref = cell.get("r")
                kind = cell.get("t")
                style = int(cell.get("s", "0"))
                value = cell.find(f"{MAIN}v")
                raw = value.text if value is not None else ""
                if kind == "s":
                    print(f"{ref:>4}  texte    {strings[int(raw)]!r}")
                elif style in dates:
                    days = float(raw)
                    when = EPOCH + datetime.timedelta(days=days)
                    print(f"{ref:>4}  DATE     {raw} -> {when.isoformat()}")
                else:
                    print(f"{ref:>4}  nombre   {raw}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage : python3 scripts/lire-xlsx.py fichier.xlsx")
    main(sys.argv[1])
