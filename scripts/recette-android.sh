#!/usr/bin/env bash
#
# UNE RECETTE ANDROID, ET PLUS UNE FRAPPE.
#
# Le pendant de `scripts/recette-ios.sh` pour le client Android. Le script crée
# un compte parent ÉPHÉMÈRE dans la Recette, compile l'application avec l'URL
# et la clé publiable du projet, l'installe sur l'AVD, s'y connecte EN TAPANT
# DANS L'APPLICATION, prend les captures en thème clair et en thème sombre, puis
# EFFACE le compte — y compris si la recette échoue, y compris sur Ctrl-C, y
# compris si le terminal se ferme.
#
# LES FORMES VIENNENT DE `recette-ios.sh`, ET ELLES SONT RECOPIÉES EXPRÈS :
#
#   - UNE CLÉ SE RECONNAÎT À SON PRÉFIXE, jamais à son nom. Un nom est écrit
#     par un humain : une clé publiable nommée « service_role » passerait un
#     filtre sur le nom, et c'est la clé secrète qu'on croirait tenir.
#   - `if ! x="$(…)"` PARTOUT. Sous `set -Eeuo pipefail`, un `curl` qui échoue
#     dans une substitution de commande tue l'étape AVANT la ligne qui explique
#     pourquoi.
#   - L'ADRESSE EST FIXÉE, ET LE NETTOYAGE ARMÉ, AVANT LA CRÉATION. Si la
#     création réussit côté serveur et échoue côté client, le compte existe et
#     nous n'avons pas son identifiant : le nettoyage retombe sur l'adresse.
#   - RIEN DE SENSIBLE DANS `argv`, lisible par `ps` pour tout le monde. Les
#     clés voyagent dans des en-têtes lus sur l'entrée standard (`curl -H @-`),
#     et le mot de passe arrive à `jq` par un tube (`-Rs`).
#   - LE NETTOYAGE QUI ÉCHOUE NOMME LE COMPTE SURVIVANT.
#
# LA DUPLICATION EST ASSUMÉE, ET ELLE EST UNE DETTE. La lecture des clés
# (épreuves d'extraction comprises) existe maintenant en deux copies. Les
# extraire dans un `scripts/lib-cles-recette.sh` partagé est le bon geste ; il
# touche l'outil de recette iOS, qui est en service, et ne se fait donc pas au
# milieu d'un lot Android. C'est signalé à la session de pilotage.
#
# CE QUI DIFFÈRE D'iOS, ET POURQUOI
#
#   - iOS lance l'application DÉJÀ CONNECTÉE, par une porte de debug dédiée.
#     Android n'en a pas, et n'en aura pas : injecter une session voudrait dire
#     écrire un jeton dans le coffre depuis l'extérieur, donc une porte vers le
#     Keystore — exactement ce que l'ADR 0071 refuse. Le script tape donc dans
#     l'application, comme un parent.
#   - LE MOT DE PASSE NE PASSE PAS PAR `argv` D'`adb`. `adb shell input text X`
#     exposerait X dans `ps`. Les commandes sont donc écrites sur l'ENTRÉE
#     STANDARD d'`adb shell`, qui les transmet par son canal : rien n'apparaît
#     dans la table des processus.
#   - LES ÉLÉMENTS SONT TROUVÉS PAR LEUR NOM, jamais par des coordonnées.
#     `MainActivity` expose les étiquettes Compose à UiAutomator en debug ; le
#     script lit la hiérarchie et calcule le centre de l'élément voulu. Un
#     script à coordonnées se casse au premier changement de marge, en silence.
#
# AUCUNE ÉCRITURE DANS LA RECETTE HORS DE SON PROPRE COMPTE : pas de `db push`,
# pas de migration, pas d'éditeur SQL (ADR 0064).
#
# Usage :  bash scripts/recette-android.sh
#          RECETTE_COMPTE_A_EFFACER=<uuid> bash scripts/recette-android.sh
set -Eeuo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
paquet='fr.overlearn.app.dev'
activite="$paquet/fr.overlearn.app.MainActivity"
captures="$racine/docs/screens/android/a1"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export JAVA_HOME="${JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"

