#!/usr/bin/env bash
#
# LES CAPTURES DE PARITÉ : les deux écrans portés, sur deux formats d'iPhone.
#
# Pourquoi deux formats et pas un : la carte d'enfant porte trois anneaux côte
# à côte, et c'est sur le PLUS PETIT iPhone encore vendu qu'elle casse si elle
# doit casser. Le grand format sert à l'inverse — vérifier que la carte ne
# s'étire pas en bande vide.
#
# Les deux simulateurs sont CRÉÉS puis SUPPRIMÉS par ce script : ce sont des
# appareils jetables, et en laisser traîner deux de plus sur cette machine
# coûterait de la place pour rien. Celui de la suite ordinaire n'est pas touché.
#
# Usage :  scripts/ios-parite.sh
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="$racine/docs/screens/ios/i2-parite"
derive="${OL_DERIVED_DATA:-$(mktemp -d)}"
journal="${OL_JOURNAL:-$(mktemp -t parite)}"
runtime="$(xcrun simctl list runtimes -j \
  | python3 -c "import json,sys;print(next(r['identifier'] for r in json.load(sys.stdin)['runtimes'] if r['isAvailable'] and 'iOS' in r['name']))")"

mkdir -p "$sortie"
cd "$racine/apps/ios"

jetables=()
nettoyer() {
  for udid in "${jetables[@]:-}"; do
    [ -n "$udid" ] || continue
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    xcrun simctl delete "$udid" >/dev/null 2>&1 || true
  done
}
trap nettoyer EXIT

capturer() {
  local nom_court="$1" type="$2"
  local udid
  udid="$(xcrun simctl create "OL parité $nom_court" "$type" "$runtime")"
  jetables+=("$udid")
  xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || xcrun simctl boot "$udid" || true

  for theme in light dark; do
    echo "→ $nom_court en $theme"
    TEST_RUNNER_OL_CAPTURE=1 \
    TEST_RUNNER_OL_CAPTURE_SCHEME="$theme" \
    xcodebuild test \
      -project Overlearn.xcodeproj \
      -scheme Overlearn \
      -destination "id=$udid" \
      -derivedDataPath "$derive" \
      -only-testing:OverlearnUITests/CaptureScreens/testCapturesDeLEspaceParent \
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
}

capturer se com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation
capturer max com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max

cd "$racine"
node scripts/ios-parite.mjs
