#!/usr/bin/env python3
"""Le relevé des tests d'interface Android : combien, lesquels tombent, lesquels durent.

Lit les fichiers JUnit de `connectedDebugAndroidTest`. Une suite qui n'a joué aucun
test est un échec : le vert d'une liste vide ne prouve rien.
"""
import sys
from pathlib import Path
from xml.etree import ElementTree

joues, tombes, sautes = [], [], 0
for fichier in sorted(Path(sys.argv[1]).rglob("TEST-*.xml")):
    for cas in ElementTree.parse(fichier).getroot().iter("testcase"):
        nom = f"{cas.get('classname', '').split('.')[-1]}.{cas.get('name')}"
        if cas.find("skipped") is not None:
            sautes += 1
            continue
        joues.append((float(cas.get("time") or 0), nom))
        defaut = cas.find("failure")
        if defaut is None:
            defaut = cas.find("error")
        if defaut is not None:
            tombes.append((nom, (defaut.text or defaut.get("message") or "").strip()))

print(f"{len(joues)} tests joués, {len(tombes)} tombés, {sautes} sautés.")
for duree, nom in sorted(joues, reverse=True)[:8]:
    print(f"  {duree:6.1f} s  {nom}")
for nom, texte in tombes:
    print(f"::error title={nom}::{texte.splitlines()[0] if texte else 'sans message'}")
    print("\n".join(texte.splitlines()[:14]))
sys.exit(0 if joues and not tombes else 1)
