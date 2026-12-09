#!/usr/bin/env bash
#
# LES CAPTURES D'ÉCRAN DE L'APPLICATION iOS, en clair et en sombre.
#
# Pourquoi un script et non une marche à suivre : une capture prise à la main se
# refait mal, se refait rarement, et finit par montrer un écran qui n'existe
# plus. Celles-ci sont prises par `CaptureScreens` (cible OverlearnUITests), qui
# est IGNORÉ sauf si `OL_CAPTURE=1` — donc elles ne pèsent pas sur la CI.
#
# Le préfixe `TEST_RUNNER_` est ce qui fait passer une variable au processus de
# test : xcodebuild la transmet au lanceur en retirant le préfixe. Sans lui, le
# test ne verrait rien et se contenterait d'être ignoré.
#
# Usage :  scripts/ios-captures.sh [dossier de sortie]
#          (par défaut docs/screens/ios/i2)
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="${1:-$racine/docs/screens/ios/i2}"
# UN CHEMIN RELATIF EST RÉSOLU TOUT DE SUITE, pas après le `cd` plus bas.
# Le script entre dans `apps/ios` pour appeler xcodebuild, et la copie finale
# cherchait alors « docs/screens/… » SOUS `apps/ios` : « Not a directory », après
# plusieurs minutes de simulateur. L'erreur arrivait à la fin, donc le plus tard
# possible.
mkdir -p "$sortie"
sortie="$(cd "$sortie" && pwd)"
appareil="${OL_SIMULATEUR:-iPhone 17 Pro}"
derive="${OL_DERIVED_DATA:-$(mktemp -d)}"
journal="${OL_JOURNAL:-$(mktemp -t captures)}"
# UNE SEULE ÉPREUVE, quand on ne veut qu'un jeu de captures : `OL_CAPTURE_TEST`
# porte le nom de la méthode (`testCapturesDeLaFiche`). Sans elle, les quinze
# parcours tournent, ce qui prend une douzaine de minutes PAR THÈME.
epreuve="${OL_CAPTURE_TEST:+/$OL_CAPTURE_TEST}"

# L'APPAREIL EST NOMMÉ PAR SON UDID, et démarré AVANT xcodebuild. Un simulateur
# que xcodebuild a démarré lui-même, il l'éteint en partant — et le conteneur du
# lanceur, où sont les captures, n'est plus lisible (« No devices are booted »).
udid="$(xcrun simctl list devices available -j \
  | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];print(next(x['udid'] for v in d.values() for x in v if x['name']=='$appareil'))")"
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || xcrun simctl boot "$udid" || true

mkdir -p "$sortie"

# LE CONTENEUR DU LANCEUR EST VIDÉ AVANT DE COMMENCER.
#
# Il survit d'une exécution à l'autre : une capture renommée ou supprimée dans
# le code restait là, et `cp` la recopiait dans le dépôt à chaque passage comme
# si elle venait d'être prise. C'est ainsi que « mode-enfant-light.png » est
# revenu deux fois après le renommage du 2026-12-09. Une capture doit venir de
# CETTE exécution, sinon elle ment sur ce que l'écran montre aujourd'hui.
conteneur_initial="$(xcrun simctl get_app_container "$udid" \
  fr.overlearn.famille.uitests.xctrunner data 2>/dev/null || true)"
if [ -n "$conteneur_initial" ] && [ -d "$conteneur_initial/Documents/captures" ]; then
  rm -f "$conteneur_initial/Documents/captures/"*.png \
        "$conteneur_initial/Documents/captures/"*.txt
fi

cd "$racine/apps/ios"

for theme in light dark; do
  echo "→ captures en $theme"
  TEST_RUNNER_OL_CAPTURE=1 \
  TEST_RUNNER_OL_CAPTURE_SCHEME="$theme" \
  xcodebuild test \
    -project Overlearn.xcodeproj \
    -scheme Overlearn \
    -destination "id=$udid" \
    -derivedDataPath "$derive" \
    -only-testing:"OverlearnUITests/CaptureScreens$epreuve" \
    CODE_SIGNING_ALLOWED=NO \
    >"$journal" 2>&1 \
    || { grep -E "error:|failed|Executed" "$journal" | tail -20; echo "journal : $journal"; exit 1; }

  # Le lanceur écrit dans SON conteneur ; on le retrouve par son identifiant.
  conteneur="$(xcrun simctl get_app_container "$udid" \
    fr.overlearn.famille.uitests.xctrunner data)"
  cp "$conteneur/Documents/captures/"*.png "$sortie/"
  # LES RELEVÉS AUSSI, et pas seulement les images.
  #
  # `CaptureScreens.note(...)` écrit des relevés texte à côté des captures, pour
  # ce qu'une image ne peut pas montrer : le clavier qu'iOS expose sans le
  # dessiner, et depuis le lot K le compte de couleurs qui distingue un avatar
  # dessiné d'un rond. Ils restaient dans le conteneur du simulateur, donc
  # illisibles pour une revue — la preuve existait et personne ne pouvait la
  # lire. `|| true` : toutes les épreuves n'en écrivent pas.
  cp "$conteneur/Documents/captures/"*.txt "$sortie/" 2>/dev/null || true
done

echo "→ $(ls -1 "$sortie"/*.png | wc -l | tr -d ' ') fichiers dans $sortie"
