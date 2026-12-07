#!/usr/bin/env bash
#
# LES CAPTURES DE PARITÉ : les deux écrans portés, sur deux formats d'iPhone.
#
# Pourquoi deux formats et pas un : la carte d'enfant porte trois anneaux côte
# à côte, et c'est sur le PLUS PETIT iPhone encore vendu qu'elle casse si elle
# doit casser. Le grand format sert à l'inverse — vérifier que la carte ne
# s'étire pas en bande vide.
#
# UN SEUL SIMULATEUR JETABLE À LA FOIS. Chaque appareil est créé, capturé, puis
# ÉTEINT ET SUPPRIMÉ aussitôt après ses deux thèmes — pas à la fin du script.
# Un premier essai gardait les deux allumés jusqu'à la sortie : deux
# simulateurs de plus en mémoire pendant une demi-heure sur une machine de
# 16 Go, c'est ce qui l'a fait geler en novembre. Le piège du `trap EXIT` est
# là : il nettoie bien, mais seulement quand le script sort, donc il ne protège
# pas la machine PENDANT la série. Il reste comme filet, et il attrape
# maintenant aussi l'interruption au clavier et l'arrêt demandé.
#
# Celui de la suite ordinaire n'est jamais touché : ces appareils portent le
# préfixe « OL parité » et sont créés par ce script.
#
# UN APPAREIL QUI SE BLOQUE DOIT ÉCHOUER VITE. Une capture s'est bloquée
# trente-cinq minutes sur « Timed out while evaluating UI query » avant
# d'abandonner : la limite d'exécution ramène cela à dix minutes, après quoi on
# préfère relancer l'appareil fautif que d'attendre.
#
# Usage :  scripts/ios-parite.sh [se|max] [light|dark]
#          sans argument, les deux formats et les deux thèmes.
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="$racine/docs/screens/ios/i2-parite"
derive="${OL_DERIVED_DATA:-$(mktemp -d)}"
journal="${OL_JOURNAL:-$(mktemp -t parite)}"
runtime="$(xcrun simctl list runtimes -j \
  | python3 -c "import json,sys;print(next(r['identifier'] for r in json.load(sys.stdin)['runtimes'] if r['isAvailable'] and 'iOS' in r['name']))")"

# Les deux choix, réductibles pour reprendre une seule capture manquante sans
# refaire la série entière.
#
# Écrit en `if` et non en `&&` : sous `set -e`, un test faux en fin de liste
# ferait sortir le script au lieu de garder la valeur par défaut.
appareils=(se max)
themes=(light dark)
if [ $# -ge 1 ]; then appareils=("$1"); fi
if [ $# -ge 2 ]; then themes=("$2"); fi

mkdir -p "$sortie"
cd "$racine/apps/ios"

jetables=()
nettoyer() {
  for udid in "${jetables[@]:-}"; do
    [ -n "$udid" ] || continue
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    xcrun simctl delete "$udid" >/dev/null 2>&1 || true
  done
  jetables=()
}
trap nettoyer EXIT INT TERM

type_de() {
  case "$1" in
    se) echo com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation ;;
    max) echo com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max ;;
    *) echo "format inconnu : $1 (se ou max)" >&2; exit 2 ;;
  esac
}

capturer() {
  local nom_court="$1"
  local udid
  udid="$(xcrun simctl create "OL parité $nom_court" "$(type_de "$nom_court")" "$runtime")"
  jetables+=("$udid")
  xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || xcrun simctl boot "$udid" || true

  for theme in "${themes[@]}"; do
    echo "→ $nom_court en $theme"
    TEST_RUNNER_OL_CAPTURE=1 \
    TEST_RUNNER_OL_CAPTURE_SCHEME="$theme" \
    xcodebuild test \
      -project Overlearn.xcodeproj \
      -scheme Overlearn \
      -destination "id=$udid" \
      -derivedDataPath "$derive" \
      -only-testing:OverlearnUITests/CaptureScreens/testCapturesDeLEspaceParent \
      -test-timeouts-enabled YES \
      -maximum-test-execution-time-allowance 600 \
      CODE_SIGNING_ALLOWED=NO \
      >"$journal" 2>&1 \
      || { grep -E "error:|failed|Executed" "$journal" | tail -20; echo "journal : $journal"; exit 1; }

    local conteneur
    conteneur="$(xcrun simctl get_app_container "$udid" \
      fr.overlearn.famille.uitests.xctrunner data)"
    # Seulement les deux écrans portés : le reste de la suite de captures est
    # déjà pris sur l'appareil de référence, et une planche par écran suffit.
    for ecran in qui-joue espace-parent; do
      cp "$conteneur/Documents/captures/$ecran-$theme.png" \
        "$sortie/$ecran-$nom_court-$theme.png"
    done
  done

  # L'appareil a fini : il part MAINTENANT, et non à la sortie du script.
  nettoyer
}

for appareil in "${appareils[@]}"; do
  capturer "$appareil"
done

cd "$racine"
node scripts/ios-parite.mjs