# ---------------------------------------------------------------------------
# LE JETON MANAGEMENT, S'IL EST DANS LE TROUSSEAU — ET IL N'EST PAS EXIGÉ
#
# Même ordre qu'iOS : l'élément de trousseau dédié d'abord, la CLI Supabase
# ensuite, qui détient déjà le jeton d'Ibrahima dans son propre trousseau.
# Rien à déposer, rien à taper.
# ---------------------------------------------------------------------------
service_du_jeton='overlearn-supabase-token'
jeton_management=''
if jeton_management="$(security find-generic-password -w -s "$service_du_jeton" 2>/dev/null)"; then
  if [ -z "$jeton_management" ]; then
    echo "Le trousseau porte « $service_du_jeton » avec une valeur VIDE : on l'ignore." >&2
  fi
else
  jeton_management=''
fi

# ---------------------------------------------------------------------------
# LE PROJET : CELUI QU'ON A LE DROIT D'APPELER
#
# `OVERLEARN_RECETTE_PROJECT_REF` est VERSIONNÉE et n'est pas un secret —
# `docs/environnements.md` l'écrit en clair. Elle vit dans le xcconfig d'iOS
# parce que c'est là qu'elle a été écrite la première fois, et il n'y a qu'UN
# projet de recette pour les trois clients : la recopier ici créerait une
# seconde vérité qui finirait par mentir. Le jour où un troisième client la
# lira, elle déménagera dans un fichier partagé — pas avant, et pas au milieu
# d'un lot.
#
# L'URL de l'application s'en DÉDUIT (`https://<ref>.supabase.co`). Android n'a
# donc aucun fichier de configuration à remplir pour que cette recette tourne,
# et surtout : il n'y a aucune façon de pointer ce script sur la production
# sans changer une valeur versionnée, visible en revue.
# ---------------------------------------------------------------------------
attendu="$(sed -n 's/^[[:space:]]*OVERLEARN_RECETTE_PROJECT_REF[[:space:]]*=[[:space:]]*//p' \
  "$racine/apps/ios/Config/Overlearn.xcconfig" | tail -1 | tr -d '[:space:]')"
if [ -z "$attendu" ]; then
  echo "OVERLEARN_RECETTE_PROJECT_REF est vide dans apps/ios/Config/Overlearn.xcconfig :" >&2
  echo "sans référence attendue, rien ne dit devant quel projet on se trouve. Refus." >&2
  exit 1
fi
hote="https://$attendu.supabase.co"
echo "Projet de recette : $attendu"

# ---------------------------------------------------------------------------
# LES DEUX CLÉS, RECONNUES À LEUR VALEUR ET À RIEN D'AUTRE
# ---------------------------------------------------------------------------
choisir_cle() {
  jq -r --arg genre "$1" '
    (if type == "object" then .keys else . end)
    | [.[] | select(.api_key | startswith("sb_" + $genre + "_"))] | first
    | .api_key // empty'
}

extraire_json() {
  local texte="$1" lignes debut fin bloc premier
  lignes="$(printf '%s\n' "$texte" | wc -l | tr -d '[:space:]')"
  for ((debut = 1; debut <= lignes; debut++)); do
    premier="$(printf '%s\n' "$texte" | sed -n "${debut}p" |
      sed 's/^[[:space:]]*//' | cut -c1)"
    [ "$premier" = '{' ] || [ "$premier" = '[' ] || continue
    for ((fin = lignes; fin >= debut; fin--)); do
      bloc="$(printf '%s\n' "$texte" | sed -n "${debut},${fin}p")"
      if printf '%s' "$bloc" | jq empty >/dev/null 2>&1; then
        printf '%s' "$bloc"
        return 0
      fi
    done
  done
  return 1
}

