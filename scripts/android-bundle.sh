#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# LE PAQUET ANDROID POUR GOOGLE PLAY (.aab), SIGNÉ, AVEC SON NUMÉRO CALCULÉ.
#
# C'EST IBRAHIMA QUI LE LANCE, dans un terminal : la clé d'envoi est la sienne,
# et `keytool` puis `jarsigner` lui demandent le mot de passe directement. Ce
# script ne le lit pas, ne le reçoit pas et ne l'écrit nulle part.
#
# La clé vit hors du dépôt, dans ~/.overlearn/overlearn-upload.jks. Elle est
# fabriquée au premier lancement. La perdre n'est pas définitif : Google garde
# la vraie clé de signature et remplace la clé d'envoi sur demande.
#
# CE SCRIPT N'ENVOIE RIEN : le fichier se dépose dans la Play Console.
#
#   bash scripts/android-bundle.sh [dossier-de-sortie]
# ---------------------------------------------------------------------------
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="${1:-$HOME/.overlearn/play}"
# Hors du dépôt : son chemin porte une apostrophe, que Gradle supporte mal
# (voir apps/android/settings.gradle.kts).
fabrique="$HOME/.overlearn/build-android/play"
cle="${OVERLEARN_UPLOAD_KEYSTORE:-$HOME/.overlearn/overlearn-upload.jks}"
alias_cle="upload"

studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
if [ -d "$studio" ]; then
  export JAVA_HOME="$studio"
fi
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"

# keytool et jarsigner : ceux du JDK choisi, sinon ceux du système.
outil() {
  if [ -x "${JAVA_HOME:-}/bin/$1" ]; then
    echo "$JAVA_HOME/bin/$1"
  else
    command -v "$1"
  fi
}
keytool="$(outil keytool)"
jarsigner="$(outil jarsigner)"

# Les trois réglages publics de l'application. Sans eux, elle compile et
# s'ouvre sur « pas configurée » : le refus doit tomber ici.
ref="$(jq -r '.recette.ref_supabase // empty' "$racine/.github/cibles.json")"
site="$(jq -r '.recette.url_web // empty' "$racine/.github/cibles.json")"
publiable="${OVERLEARN_SUPABASE_PUBLISHABLE_KEY:-$(cd "$racine" && gh variable get SUPABASE_PUBLISHABLE_KEY --env recette)}"
if [ -z "$ref" ] || [ -z "$site" ]; then
  echo "✗ .github/cibles.json ne donne pas l'adresse de la base ou du site." >&2
  exit 1
fi
if [[ ! "$publiable" =~ ^sb_publishable_[A-Za-z0-9_-]+$ ]]; then
  echo "✗ la clé publiable est absente, ou n'en est pas une. Rien n'est fabriqué." >&2
  exit 1
fi

numero="$(git -C "$racine" rev-list --count HEAD)"
version="$(sed -n 's/^ *versionName = "\(.*\)"$/\1/p' "$racine/apps/android/app/build.gradle.kts")"
echo "→ Over'Learn $version (numéro $numero)"

(
  cd "$racine/apps/android"
  OVERLEARN_SUPABASE_URL="https://$ref.supabase.co" \
  OVERLEARN_SUPABASE_PUBLISHABLE_KEY="$publiable" \
  OVERLEARN_WEB_URL="$site" \
  OVERLEARN_VERSION_CODE="$numero" \
  OVERLEARN_BUILD_DIR="$fabrique" \
    ./gradlew :app:bundleRelease --no-daemon --console=plain -q
)

mkdir -p "$sortie"
paquet="$sortie/overlearn-$version-$numero.aab"

if [ ! -f "$cle" ]; then
  echo
  echo "→ Première fois : fabrication de ta clé d'envoi."
  echo "  Choisis un mot de passe et garde-le dans ton gestionnaire de mots de passe."
  mkdir -p "$(dirname "$cle")"
  chmod 700 "$(dirname "$cle")"
  "$keytool" -genkeypair -keystore "$cle" -storetype PKCS12 -alias "$alias_cle" \
    -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Over'Learn, C=FR"
  chmod 600 "$cle"
fi

echo
echo "→ Signature : tape le mot de passe de ta clé d'envoi."
"$jarsigner" -keystore "$cle" -sigalg SHA256withRSA -digestalg SHA-256 \
  -signedjar "$paquet.partiel" \
  "$fabrique/app/outputs/bundle/release/app-release.aab" "$alias_cle" >/dev/null
verdict="$("$jarsigner" -verify "$paquet.partiel")"
if [[ "$verdict" != *"jar verified"* ]]; then
  echo "✗ la signature ne se vérifie pas : rien n'est livré." >&2
  exit 1
fi
mv "$paquet.partiel" "$paquet"

echo
echo "✓ paquet signé : $paquet"
echo "  À déposer dans la Play Console : Tests > Test interne > Créer une version."
