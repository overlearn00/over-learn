#!/usr/bin/env bash
# =============================================================================
# LE FILTRE DE CHEMINS — un seul endroit décide ce qu'un changement touche.
#
# Lit une liste de chemins sur l'entrée standard (un par ligne, telle que la
# rend `git diff --name-only`) et écrit deux lignes sur la sortie standard :
#
#   web=true|false   faut-il monter un navigateur ? (job `e2e` de ci.yml)
#   ios=true|false   faut-il compiler la partie Swift ? (job à venir en I1,
#                    cf. ADR 0054 — la sortie est posée avant le job)
#   android=true|false  faut-il compiler la partie Kotlin ? (job `android` de
#                    ci.yml, cf. ADR 0074)
#
# Ce fichier est appelé par `.github/workflows/ci.yml` ET par
# `.github/filtre-chemins.test.sh`. Deux copies de cette logique auraient
# divergé, et c'est la plus permissive qui aurait décidé. Le test tourne sur un
# Mac en une seconde, sans GitHub Actions : c'est la seule façon de relire ce
# filtre quand les minutes d'Actions sont bloquées.
#
#   bash .github/filtre-chemins.test.sh
#
# L'ORDRE des motifs EST la règle : le premier qui correspond gagne. En motif
# `case`, `*` traverse les `/` — `docs/*` attrape `docs/adr/x.md`, et `*.md`
# attrape `apps/web/README.md`.
# =============================================================================
set -euo pipefail

web=false
ios=false
android=false

while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    # Les barrières elles-mêmes — workflows ET ce filtre. Un changement de
    # barrière peut déplacer n'importe quoi, y compris la décision de sauter :
    # rien n'est sauté.
    .github/workflows/*|.github/filtre-chemins*)
      web=true
      ios=true
      android=true
      ;;
    # iOS seul. Le répertoire n'existe pas encore (il arrive en I1) ; le
    # motif, lui, est en place. C'est la partie de ce filtre que personne n'a
    # pu voir fonctionner sur un vrai changement.
    apps/ios/*)
      ios=true
      ;;
    # Android seul. Le projet Gradle est entièrement sous ce répertoire
    # (ADR 0067) : rien d'Android ne vit ailleurs, hors les paquets partagés
    # ci-dessous.
    # Les scripts du job `emulateur` (ADR 0094) ne servent qu'à lui.
    apps/android/*|.github/emulateur-android.sh|.github/resultats-android.py)
      android=true
      ;;
    # Paquets partagés qui produisent du code Swift ou des vecteurs de test
    # (ADR 0054) : ils concernent les DEUX plateformes.
    packages/design-tokens/*|packages/i18n/*|packages/avatar/*)
      web=true
      ios=true
      android=true
      ;;
    # `supabase/` et `packages/` ne sont JAMAIS de la documentation, même en
    # `.md` : une migration, un générateur ou un paquet ne se relit pas comme
    # un texte. Ce motif passe AVANT celui de la documentation, et c'est tout
    # l'intérêt de l'ordre.
    supabase/*|packages/*)
      web=true
      ;;
    # Documentation : `docs/` et n'importe quel `.md` ailleurs.
    docs/*|*.md)
      ;;
    # Le reste est du code web : `apps/web/`, la racine, les fichiers de
    # configuration, `.github/` hors workflows.
    *)
      web=true
      ;;
  esac
done

printf 'web=%s\n' "$web"
printf 'ios=%s\n' "$ios"
printf 'android=%s\n' "$android"