# Les épreuves, rejouées à chaque exécution : ce qui n'est pas rejoué se remet
# à mentir. La clé publiable factice s'appelle « service_role » — le tri par
# VALEUR doit tenir.
epreuves_extraction() {
  local faux_publiable='sb_publishable_FAUSSE_VALEUR_D_EPREUVE'
  local faux_secret='sb_secret_FAUSSE_VALEUR_D_EPREUVE'
  local avis='A new version of Supabase CLI is available: v9.9.9'
  local compact indente defauts=0 nom texte extrait p s
  compact="$(jq -cn --arg p "$faux_publiable" --arg s "$faux_secret" \
    '{keys: [{name: "service_role", api_key: $p}, {name: "anon", api_key: $s}]}')"
  indente="$(printf '%s' "$compact" | jq .)"
  for nom in 'JSON seul' 'JSON puis avis' 'avis puis JSON' 'indenté entre deux avis'; do
    case "$nom" in
      'JSON seul') texte="$compact" ;;
      'JSON puis avis') texte="$compact"$'\n'"$avis" ;;
      'avis puis JSON') texte="$avis"$'\n'"$compact" ;;
      *) texte="$avis"$'\n'"$indente"$'\n'"$avis" ;;
    esac
    if ! extrait="$(extraire_json "$texte")"; then
      echo "Épreuve « $nom » : aucun bloc JSON trouvé." >&2
      defauts=$((defauts + 1))
      continue
    fi
    if ! p="$(printf '%s' "$extrait" | choisir_cle publishable)" ||
      ! s="$(printf '%s' "$extrait" | choisir_cle secret)"; then
      echo "Épreuve « $nom » : bloc illisible." >&2
      defauts=$((defauts + 1))
      continue
    fi
    if [ "$p" != "$faux_publiable" ] || [ "$s" != "$faux_secret" ]; then
      echo "Épreuve « $nom » : la paire factice attendue n'est pas ressortie." >&2
      defauts=$((defauts + 1))
    fi
  done
  if [ "$defauts" -ne 0 ]; then
    echo "$defauts épreuve(s) en défaut : refus de lire une vraie clé avec ce filtre." >&2
    return 1
  fi
  echo "Lecture des clés : 4 épreuves d'extraction rejouées, toutes passées."
}

cle_secrete=''
cle_publiable=''

lire_les_cles() {
  local brut='' reponse='' journal=''
  if [ -n "$jeton_management" ]; then
    if ! brut="$(curl -sS --fail-with-body \
      -H @<(printf 'Authorization: Bearer %s\n' "$jeton_management") \
      "https://api.supabase.com/v1/projects/$attendu/api-keys?reveal=true")"; then
      echo "L'API Management a refusé la lecture des clés de $attendu : $brut" >&2
      return 1
    fi
  else
    journal="$(mktemp "${TMPDIR:-/tmp}/recette-android-cli.XXXXXX")"
    if ! brut="$(supabase projects api-keys --reveal --remote="$attendu" \
      --output-format json 2>"$journal")"; then
      cat >&2 <<AIDE
Ni jeton dans le trousseau, ni CLI Supabase utilisable.

La CLI a répondu : $(cat "$journal")

DEUX FAÇONS D'EN SORTIR :
  1. connecter la CLI :  supabase login
  2. ou déposer un jeton Management dans le trousseau, UNE FOIS :
       security add-generic-password -a "\$USER" -s $service_du_jeton -w
     (la commande demande la valeur sans l'afficher)
AIDE
      rm -f "$journal"
      return 1
    fi
    rm -f "$journal"
  fi

  if ! reponse="$(extraire_json "$brut")"; then
    unset brut
    echo "La réponse reçue ne porte aucun bloc JSON valide : refus de deviner." >&2
    return 1
  fi
  unset brut
  cle_secrete="$(printf '%s' "$reponse" | choisir_cle secret)"
  cle_publiable="$(printf '%s' "$reponse" | choisir_cle publishable)"
  unset reponse
  if [ -z "$cle_secrete" ] || [ -z "$cle_publiable" ]; then
    echo "Le projet $attendu n'a pas rendu ses deux clés « sb_ ». Refus de continuer." >&2
    return 1
  fi
  if [ "$cle_secrete" = "$cle_publiable" ]; then
    echo "Les deux clés lues sont IDENTIQUES : le tri a échoué. Refus d'agir." >&2
    return 1
  fi
}

if ! epreuves_extraction; then exit 1; fi
if ! lire_les_cles; then exit 1; fi
echo "Clés du projet lues (aucune n'est affichée)."

# ---------------------------------------------------------------------------
# LE COMPTE ÉPHÉMÈRE
#
# Mot de passe en hexadécimal : aucun caractère à échapper, ni pour le shell,
# ni pour JSON, ni pour `input text` de l'émulateur. `example.com` est réservé
# par la RFC 2606 : il ne reçoit rien.
# ---------------------------------------------------------------------------
mot_de_passe="$(openssl rand -hex 24)"
adresse="android-recette+$(date -u +%Y%m%d%H%M%S)-$$@example.com"
identifiant=''

appel_admin() {
  local methode="$1" chemin="$2"
  shift 2
  curl -sS --fail-with-body -X "$methode" \
    -H @<(printf 'apikey: %s\nAuthorization: Bearer %s\n' "$cle_secrete" "$cle_secrete") \
    "$@" "$hote/auth/v1$chemin"
}

laisse() {
  echo "" >&2
  echo "LE COMPTE ÉPHÉMÈRE « ${identifiant:-$adresse} » N'A PAS ÉTÉ EFFACÉ : $1" >&2
  echo "À supprimer à la main : tableau de bord Supabase → Authentication → Users." >&2
}

nettoyer() {
  local etat=$?
  trap - EXIT INT TERM HUP

  echo ''
  echo 'Effacement du compte éphémère…'
  if [ -z "$identifiant" ]; then
    echo "  identifiant inconnu : recherche de « $adresse »…"
    local liste
    if ! liste="$(appel_admin GET /admin/users -G --data-urlencode "filter=$adresse")"; then
      laisse "la recherche par adresse a échoué ($liste)"
      exit 1
    fi
    if ! identifiant="$(printf '%s' "$liste" |
      jq -r --arg a "$adresse" 'first(.users[]? | select(.email == $a) | .id) // empty')"; then
      laisse "la réponse de la recherche par adresse est illisible"
      exit 1
    fi
    if [ -z "$identifiant" ]; then
      echo "  aucun compte ne porte « $adresse » : la création n'avait rien laissé."
      exit "$etat"
    fi
    echo "  trouvé : $identifiant"
  fi

  local sortie code_erreur=''
  if ! sortie="$(appel_admin DELETE "/admin/users/$identifiant")"; then
    code_erreur="$(printf '%s' "$sortie" | jq -r '.error_code // empty' 2>/dev/null || true)"
    if [ "$code_erreur" = 'user_not_found' ]; then
      echo "  compte $identifiant déjà absent."
      exit "$etat"
    fi
    laisse "la suppression a échoué ($sortie)"
    exit 1
  fi
  echo "  compte $identifiant effacé, en cascade."
  exit "$etat"
}
# `HUP` en plus des trois autres : un terminal qu'on ferme envoie SIGHUP, et
# sans cette ligne le compte éphémère survivrait dans la Recette.
trap nettoyer EXIT INT TERM HUP

