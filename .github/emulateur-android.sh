#!/usr/bin/env bash
#
# LES TESTS D'INTERFACE ANDROID SUR UN ÉMULATEUR DE GITHUB (ADR 0094).
#
#   emulateur-android.sh installer   ouvre KVM, prend l'image système, crée le téléphone
#   emulateur-android.sh demarrer    l'allume, et attend qu'il soit vraiment prêt
#   emulateur-android.sh jouer       joue toute la suite, puis range captures et journaux
#
# Les outils sont ceux du SDK déjà posé sur le coureur : aucune action tierce.
# Tout ce qui se regarde après coup est écrit dans $RUNNER_TEMP/android.
set -uo pipefail

sdk="${ANDROID_HOME:?le SDK du coureur manque}"
sortie="${RUNNER_TEMP:?}/android"
image='system-images;android-36;google_apis;x86_64'
telephone='pixel'
adb="$sdk/platform-tools/adb"
# Sans elle, `avdmanager` et `emulator` ne rangent pas le téléphone au même endroit.
export ANDROID_AVD_HOME="${RUNNER_TEMP}/avd"
mkdir -p "$sortie/captures" "$ANDROID_AVD_HOME"

outil() {
  local nom=$1 trouve
  shift
  trouve="$(ls "$sdk"/cmdline-tools/*/bin/"$nom" | sort -V | tail -1)"
  "$trouve" "$@"
}

installer() {
  # KVM est là, mais réservé à root : sans lui, l'émulateur mettrait dix fois plus.
  echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' |
    sudo tee /etc/udev/rules.d/99-kvm4all.rules > /dev/null
  sudo udevadm control --reload-rules
  sudo udevadm trigger --name-match=kvm
  [ -w /dev/kvm ] || sudo chmod 666 /dev/kvm
  [ -w /dev/kvm ] || { echo '::error::Pas de KVM sur ce coureur.'; exit 1; }

  yes 2> /dev/null | outil sdkmanager --licenses > /dev/null
  outil sdkmanager --install emulator platform-tools "$image" > "$sortie/sdk.log" 2>&1 ||
    { tail -30 "$sortie/sdk.log"; exit 1; }
  # Un Pixel 7 : 1080 × 2400, soit 411 × 914 dp. Une taille courante.
  echo no | outil avdmanager create avd --force --name "$telephone" \
    --package "$image" --device pixel_7 || exit 1
}

demarrer() {
  local debut=$SECONDS
  nohup "$sdk/emulator/emulator" -avd "$telephone" \
    -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics \
    -gpu swiftshader_indirect -camera-back none -camera-front none \
    -memory 4096 -change-locale fr-FR > "$sortie/emulateur.log" 2>&1 &

  # `wait-for-device` rend la main bien avant la fin du démarrage : c'est la
  # propriété, puis le gestionnaire de paquets, qui disent la vérité.
  for _ in $(seq 1 150); do
    if [ "$("$adb" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ] &&
      "$adb" shell pm path android > /dev/null 2>&1; then
      break
    fi
    pgrep -f "avd $telephone" > /dev/null ||
      { echo '::error::L’émulateur s’est arrêté.'; tail -40 "$sortie/emulateur.log"; exit 1; }
    sleep 2
  done
  [ "$("$adb" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ] ||
    { echo '::error::L’émulateur n’a pas démarré en cinq minutes.'; exit 1; }

  for echelle in window_animation_scale transition_animation_scale animator_duration_scale; do
    "$adb" shell settings put global "$echelle" 0
  done
  # Une boîte « ne répond pas » du système cacherait l'écran sous test.
  "$adb" shell settings put global hide_error_dialogs 1
  "$adb" shell input keyevent KEYCODE_WAKEUP
  "$adb" shell wm dismiss-keyguard
  echo "Téléphone prêt en $((SECONDS - debut)) s : Android" \
    "$("$adb" shell getprop ro.build.version.release)" \
    "$("$adb" shell wm size)" "$("$adb" shell getprop persist.sys.locale)"
}

jouer() {
  local debut=$SECONDS code
  "$adb" logcat -c
  "$adb" logcat -v time '*:W' TestRunner:I > "$sortie/appareil.log" 2>&1 &
  local journal=$!
  ./gradlew :app:connectedDebugAndroidTest --no-daemon --console=plain
  code=$?
  kill "$journal" 2> /dev/null
  echo "Suite jouée en $((SECONDS - debut)) s."

  find app/build/outputs/connected_android_test_additional_output -name '*.png' \
    -exec cp {} "$sortie/captures/" \; 2> /dev/null
  cp -R app/build/reports/androidTests "$sortie/rapport" 2> /dev/null
  cp -R app/build/outputs/androidTest-results "$sortie/resultats" 2> /dev/null
  python3 "$(dirname "${BASH_SOURCE[0]}")/resultats-android.py" "$sortie/resultats" || code=1
  return "$code"
}

"$@"
