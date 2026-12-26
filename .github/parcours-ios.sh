#!/usr/bin/env bash
#
# LES PARCOURS D'INTERFACE iOS SUR UN MAC DE GITHUB, sans le noyer.
#
# Relevé du 2026-12-23 (PR 120) : un Mac standard a 7 Go de mémoire et AUCUN
# swap. Au premier démarrage, le simulateur y lance ses widgets, ses fonds
# d'écran et Siri. Sur l'image `xcode-27` (iOS 27), la machine entière se fige,
# même avec l'application de `main` seule à l'écran ; sur `macos-26` (iOS 26),
# les mêmes parcours passent. D'où l'image choisie dans `ci.yml`, et l'arrêt
# forcé ci-dessous : une machine figée n'applique plus aucune limite.
#
#   parcours-ios.sh demarrer                       allège, puis démarre l'iPhone
#   parcours-ios.sh jouer NOM SECONDES OPTIONS…    joue des tests, arrêt forcé
#
# Tout ce qui doit survivre à un blocage est écrit dans $RUNNER_TEMP/captures.
set -uo pipefail

sortie="$RUNNER_TEMP/captures"
mkdir -p "$sortie"

# Des services du simulateur dont aucun écran de l'application ne se sert.
services=(
  apsd chronod PosterBoard liveactivitiesd navd homed healthd passd wcd
  assetsd photoanalysisd mediaanalysisd searchd duetexpertd biomed triald
  geoanalyticsd storekitd videosubscriptionsd assistant_cdmd corespeechd
  generativeexperiencesd sharingd email.maild amsengagementd
)

# `borne N commande…` : la tue pour de vrai au bout de N secondes.
borne() {
  local n=$1; shift
  "$@" & local p=$!
  for _ in $(seq 1 "$n"); do kill -0 "$p" 2>/dev/null || break; sleep 1; done
  if kill -9 "$p" 2>/dev/null; then echo "::warning::Tué après $n s : $1 ${2:-} ${3:-}"; fi
  wait "$p" 2>/dev/null
}

releve() {
  while :; do
    echo "=== $(date -u +%H:%M:%S) $(uptime | sed 's/.*load/load/')"
    vm_stat | awk '/free|occupied/ {gsub(/\./, "", $NF); printf "%s %d Mo  ", /free/ ? "libre" : "compressé", $NF * 16384 / 1048576} END {print ""}'
    ps -Aceo rss,%cpu,comm -m | sed -n 2,6p
    ps -Aceo %cpu,rss,comm -r | sed -n 2,4p
    sleep 10
  done
}

demarrer() {
  releve > "$sortie/machine.log" 2>&1 &
  disown
  sudo mdutil -a -i off > /dev/null 2>&1

  local udid
  udid="$(xcrun simctl list devices available -j |
    jq -r --arg ios "iOS-26" '.devices | to_entries[]
      | select(.key | contains($ios)) | .value[]
      | select(.name == "iPhone 17") | .udid' | tail -1)"
  [ -n "$udid" ] || { xcrun simctl list devices available; exit 1; }

  # AVANT le démarrage : le simulateur lit cette liste en s'allumant. Le chemin
  # n'est pas documenté par Apple, d'où le contrôle juste après.
  local liste="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$udid"
  mkdir -p "$liste"
  python3 -c 'import plistlib, sys
with open(sys.argv[1], "wb") as f:
    plistlib.dump({"com.apple." + s: True for s in sys.argv[2:]}, f)' \
    "$liste/disabled.plist" "${services[@]}"

  borne 240 xcrun simctl bootstatus "$udid" -b || exit 1
  if pgrep -x chronod | xargs -I{} ps -o command= -p {} | grep -q CoreSimulator; then
    echo '::warning::Le simulateur a ignoré la liste des services à éteindre.'
  fi
  echo "UDID=$udid" >> "$GITHUB_ENV"
  tail -10 "$sortie/machine.log"
}

jouer() {
  local nom=$1 limite=$2; shift 2
  local journal="$sortie/$nom.log" resultat="$RUNNER_TEMP/$nom.xcresult" code
  NSUnbufferedIO=YES xcodebuild test-without-building \
    -xctestrun "$(ls "$RUNNER_TEMP"/Products/*.xctestrun)" \
    -destination "platform=iOS Simulator,id=$UDID" \
    -resultBundlePath "$resultat" \
    -parallel-testing-enabled NO \
    -test-timeouts-enabled YES \
    -default-test-execution-time-allowance 180 \
    -maximum-test-execution-time-allowance 180 \
    "$@" > "$journal" 2>&1 &
  local x=$!
  for _ in $(seq 1 "$limite"); do kill -0 $x 2>/dev/null || break; sleep 1; done
  if kill -0 $x 2>/dev/null; then
    echo "::error::$nom : arrêt forcé après $limite s."
    borne 15 xcrun simctl io "$UDID" screenshot "$sortie/$nom-fige.png"
    kill -9 $x
    # Rend tout de suite la mémoire, sinon l'envoi du journal se fige aussi.
    pkill -9 -f launchd_sim
    code=1
  else
    wait $x; code=$?
  fi
  grep -aE "Test Case .*(passed|failed)|error:|Executed|TEST EXECUTE" "$journal"

  if [ -d "$resultat" ] &&
    borne 120 xcrun xcresulttool export attachments --path "$resultat" --output-path "$RUNNER_TEMP/brut-$nom"; then
    jq -r '.[].attachments[] | [.exportedFileName, .suggestedHumanReadableName] | @tsv' \
      "$RUNNER_TEMP/brut-$nom/manifest.json" |
      while IFS=$'\t' read -r fichier lisible; do
        # GitHub refuse TOUT l'envoi pour un seul guillemet dans un nom, et Xcode
        # en met un quand une attente échoue : les captures d'un échec se
        # perdaient, justement celles-là.
        lisible="$(printf '%s' "$lisible" | tr -d '"<>|*?:/\\\r\n')"
        cp "$RUNNER_TEMP/brut-$nom/$fichier" "$sortie/$lisible"
      done
  fi
  return "$code"
}

"$@"