if [ -n "${RECETTE_COMPTE_A_EFFACER:-}" ]; then
  identifiant="$RECETTE_COMPTE_A_EFFACER"
  echo "Rattrapage : effacement du compte $identifiant."
  nettoyer
fi

echo "Compte éphémère : $adresse"
corps="$(printf '%s' "$mot_de_passe" |
  jq -Rsc --arg a "$adresse" '{email: $a, password: ., email_confirm: true}')"
if ! utilisateur="$(printf '%s' "$corps" |
  appel_admin POST /admin/users -H 'Content-Type: application/json' --data @-)"; then
  echo "La création du compte éphémère a échoué : $utilisateur" >&2
  exit 1
fi
unset corps
identifiant="$(printf '%s' "$utilisateur" | jq -r '.id // empty')"
if [ -z "$identifiant" ]; then
  echo "La création a répondu sans identifiant. Le nettoyage cherchera $adresse." >&2
  exit 1
fi
echo "  créé : $identifiant"

# ---------------------------------------------------------------------------
# L'APPAREIL
#
# L'émulateur DÉJÀ DÉMARRÉ est repris tel quel. Aucun AVD n'est créé ni
# supprimé par ce script : celui du poste porte le Play Store, dont A8 aura
# besoin pour la facturation, et le recréer coûte un téléchargement d'image.
# ---------------------------------------------------------------------------
if ! appareil="$(adb devices | awk '/emulator-[0-9]+\tdevice/ {print $1; exit}')" ||
  [ -z "$appareil" ]; then
  echo "Aucun émulateur démarré. Le lancer d'abord :" >&2
  echo "  \$ANDROID_HOME/emulator/emulator -avd Pixel7_36 &" >&2
  exit 1
fi
echo "Appareil : $appareil"

