#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# UNE ARCHIVE D'OVER'LEARN, AVEC SON NUMÉRO DE BUILD CALCULÉ.
#
# Pourquoi un script plutôt que le menu « Product > Archive » d'Xcode : le
# numéro de build (CFBundleVersion) doit croître à chaque envoi sur App Store
# Connect, et un nombre tapé à la main s'oublie exactement une fois — au
# deuxième envoi, dix minutes après le début du téléversement.
#
# Le numéro vient donc de `git rev-list --count HEAD` : il croît à chaque
# commit, il est le même pour tout le monde, et il nomme exactement le code
# archivé. La version COMMERCIALE, elle, se décide à la main dans
# `apps/ios/Config/Overlearn.xcconfig` (OVERLEARN_MARKETING_VERSION).
#
# DEUX MODES :
#   - sans Team ID → archive NON SIGNÉE. Elle ne s'envoie pas, mais elle prouve
#     que la configuration tient : réglages, Info.plist, droits, ressources.
#     C'est le contrôle qu'on peut faire sans compte Apple.
#   - avec DEVELOPMENT_TEAM rempli dans `Config/Local.xcconfig` → archive
#     signée, exportable avec `apps/ios/ExportOptions.plist`.
#
# CE SCRIPT NE TÉLÉVERSE RIEN et ne touche à aucun compte : l'envoi se fait
# depuis Xcode, par Ibrahima (ADR 0054).
#
#   bash scripts/ios-archive.sh [dossier-de-sortie]
# ---------------------------------------------------------------------------
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="${1:-$racine/apps/ios/build}"
projet="$racine/apps/ios/Overlearn.xcodeproj"

build="$(git -C "$racine" rev-list --count HEAD)"
version="$(sed -n 's/^OVERLEARN_MARKETING_VERSION = //p' \
  "$racine/apps/ios/Config/Overlearn.xcconfig" | tr -d ' ')"

equipe=""
if [ -f "$racine/apps/ios/Config/Local.xcconfig" ]; then
  equipe="$(sed -n 's/^DEVELOPMENT_TEAM = //p' \
    "$racine/apps/ios/Config/Local.xcconfig" | tr -d ' ')"
fi

echo "→ Over'Learn $version (build $build)"
mkdir -p "$sortie"
archive="$sortie/Overlearn-$version-$build.xcarchive"

commun=(
  -project "$projet"
  -scheme Overlearn
  -configuration Release
  -destination 'generic/platform=iOS'
  -archivePath "$archive"
  "CURRENT_PROJECT_VERSION=$build"
)

if [ -z "$equipe" ]; then
  echo "→ aucun Team ID : archive NON SIGNÉE (contrôle de configuration)"
  echo "  Pour une archive envoyable : remplir DEVELOPMENT_TEAM dans"
  echo "  apps/ios/Config/Local.xcconfig, puis relancer."
  xcodebuild archive "${commun[@]}" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
    | tail -40
else
  echo "→ Team ID trouvé : archive signée"
  xcodebuild archive "${commun[@]}" "DEVELOPMENT_TEAM=$equipe" | tail -40
fi

echo
echo "archive : $archive"
echo
echo "ENSUITE, ET C'EST IBRAHIMA QUI LE FAIT :"
echo "  Xcode > Window > Organizer > Archives > Distribute App"
echo "  ou : xcodebuild -exportArchive -archivePath \"$archive\" \\"
echo "        -exportOptionsPlist apps/ios/ExportOptions.plist \\"
echo "        -exportPath \"$sortie/export\""