adb() { command adb -s "${appareil:-}" "$@"; }

# Les commandes qui portent une valeur sensible passent par l'ENTRÉE STANDARD
# d'`adb shell`, jamais par `argv` : `ps` ne doit rien pouvoir lire.
shell_discret() { printf '%s\n' "$1" | command adb -s "$appareil" shell; }

# L'élément est trouvé PAR SON NOM. `testTagsAsResourceId` est posé par
# `MainActivity` en debug : les étiquettes Compose apparaissent alors comme
# `resource-id` dans le vidage d'UiAutomator.
centre_de() {
  local etiquette="$1" vidage essai
  for essai in 1 2 3 4 5 6 7 8 9 10; do
    vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
    local bornes
    bornes="$(printf '%s' "$vidage" |
      tr '>' '\n' |
      grep -F "resource-id=\"$etiquette\"" |
      sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p' |
      head -1)"
    if [ -n "$bornes" ]; then
      # shellcheck disable=SC2086
      set -- $bornes
      printf '%s %s\n' "$(((  $1 + $3 ) / 2))" "$(((  $2 + $4 ) / 2))"
      return 0
    fi
    sleep 1
  done
  echo "L'élément « $etiquette » n'est pas apparu après dix secondes." >&2
  return 1
}

taper_sur() {
  local position
  if ! position="$(centre_de "$1")"; then return 1; fi
  # shellcheck disable=SC2086
  adb shell input tap $position
  sleep 1
}

capturer() {
  mkdir -p "$captures"
  command adb -s "$appareil" exec-out screencap -p > "$captures/$1.png"
  echo "  capture : docs/screens/android/a1/$1.png"
}

nuit() {
  adb shell cmd uimode night "$1" >/dev/null
  sleep 2
}

# ---------------------------------------------------------------------------
# COMPILATION ET INSTALLATION
#
# L'URL et la clé publiable passent par l'ENVIRONNEMENT, lu par
# `app/build.gradle.kts` : aucun fichier n'est écrit, donc rien à nettoyer et
# rien à oublier dans un dépôt. La clé SECRÈTE, elle, ne va jamais sur
# l'appareil — elle ne sert qu'aux appels d'administration de ce script.
# ---------------------------------------------------------------------------
echo 'Compilation…'
(
  cd "$racine/apps/android"
  OVERLEARN_SUPABASE_URL="$hote" \
    OVERLEARN_SUPABASE_PUBLISHABLE_KEY="$cle_publiable" \
    ./gradlew :app:installDebug --console=plain -q
)
echo '  installée.'

nuit no
adb shell am force-stop "$paquet" >/dev/null 2>&1 || true
adb shell am start -n "$activite" >/dev/null
sleep 3

echo 'Écran de connexion…'
capturer 'a1-connexion-clair'
nuit yes
capturer 'a1-connexion-sombre'
nuit no

echo 'Connexion du parent…'
taper_sur 'connexion.adresse'
shell_discret "input text $adresse"
taper_sur 'connexion.motDePasse'
shell_discret "input text $mot_de_passe"
adb shell input keyevent 111 >/dev/null  # ESC : referme le clavier
sleep 1
taper_sur 'connexion.envoyer'

# La connexion demande un aller-retour réseau : on attend que l'écran du parent
# soit là, par son NOM, plutôt que de dormir un temps deviné.
if ! centre_de 'accueil.adresse' >/dev/null; then
  capturer 'a1-echec-connexion'
  echo "La connexion n'a pas abouti : voir la capture a1-echec-connexion." >&2
  exit 1
fi
echo '  connecté.'

echo 'Espace parent…'
capturer 'a1-accueil-clair'
taper_sur 'accueil.theme.dark'
sleep 1
capturer 'a1-accueil-sombre'
taper_sur 'accueil.theme.auto'

echo 'Déconnexion…'
taper_sur 'accueil.deconnexion'
if ! centre_de 'connexion.titre' >/dev/null; then
  echo "La déconnexion n'a pas ramené l'écran de connexion." >&2
  exit 1
fi
echo '  revenu à l'\''écran de connexion.'

adb shell am force-stop "$paquet" >/dev/null 2>&1 || true
echo ''
echo 'Recette terminée. Le compte éphémère est effacé par le nettoyage ci-dessous.'
