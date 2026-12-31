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
lot="${OVERLEARN_LOT:-a2}"
captures="$racine/docs/screens/android/$lot"
# Les empreintes du passage EN COURS, hors du dépôt, effacées avec le dossier
# temporaire. Elles ne servent qu'à `comparer_les_empreintes`.
empreintes="$(mktemp "${TMPDIR:-/tmp}/overlearn-empreintes.XXXXXX")"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export JAVA_HOME="${JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"

# ---------------------------------------------------------------------------
# LE JETON MANAGEMENT, D'OÙ QU'IL VIENNE — ET IL N'EST PAS EXIGÉ
#
# Même ordre qu'iOS : l'élément de trousseau dédié d'abord, la CLI Supabase
# ensuite, qui détient déjà le jeton d'Ibrahima dans son propre trousseau.
# Rien à déposer, rien à taper.
#
# LA SOURCE EST ENFICHABLE, ET C'EST TOUT CE QUI SÉPARE CE SCRIPT D'UN RUNNER
# (ADR 0086). Sur un runner Linux il n'y a pas de trousseau : `security`
# n'existe même pas, et le jeton arrive par `SUPABASE_ACCESS_TOKEN`, lue depuis
# le secret du dépôt dans la seule étape qui en a besoin.
#
# LE TROUSSEAU PASSE D'ABORD, EXPRÈS : sur le Mac d'Ibrahima, ce script se
# comporte EXACTEMENT comme avant ce lot. Une variable d'environnement traînant
# dans un shell ne peut pas détourner une recette locale vers un autre jeton.
# ---------------------------------------------------------------------------
service_du_jeton='overlearn-supabase-token'
jeton_management=''
if command -v security >/dev/null 2>&1; then
  if jeton_management="$(security find-generic-password -w -s "$service_du_jeton" 2>/dev/null)"; then
    if [ -z "$jeton_management" ]; then
      echo "Le trousseau porte « $service_du_jeton » avec une valeur VIDE : on l'ignore." >&2
    fi
  else
    jeton_management=''
  fi
fi
if [ -z "$jeton_management" ] && [ -n "${SUPABASE_ACCESS_TOKEN:-}" ]; then
  jeton_management="$SUPABASE_ACCESS_TOKEN"
  echo 'Jeton Management : variable SUPABASE_ACCESS_TOKEN (aucun trousseau ici).'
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
#
# Depuis le lot P1, la lecture elle-même vit dans
# `scripts/lib/cible-de-recette.sh`, partagé par les trois marches de recette :
# il contrôle aussi la FORME de la référence, et il refuse que le
# `Local.xcconfig` hors dépôt prétende la redéfinir.
# ---------------------------------------------------------------------------
. "$racine/scripts/lib/cible-de-recette.sh"
if ! attendu="$(ol_reference_de_recette "$racine/apps/ios/Config")"; then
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

# LE MASQUE DU JOURNAL, POSÉ DÈS QUE LA VALEUR EST EN MAIN (ADR 0065).
#
# Sur le Mac, cette fonction ne fait rien : le journal est le terminal
# d'Ibrahima. Dans un runner, `::add-mask::` fait remplacer la valeur PARTOUT
# dans le journal, y compris dans un message d'erreur que nous n'avons pas
# écrit — `curl` qui recopie une en-tête, Gradle qui affiche son environnement.
# Elle est appelée AVANT tout usage, et jamais après.
masquer_dans_le_journal() {
  [ "${GITHUB_ACTIONS:-}" = 'true' ] || return 0
  local valeur
  for valeur in "$@"; do
    [ -n "$valeur" ] || continue
    echo "::add-mask::$valeur"
  done
}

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
  3. ou poser SUPABASE_ACCESS_TOKEN dans l'environnement — c'est par là que
     passe le runner de CI, qui n'a pas de trousseau (ADR 0086).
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
  masquer_dans_le_journal "$cle_secrete" "$cle_publiable"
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
masquer_dans_le_journal "$mot_de_passe"
# Les seize chiffres hexadécimaux tirés au hasard sont du lot P2 : depuis
# l'ADR 0091, cette base porte les FAMILLES. Un horodatage et un numéro de
# processus se devinent ; quelqu'un qui inscrirait d'avance une adresse de
# cette forme ferait échouer la création, et le nettoyage — qui cherche alors
# par adresse — trouverait SON compte. Une adresse qu'on ne peut pas prévoir
# ferme cela.
adresse="android-recette+$(date -u +%Y%m%d%H%M%S)-$$-$(openssl rand -hex 8)@example.com"
identifiant=''

# LE CODE PARENTAL EST TIRÉ, LUI AUSSI, ET N'EST ÉCRIT NULLE PART.
#
# Quatre chiffres tirés au hasard, pour un compte qui n'existera que le temps
# de cette exécution : personne ne le connaît, et il disparaît avec le compte.
# Un code en dur dans le script serait un identifiant écrit dans le dépôt, ce
# que CLAUDE.md interdit — même pour un compte jetable.
code_parental="$(printf '%04d' "$((0x$(openssl rand -hex 2) % 10000))")"
# Un code FAUX, forcément différent : il sert à vérifier qu'un refus se voit.
code_faux="$(printf '%04d' "$(( (10#$code_parental + 1111) % 10000 ))")"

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

# La valeur d'avant, déclarée ICI : `set -u` tuerait le nettoyage si le gel
# n'avait pas encore eu lieu au moment d'une sortie précoce.
demo_avant=''
# « Avons-nous posé le réglage ? », et non « quelle en était la valeur ? ».
# Sans ce drapeau, une sortie précoce AVANT le gel supprimait une clé que
# nous n'avions jamais écrite — sur un appareil qui n'est pas à nous.
demo_pose='non'

# CES DEUX FONCTIONS VIVENT AVANT `nettoyer`, ET CE N'EST PAS UN DÉTAIL DE STYLE.
#
# `nettoyer` appelle `degeler_la_barre_du_systeme`, et le `trap` est posé bien
# avant le milieu du fichier. Bash exécute les définitions dans l'ordre : une
# sortie précoce — un appareil introuvable, par exemple — déclenchait donc le
# nettoyage alors que la fonction N'EXISTAIT PAS ENCORE. Avec `set -e`, le
# « command not found » tuait le nettoyage AVANT l'effacement du compte
# éphémère, et un compte de test serait resté dans la Recette.
#
# Écrit plus bas, le code passait `bash -n` et toutes les exécutions réussies.
# Seule une sortie précoce le révélait. Reproduit puis corrigé le 2026-12-09.

# GELER LA BARRE D'ÉTAT, SANS QUOI LA BARRIÈRE CI-DESSUS NE TIENT PAS.
#
# Le mode démo de SystemUI fige l'heure, la batterie et le réseau. Mesuré sur
# l'émulateur le 2026-12-09 : sans lui, deux captures du MÊME écran prises à
# 65 s d'écart diffèrent — ce ne sont pas les chiffres de l'horloge qui
# bougeaient, mais les barres du réseau mobile, qui changent de teinte toutes
# seules. Avec `mobile hide`, les deux captures sont identiques à l'octet près.
geler_la_barre_du_systeme() {
  # L'ÉMULATEUR N'EST PAS À NOUS : ce script ne le démarre pas, il l'emprunte.
  # On relève donc la valeur d'avant pour la rendre telle quelle, au lieu de
  # laisser `sysui_demo_allowed` à 1 derrière nous. Une clé jamais posée se lit
  # « null » : on la supprime au lieu d'inventer un 0.
  demo_avant="$(adb shell settings get global sysui_demo_allowed 2>/dev/null | tr -d '\r')"
  adb shell settings put global sysui_demo_allowed 1 >/dev/null 2>&1 || return 0
  demo_pose='oui'
  local demo='am broadcast -a com.android.systemui.demo'
  adb shell $demo -e command enter >/dev/null 2>&1
  adb shell $demo -e command clock -e hhmm 0941 >/dev/null 2>&1
  adb shell $demo -e command battery -e level 100 -e plugged false >/dev/null 2>&1
  adb shell $demo -e command network -e wifi show -e level 4 -e fully true >/dev/null 2>&1
  adb shell $demo -e command network -e mobile hide >/dev/null 2>&1
  adb shell $demo -e command notifications -e visible false >/dev/null 2>&1
  echo '  barre d'"'"'état gelée (9:41) : les captures d'"'"'un même écran sont reproductibles.'
}

degeler_la_barre_du_systeme() {
  [ "${demo_pose:-non}" = 'oui' ] || return 0
  adb shell am broadcast -a com.android.systemui.demo -e command exit >/dev/null 2>&1 || true
  case "${demo_avant:-}" in
    '' | null) adb shell settings delete global sysui_demo_allowed >/dev/null 2>&1 || true ;;
    1) : ;;  # déjà autorisé avant nous : on ne touche à rien
    *) adb shell settings put global sysui_demo_allowed "$demo_avant" >/dev/null 2>&1 || true ;;
  esac
}

# ---------------------------------------------------------------------------
# C1 — LE MOTEUR VOCAL, RETIRÉ PUIS RENDU
#
# LE CAS « AUCUNE VOIX INSTALLÉE » NE S'OBSERVE QU'EN RETIRANT LE MOTEUR.
# Aucun test ne peut le couvrir : la CI Android tourne sans émulateur (ADR
# 0074), et sur l'appareil le moteur est toujours là. C'est donc la recette qui
# le retire, le temps d'une capture, et qui le REND.
#
# CETTE FONCTION VIT AVANT `nettoyer`, POUR LA MÊME RAISON QUE
# `degeler_la_barre_du_systeme` : bash exécute les définitions dans l'ordre, et
# une sortie précoce déclencherait le nettoyage alors que la fonction n'existe
# pas encore. Le moteur resterait alors désactivé sur l'appareil — pour toutes
# les sessions suivantes, et pour l'autre projet qui partage cette machine.
paquet_de_la_voix='com.google.android.tts'
voix_retiree='non'

reactiver_la_voix() {
  [ "${voix_retiree:-non}" = 'oui' ] || return 0
  [ -n "${appareil:-}" ] || return 0
  command adb -s "$appareil" shell pm enable "$paquet_de_la_voix" >/dev/null 2>&1 || true
  voix_retiree='non'
  echo "  moteur vocal « $paquet_de_la_voix » rendu à l'appareil."
}

# LE RÉGLAGE DE TAILLE DE TEXTE, RENDU LUI AUSSI. Un `font_scale` à 2 laissé
# derrière nous ferait croire au prochain passage que l'application déborde.
echelle_avant=''
echelle_posee='non'

rendre_l_echelle_de_texte() {
  [ "${echelle_posee:-non}" = 'oui' ] || return 0
  [ -n "${appareil:-}" ] || return 0
  case "${echelle_avant:-}" in
    '' | null)
      command adb -s "$appareil" shell settings delete system font_scale >/dev/null 2>&1 || true
      ;;
    *)
      command adb -s "$appareil" shell settings put system font_scale "$echelle_avant" \
        >/dev/null 2>&1 || true
      ;;
  esac
  echelle_posee='non'
  echo '  taille de texte rendue à sa valeur d'"'"'avant.'
}

nettoyer() {
  local etat=$?
  trap - EXIT INT TERM HUP

  # La barre est rendue au système même si la marche a échoué : sans cette
  # ligne, l'émulateur resterait figé à 9:41 pour toutes les sessions suivantes.
  degeler_la_barre_du_systeme
  rm -f "$empreintes"
  reactiver_la_voix
  rendre_l_echelle_de_texte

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

# L'INSTALLATION NE VA QUE SUR CET APPAREIL-LÀ.
#
# `./gradlew :app:installDebug` installe sur TOUS les appareils connectés. Le
# 2026-12-10, l'autre projet a démarré son émulateur pendant une marche : l'APK
# de debug est allé sur son appareil aussi, et il a fallu le désinstaller à la
# main. Toutes les commandes `adb` de ce script sont déjà épinglées par `-s` ;
# Gradle, lui, ne lit que cette variable.
export ANDROID_SERIAL="$appareil"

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

# LE VIDAGE, UN NŒUD PAR LIGNE.
#
# UiAutomator rend tout l'arbre sur UNE ligne : `grep -c` y compterait donc
# toujours 1, et un motif qui enjambe deux attributs pourrait apparier la fin
# d'un nœud avec le début du suivant — « cette pièce est désactivée » serait
# alors affirmé à partir de deux nœuds différents. On coupe sur « > », comme
# `centre_de`, pour que chaque ligne soit un nœud et un seul.
vidage() {
  command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null | tr '>' '\n'
}

# LES BORNES D'UN ÉLÉMENT, ET PAS SEULEMENT SON CENTRE.
#
# Un élément COUPÉ par le bas de la zone qui défile a un centre parfaitement
# valide : UiAutomator rend les bornes de ce qui est visible, pas celles du
# composant entier. On peut donc frapper « dedans » et n'obtenir aucun effet.
# Il faut voir le bas pour savoir si l'élément est entier.
bornes_de() {
  vidage | grep -F "resource-id=\"$1\"" |
    sed -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p' |
    head -1
}

# LA HAUTEUR DE L'ÉCRAN, LUE UNE FOIS. Un élément dont le centre tombe
# au-delà n'est pas touchable : le `tap` part dans le vide, sans erreur.
hauteur_ecran="$(adb shell wm size | sed -n 's/.*: *[0-9]*x\([0-9]*\).*/\1/p' | tr -d '\r')"
: "${hauteur_ecran:=2400}"

geler_la_barre_du_systeme

# LE CLAVIER CACHE LA MOITIÉ DE L'ÉCRAN, ET LES GESTES AVEC.
#
# Un `input swipe` qui part d'une ordonnée située sous le clavier ouvert est
# reçu par le clavier, pas par la liste : la colonne ne défile pas d'un pixel,
# et les éléments plus bas restent ABSENTS du vidage — Compose ne publie pas
# ce qui n'est pas composé. On a cru, le 2026-12-09, que l'application ne
# proposait que quatre niveaux scolaires ; elle les propose tous, mais les
# suivants étaient derrière le clavier.
#
# ESC (111) ne referme pas toujours le clavier sur cet AVD. On vérifie donc
# auprès du service, et on insiste avec RETOUR (4) tant qu'il est montré.
fermer_le_clavier() {
  local essai
  for essai in 1 2 3; do
    if ! adb shell dumpsys input_method 2>/dev/null | grep -q 'mInputShown=true'; then
      return 0
    fi
    adb shell input keyevent 4 >/dev/null 2>&1 || true
    sleep 1
  done
}

# Le geste part des deux tiers de l'écran et monte jusqu'au tiers : au-dessus
# du clavier même ouvert, et dans la zone qui défile quelle que soit la taille
# de l'appareil.
defiler_vers_le_bas() {
  local depart arrivee avant apres
  depart=$(( hauteur_ecran * 2 / 3 ))
  arrivee=$(( hauteur_ecran / 3 ))
  if [ "${OVERLEARN_TRACE:-}" = 1 ]; then
    avant="$(vidage | grep -F 'resource-id="enfant.cours.ouvrir"' |
      sed -n 's/.*bounds="\[[0-9]*,\([0-9]*\)\].*/\1/p' | head -1)"
  fi
  adb shell input swipe 540 "$depart" 540 "$arrivee" 300 >/dev/null
  if [ "${OVERLEARN_TRACE:-}" = 1 ]; then
    sleep 1
    apres="$(vidage | grep -F 'resource-id="enfant.cours.ouvrir"' |
      sed -n 's/.*bounds="\[[0-9]*,\([0-9]*\)\].*/\1/p' | head -1)"
    echo "  [trace] défilement : « Cours » passe de ${avant:-absent} à ${apres:-absent}" >&2
  fi
}

# FAIRE APPARAÎTRE UN ÉLÉMENT SANS LE TOUCHER.
#
# `centre_de` ne fait pas défiler, et UiAutomator ne voit pas ce qui est hors
# de l'écran : un texte long — une licence fait quatre pages — cache tout ce
# qui le suit. Cette fonction descend jusqu'à ce que l'élément paraisse, pour
# qu'une recette puisse VÉRIFIER une présence sans la confondre avec un geste.
#
# Le second argument est le NOMBRE DE GESTES accordés (douze par défaut). Il
# dépend de ce qu'il faut traverser, pas de l'élément cherché : douze tiers
# d'écran font quatre pages, soit exactement UNE licence.
faire_apparaitre() {
  local essai=0 gestes="${2:-12}"
  if centre_de "$1" >/dev/null 2>&1; then return 0; fi
  while [ "$essai" -lt "$gestes" ]; do
    essai=$(( essai + 1 ))
    defiler_vers_le_bas
    sleep 1
    # Un vidage suffit ici : `centre_de` attend dix secondes un élément absent,
    # ce qui n'a de sens que pour un écran qui charge, pas pour une descente.
    if [ -n "$(bornes_de "$1")" ]; then return 0; fi
  done
  return 1
}

# LES ÉCRANS DE LA PARITÉ AVEC LE SITE (lot `parite`), un par appel : ouvrir,
# vérifier, photographier, revenir. Un écran manqué est NOTÉ et n'arrête pas le
# parcours — les suivants valent d'être vus —, mais il fait échouer la fin.
parite_echecs=0
parite_ecran() {
  local bouton="$1" ecran="$2" nom="$3"
  [ "$lot" = parite ] || return 0
  if taper_sur "$bouton" && centre_de "$ecran" >/dev/null; then
    capturer_les_deux "$nom"
  else
    parite_echecs=$(( parite_echecs + 1 ))
    capturer "$lot-echec-$nom"
    echo "PARITÉ : « $ecran » ne s'ouvre pas par « $bouton »." >&2
  fi
}

parite_retour() {
  [ "$lot" = parite ] || return 0
  adb shell input keyevent 4 >/dev/null
  sleep 2
}

taper_sur() {
  local position y essai
  # Compose ne publie pas toujours les nœuds restés hors de l'écran : un
  # élément plus bas dans une colonne qui défile est ABSENT du vidage, et non
  # pas simplement mal placé. On fait donc défiler avant d'abandonner.
  # Le premier essai est SILENCIEUX : ne pas trouver un élément qu'on va
  # chercher en faisant défiler n'est pas un incident, et l'écrire ferait lire
  # un échec là où il n'y en a pas.
  if ! position="$(centre_de "$1" 2>/dev/null)"; then
    fermer_le_clavier
    for essai in 1 2 3 4 5 6 7 8; do
      defiler_vers_le_bas
      sleep 1
      if position="$(centre_de "$1" 2>/dev/null)"; then break; fi
    done
    if [ -z "${position:-}" ]; then
      centre_de "$1" >/dev/null || true
    fi
  fi
  if [ -z "${position:-}" ]; then return 1; fi

  # ON NE FRAPPE PAS UN ÉLÉMENT COUPÉ PAR LE BAS.
  #
  # La carte « Cours » de l'accueil tombait exactement sur le bord de la zone
  # qui défile : 126 px visibles sur une carte bien plus haute, un centre
  # calculé dans cette lisière, et un `tap` sans effet — dix minutes de
  # recette pour rien, trois fois de suite, le 2026-12-09. Le test d'interface
  # a montré que l'écran défilait et que la carte réagissait : le fautif était
  # ce geste. On fait donc remonter l'élément tant que son bas touche le
  # dernier cinquième de l'écran, et on abandonne si plus rien ne bouge.
  local bornes bas avant_bas essai_entier
  for essai_entier in 1 2 3 4; do
    bornes="$(bornes_de "$1")"
    [ -n "$bornes" ] || break
    bas="${bornes##* }"
    if [ "$bas" -lt $(( hauteur_ecran * 4 / 5 )) ]; then break; fi
    avant_bas="$bas"
    defiler_vers_le_bas
    sleep 1
    bornes="$(bornes_de "$1")"
    [ -n "$bornes" ] || break
    bas="${bornes##* }"
    # Rien n'a bougé : la liste est au bout, inutile d'insister.
    if [ "$bas" = "$avant_bas" ]; then break; fi
  done
  if ! position="$(centre_de "$1")"; then return 1; fi

  # LA LISTE GLISSE ENCORE APRÈS LE GESTE, ET LA FRAPPE TOMBE À CÔTÉ.
  #
  # `input swipe` lance un mouvement avec inertie : la colonne continue de
  # défiler après le relâchement, donc la position lue dans le vidage n'est
  # plus la bonne une seconde plus tard. On ne frappe qu'une position STABLE —
  # deux lectures identiques. Sans cela, le `tap` atterrit sur ce qui a pris
  # la place de l'élément, et l'écran attendu ne s'ouvre jamais : relevé le
  # 2026-12-09 sur « Cours », quand l'accueil s'est allongé de la bande
  # d'avatar et a commencé à défiler pour de bon.
  local precedente essai_stable
  for essai_stable in 1 2 3 4 5 6; do
    precedente="$position"
    sleep 1
    if ! position="$(centre_de "$1")"; then return 1; fi
    if [ "$position" = "$precedente" ]; then break; fi
  done
  y="${position##* }"
  # Un élément sous le bas de l'écran — une liste longue, un clavier ouvert —
  # se remonte avant d'être touché. Sans cela, `input tap` réussit sur une
  # coordonnée que personne ne voit, et c'est le pire des deux mondes : aucun
  # message, aucun effet. Vu le 2026-12-09 sur « Ajouter un premier enfant ».
  for essai in 1 2 3 4 5; do
    if [ "$y" -lt "$hauteur_ecran" ]; then break; fi
    defiler_vers_le_bas
    sleep 1
    if ! position="$(centre_de "$1")"; then return 1; fi
    y="${position##* }"
  done
  # UNE TRACE, À LA DEMANDE. `OVERLEARN_TRACE=1` fait dire au script OÙ il
  # frappe et ce que l'arbre dit de l'élément : sans cela, un `tap` qui part
  # dans le vide ne laisse aucune trace, et on en est réduit aux hypothèses.
  if [ "${OVERLEARN_TRACE:-}" = 1 ]; then
    echo "  [trace] frappe « $1 » en ($position), écran de $hauteur_ecran" >&2
    vidage | grep -F "resource-id=\"$1\"" |
      sed -n 's/.*\(bounds="[^"]*"\).*/    [trace] \1/p' >&2 || true
  fi
  # shellcheck disable=SC2086
  adb shell input tap $position
  sleep 1
  if [ "${OVERLEARN_TRACE:-}" = 1 ]; then
    echo "  [trace] après la frappe, racines visibles :" >&2
    vidage | grep -oE 'resource-id="(enfant\.accueil|cours|progres|badges|avatar)"' |
      sort -u | sed 's/^/    [trace] /' >&2 || true
  fi
}

# L'EMPREINTE, ET L'OUTIL QUI LA CALCULE N'A PAS LE MÊME NOM PARTOUT.
# macOS porte `shasum` (Perl), Linux `sha256sum` (coreutils) : on prend celui
# qui est là, parce que ce script tourne désormais sur les deux (ADR 0086).
empreinte_de() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | cut -d' ' -f1
  else
    sha256sum "$1" | cut -d' ' -f1
  fi
}

capturer() {
  mkdir -p "$captures"
  command adb -s "$appareil" exec-out screencap -p > "$captures/$1.png"
  echo "  capture : docs/screens/android/$lot/$1.png"
  # L'empreinte est relevée ICI, à la prise, et seulement pour ce passage :
  # une capture périmée laissée dans le dépôt par une marche renommée ne peut
  # donc pas faire échouer un lot qui ne l'a jamais produite.
  printf '%s\t%s\n' "$(empreinte_de "$captures/$1.png")" "$1" \
    >> "$empreintes"
}

# DEUX CAPTURES IDENTIQUES À L'OCTET PRÈS SONT UN TAP QUI N'A PAS ATTEINT SA CIBLE.
#
# Le contrôle de poids attrape une capture prise trop tôt. Celui-ci attrape
# l'inverse : un écran qui n'a JAMAIS changé, photographié deux fois sous deux
# noms. Sans lui, un parcours qui n'avance plus livre des preuves d'écrans
# qu'il n'a jamais ouverts — c'est ce qu'a trouvé l'audit du lot K côté iOS,
# le 2026-12-09.
#
# Il ne tient que parce que la barre d'état est gelée (voir
# `geler_la_barre_du_systeme`) : sans cela l'horloge change de minute en
# minute et deux captures d'un écran figé n'ont déjà plus la même empreinte.
comparer_les_empreintes() {
  [ -s "$empreintes" ] || return 0
  local doublons
  doublons="$(sort "$empreintes" | awk -F'\t' '
    { if ($1 == precedente) { print precedente_nom " et " $2 } ; precedente = $1 ; precedente_nom = $2 }')"
  [ -n "$doublons" ] || return 0
  echo '' >&2
  echo 'DEUX CAPTURES SONT IDENTIQUES À L'"'"'OCTET PRÈS :' >&2
  printf '  %s\n' "$doublons" >&2
  echo 'Le parcours a photographié le même écran sous deux noms : un tap n'"'"'a pas' >&2
  echo 'atteint sa cible, ou la navigation n'"'"'a pas eu lieu. Les captures mentent.' >&2
  return 1
}


nuit() {
  adb shell cmd uimode night "$1" >/dev/null
  sleep 2
}

# UNE CAPTURE QUI APPARTIENT À UN LOT.
#
# Le parcours est un seul chemin, de la connexion à la suppression du compte :
# le mode enfant s'ouvre au milieu, entre « Qui joue ? » et l'espace parent. Il
# tourne donc en entier à chaque exécution, mais chaque lot ne garde QUE ses
# écrans — sinon la PR d'A3a montrerait les écrans d'A2 sous le nom d'A3a.
capturer_du_lot() {
  if [ "$lot" = "$1" ]; then capturer_les_deux "$2"; fi
}

# Une capture dans les deux thèmes, sans répéter trois lignes à chaque écran.
capturer_les_deux() {
  capturer "$lot-$1-clair"
  nuit yes
  attendre_la_fin_du_chargement
  capturer "$lot-$1-sombre"
  nuit no
  attendre_la_fin_du_chargement
  comparer_les_jumelles "$lot-$1"
}

# UNE CAPTURE BEAUCOUP PLUS LÉGÈRE QUE SA JUMELLE EST UNE CAPTURE PRISE TROP
# TÔT.
#
# C'est le réflexe qui a démasqué la progression sombre : 22 ko contre 136.
# Un écran vide ou une roue sur fond uni se compresse bien mieux qu'un écran
# plein. La recette le dit maintenant toute seule, au lieu de laisser un
# fichier se faire passer pour une preuve.
comparer_les_jumelles() {
  local clair sombre petite grande
  clair="$captures/$1-clair.png"
  sombre="$captures/$1-sombre.png"
  [ -f "$clair" ] && [ -f "$sombre" ] || return 0
  # `wc -c` plutôt que `stat` : `-f %z` est du BSD, `-c %s` du GNU, et ce
  # script tourne sur les deux (ADR 0086). `wc` compte pareil partout.
  petite=$(wc -c < "$clair" | tr -d '[:space:]')
  grande=$(wc -c < "$sombre" | tr -d '[:space:]')
  if [ "$grande" -lt "$petite" ]; then
    local echange="$petite"; petite="$grande"; grande="$echange"
  fi
  if [ "$grande" -gt 0 ] && [ $(( petite * 100 / grande )) -lt 40 ]; then
    echo "  ATTENTION : « $1 » — une capture pèse moins de la moitié de sa jumelle" >&2
    echo "  ($petite octets contre $grande). Ouvre-la : elle montre sans doute un écran" >&2
    echo "  en cours de chargement, pas l'écran annoncé." >&2
  fi
}

# ===========================================================================
# LA PREUVE PAR LES PIXELS — AJOUTÉE PAR LE LOT M
# ===========================================================================
#
# LE PROBLÈME QUE NI `comparer_les_jumelles` NI L'OEIL NE RÈGLENT. Un avatar
# est un `Canvas` : il n'a aucun texte, et il est muet pour le lecteur d'écran
# par décision de produit. La hiérarchie d'UiAutomator ne dit donc RIEN de lui,
# et une capture de carte « avec avatar » est indistinguable, pour ce script,
# d'une capture de carte sans — tant qu'on ne regarde pas les pixels.
#
# CE QU'ON MESURE : le nombre de couleurs DISTINCTES du rectangle de chaque
# carte, lu par `scripts/compter-les-couleurs.py`. Les deux cartes sont sur le
# MÊME écran, dans le même thème, avec la même structure et les mêmes styles de
# texte : la seule différence entre elles est l'avatar. La comparaison est donc
# RELATIVE, et c'est ce qui la rend solide — un seuil absolu dépendrait de la
# densité de l'appareil et de l'anticrénelage des polices, qui peignent à eux
# seuls près de deux cents couleurs sur un carré de texte en 1080 points.
#
# LA PREUVE EXACTE, AU RECTANGLE DE L'AVATAR PRÈS, EST AILLEURS :
# `CarteDEnfantTest` capture le rectangle de l'avatar lui-même (par l'arbre non
# fusionné, que seuls les tests Compose voient) et exige des bornes serrées —
# au moins vingt couleurs pour un portrait, et le teint 1 pour un visage par
# défaut (celui d'un enfant qui n'a rien composé, comme sur le site). Ce
# script-ci prouve la même chose sur un VRAI écran, avec de VRAIES données de
# Recette, ce qu'un test instrumenté ne fait pas.
ECART_DE_COULEURS_ATTENDU=24

prouver_l_avatar() {
  local base="$1" avec="$2" sans="$3"
  local releve="$captures/$base-couleurs.txt"
  local bornes_avec bornes_sans theme fichier n_avec n_sans ecart
  bornes_avec="$(bornes_de "$avec")"
  bornes_sans="$(bornes_de "$sans")"
  if [ -z "$bornes_avec" ] || [ -z "$bornes_sans" ]; then
    echo "  ÉCHEC : les bornes des deux cartes ne sont pas lisibles ($avec / $sans)." >&2
    exit 1
  fi

  mkdir -p "$captures"
  {
    echo "# Couleurs distinctes par carte — $base"
    echo "#"
    echo "# Les deux cartes sont sur le même écran, dans le même thème, avec la"
    echo "# même structure : la seule différence entre elles est l'avatar."
    echo "# Carte AVEC avatar : $avec"
    echo "# Carte SANS avatar : $sans"
    echo "# Écart minimal exigé : $ECART_DE_COULEURS_ATTENDU couleurs."
    echo "#"
  } > "$releve"

  for theme in clair sombre; do
    fichier="$captures/$base-$theme.png"
    if [ ! -f "$fichier" ]; then
      echo "  ÉCHEC : la capture « $base-$theme.png » n'existe pas." >&2
      exit 1
    fi
    n_avec="$(compter_les_couleurs "$fichier" "$bornes_avec")"
    n_sans="$(compter_les_couleurs "$fichier" "$bornes_sans")"
    ecart=$(( n_avec - n_sans ))
    printf '%-8s avec avatar : %5d couleurs | sans : %5d | écart : %+d\n' \
      "$theme" "$n_avec" "$n_sans" "$ecart" | tee -a "$releve"
    if [ "$ecart" -lt "$ECART_DE_COULEURS_ATTENDU" ]; then
      echo "  ÉCHEC : en thème $theme, la carte avec avatar ne peint que $ecart couleurs" >&2
      echo "  de plus que celle sans ($n_avec contre $n_sans). L'avatar n'est pas dessiné," >&2
      echo "  ou l'écran n'avait pas fini de charger. Relevé : $releve" >&2
      exit 1
    fi
  done
  echo "  relevé des couleurs : docs/screens/android/$lot/$base-couleurs.txt"
  empreintes_distinctes "$base-clair" "$base-sombre"
}

# Le compte de couleurs d'un rectangle donné en bornes UiAutomator.
compter_les_couleurs() {
  local fichier="$1" x1 y1 x2 y2
  read -r x1 y1 x2 y2 <<EOF
$2
EOF
  python3 -I "$racine/scripts/compter-les-couleurs.py" \
    "$fichier" "$x1" "$y1" "$(( x2 - x1 ))" "$(( y2 - y1 ))" |
    sed -n 's/^\([0-9]*\) couleurs.*/\1/p'
}

# DEUX CAPTURES D'ÉCRANS DIFFÉRENTS NE PEUVENT PAS ÊTRE LE MÊME FICHIER.
#
# C'est arrivé le 2026-12-09 côté iOS : deux noms, un seul écran, identiques à
# l'octet près, et la revue ne l'a pas vu. Le thème clair et le thème sombre
# d'un même écran ne peuvent pas l'être non plus — s'ils le sont, le changement
# de thème n'a pas pris et l'une des deux captures porte un nom faux.
empreintes_distinctes() {
  local nom empreinte vues='' doublon=''
  for nom in "$@"; do
    [ -f "$captures/$nom.png" ] || continue
    empreinte="$(shasum -a 256 "$captures/$nom.png" | cut -d' ' -f1)"
    case "$vues" in
      *"$empreinte"*) doublon="$nom" ;;
    esac
    vues="$vues$empreinte"
  done
  if [ -n "$doublon" ]; then
    echo "  ÉCHEC : « $doublon.png » a la même empreinte qu'une autre capture du lot." >&2
    echo "  Deux noms pour une seule image : l'une des deux montre autre chose que" >&2
    echo "  ce que son nom annonce." >&2
    exit 1
  fi
}

# DEUX CAPTURES D'ÉCRANS DIFFÉRENTS QUI SE RESSEMBLENT À L'OCTET PRÈS NE SONT
# QU'UNE SEULE CAPTURE.
#
# C'est arrivé le 2026-12-09 : un défilement ne déplaçait rien, et deux fichiers
# nommés différemment portaient la même image. Le poids ne l'avait pas vu — il
# était identique, évidemment. L'empreinte, elle, le dit en une ligne.
#
# Employée par le lot L pour ses deux preuves centrales : « un texte AVEC
# illustration » et « un texte SANS ». Si elles ont la même empreinte, l'une des
# deux ne montre pas ce que son nom annonce, et la recette échoue au lieu de
# déposer une preuve fausse au dépôt.
comparer_deux_captures() {
  local a="$captures/$1.png" b="$captures/$2.png"
  if [ ! -f "$a" ] || [ ! -f "$b" ]; then
    echo "  ATTENTION : « $1 » ou « $2 » manque : rien à comparer." >&2
    return 0
  fi
  if [ "$(shasum -a 256 <"$a" | cut -d' ' -f1)" = "$(shasum -a 256 <"$b" | cut -d' ' -f1)" ]; then
    echo "  ÉCHEC : « $1 » et « $2 » sont IDENTIQUES à l'octet près." >&2
    echo "  Deux écrans différents ne peuvent pas donner le même fichier : l'un des" >&2
    echo "  deux ne montre pas ce que son nom annonce." >&2
    return 1
  fi
  echo "  empreintes distinctes : « $1 » et « $2 » montrent bien deux écrans."
  return 0
}

# CHANGER DE THÈME RECRÉE L'ACTIVITÉ, ET L'ÉCRAN RELIT LA BASE.
#
# Deux secondes d'attente ne suffisent donc pas : la capture sombre attrapait
# une ROUE DE CHARGEMENT sur fond vide. Elle a passé la recette, le commit et
# la revue — c'est l'audit du lot A5 qui l'a ouverte, le 2026-12-09, parce
# qu'elle pesait 22 ko quand sa jumelle claire en pesait 136. On attend donc
# que la roue ait disparu, et on le dit quand elle s'attarde.
attendre_la_fin_du_chargement() {
  local essai
  for essai in 1 2 3 4 5 6 7 8 9 10 11 12; do
    if ! vidage | grep -q 'resource-id="enfant.chargement"'; then
      attendre_l_illustration
      return 0
    fi
    sleep 1
  done
  echo '  (l'"'"'écran charge encore : la capture risque de montrer la roue.)' >&2
}

# ---------------------------------------------------------------------------
# C1 — CE QUE LA VOIX FAIT VRAIMENT, LU AU SERVICE AUDIO
#
# UNE CAPTURE NE DIT PAS SI LA VOIX S'EST TUE. Un écran quitté pendant qu'elle
# parle a exactement la même image selon qu'elle s'arrête ou qu'elle continue
# dans la poche — et c'est précisément ce qu'on vient vérifier. On demande donc
# au service audio, qui le sait :
#
#   - LA PILE DE FOCUS nomme l'application qui tient le focus audio. Elle est
#     vide au repos : `VoixDuTelephone` prend le focus avant de parler et le
#     rend dès que plus rien ne parle.
#   - LES LECTEURS `state:started` disent qu'un flux sort réellement. Le nôtre
#     porte `USAGE_ASSISTANCE_ACCESSIBILITY` — de l'accessibilité et non du
#     média, ce qui le distingue de tout le reste de l'appareil.
#
# Les deux sont écrits dans un relevé versionné à côté des captures : une
# mesure qu'on ne peut pas relire n'est pas une preuve, et une commande qui
# attend ne mesure pas (ADR 0078).
releve="$captures/c1-releve.txt"
relire_vu='non'
sans_relire_vu='non'

noter() {
  mkdir -p "$captures"
  printf '%s\n' "$1" >> "$releve"
  echo "  $1"
}

pile_de_focus() {
  adb shell dumpsys audio 2>/dev/null | tr -d '\r' |
    sed -n '/Audio Focus stack entries/,/No external focus policy/p' |
    sed '1d;$d' | grep -v '^[[:space:]]*$' || true
}

flux_d_accessibilite() {
  adb shell dumpsys audio 2>/dev/null | tr -d '\r' |
    sed -n '/players:/,/^[[:space:]]*$/p' |
    grep 'state:started' | grep -c 'USAGE_ASSISTANCE_ACCESSIBILITY' || true
}

# L'ÉTAT DE LA VOIX, EN UNE LIGNE DE RELEVÉ — et la valeur rendue est le nombre
# de flux d'accessibilité en cours, pour que l'appelant puisse en conclure.
etat_de_la_voix() {
  local parle focus
  parle="$(flux_d_accessibilite)"
  focus="$(pile_de_focus | grep -c "$paquet" || true)"
  noter "$1 — flux d'accessibilité en cours : $parle · focus tenu par l'application : $focus"
  printf '%s\n' "$parle"
}

# LA HAUTEUR D'UN ÉLÉMENT, EN PIXELS.
#
# C'est par elle qu'on MESURE un aperçu qui suit un réglage : la phrase
# d'exemple de l'écran de confort grandit quand l'interligne grandit. Sans
# cette mesure, « l'aperçu suit » ne se vérifierait qu'à l'oeil, sur deux
# captures posées côte à côte — et deux captures ne savent pas compter.
hauteur_de() {
  local bornes
  bornes="$(bornes_de "$1")"
  [ -n "$bornes" ] || return 1
  # shellcheck disable=SC2086
  set -- $bornes
  printf '%s\n' "$(( $4 - $2 ))"
}

# ---------------------------------------------------------------------------
# C1 — LES RÉGLAGES DE L'ENFANT (A10), MESURÉS PLUTÔT QUE REGARDÉS
#
# L'écran que l'enfant ouvre depuis son accueil, avant d'ouvrir un texte. Trois
# choses s'y vérifient, et deux d'entre elles ne se voient pas sur une image :
#
#   - L'APERÇU SUIT LE RÉGLAGE : la phrase d'exemple doit grandir quand
#     l'interligne grandit. On lit sa hauteur avant et après, et on la dit.
#   - L'ÉTAT CHOISI EST UNE FORME : `selected` est porté par le noeud, donc une
#     recette peut dire LEQUEL est choisi sans juger une couleur. Que ce soit
#     une forme et non une teinte seule se vérifie ensuite sur la capture, en
#     la désaturant — une couleur seule disparaît en niveaux de gris.
#   - LE PLUS GROS RÉGLAGE QUE L'ÉCRAN PROPOSE LUI-MÊME : on pousse la taille
#     jusqu'à ce que la base refuse d'aller plus loin, et l'écran doit tenir.
#
# Les réglages sont RENDUS à la fin : ce qui suit dans le parcours — la voix, le
# lecteur — se lirait sinon à la plus grande taille, et les captures de ces
# lots-là montreraient autre chose que leur nom.
c1_les_reglages_de_l_enfant() {
  local avant apres essai bas_avant bas_apres
  [ "$lot" = c1 ] || return 0

  if ! faire_apparaitre 'enfant.confort.ouvrir'; then
    capturer "$lot-echec-lien-reglages"
    echo "L'accueil de l'élève ne mène pas aux réglages de l'enfant." >&2
    return 1
  fi
  taper_sur 'enfant.confort.ouvrir'
  if ! centre_de 'enfant.confort' >/dev/null; then
    capturer "$lot-echec-reglages-enfant"
    echo "Les réglages de l'enfant ne s'ouvrent pas." >&2
    return 1
  fi
  if ! centre_de 'enfant.confort.apercu' >/dev/null; then
    capturer "$lot-echec-apercu-absent"
    echo "L'écran de réglages n'affiche aucune phrase d'exemple." >&2
    return 1
  fi
  capturer_les_deux 'reglages-enfant'

  # ------------------------------------------- L'APERÇU SUIT L'INTERLIGNE
  avant="$(hauteur_de 'enfant.confort.apercu')"
  for essai in 1 2 3 4; do
    taper_sur 'lecture.confort.interligne.plus' >/dev/null 2>&1 || true
    sleep 1
  done
  apres="$(hauteur_de 'enfant.confort.apercu')"
  if [ -n "$avant" ] && [ -n "$apres" ] && [ "$apres" -gt "$avant" ]; then
    noter "la phrase d'exemple suit l'interligne : $avant px puis $apres px (+$(( apres - avant )))."
  else
    noter "DÉFAUT : la phrase d'exemple ne suit pas l'interligne (${avant:-?} px puis ${apres:-?} px)."
  fi
  capturer_les_deux 'reglages-enfant-interligne-pousse'

  # -------------------------------------- L'ÉTAT CHOISI SE LIT DANS L'ARBRE
  if vidage | grep -q 'resource-id="enfant\.confort\.theme\.[a-z]*".*selected="true"'; then
    noter "le thème choisi porte selected=true : la recette sait lequel est choisi."
  else
    noter "DÉFAUT : aucun thème ne porte selected=true (l'état n'est pas dans l'arbre)."
  fi
  if vidage | grep -q 'resource-id="enfant\.confort\.police\.[a-z]*".*selected="true"'; then
    noter "la police choisie porte selected=true."
  else
    noter "DÉFAUT : aucune police ne porte selected=true."
  fi

  # ------------------------------- LE PLUS GROS RÉGLAGE QU'IL PROPOSE LUI-MÊME
  #
  # On pousse jusqu'à ce que RIEN NE BOUGE PLUS : la borne est tenue par la
  # base, et l'écrire dans ce script en ferait une seconde vérité.
  bas_avant=''
  for essai in 1 2 3 4 5 6 7 8 9 10; do
    taper_sur 'lecture.confort.taille.plus' >/dev/null 2>&1 || break
    sleep 1
    bas_apres="$(hauteur_de 'enfant.confort.apercu' || true)"
    [ "$bas_apres" = "$bas_avant" ] && break
    bas_avant="$bas_apres"
  done
  noter "taille poussée jusqu'à la borne de la base : aperçu de ${bas_avant:-?} px de haut."
  if ! centre_de 'enfant.confort.apercu' >/dev/null; then
    capturer "$lot-echec-reglages-taille-max"
    noter 'DÉFAUT : au plus gros réglage, la phrase d'"'"'exemple a disparu de l'"'"'écran.'
  else
    capturer_les_deux 'reglages-enfant-taille-maximale'
  fi
  if centre_de 'enfant.confort.fermer' >/dev/null 2>&1; then
    noter 'au plus gros réglage, la sortie de l'"'"'écran reste atteignable.'
  else
    noter 'DÉFAUT : au plus gros réglage, la sortie de l'"'"'écran n'"'"'est plus atteignable.'
  fi

  # -------------------------- LE THÈME, CHOISI PAR L'ENFANT ET NON PAR LE SYSTÈME
  #
  # C'est tout l'objet d'A10 : l'enfant choisit, et l'application change sans
  # passer par les réglages d'Android. On le prend en clair seulement — la
  # jumelle sombre serait la même image, puisque c'est l'écran qui l'a décidé.
  if taper_sur 'enfant.confort.theme.dark' 2>/dev/null; then
    sleep 2
    attendre_la_fin_du_chargement
    capturer "$lot-reglages-enfant-theme-sombre-choisi"
    noter 'le thème sombre choisi dans l'"'"'écran s'"'"'applique sans toucher au système.'
    taper_sur 'enfant.confort.theme.auto' >/dev/null 2>&1 || true
    sleep 2
  else
    noter 'aucun choix de thème « dark » proposé : le thème n'"'"'a pas été exercé.'
  fi

  # ------------------------------------------------------ LES RÉGLAGES RENDUS
  for essai in 1 2 3 4 5 6 7 8 9 10 11 12; do
    taper_sur 'lecture.confort.taille.moins' >/dev/null 2>&1 || true
  done
  for essai in 1 2 3 4 5 6 7 8 9 10 11 12; do
    taper_sur 'lecture.confort.interligne.moins' >/dev/null 2>&1 || true
  done
  noter 'taille et interligne ramenés à la borne basse : la suite du parcours est lisible.'
  taper_sur 'enfant.confort.fermer' || true
  if ! centre_de 'enfant.accueil' >/dev/null; then
    capturer "$lot-echec-retour-apres-reglages"
    echo "Fermer les réglages de l'enfant n'a pas ramené à l'accueil." >&2
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# C1 — LES NEUF VIDES NOMMÉS (A11), PROVOQUÉS PLUTÔT QU'ATTENDUS
#
# UN VIDE NE SE CAPTURE QU'EN LE PROVOQUANT. Le compte de cette recette a du
# contenu : son enfant est créé au niveau qui en a, exprès, pour que le lecteur
# et la série soient exercés. Aucun de ses écrans n'est donc vide, et attendre
# qu'il le devienne serait attendre pour rien.
#
# ON CRÉE DONC UN SECOND ENFANT À UN NIVEAU SANS RIEN DE PUBLIÉ. Le niveau est
# CALCULÉ : tous ceux que l'écran propose, moins ceux dont la base dit qu'ils
# ont des questions ou de la lecture. L'écrire en dur (« CP ») ferait une
# seconde vérité, qui mentirait le jour où Aïda publierait pour le CP.
#
# Six vides tombent alors sur le même profil, en une entrée en mode enfant :
# la carte du jour, la bande « Reprendre », la bibliothèque, la progression, la
# galerie de badges et son rail. Un septième, la matière sans exercice, est sur
# l'écran de choix. Les deux derniers — l'espace parent et « Qui joue ? » sans
# aucun enfant — demandent de SUPPRIMER les profils, et se prennent donc à la
# toute fin, juste avant la suppression du compte.
niveau_sans_contenu() {
  local avec code
  avec="$(niveaux_par_interet)"
  for code in $(tous_les_niveaux); do
    case "$(printf '%s\n' "$avec" | grep -c "^${code##*.}$" || true)" in
      0) printf '%s\n' "$code"; return 0 ;;
    esac
  done
  return 1
}

# UN VIDE, SA CAPTURE ET SON RELEVÉ. L'étiquette est la preuve que l'écran DIT
# le vide au lieu de le montrer : un écran nu n'en porte aucune.
capturer_un_vide() {
  local etiquette="$1" nom="$2"
  if faire_apparaitre "$etiquette"; then
    capturer_les_deux "vide-$nom"
    noter "vide nommé « $nom » : l'écran le dit (étiquette $etiquette)."
    return 0
  fi
  noter "vide « $nom » NON OBTENU : $etiquette n'est pas à l'écran (contenu présent, ou vide muet)."
  return 1
}

c1_les_vides_nommes() {
  local niveau second matiere_vide
  [ "$lot" = c1 ] || return 0

  if ! taper_sur 'parent.enfants.ajouter' 2>/dev/null; then
    noter 'le bouton « Ajouter » est absent : le second profil n'"'"'a pas pu être créé.'
    return 0
  fi
  if ! centre_de 'parent.enfant.formulaire' >/dev/null; then
    capturer "$lot-echec-formulaire-second"
    echo "« Ajouter » n'ouvre pas le formulaire d'un profil." >&2
    return 1
  fi

  # LE NIVEAU SE CALCULE ICI, ET PAS PLUS TÔT : `tous_les_niveaux` LIT L'ÉCRAN,
  # et les niveaux ne sont à l'écran qu'une fois le formulaire ouvert.
  niveau="$(niveau_sans_contenu || true)"
  if [ -z "$niveau" ]; then
    noter 'aucun niveau sans contenu publié : les vides de l'"'"'élève ne sont pas provocables.'
    adb shell input keyevent 4 >/dev/null
    sleep 2
    return 0
  fi
  echo "  niveau sans contenu retenu : $niveau"
  taper_sur 'parent.enfant.prenom'
  shell_discret 'input text Sans'
  adb shell input keyevent 111 >/dev/null
  sleep 1
  fermer_le_clavier
  taper_sur "$niveau"
  taper_sur 'parent.enfant.envoyer'
  sleep 2
  if ! centre_de 'parent.espace' >/dev/null; then
    capturer "$lot-echec-second-profil"
    echo "La création du second profil n'a pas ramené à l'espace parent." >&2
    return 1
  fi
  echo '  second profil créé, à un niveau sans contenu.'

  # ------------------------------------- ENTRER EN MODE ENFANT COMME CE PROFIL
  adb shell input keyevent 4 >/dev/null
  sleep 2
  if ! centre_de 'parent.quiJoue' >/dev/null; then
    capturer "$lot-echec-qui-joue-vides"
    echo "Le retour depuis l'espace parent n'a pas ramené à « Qui joue ? »." >&2
    return 1
  fi
  # LE SECOND, ET NON LE PREMIER : c'est lui qui n'a rien. On prend donc la
  # DERNIÈRE carte affichée, et non la première.
  second="$(vidage | sed -n 's/.*resource-id="\(parent\.enfant\.[0-9a-f-]\{36\}\)".*/\1/p' | tail -1)"
  if [ -z "$second" ]; then
    capturer "$lot-echec-aucune-carte-vides"
    echo "« Qui joue ? » n'affiche aucun profil." >&2
    return 1
  fi
  taper_sur "$second"
  if ! centre_de 'enfant.accueil' >/dev/null; then
    capturer "$lot-echec-accueil-vides"
    echo "Le second profil n'ouvre pas le mode enfant." >&2
    return 1
  fi
  attendre_la_fin_du_chargement

  # 1 et 2 — l'accueil : la carte du jour et la bande « Reprendre »
  capturer_les_deux 'accueil-sans-rien'
  capturer_un_vide 'enfant.duJour.vide' 'carte-du-jour' || true
  capturer_un_vide 'enfant.reprendre.vide' 'reprendre' || true

  # 3 — la bibliothèque
  if taper_sur 'enfant.cours.ouvrir' 2>/dev/null && centre_de 'cours' >/dev/null 2>&1; then
    attendre_la_fin_du_chargement
    capturer_un_vide 'cours.vide' 'bibliotheque' || true
    adb shell input keyevent 4 >/dev/null
    sleep 2
  else
    noter 'la bibliothèque ne s'"'"'ouvre pas pour ce profil : vide « bibliothèque » non pris.'
  fi

  # 4 — la progression
  if taper_sur 'enfant.progres.ouvrir' 2>/dev/null && centre_de 'progres' >/dev/null 2>&1; then
    attendre_la_fin_du_chargement
    capturer_un_vide 'progres.vide' 'progression' || true
    # 5 et 6 — la galerie de badges, et son rail sur la progression
    capturer_un_vide 'badges.rail.vide' 'rail-de-badges' || true
    if taper_sur 'enfant.badges.ouvrir' 2>/dev/null && centre_de 'badges' >/dev/null 2>&1; then
      attendre_la_fin_du_chargement
      capturer_un_vide 'badges.vide' 'galerie-de-badges' || true
      adb shell input keyevent 4 >/dev/null
      sleep 2
    fi
    adb shell input keyevent 4 >/dev/null
    sleep 2
  else
    noter 'la progression ne s'"'"'ouvre pas pour ce profil : vides « progression » non pris.'
  fi

  # 7 — une matière proposée, mais sans aucun exercice à ce niveau
  if ! centre_de 'enfant.accueil' >/dev/null 2>&1; then
    adb shell input keyevent 4 >/dev/null
    sleep 2
  fi
  matiere_vide="$(premiere_matiere)"
  if [ -n "$matiere_vide" ] && taper_sur "$matiere_vide" 2>/dev/null &&
    centre_de 'enfant.choix' >/dev/null 2>&1; then
    attendre_la_fin_du_chargement
    capturer_un_vide "enfant.offre.${matiere_vide##*.}.vide" 'matiere-sans-exercice' || true
    taper_sur 'enfant.choix.fermer' >/dev/null 2>&1 || true
  else
    noter 'aucune matière ouvrable pour ce profil : vide « matière sans exercice » non pris.'
  fi

  # ------------------------------------------- RESSORTIR PAR LA PORTE PRÉVUE
  if ! centre_de 'enfant.accueil' >/dev/null 2>&1; then
    adb shell input keyevent 4 >/dev/null
    sleep 2
  fi
  taper_sur 'enfant.sortir'
  if centre_de 'parent.verrou.champ' >/dev/null 2>&1; then
    taper_sur 'parent.verrou.champ'
    shell_discret "input text $code_parental"
    adb shell input keyevent 111 >/dev/null
    sleep 1
    taper_sur 'parent.verrou.envoyer'
  fi
  if ! centre_de 'parent.quiJoue' >/dev/null; then
    capturer "$lot-echec-sortie-vides"
    echo "La sortie du mode enfant n'a pas ramené à « Qui joue ? »." >&2
    return 1
  fi
  if ! ouvrir_l_espace_parent; then
    capturer "$lot-echec-espace-apres-vides"
    echo "L'espace parent ne se rouvre pas après la passe des vides." >&2
    return 1
  fi
  return 0
}

# LES DEUX DERNIERS VIDES : UN COMPTE SANS AUCUN ENFANT.
#
# Ils demandent de SUPPRIMER les profils, donc ils se prennent à la toute fin :
# un compte sans enfant change l'aiguillage de `account_state()`, et tout ce qui
# précède a besoin d'un enfant pour exister.
c1_les_vides_sans_enfant() {
  local id reste
  [ "$lot" = c1 ] || return 0

  # LA SUPPRESSION D'UN PROFIL DEMANDE LE CODE PARENTAL (ADR 0055 : `delete_child`
  # est le seul chemin, et un code faux revient en STATUT, pas en exception). La
  # boîte porte donc le même champ que le verrou, et son bouton est
  # `parent.suppression.confirmer`. On relit la liste à chaque tour : elle
  # change sous nos pieds à chaque suppression.
  while :; do
    id="$(vidage | sed -n 's/.*resource-id="parent\.enfant\.supprimer\.\([0-9a-f-]\{36\}\)".*/\1/p' | head -1)"
    [ -n "$id" ] || break
    taper_sur "parent.enfant.supprimer.$id" || break
    if ! centre_de 'parent.verrou.champ' >/dev/null; then
      capturer "$lot-echec-boite-suppression-enfant"
      noter 'la boîte de suppression d'"'"'un profil ne s'"'"'ouvre pas : vides « sans enfant » non pris.'
      return 0
    fi
    taper_sur 'parent.verrou.champ'
    shell_discret "input text $code_parental"
    adb shell input keyevent 111 >/dev/null
    sleep 1
    fermer_le_clavier
    taper_sur 'parent.suppression.confirmer'
    sleep 3
    reste="$(vidage | grep -c "parent\.enfant\.supprimer\.$id" || true)"
    case "$reste" in
      0) : ;;
      *)
        capturer "$lot-echec-profil-non-supprime"
        noter "le profil $id est encore là après confirmation : vides « sans enfant » non pris."
        return 0
        ;;
    esac
  done

  if faire_apparaitre 'parent.espace.sansEnfant'; then
    capturer_les_deux 'vide-espace-parent-sans-enfant'
    noter 'vide nommé « espace parent sans enfant » : l'"'"'écran le dit.'
  else
    capturer "$lot-echec-vide-espace-parent"
    noter 'vide « espace parent sans enfant » NON OBTENU alors que plus aucun profil n'"'"'est listé.'
    return 0
  fi

  # « QUI JOUE ? » SANS ENFANT : on y revient par la porte de l'espace parent.
  adb shell input keyevent 4 >/dev/null
  sleep 3
  if faire_apparaitre 'parent.quiJoue.sansEnfant'; then
    capturer_les_deux 'vide-qui-joue-sans-enfant'
    noter 'vide nommé « Qui joue ? sans enfant » : l'"'"'écran le dit.'
  else
    capturer "$lot-vide-qui-joue-introuvable"
    noter 'vide « Qui joue ? sans enfant » NON OBTENU : l'"'"'aiguillage mène ailleurs (capture gardée).'
  fi
  return 0
}

# ---------------------------------------------------------------------------
# C1 — « RELIRE LE TEXTE » (A9), SUR UNE QUESTION PUIS SUR UNE AUTRE
#
# L'ABSENCE EST LA PREUVE, ET ELLE NE SE PHOTOGRAPHIE PAS TOUTE SEULE. Un
# bouton absent d'une image peut l'être parce qu'il a été rogné, parce que
# l'écran défilait, ou parce qu'il n'existe pas. Le vidage d'UiAutomator est la
# seule source qui distingue « pas là » de « pas visible » : on relève donc le
# constat dans le texte, et la capture se lit à côté de lui.
#
# APPELÉE SUR CHAQUE QUESTION RENCONTRÉE, et chaque cas n'est pris qu'une fois :
# la Recette ne garantit pas qu'une même série porte les deux.
c1_relire_sur_la_question() {
  [ "$lot" = c1 ] || return 0
  if centre_de 'serie.relire' >/dev/null 2>&1; then
    [ "$relire_vu" = 'non' ] || return 0
    noter 'question AVEC texte : « Relire le texte » est posé par la question.'
    capturer_les_deux 'serie-avec-relire'
    taper_sur 'serie.relire'
    if ! centre_de 'lecture.texte' >/dev/null; then
      capturer "$lot-echec-relecture"
      echo "« Relire le texte » n'ouvre pas le texte." >&2
      return 1
    fi
    # LA SORTIE N'EST PAS CELLE DU LECTEUR ORDINAIRE : « Revenir aux questions »
    # ramène à la question, là où « Fermer » ramène à la bibliothèque. Deux
    # étiquettes pour deux sorties, et c'est celle-ci qu'on exige ici.
    if ! centre_de 'lecture.retourAuxQuestions' >/dev/null; then
      capturer "$lot-echec-sortie-relecture"
      echo "La relecture ne propose pas de revenir aux questions." >&2
      return 1
    fi
    capturer_les_deux 'relecture-depuis-serie'

    # LA VOIX EST BRANCHÉE DANS LA RELECTURE, ET ELLE SE TAIT AU RETOUR.
    # Ni l'une ni l'autre ne se voit sur une image : on les mesure.
    if centre_de 'lecture.voix' >/dev/null 2>&1; then
      taper_sur 'lecture.voix'
      sleep 2
      capturer "$lot-relecture-voix-clair"
      etat_de_la_voix 'la voix parle dans la relecture ouverte depuis la série' >/dev/null
      taper_sur 'lecture.retourAuxQuestions'
      sleep 3
      etat_de_la_voix 'retour aux questions, la voix devait se taire' >/dev/null
    else
      noter 'la relecture n'"'"'offre aucun bouton « Écouter » (voir le relevé du moteur).'
      taper_sur 'lecture.retourAuxQuestions'
    fi

    if ! centre_de 'serie.consigne' >/dev/null; then
      capturer "$lot-echec-retour-question"
      echo "Le retour depuis la relecture n'a pas ramené à la question." >&2
      return 1
    fi
    # LE RETOUR NE COÛTE RIEN : la question est toujours posée, et aucune
    # réponse n'a été consommée. Un essai perdu pour avoir relu serait une
    # punition, et c'est ce que cette capture montre ne pas arriver.
    capturer_les_deux 'retour-a-la-question'
    relire_vu='oui'
  else
    [ "$sans_relire_vu" = 'non' ] || return 0
    noter 'question SANS texte : « Relire le texte » est ABSENT du vidage, et c'"'"'est juste.'
    capturer_les_deux 'serie-sans-relire'
    sans_relire_vu='oui'
  fi
  return 0
}

# ---------------------------------------------------------------------------
# C1 — LA VOIX DANS LE LECTEUR (A8), DU BOUTON AU SILENCE
#
# APPELÉE DEPUIS LA BIBLIOTHÈQUE, et elle y revient : le parcours qui suit
# attend « Cours » à l'écran.
c1_la_voix_dans_le_lecteur() {
  local ressource="$1" mot parle
  [ "$lot" = c1 ] || return 0

  if ! centre_de 'cours' >/dev/null 2>&1; then taper_sur 'lecture.fermer' || true; fi
  taper_sur "$ressource"
  if ! centre_de 'lecture.texte' >/dev/null; then
    capturer "$lot-echec-lecteur-voix"
    echo "La ressource ne s'ouvre pas pour la passe de voix." >&2
    return 1
  fi

  # ------------------------------------------------------- LE BOUTON AU REPOS
  if ! centre_de 'lecture.voix' >/dev/null 2>&1; then
    if centre_de 'lecture.voix.absente' >/dev/null 2>&1; then
      capturer_les_deux 'voix-absente-alors-que-le-moteur-est-la'
      noter 'DÉFAUT : le lecteur annonce « pas de voix » alors que le moteur est installé.'
      return 1
    fi
    capturer "$lot-echec-ni-bouton-ni-phrase"
    echo "Le lecteur n'offre ni bouton « Écouter » ni phrase d'absence." >&2
    return 1
  fi
  capturer_les_deux 'lecteur-voix-au-repos'
  etat_de_la_voix 'au repos, avant toute lecture' >/dev/null

  # ------------------------------------- LA PAGE LUE, ET LE MOT QUI SE DÉPLACE
  #
  # DEUX CAPTURES À DEUX INSTANTS, ET C'EST TOUT LE SUJET : un surlignage qui
  # ne bouge pas serait une image, pas un suivi. Les deux fichiers doivent donc
  # différer — la barrière d'empreintes du script le dira toute seule.
  #
  # AUCUN CHANGEMENT DE THÈME ICI, ET CE N'EST PAS UN OUBLI : il recrée
  # l'activité, donc il rend le moteur (`onDispose` → `liberer`) et la voix se
  # tait. Une « jumelle sombre » d'une voix en cours montrerait un écran muet
  # sous un nom qui promet le contraire.
  taper_sur 'lecture.voix'
  sleep 2
  capturer "$lot-voix-surlignage-1-clair"
  parle="$(etat_de_la_voix 'pendant que la page est lue (première capture)')"
  if [ "$parle" = '0' ]; then
    noter 'ATTENTION : aucun flux d'"'"'accessibilité pendant la lecture de la page.'
  fi
  sleep 4
  capturer "$lot-voix-surlignage-2-clair"
  etat_de_la_voix 'pendant que la page est lue (seconde capture)' >/dev/null

  # ------------------------------------------- DEUX LECTURES ENCHAÎNÉES
  #
  # Toucher un mot pendant que la page est lue coupe l'énoncé en cours
  # (`QUEUE_FLUSH`) et en lance un autre. Le bouton ne doit alors PLUS annoncer
  # « Arrêter » : il n'a pas lancé ce qui parle. C'est la décision du web,
  # tenue par `EtatDeLaVoix.cleDuBouton`, et elle ne se voit que là.
  mot="$(vidage | sed -n 's/.*resource-id="\(lecture\.mot\.[0-9]*\)".*/\1/p' | head -1)"
  if [ -n "$mot" ]; then
    taper_sur "$mot"
    sleep 1
    capturer "$lot-voix-mot-touche-clair"
    etat_de_la_voix "après avoir touché « $mot » pendant la lecture de la page" >/dev/null
  else
    noter 'aucun mot touchable dans le vidage : l'"'"'enchaînement n'"'"'a pas été exercé.'
  fi

  # --------------------------------------- L'ÉCRAN SE VERROUILLE, LA VOIX SE TAIT
  #
  # `ON_STOP` doit faire taire la voix : une voix qui continue dans la poche est
  # un défaut, pas un détail. Le constat est une MESURE, parce qu'un écran
  # éteint ne se photographie pas.
  taper_sur 'lecture.voix' || true
  sleep 2
  etat_de_la_voix 'la page est lue, juste avant le verrouillage' >/dev/null
  adb shell input keyevent 26 >/dev/null
  sleep 3
  etat_de_la_voix 'écran verrouillé' >/dev/null
  adb shell input keyevent 224 >/dev/null
  sleep 2
  adb shell input swipe 540 1800 540 600 300 >/dev/null
  sleep 2
  if ! centre_de 'lecture.texte' >/dev/null; then
    capturer "$lot-echec-reveil"
    echo "Après le réveil, le lecteur n'est plus affiché." >&2
    return 1
  fi
  capturer_les_deux 'lecteur-apres-reveil'

  # ------------------------------------ LE PLUS GROS RÉGLAGE DE TEXTE DU SYSTÈME
  #
  # Ce n'est pas le confort de lecture de l'application (qui a ses bornes en
  # base) : c'est l'échelle du SYSTÈME, celle qu'un parent dys pousse dans les
  # réglages d'Android. Elle multiplie tous les `sp` de l'écran d'un coup, et
  # elle recrée l'activité au passage.
  echelle_avant="$(adb shell settings get system font_scale 2>/dev/null | tr -d '\r')"
  adb shell settings put system font_scale 2.0 >/dev/null
  echelle_posee='oui'
  sleep 3
  attendre_la_fin_du_chargement
  if ! centre_de 'lecture.texte' >/dev/null; then
    capturer "$lot-echec-grand-texte-lecteur"
    noter 'DÉFAUT : au plus gros réglage de texte, le lecteur n'"'"'affiche plus son corps.'
  else
    capturer_les_deux 'lecteur-grand-texte'
    if centre_de 'lecture.voix' >/dev/null 2>&1; then
      noter 'au plus gros réglage de texte, le bouton « Écouter » est encore atteignable.'
    else
      noter 'DÉFAUT : au plus gros réglage de texte, le bouton « Écouter » n'"'"'est plus là.'
    fi
  fi
  rendre_l_echelle_de_texte
  sleep 3

  # ------------------------------- QUITTER LE LECTEUR PENDANT QU'ELLE PARLE
  if ! centre_de 'lecture.voix' >/dev/null 2>&1; then
    taper_sur 'lecture.fermer' || true
  else
    taper_sur 'lecture.voix'
    sleep 2
    etat_de_la_voix 'la page est lue, juste avant de fermer le lecteur' >/dev/null
    taper_sur 'lecture.fermer'
    sleep 3
    etat_de_la_voix 'lecteur fermé, la voix devait se taire' >/dev/null
  fi
  if ! centre_de 'cours' >/dev/null; then
    capturer "$lot-echec-retour-cours-apres-voix"
    echo "Fermer le lecteur après la passe de voix n'a pas ramené à la bibliothèque." >&2
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# C1 — L'APPAREIL SANS AUCUN MOTEUR VOCAL
#
# LE SEUL CHEMIN QU'AUCUN TEST NE PEUT COUVRIR. On retire le moteur, on sort de
# l'onglet « Cours » et on y revient : `rememberVoix` construit alors un nouveau
# `VoixDuTelephone`, dont la liaison échoue, et l'écran doit DIRE qu'il n'a pas
# de voix au lieu d'offrir un bouton mort.
#
# CE QUE CE PASSAGE EXERCE EXACTEMENT : `statut != TextToSpeech.SUCCESS` dans le
# rappel d'initialisation — aucun moteur n'est installé du tout. Le second
# chemin, `LANG_MISSING_DATA` (un moteur présent mais sans voix française), n'est
# pas atteignable sur cet AVD : il n'y porte qu'un seul moteur, et retirer les
# données d'une seule langue ne s'y commande pas. Les deux mènent au même écran,
# par `disponible = faux`, mais il faut le dire plutôt que le laisser croire.
c1_l_appareil_sans_voix() {
  local ressource="$1"
  [ "$lot" = c1 ] || return 0

  adb shell pm disable-user --user 0 "$paquet_de_la_voix" >/dev/null 2>&1 || {
    noter 'le moteur vocal ne peut pas être désactivé sur cet appareil : cas non couvert.'
    return 0
  }
  voix_retiree='oui'
  if adb shell pm list packages -e 2>/dev/null | tr -d '\r' | grep -q "$paquet_de_la_voix"; then
    noter 'le moteur est toujours actif après la désactivation : cas non couvert.'
    reactiver_la_voix
    return 0
  fi
  noter 'moteur vocal retiré de l'"'"'appareil : plus aucun service de synthèse.'

  # SORTIR DE « COURS » ET Y REVENIR : la voix naît avec l'onglet et meurt avec
  # lui, donc c'est ce geste — et non un redémarrage — qui reconstruit l'objet.
  adb shell input keyevent 4 >/dev/null
  sleep 2
  if ! centre_de 'enfant.accueil' >/dev/null; then
    capturer "$lot-echec-accueil-sans-voix"
    echo "Le retour depuis la bibliothèque n'a pas ramené à l'accueil." >&2
    reactiver_la_voix
    return 1
  fi
  taper_sur 'enfant.cours.ouvrir'
  if ! centre_de 'cours' >/dev/null; then
    capturer "$lot-echec-cours-sans-voix"
    echo "« Cours » ne se rouvre pas après le retrait du moteur." >&2
    reactiver_la_voix
    return 1
  fi
  taper_sur "$ressource"
  if ! centre_de 'lecture.texte' >/dev/null; then
    capturer "$lot-echec-lecteur-sans-voix"
    echo "La ressource ne se rouvre pas après le retrait du moteur." >&2
    reactiver_la_voix
    return 1
  fi

  if centre_de 'lecture.voix' >/dev/null 2>&1; then
    capturer_les_deux 'bouton-ecouter-sans-moteur'
    noter 'DÉFAUT : sans aucun moteur, le lecteur offre encore le bouton « Écouter ».'
  elif centre_de 'lecture.voix.absente' >/dev/null 2>&1; then
    capturer_les_deux 'voix-absente'
    noter 'sans moteur : le bouton a disparu et l'"'"'écran dit pourquoi (`speech.unavailable`).'
  else
    capturer_les_deux 'voix-ni-bouton-ni-phrase'
    noter 'DÉFAUT : sans moteur, ni bouton « Écouter » ni phrase d'"'"'absence.'
  fi

  # LE RÉGLAGE DE VITESSE SUIT LA VOIX : sans voix, régler la vitesse d'un
  # silence ferait croire à une application cassée (décision d'A8).
  taper_sur 'lecture.reglages'
  if centre_de 'lecture.confort' >/dev/null 2>&1; then
    capturer_les_deux 'confort-sans-voix'
    if vidage | grep -q 'resource-id="lecture.confort.vitesse'; then
      noter 'DÉFAUT : le réglage de vitesse est affiché sur un appareil sans voix.'
    else
      noter 'sans voix, le réglage de vitesse n'"'"'est pas affiché : c'"'"'est la règle d'"'"'A8.'
    fi
    taper_sur 'lecture.confort.fermer' || true
  fi
  taper_sur 'lecture.fermer' || true
  reactiver_la_voix
  if ! centre_de 'cours' >/dev/null; then
    capturer "$lot-echec-retour-cours-sans-voix"
    echo "Fermer le lecteur n'a pas ramené à la bibliothèque." >&2
    return 1
  fi
  return 0
}

# LA MÊME ROUE, MAIS CELLE DE L'ILLUSTRATION (lot L).
#
# L'image n'arrive PAS avec la fiche : la base rend un chemin, le client
# demande une adresse signée, puis les octets. Le texte est lisible pendant ce
# temps — c'est voulu —, donc `enfant.chargement` a déjà disparu quand la roue
# de l'image tourne encore. Une capture prise là montre le texte ET une roue à
# la place du dessin : exactement la demi-preuve du 2026-12-09, en plus
# sournoise, puisque l'écran a l'air plein.
#
# Pire, le changement de thème RECRÉE l'activité : la capture sombre
# rechargerait l'image et attraperait la roue alors que la claire la montrait.
# L'attente est donc appelée depuis `attendre_la_fin_du_chargement`, c'est-à-dire
# après chaque bascule de `capturer_les_deux`.
#
# Les écrans qui n'ont pas d'illustration n'attendent rien : l'étiquette est
# absente du vidage, la boucle rend la main au premier tour.
attendre_l_illustration() {
  local essai
  for essai in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    if ! vidage | grep -q 'resource-id="lecture.illustration.attente"'; then
      return 0
    fi
    sleep 1
  done
  echo '  (l'"'"'illustration charge encore : la capture montrerait la roue.)' >&2
}

# LE PREMIER NIVEAU SCOLAIRE AFFICHÉ, LU À L'ÉCRAN.
#
# Les niveaux viennent de `school_levels` : les écrire dans ce script en
# ferait une seconde liste, qui se tairait le jour où la base change. On lit
# donc les étiquettes `parent.niveau.<code>` que l'écran a réellement posées.
# LE NIVEAU QUI A DU CONTENU — pour que la recette exerce vraiment le lecteur.
#
# Prendre le premier niveau de la liste (CP) donnait un enfant sans aucune
# question publiée : le parcours tournait vert, mais le lecteur d'exercice
# n'était jamais ouvert. Ce n'est pas un défaut du produit, c'est un catalogue
# de Recette partiel — et une recette qui ne le voit pas ne prouve rien.
#
# On DEMANDE donc à la base quels niveaux ont des questions publiées, et on
# crée l'enfant à l'un d'eux. Lecture seule, avec la clé secrète déjà en main (le
# contenu publié ne se lit plus sans compte, ADR 0096), et aucune écriture : le
# contenu est le travail d'Aïda depuis l'admin, jamais celui d'un script. Si la
# lecture ne rend rien (catalogue vide), on retombe sur le premier niveau affiché
# et la recette le dit.
niveaux_avec_du_contenu() {
  local reponse
  reponse="$(/usr/bin/curl -sS \
    -H @<(printf 'apikey: %s\nAuthorization: Bearer %s\n' "$cle_secrete" "$cle_secrete") \
    "$hote/rest/v1/exercises?select=level_code&status=eq.published&type=in.(reformulation,comprehension)&limit=500" \
    2>/dev/null || true)"
  # TOUS les niveaux, et non le premier : un contenu peut vivre à un niveau
  # qu'aucun parent ne peut choisir (`school_levels.is_active` à faux). Vu le
  # 2026-12-09 en Recette, où les seules questions publiées sont en « 4e »
  # alors que l'application ne propose que CP, CE1, CE2 et CM1.
  printf '%s' "$reponse" | tr ',' '\n' |
    sed -n 's/.*"level_code"[[:space:]]*:[[:space:]]*"\([a-z0-9_]*\)".*/\1/p' |
    sort -u
}

# LES NIVEAUX QUI ONT DE LA LECTURE PUBLIÉE — textes et leçons.
#
# Même raison que pour les questions, et même piège : un enfant créé à un
# niveau sans aucune ressource ouvre un onglet « Cours » vide. La recette
# tournerait verte sans jamais avoir ouvert un lecteur, et ne prouverait rien
# du lot A4. Lecture seule, là aussi : le contenu est le travail
# d'Aïda depuis l'admin, jamais celui d'un script.
niveaux_avec_de_la_lecture() {
  local table reponse
  for table in texts lessons; do
    reponse="$(/usr/bin/curl -sS \
      -H @<(printf 'apikey: %s\nAuthorization: Bearer %s\n' "$cle_secrete" "$cle_secrete") \
      "$hote/rest/v1/$table?select=level_code&status=eq.published&limit=500" \
      2>/dev/null || true)"
    printf '%s' "$reponse" | tr ',' '\n' |
      sed -n 's/.*"level_code"[[:space:]]*:[[:space:]]*"\([a-z0-9_]*\)".*/\1/p'
  done | sort -u
}

# LE NIVEAU IDÉAL A LES DEUX : des questions pour le lecteur d'exercice (A3b)
# et des ressources pour l'onglet « Cours » (A4). Un seul enfant parcourt tout
# le chemin — en créer deux doublerait un parcours de quinze minutes.
#
# L'ORDRE EST UN CHOIX : les niveaux qui ont les deux d'abord, puis ceux qui
# n'ont que des questions, puis ceux qui n'ont que de la lecture. Ainsi la
# recette exerce le plus de produit possible avec ce que la Recette contient
# réellement, et le dit quand elle doit se contenter de moins.
niveaux_par_interet() {
  local questions lecture code
  questions="$(niveaux_avec_du_contenu)"
  lecture="$(niveaux_avec_de_la_lecture)"
  for code in $questions; do
    if printf '%s\n' "$lecture" | grep -qx "$code"; then printf '%s\n' "$code"; fi
  done
  for code in $questions; do
    if ! printf '%s\n' "$lecture" | grep -qx "$code"; then printf '%s\n' "$code"; fi
  done
  for code in $lecture; do
    if ! printf '%s\n' "$questions" | grep -qx "$code"; then printf '%s\n' "$code"; fi
  done
}

premier_niveau() {
  tous_les_niveaux | head -1
}

# LA PREMIÈRE RESSOURCE AFFICHÉE DANS « COURS », LUE À L'ÉCRAN.
#
# Son étiquette porte le type et l'identifiant que la base a rendus
# (`cours.ressource.text:<uuid>`) : ni l'un ni l'autre ne s'invente. La bande
# « Reprendre » est volontairement incluse — c'est une ressource ouvrable comme
# une autre, et la recette prend la première qu'un enfant a sous les yeux.
premiere_ressource() {
  toutes_les_ressources | head -1
}

# TOUTES LES RESSOURCES AFFICHÉES, dans l'ordre de l'écran. Sert à ouvrir un
# TEXTE *et* une LEÇON : les deux se lisent dans le même écran paginé, c'est
# une décision produit, et une recette qui n'en ouvre qu'un seul ne la vérifie
# qu'à moitié.
toutes_les_ressources() {
  local vidage
  vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
  printf '%s' "$vidage" | tr '>' '\n' |
    sed -n 's/.*resource-id="\(cours\.ressource\.[^"]*\)".*/\1/p'
}

# La première ressource d'un TYPE donné (`text` ou `lesson`). L'étiquette porte
# le type parce que l'identifiant composé le porte : `cours.ressource.text:<uuid>`.
premiere_ressource_de_type() {
  toutes_les_ressources | grep -F "cours.ressource.$1:" | head -1
}

# TOUS LES NIVEAUX VISIBLES, pour que l'échec dise ce qu'il a vu.
# Une recette qui dit « pas atteignable » sans dire ce qui était à l'écran
# oblige à relancer dix minutes pour le savoir.
tous_les_niveaux() {
  local vidage
  fermer_le_clavier
  vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
  printf '%s' "$vidage" | tr '>' '\n' |
    sed -n 's/.*resource-id="\(parent\.niveau\.[a-z0-9]*\)".*/\1/p'
}

# LE PREMIER ENFANT AFFICHÉ, LU À L'ÉCRAN.
#
# Son étiquette porte l'identifiant que la base vient d'attribuer : le script ne
# peut pas le connaître, et le deviner n'aurait aucun sens. On le lit donc, tel
# que l'écran l'a posé.
# LA PREMIÈRE MATIÈRE AFFICHÉE, LUE À L'ÉCRAN.
#
# Les codes de matière viennent de `subjects` : les écrire ici en ferait une
# seconde liste, qui se tairait le jour où la base change. La recette a mis dix
# secondes à ne pas trouver « french » le 2026-12-09 — la base dit autre chose.
# ON FAIT DÉFILER AVANT DE CONCLURE QU'IL N'Y A PAS DE MATIÈRE.
#
# Compose ne publie pas ce qui n'est pas composé : une pastille sous le bas de
# l'écran est ABSENTE du vidage, pas simplement mal placée. Un vidage unique a
# donc fait dire « aucune matière n'est affichée » le 2026-12-09, alors que
# l'accueil venait seulement de grandir d'une bande d'avatar. Le défaut
# d'ordre a été corrigé côté application ; cette fonction, elle, ne doit plus
# pouvoir se tromper pour une raison de hauteur.
premiere_matiere() {
  local essai trouvee
  for essai in 1 2 3 4 5 6 7 8; do
    trouvee="$(vidage |
      sed -n 's/.*resource-id="\(enfant\.matiere\.[a-z0-9_-]*\)".*/\1/p' | head -1)"
    if [ -n "$trouvee" ]; then
      printf '%s\n' "$trouvee"
      return 0
    fi
    defiler_vers_le_bas
    sleep 1
  done
  return 0
}

# LA PREMIÈRE OFFRE DE MATIÈRE AFFICHÉE, et le PREMIER CHOIX d'une question :
# lus à l'écran, pour la même raison que la matière — les identifiants viennent
# de la base, et les écrire ici en ferait une seconde liste.
premiere_offre() {
  local vidage
  vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
  printf '%s' "$vidage" | tr '>' '\n' |
    sed -n 's/.*resource-id="\(enfant\.offre\.[a-z0-9_-]*\)".*/\1/p' | head -1
}

premier_choix() {
  local vidage
  vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
  printf '%s' "$vidage" | tr '>' '\n' |
    sed -n 's/.*resource-id="\(serie\.choix\.[A-Za-z0-9_-]*\)".*/\1/p' | head -1
}

premier_enfant() {
  local vidage
  vidage="$(command adb -s "$appareil" exec-out uiautomator dump /dev/tty 2>/dev/null || true)"
  printf '%s' "$vidage" | tr '>' '\n' |
    sed -n 's/.*resource-id="\(parent\.enfant\.[0-9a-f-]\{36\}\)".*/\1/p' | head -1
}

# LE MOT DE CONFIRMATION, LU DANS `ui_strings` ET NON RECOPIÉ ICI.
#
# Il est sensible à la casse en base, et c'est Aïda qui peut le changer depuis
# l'administration. Un script qui écrirait « SUPPRIMER » en dur passerait au
# vert jusqu'au jour où il mentirait.
mot_de_suppression() {
  local reponse
  reponse="$(/usr/bin/curl -sS \
    -H "apikey: $cle_publiable" \
    -H "Authorization: Bearer $cle_publiable" \
    "$hote/rest/v1/ui_strings?key=eq.settings.delete.keyword&lang=eq.fr&select=value")"
  printf '%s' "$reponse" | sed -n 's/.*"value"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'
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
    OVERLEARN_WEB_URL="$(sed -n 's/.*"url_web": *"\([^"]*\)".*/\1/p' "$racine/.github/cibles.json" | head -1)" \
    OVERLEARN_SUPABASE_PUBLISHABLE_KEY="$cle_publiable" \
    ./gradlew :app:installDebug --console=plain -q
)
echo '  installée.'

nuit no
adb shell am force-stop "$paquet" >/dev/null 2>&1 || true
adb shell am start -n "$activite" >/dev/null
sleep 3

# ON PART D'UNE APPLICATION SANS PASSÉ.
#
# `installDebug` garde les données de la précédente exécution, dont la session
# dans le coffre. Or la recette supprime le compte à la fin : la session de
# l'exécution d'avant désigne donc un compte qui n'existe plus, et l'écran de
# connexion n'apparaît jamais. Vu le 2026-12-09 : la deuxième exécution
# s'arrêtait sur « connexion.adresse n'est pas apparu ».
#
# L'application sait maintenant s'en sortir (l'écran d'erreur offre de se
# déconnecter), mais une recette doit partir d'un état connu, pas d'un état
# rattrapé.
adb shell pm clear "$paquet" >/dev/null
adb shell am start -n "$paquet/fr.overlearn.app.MainActivity" >/dev/null
sleep 3

echo 'Écran de connexion…'
capturer_du_lot a2 'connexion'
if [ "$lot" = parite ]; then capturer_les_deux 'connexion'; fi
# Rien n'est ENVOYÉ depuis ces écrans : ni courriel, ni compte.
parite_ecran 'connexion.oublie' 'acces.oublie' 'mot-de-passe-oublie'
parite_retour
if [ "$lot" = parite ] && centre_de 'connexion.inscription' >/dev/null 2>&1; then
  parite_ecran 'connexion.inscription' 'acces.inscription' 'inscription'
  parite_retour
else
  parite_ecran 'connexion.demo' 'demo' 'demonstration'
  parite_retour
fi

# LA CONNEXION, EN UNE FONCTION : le parcours s'y reprend à deux fois (voir
# « Reconnexion » plus bas).
se_connecter() {
  taper_sur 'connexion.adresse'
  shell_discret "input text $adresse"
  taper_sur 'connexion.motDePasse'
  shell_discret "input text $mot_de_passe"
  adb shell input keyevent 111 >/dev/null  # ESC : referme le clavier
  sleep 1
  taper_sur 'connexion.envoyer'
}

# LE VERROU PARENTAL, EN UNE FONCTION, pour la même raison.
ouvrir_l_espace_parent() {
  taper_sur 'parent.espace.ouvrir'
  taper_sur 'parent.verrou.champ'
  shell_discret "input text $code_parental"
  adb shell input keyevent 111 >/dev/null
  sleep 1
  taper_sur 'parent.verrou.envoyer'
  centre_de 'parent.espace' >/dev/null
}

echo 'Connexion du parent…'
se_connecter

# La connexion demande un aller-retour réseau : on attend l'écran suivant PAR
# SON NOM, plutôt que de dormir un temps deviné. Un compte neuf n'a pas
# consenti : `account_state()` envoie donc sur le consentement, et c'est ce
# qu'on vérifie — l'aiguillage vient du serveur, pas du script.
if ! centre_de 'parent.consentement' >/dev/null; then
  capturer "$lot-echec-connexion"
  echo "La connexion n'a pas abouti, ou l'aiguillage n'a pas mené au consentement." >&2
  exit 1
fi
echo '  connecté, et renvoyé vers le consentement.'

echo 'Consentement parental…'
capturer_du_lot a2 'consentement'
taper_sur 'parent.consentement.cgu'
taper_sur 'parent.consentement.confidentialite'
taper_sur 'parent.consentement.envoyer'

# Après l'enregistrement, c'est `account_state()` qui dit la suite : le code
# parental. Si l'écran n'apparaît pas, l'aiguillage ou l'écriture a échoué.
if ! centre_de 'parent.code.choisir' >/dev/null; then
  capturer "$lot-echec-consentement"
  echo "Le consentement n'a pas mené au choix du code parental." >&2
  exit 1
fi
echo '  consentement horodaté, version acceptée enregistrée.'

echo 'Code parental…'
capturer_du_lot a2 'code'
taper_sur 'parent.code.nouveau'
shell_discret "input text $code_parental"
taper_sur 'parent.code.confirmation'
shell_discret "input text $code_parental"
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.code.envoyer'

if ! centre_de 'parent.enfant.formulaire' >/dev/null; then
  capturer "$lot-echec-code"
  echo "Le code parental n'a pas mené au premier enfant." >&2
  exit 1
fi
echo '  code enregistré.'

echo 'Premier enfant…'
capturer_du_lot a2 'premier-enfant'
taper_sur 'parent.enfant.prenom'
shell_discret 'input text Lina'
adb shell input keyevent 111 >/dev/null
sleep 1
niveau="$(premier_niveau)"
if [ -z "$niveau" ]; then
  capturer "$lot-echec-niveaux"
  echo "Aucun niveau scolaire n'est affiché : la lecture de school_levels a échoué." >&2
  exit 1
fi
# Si un niveau a du contenu publié ET qu'il est proposé à l'écran, c'est lui
# qu'on choisit : sinon le lecteur d'exercice ne serait jamais ouvert.
# `taper_sur` FAIT DÉFILER, `centre_de` NON : la liste des niveaux va du CP à
# la terminale, et celui qui a du contenu est rarement le premier affiché.
# C'est donc la frappe elle-même qui dit si le niveau est atteignable.
candidats="$(niveaux_par_interet)"
choisi=''
for code in $candidats; do
  if taper_sur "parent.niveau.$code" 2>/dev/null; then
    choisi="parent.niveau.$code"
    echo "  niveau choisi : $choisi (il a du contenu publié)"
    break
  fi
done
if [ -z "$choisi" ]; then
  if [ -n "$candidats" ]; then
    echo "  du contenu existe en « $(printf '%s' "$candidats" | tr '\n' ' ')», "
    echo "  mais aucun de ces niveaux n'est proposé par l'application."
    echo "  niveaux proposés : $(tous_les_niveaux | tr '\n' ' ')"
  else
    echo "  aucun niveau n'a de question publiée lisible depuis ce script."
  fi
fi
if [ -z "$choisi" ]; then
  niveau="$(premier_niveau)"
  echo "  niveau choisi : $niveau"
  taper_sur "$niveau"
fi
taper_sur 'parent.enfant.envoyer'

if ! centre_de 'parent.quiJoue' >/dev/null; then
  capturer "$lot-echec-premier-enfant"
  echo "La création du premier enfant n'a pas mené à « Qui joue ? »." >&2
  exit 1
fi
echo '  profil créé, et « Qui joue ? » s'"'"'ouvre.'

echo 'Qui joue ?…'
capturer_du_lot a2 'qui-joue'
# A7 : la vitrine Google. Les cinq « fiche-N » portent les mêmes noms que leurs
# jumelles d'iOS (`docs/screens/ios/i7-store/`) — les deux magasins montrent la
# même application, et une fiche qui diverge de l'autre se repère à l'œil.
capturer_du_lot a7-store 'fiche-1-qui-joue'

# ---------------------------------------------------------------------------
# A3a — LE MODE ENFANT
# ---------------------------------------------------------------------------
echo 'Entrée en mode enfant…'
enfant="$(premier_enfant)"
if [ -z "$enfant" ]; then
  capturer "$lot-echec-aucun-enfant"
  echo "Aucun profil enfant n'est affiché sur « Qui joue ? »." >&2
  exit 1
fi
taper_sur "$enfant"
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-accueil-enfant"
  echo "Choisir un enfant n'a pas ouvert le mode enfant." >&2
  exit 1
fi
echo '  accueil de l'"'"'élève ouvert.'
capturer_du_lot a3a 'accueil-enfant'
# A6 : « Reprendre » est passée ici, et la barre d'état suit le thème.
capturer_du_lot a6 'accueil-enfant'
capturer_du_lot a7-store 'fiche-2-accueil-enfant'

if [ "$lot" = parite ]; then
  capturer_les_deux 'accueil-enfant'
  parite_ecran 'enfant.onglet.exercices' 'enfant.choix' 'onglet-exercices'
  parite_ecran 'enfant.onglet.cours' 'cours' 'onglet-cours'
  parite_ecran 'enfant.onglet.progres' 'progres' 'onglet-progres'
  taper_sur 'enfant.onglet.accueil'
  parite_ecran 'enfant.confort.ouvrir' 'enfant.confort' 'confort-tailles'
  taper_sur 'enfant.onglet.accueil'
  centre_de 'enfant.accueil' >/dev/null
fi

# C1 : les réglages de l'enfant (A10), avant tout le reste — ils sont sur
# l'accueil, et ils touchent à la taille du texte de tout ce qui suit.
if [ "$lot" = c1 ]; then
  c1_les_reglages_de_l_enfant || exit 1
fi

echo 'Aide…'
taper_sur 'enfant.aide.ouvrir'
if ! centre_de 'enfant.aide' >/dev/null; then
  capturer "$lot-echec-aide"
  echo "L'aide ne s'ouvre pas." >&2
  exit 1
fi
# AUCUNE PORTE PARENTALE DEVANT LES NUMÉROS : on le vérifie sur l'appareil, pas
# en relisant le code. Un champ de code sur cet écran serait un défaut grave.
if centre_de 'parent.verrou.champ' >/dev/null 2>&1; then
  capturer "$lot-echec-aide-verrouillee"
  echo "L'aide demande un code parental : c'est exactement ce qu'elle ne doit pas faire." >&2
  exit 1
fi
if ! centre_de 'aide.numero.119' >/dev/null; then
  capturer "$lot-echec-numeros"
  echo "Le 119 n'est pas affiché sur l'écran d'aide." >&2
  exit 1
fi
capturer_du_lot a3a 'aide'
echo '  trois numéros, et aucun code demandé.'
taper_sur 'enfant.aide.fermer'

# ---------------------------------------------------------------------------
# A3b — LE LECTEUR D'EXERCICE
# ---------------------------------------------------------------------------
#
# CE PARCOURS NE S'EXÉCUTE QUE S'IL Y A DU CONTENU PUBLIÉ AU NIVEAU DE L'ENFANT.
# En Recette, le catalogue peut être vide pour un niveau : la recette le DIT et
# continue, au lieu d'échouer sur une absence qui n'est pas un défaut — ou pire,
# d'affirmer un lecteur vérifié qu'elle n'a pas vu.
parcours_de_serie() {
  if ! centre_de 'serie.consigne' >/dev/null; then
    capturer "$lot-echec-serie-question"
    echo "La série s'est ouverte sans poser de question." >&2
    return 1
  fi
  capturer_du_lot a3b 'serie-question'
  # A6 : les réponses sont des cartes espacées — avant, elles se touchaient.
  capturer_du_lot a6 'serie-question'
  capturer_du_lot a7-store 'fiche-3-une-question'

  # C1 : « Relire le texte » est là, ou il n'y est pas — et les deux se prouvent.
  c1_relire_sur_la_question || return 1

  local choix
  choix="$(premier_choix)"
  if [ -z "$choix" ]; then
    capturer "$lot-echec-aucune-reponse"
    echo "La question n'offre aucune réponse à cocher." >&2
    return 1
  fi
  taper_sur "$choix"
  taper_sur 'serie.valider'
  sleep 2

  # DEUX SUITES POSSIBLES, ET LA BASE SEULE DÉCIDE : la question est réglée
  # (verdict + explication), ou il reste un essai.
  if centre_de 'serie.essaisRestants' >/dev/null 2>&1; then
    echo '  réponse fausse : il reste un essai.'
    # LE POINT QUI SE VÉRIFIE ICI ET NULLE PART AILLEURS : l'explication n'est
    # PAS donnée tant qu'il reste un essai. La donner rendrait le second essai
    # sans objet.
    if centre_de 'serie.explication' >/dev/null 2>&1; then
      capturer "$lot-echec-explication-trop-tot"
      echo "L'explication est montrée alors qu'il reste un essai." >&2
      return 1
    fi
    capturer_du_lot a3b 'serie-essai-restant'
    choix="$(premier_choix)"
    taper_sur "$choix"
    taper_sur 'serie.valider'
    sleep 2
  fi

  if ! centre_de 'serie.verdict' >/dev/null; then
    capturer "$lot-echec-verdict"
    echo "La question réglée n'a pas affiché de verdict." >&2
    return 1
  fi
  # CHAQUE EXERCICE S'EXPLIQUE : une question réglée sans explication serait un
  # manquement à la règle du produit.
  if ! centre_de 'serie.explication' >/dev/null; then
    capturer "$lot-echec-sans-explication"
    echo "Une question réglée n'affiche pas son explication." >&2
    return 1
  fi
  echo '  question réglée : verdict et explication.'
  # A7 — L'EXPLICATION SE PREND EN CLAIR SEULEMENT, et c'est la MÊME raison que
  # celle écrite trois lignes plus bas pour A3b : changer de thème recrée
  # l'activité, et la série REPREND où la base dit qu'elle en est, c'est-à-dire
  # sur la question suivante. `capturer_les_deux` photographierait donc, sous le
  # nom « fiche-4-l-explication-sombre », un écran qui n'est pas l'explication.
  # Une vitrine de magasin ne peut pas se permettre cette image-là : on prend
  # donc une seule capture, et la fiche sombre d'A7 n'a que quatre jumelles.
  if [ "$lot" = a7-store ]; then
    capturer "$lot-fiche-4-l-explication-clair"
  fi
  # LE RETOUR SE CAPTURE EN CLAIR SEULEMENT, ET CE N'EST PAS UN OUBLI.
  # Changer de thème recrée l'activité, et la série REPREND là où la base dit
  # qu'elle en est : sur la question suivante, pas sur le verdict qu'on vient
  # de lire. Une capture « sombre » du retour montrerait donc autre chose que
  # son nom. On prend donc le thème sombre juste après, sous le nom de ce qu'il
  # montre vraiment : la reprise.
  if [ "$lot" = a3b ]; then
    capturer "$lot-serie-retour-clair"
    nuit yes
    capturer "$lot-serie-reprise-sombre"
    nuit no
  fi

  # LA QUESTION SUIVANTE, PUIS LA FIN. Les captures en thème sombre recréent
  # l'activité : l'écran revient alors sur la question en cours, et le bouton
  # « Question suivante » n'est plus là — c'est la reprise qui a joué, et c'est
  # le comportement voulu.
  if centre_de 'serie.suivant' >/dev/null 2>&1; then
    taper_sur 'serie.suivant'
    sleep 2
    # C1 : LA QUESTION SUIVANTE EST UNE AUTRE OCCASION. La Recette ne garantit
    # pas qu'une même série porte une question avec texte ET une sans : chaque
    # question rencontrée est donc regardée, et chaque cas n'est pris qu'une fois.
    if centre_de 'serie.consigne' >/dev/null 2>&1; then
      c1_relire_sur_la_question || return 1
    fi
  elif centre_de 'serie.consigne' >/dev/null 2>&1; then
    echo '  la série a repris sur la question en cours.'
  fi
  if centre_de 'serie.terminer' >/dev/null 2>&1; then
    taper_sur 'serie.terminer'
    sleep 2
  fi
  if ! centre_de 'serie.fin' >/dev/null; then
    capturer "$lot-echec-fin-de-serie"
    echo "La série ne mène pas à l'écran de fin." >&2
    return 1
  fi
  if ! centre_de 'serie.score' >/dev/null; then
    capturer "$lot-echec-score"
    echo "L'écran de fin n'affiche pas de score." >&2
    return 1
  fi
  echo '  écran de fin, avec le score de la base.'
  capturer_du_lot a3b 'serie-fin'
  taper_sur 'serie.retourAccueil'
  if ! centre_de 'enfant.accueil' >/dev/null; then
    capturer "$lot-echec-retour-apres-serie"
    echo "La fin de série ne ramène pas à l'accueil de l'élève." >&2
    return 1
  fi
  return 0
}

echo 'Série du jour…'
if centre_de 'enfant.commencer' >/dev/null 2>&1; then
  taper_sur 'enfant.commencer'
  if ! centre_de 'serie' >/dev/null; then
    capturer "$lot-echec-ouverture-serie"
    echo "« Commencer » n'a pas ouvert de série." >&2
    exit 1
  fi
  echo '  série du jour ouverte.'
  parcours_de_serie || exit 1
  serie_vue=oui
else
  echo '  rien de publié aujourd'"'"'hui : pas de série du jour à ouvrir.'
fi

echo 'Choix d'"'"'une matière…'
matiere="$(premiere_matiere)"
if [ -z "$matiere" ]; then
  capturer "$lot-echec-aucune-matiere"
  echo "Aucune matière n'est affichée sur l'accueil de l'élève." >&2
  exit 1
fi
echo "  matière choisie : $matiere"
taper_sur "$matiere"
if ! centre_de 'enfant.choix' >/dev/null; then
  capturer "$lot-echec-choix"
  echo "Le choix d'une matière ne s'ouvre pas." >&2
  exit 1
fi
capturer_du_lot a3a 'choix-de-matiere'
capturer_du_lot a3b 'choix-de-matiere'

# OUVRIR UNE SÉRIE DEPUIS LE CHOIX — seulement si une matière est jouable.
# Une carte vide n'est pas cliquable : la série ne s'ouvre pas, et c'est le bon
# comportement. On le dit, et on ne le confond pas avec un défaut.
offre="$(premiere_offre)"
if [ -n "$offre" ]; then
  taper_sur "$offre" || true
  if centre_de 'serie.consigne' >/dev/null 2>&1; then
    echo "  série ouverte depuis « $offre »."
    parcours_de_serie || exit 1
    serie_vue=oui
  elif centre_de 'erreur' >/dev/null 2>&1; then
    # LA MATIÈRE EST PROPOSÉE MAIS N'OUVRE RIEN : le dire, et revenir par le
    # chemin que l'enfant a sous les yeux plutôt que par un retour arrière.
    echo "  « $offre » est proposée mais n'ouvre aucune question."
    capturer_du_lot a3b 'serie-sans-question'
    taper_sur 'serie.retourAccueil'
  else
    echo "  « $offre » n'est pas jouable (aucune question publiée à ce niveau)."
  fi
fi

# LE TEST DE POSITIONNEMENT EMPRUNTE LE MÊME LECTEUR : s'il est proposé, c'est
# qu'il existe au moins un `positioning` publié pour ce niveau. On le prend
# donc comme seconde occasion d'exercer le lecteur.
if [ "${serie_vue:-non}" != "oui" ] && centre_de 'enfant.positionnement' >/dev/null 2>&1; then
  taper_sur 'enfant.positionnement'
  if centre_de 'serie' >/dev/null 2>&1; then
    echo '  série ouverte depuis le test de positionnement.'
    parcours_de_serie || exit 1
    serie_vue=oui
  fi
fi

if centre_de 'enfant.choix.fermer' >/dev/null 2>&1; then
  taper_sur 'enfant.choix.fermer'
fi

# ---------------------------------------------------------------------------
# A4 — L'ONGLET « COURS » : BIBLIOTHÈQUE, LECTEUR, CONFORT
# ---------------------------------------------------------------------------
#
# CE PARCOURS NE S'EXÉCUTE QUE S'IL Y A DE LA LECTURE PUBLIÉE AU NIVEAU DE
# L'ENFANT. Un catalogue de Recette partiel n'est pas un défaut du produit : la
# recette le DIT et continue, plutôt que d'échouer — ou pire, d'affirmer un
# lecteur vérifié qu'elle n'a pas vu.
echo 'Onglet Cours…'
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-accueil-avant-cours"
  echo "L'accueil de l'élève n'est pas affiché avant d'ouvrir les cours." >&2
  exit 1
fi
taper_sur 'enfant.cours.ouvrir'
if ! centre_de 'cours' >/dev/null; then
  capturer "$lot-echec-cours"
  echo "« Cours » n'ouvre pas la bibliothèque." >&2
  exit 1
fi
echo '  bibliothèque ouverte.'
capturer_du_lot a4 'cours'

# LE FILTRE PASSE PAR LA BASE, ET ON LE VOIT : après « Leçons », la liste est
# celle que `child_library` a rendue pour ce type — pas la précédente filtrée
# sur l'appareil. On remet « Tout » ensuite, pour lire ce que l'enfant voit.
if centre_de 'cours.filtre.lecons' >/dev/null 2>&1; then
  taper_sur 'cours.filtre.lecons'
  sleep 2
  capturer_du_lot a4 'cours-filtre-lecons'
  taper_sur 'cours.filtre.tout'
  sleep 2
  echo '  filtres de type exercés.'
fi

# OUVRIR UNE RESSOURCE, ET LA LIRE. La fonction est appelée deux fois — un
# texte, puis une leçon — parce que les deux se lisent dans le MÊME écran
# paginé : c'est une décision produit, et l'ouvrir une seule fois ne la
# vérifierait qu'à moitié. Le premier passage prend les captures ; le second
# vérifie seulement que l'écran tient, sans doubler les images.
lire_une_ressource() {
  local etiquette="$1" captures_du_passage="$2"
  echo "  ressource ouverte : $etiquette"
  taper_sur "$etiquette"
  if ! centre_de 'lecture' >/dev/null; then
    capturer "$lot-echec-lecteur"
    echo "Toucher une ressource n'ouvre pas le lecteur." >&2
    return 1
  fi
  if ! centre_de 'lecture.compteur' >/dev/null; then
    capturer "$lot-echec-compteur"
    echo "Le lecteur n'affiche pas « Page n sur m »." >&2
    return 1
  fi
  if ! centre_de 'lecture.texte' >/dev/null; then
    capturer "$lot-echec-corps"
    echo "Le lecteur n'affiche aucun corps de texte." >&2
    return 1
  fi
  echo '  lecteur ouvert, avec son compteur et son texte.'
  if [ "$captures_du_passage" = oui ]; then
    capturer_du_lot a4 'lecteur'
    capturer_du_lot a7-store 'fiche-5-la-lecture'
  fi
  return 0
}

ressource="$(premiere_ressource)"
if [ -z "$ressource" ]; then
  # LA BIBLIOTHÈQUE EST VIDE : on vérifie que l'écran le DIT, au lieu de
  # laisser un écran nu — c'est la règle « le vide ne s'annonce qu'une fois lu ».
  if centre_de 'cours.vide' >/dev/null 2>&1; then
    echo '  rien de publié à ce niveau : la bibliothèque le dit.'
    capturer_du_lot a4 'cours-vide'
  else
    capturer "$lot-echec-cours-ni-liste-ni-vide"
    echo "La bibliothèque n'affiche ni ressource ni message de vide." >&2
    exit 1
  fi
else
  # ---------------------------------------------------------------- un TEXTE
  un_texte="$(premiere_ressource_de_type text)"
  une_lecon="$(premiere_ressource_de_type lesson)"
  lire_une_ressource "${un_texte:-$ressource}" oui || exit 1

  # TOURNER LA PAGE. Une ressource d'une seule page n'a pas de « suivante »
  # active : ce n'est pas un défaut, et la recette ne le confond pas.
  page_tournee=non
  if taper_sur 'lecture.suivante' 2>/dev/null; then
    if centre_de 'lecture.precedente' >/dev/null 2>&1; then
      page_tournee=oui
      echo '  page tournée, et le retour en arrière est proposé.'
      capturer_du_lot a4 'lecteur-page-2'
    fi
  fi
  if [ "$page_tournee" = non ]; then
    echo '  ressource d'"'"'une seule page : pas de page à tourner.'
  fi

  # LE CONFORT DE LECTURE : les bornes sont tenues PAR LA BASE. On pousse la
  # taille jusqu'à ce que la fonction refuse d'aller plus loin ; l'écran doit
  # alors afficher la valeur retenue, et surtout ne pas se bloquer.
  taper_sur 'lecture.reglages'
  if ! centre_de 'lecture.confort' >/dev/null; then
    capturer "$lot-echec-confort"
    echo "Le lecteur n'ouvre pas les réglages de confort." >&2
    exit 1
  fi
  capturer_du_lot a4 'confort'
# A6 : le réglage de vitesse a disparu — Android n'a pas de voix.
capturer_du_lot a6 'confort'
  for _ in 1 2 3 4 5 6; do taper_sur 'lecture.confort.taille.plus' >/dev/null 2>&1 || true; done
  if ! centre_de 'lecture.confort.police' >/dev/null; then
    capturer "$lot-echec-confort-bloque"
    echo "Les réglages ne répondent plus après plusieurs crans de taille." >&2
    exit 1
  fi
  taper_sur 'lecture.confort.police.dys'
  sleep 2
  capturer_du_lot a4 'confort-dys'
  echo '  confort poussé jusqu'"'"'aux bornes de la base, police dys comprise.'
  taper_sur 'lecture.confort.fermer'

  # LA RECRÉATION D'ACTIVITÉ, ET ELLE NE SORT PAS DE CETTE RECETTE.
  #
  # Le passage en thème sombre RECRÉE l'activité. C'est ce geste qui a révélé,
  # le 2026-12-09, qu'une série se rouvrait au lieu de se reprendre ; la CI
  # Android tourne sur Linux sans émulateur (ADR 0074), donc aucun test
  # instrumenté ne la rejouera jamais. Ce passage est le seul filet sur le
  # chemin « on reprend, on ne recommence pas » — ici pour la lecture : la page
  # affichée après la recréation doit être celle que la base garde, pas la
  # première.
  nuit yes
  if ! centre_de 'lecture' >/dev/null; then
    capturer "$lot-echec-lecture-apres-recreation"
    nuit no
    echo "Après le passage en thème sombre, le lecteur n'est plus affiché." >&2
    exit 1
  fi
  if ! centre_de 'lecture.compteur' >/dev/null; then
    capturer "$lot-echec-compteur-apres-recreation"
    nuit no
    echo "Après la recréation d'activité, le lecteur a perdu sa page." >&2
    exit 1
  fi
  capturer "$lot-lecteur-reprise-sombre"
  nuit no
  echo '  la recréation d'"'"'activité garde la lecture, et sa page.'

  # FERMER LE LECTEUR RAMÈNE À LA BIBLIOTHÈQUE, et pas à l'accueil : un enfant
  # qui ferme un texte en ouvre souvent un autre.
  taper_sur 'lecture.fermer'
  if ! centre_de 'cours' >/dev/null; then
    capturer "$lot-echec-retour-bibliotheque"
    echo "Fermer le lecteur n'a pas ramené à la bibliothèque." >&2
    exit 1
  fi
  echo '  fermer le lecteur ramène à la bibliothèque.'
  capturer_du_lot a4 'cours-apres-lecture'

  # ------------------------------------------------- LA REPRISE, PAR LA BASE
  #
  # On rouvre LA MÊME ressource, après l'avoir quittée. La page affichée doit
  # être celle que `child_library` garde (`last_page`), pas la première : c'est
  # tout l'intérêt d'un compte, et c'est ce qu'un numéro gardé sur l'appareil
  # ne donnerait pas.
  if [ "$page_tournee" = oui ]; then
    taper_sur "${un_texte:-$ressource}"
    if ! centre_de 'lecture.compteur' >/dev/null; then
      capturer "$lot-echec-reprise"
      echo "Rouvrir la ressource n'a pas rouvert le lecteur." >&2
      exit 1
    fi
    if centre_de 'lecture.precedente' >/dev/null 2>&1; then
      echo '  reprise : la ressource rouvre à la page gardée par la base, pas à la première.'
      capturer_du_lot a4 'lecteur-reprise'
    else
      capturer "$lot-echec-reprise-page-1"
      echo "La ressource rouvre à la PREMIÈRE page : l'avancement n'a pas été gardé." >&2
      exit 1
    fi

    # LE CONFORT SUIT LE PROFIL, PAS L'APPAREIL (ADR 0072) : on rouvre les
    # réglages et la police dys doit toujours être celle qu'on a choisie —
    # relue de `children.reading_preferences`, pas d'une mémoire d'écran.
    taper_sur 'lecture.reglages'
    if centre_de 'lecture.confort.police' >/dev/null 2>&1; then
      capturer_du_lot a4 'confort-repris'
      echo '  le confort est relu du profil de l'"'"'enfant.'
    fi
    taper_sur 'lecture.confort.fermer'
    taper_sur 'lecture.fermer'
  fi

  # ---------------------------------------------------------------- une LEÇON
  #
  # Une leçon suit ses SECTIONS (`lesson.kind.*`), un texte est découpé par la
  # base : deux chemins SQL, un seul écran. Si la Recette n'a pas de leçon
  # publiée à ce niveau, on le dit plutôt que de prétendre l'avoir vue.
  if [ -n "$une_lecon" ] && [ "$une_lecon" != "${un_texte:-}" ]; then
    if ! centre_de 'cours' >/dev/null; then taper_sur 'lecture.fermer' || true; fi
    lire_une_ressource "$une_lecon" non || exit 1
    if centre_de 'lecture.section' >/dev/null 2>&1; then
      echo '  la leçon porte l'"'"'étiquette de sa section.'
    else
      echo '  leçon sans étiquette de section (aucune section n'"'"'en porte).'
    fi
    capturer_du_lot a4 'lecteur-lecon'
    taper_sur 'lecture.fermer'
  else
    echo '  aucune leçon publiée à ce niveau : le lecteur n'"'"'a été exercé que sur un texte.'
  fi

  # ------------------------------------------------------ C1 : LA VOIX (A8)
  #
  # ICI ET PAS PLUS HAUT : la passe de voix ouvre, ferme et rouvre le lecteur,
  # et elle verrouille l'écran. La placer au milieu du parcours A4 aurait rendu
  # les captures d'A4 dépendantes de la voix — deux lots dans une même marche,
  # et aucun des deux lisible.
  if [ "$lot" = c1 ]; then
    c1_la_voix_dans_le_lecteur "${un_texte:-$ressource}" || exit 1
    c1_l_appareil_sans_voix "${un_texte:-$ressource}" || exit 1
  fi

  # ------------------------------------------------- L'ILLUSTRATION (lot L)
  #
  # LA PREUVE DEMANDE DEUX ÉCRANS : un texte AVEC illustration, un texte SANS.
  # Or la Recette ne dit pas lequel est lequel, et on ne va pas le DEVINER :
  # une ressource dont l'image existe mais dont la FICHE n'est pas publiée
  # s'affiche sans image, légitimement (c'est la jointure de `resource_detail`,
  # et c'est un vrai geste d'Aïda). Lire `texts.media_id` en REST donnerait donc
  # une réponse fausse une fois sur deux.
  #
  # ON DEMANDE DONC À L'ÉCRAN, pas au catalogue : on ouvre les ressources une
  # par une, on attend la fin du chargement de l'image, et on regarde si
  # l'étiquette `lecture.illustration` est là. C'est la seule source qui ne
  # puisse pas mentir, puisque c'est elle qu'on photographie.
  #
  # Gardé par le lot : ouvrir toute la bibliothèque coûte une minute par
  # ressource, et aucun autre lot n'en a besoin.
  if [ "$lot" = l ]; then
    avec_illustration=non
    sans_illustration=non
    if ! centre_de 'cours' >/dev/null 2>&1; then taper_sur 'lecture.fermer' || true; fi

    for candidate in $(toutes_les_ressources); do
      if [ "$avec_illustration" = oui ] && [ "$sans_illustration" = oui ]; then break; fi
      if ! centre_de 'cours' >/dev/null 2>&1; then taper_sur 'lecture.fermer' || true; fi
      taper_sur "$candidate"
      if ! centre_de 'lecture.texte' >/dev/null; then
        echo "  ($candidate ne s'ouvre pas : on passe.)" >&2
        continue
      fi
      # L'IMAGE ARRIVE APRÈS LE TEXTE : sans cette attente, toute ressource
      # serait classée « sans illustration » parce qu'on l'aurait regardée
      # trop tôt. C'est l'inverse du piège de la roue, et il est pire : il
      # produirait une preuve VERTE et FAUSSE.
      attendre_l_illustration
      if vidage | grep -q 'resource-id="lecture.illustration"'; then
        if [ "$avec_illustration" = non ]; then
          echo "  $candidate porte une illustration : la base en a rendu une."
          capturer_du_lot l 'lecteur-avec-illustration'
          avec_illustration=oui
        fi
      else
        if [ "$sans_illustration" = non ]; then
          echo "  $candidate n'a pas d'illustration : l'écran ne montre rien, et c'est juste."
          capturer_du_lot l 'lecteur-sans-illustration'
          sans_illustration=oui
        fi
      fi
      taper_sur 'lecture.fermer' || true
    done

    # CE QUI MANQUE SE DIT, ET NE S'INVENTE PAS.
    #
    # Un catalogue de Recette sans aucune image publiée à ce niveau est un
    # manque de CONTENU, pas un défaut du produit : la recette le nomme et
    # s'arrête, au lieu de laisser croire que l'illustration a été vue.
    if [ "$avec_illustration" = non ]; then
      echo "ÉCHEC : aucune ressource illustrée à ce niveau en Recette." >&2
      echo "La capture « avec illustration » n'existe donc pas, et le lot L n'est pas prouvé." >&2
      echo "Ce n'est pas un défaut du client : il faut une image PUBLIÉE sur un texte publié" >&2
      echo "de ce niveau, posée depuis l'admin." >&2
      exit 1
    fi
    if [ "$sans_illustration" = non ]; then
      echo '  (toutes les ressources de ce niveau sont illustrées : pas de capture « sans ».)' >&2
    else
      # DEUX ÉCRANS DIFFÉRENTS, DEUX FICHIERS DIFFÉRENTS. Sinon l'une des deux
      # captures ne montre pas ce que son nom annonce.
      comparer_deux_captures 'l-lecteur-avec-illustration-clair' \
        'l-lecteur-sans-illustration-clair' || exit 1
      comparer_deux_captures 'l-lecteur-avec-illustration-sombre' \
        'l-lecteur-sans-illustration-sombre' || exit 1
    fi
    if ! centre_de 'cours' >/dev/null 2>&1; then taper_sur 'lecture.fermer' || true; fi
  fi
fi

# LE RETOUR ARRIÈRE DEPUIS LA BIBLIOTHÈQUE RAMÈNE À L'ACCUEIL (ADR 0072) :
# il ne fait pas sortir du mode enfant, et il ne met pas l'application en
# arrière-plan depuis un écran qui a un parent.
adb shell input keyevent 4 >/dev/null
sleep 2
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-retour-depuis-cours"
  echo "Le retour arrière depuis la bibliothèque n'a pas ramené à l'accueil." >&2
  exit 1
fi
echo '  le retour depuis la bibliothèque ramène à l'"'"'accueil.'

# ---------------------------------------------------------------------------
# A5 — PROGRESSION, BADGES, AVATAR
# ---------------------------------------------------------------------------
#
# CE QUE CE PARCOURS PROUVE, et qu'aucun test ne peut prouver seul : les
# chiffres viennent de `child_metrics` (donc de la série jouée plus haut dans
# CE parcours), la série de `child_streak`, les badges de `student_badges`, et
# l'avatar enregistré est RELU depuis la base — pas depuis l'appareil.
echo 'Progression, badges et avatar…'

# LA BANDE D'AVATAR EST SUR L'ACCUEIL, avec sa bulle. La bulle ne disparaît
# jamais : son repli est le message neutre, choisi par `avatar_message_today`
# pour le jour de la FAMILLE.
# ON FAIT DÉFILER POUR LA VOIR : depuis A5, la bande vient APRÈS la carte du
# jour et les matières — c'est l'ordre d'iOS, et c'est le bon : un enfant
# ouvre son application pour travailler, pas pour se regarder.
if ! faire_apparaitre 'enfant.avatar.ouvrir'; then
  capturer "$lot-echec-bande-avatar"
  echo "L'accueil n'affiche pas la bande d'avatar." >&2
  exit 1
fi
if ! faire_apparaitre 'avatar.bulle'; then
  capturer "$lot-echec-bulle"
  echo "La bulle de l'avatar est absente : elle ne doit jamais l'être." >&2
  exit 1
fi
echo '  avatar et bulle affichés sur l'"'"'accueil.'
capturer_du_lot a5 'accueil-avatar'

# ------------------------------------------------------------- les progrès
taper_sur 'enfant.progres.ouvrir'
if ! centre_de 'progres' >/dev/null; then
  capturer "$lot-echec-progres"
  echo "« Mes progrès » n'ouvre pas l'écran de progression." >&2
  exit 1
fi

# LES TROIS CHIFFRES DOIVENT ÊTRE LÀ, et ils le doivent PARCE QU'une série
# vient d'être jouée : un écran « tu n'as encore rien fait » après une série
# répondue voudrait dire que `child_metrics` ne voit pas ce que
# `record_attempt` a écrit.
if centre_de 'progres.vide' >/dev/null 2>&1; then
  capturer "$lot-echec-progres-vide"
  echo "La progression annonce « rien fait » après une série jouée." >&2
  exit 1
fi
for chiffre in progres.repondues progres.bonnes progres.sansAide; do
  if ! faire_apparaitre "$chiffre"; then
    capturer "$lot-echec-$chiffre"
    echo "Le chiffre « $chiffre » n'est pas affiché." >&2
    exit 1
  fi
done
echo '  les trois chiffres viennent de la base.'

# LA BARRE PAR MATIÈRE : `by_subject` est rendu par la même fonction, et la
# matière est celle de la série jouée.
code_de_matiere="${matiere##*.}"
if faire_apparaitre "progres.matiere.$code_de_matiere"; then
  echo "  la matière « $code_de_matiere » a sa barre d'avancement."
else
  echo "  pas de barre pour « $code_de_matiere » (la série n'a peut-être rien compté)."
fi

# « À REVOIR » N'EST PAS GARANTI : il n'apparaît que si une question a résisté.
# La recette le DIT au lieu d'exiger un échec de l'enfant.
if vidage | grep -q 'resource-id="progres\.aRevoir'; then
  echo '  « À revoir » nomme au moins une question qui a résisté.'
else
  echo '  rien à revoir (toutes les questions ont été trouvées du premier coup).'
fi

capturer_du_lot a5 'progres'
# A6 : la barre d'avancement n'est plus corail.
capturer_du_lot a6 'progres'

# ------------------------------------------------------------- les badges
#
# LA GALERIE MONTRE LES GAGNÉS ET LES AUTRES. Le compte est dit en mots, et
# c'est lui qu'on vérifie : « 1 badge gagné sur 5 » prouve que le catalogue ET
# `student_badges` ont été lus, là où une liste vide ne prouverait rien.
if ! faire_apparaitre 'enfant.badges.ouvrir'; then
  capturer "$lot-echec-lien-badges"
  echo "La progression ne mène pas à la galerie des badges." >&2
  exit 1
fi
taper_sur 'enfant.badges.ouvrir'
if ! centre_de 'badges' >/dev/null; then
  capturer "$lot-echec-badges"
  echo "La galerie des badges ne s'ouvre pas." >&2
  exit 1
fi
if centre_de 'badges.vide' >/dev/null 2>&1; then
  echo '  aucun badge publié en Recette : la galerie le dit.'
else
  if ! centre_de 'badges.compte' >/dev/null 2>&1; then
    capturer "$lot-echec-badges-compte"
    echo "La galerie n'affiche pas le compte des badges." >&2
    exit 1
  fi
  cartes=$(vidage | grep -c 'resource-id="badges\.badge\.' || true)
  echo "  galerie ouverte, $cartes badge(s) du catalogue affiché(s)."
fi
capturer_du_lot a5 'badges'

# LE RETOUR DEPUIS LA GALERIE RAMÈNE AUX PROGRÈS, pas à l'accueil : on y vient
# depuis la progression, et le retour refait le chemin à l'envers (ADR 0072).
adb shell input keyevent 4 >/dev/null
sleep 2
if ! centre_de 'progres' >/dev/null; then
  capturer "$lot-echec-retour-badges"
  echo "Le retour depuis la galerie n'a pas ramené à la progression." >&2
  exit 1
fi
echo '  le retour depuis la galerie ramène aux progrès.'

adb shell input keyevent 4 >/dev/null
sleep 2
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-retour-progres"
  echo "Le retour depuis la progression n'a pas ramené à l'accueil." >&2
  exit 1
fi

# ------------------------------------------------------------- l'avatar
taper_sur 'enfant.avatar.ouvrir'
if ! centre_de 'avatar' >/dev/null; then
  capturer "$lot-echec-avatar"
  echo "L'éditeur d'avatar ne s'ouvre pas." >&2
  exit 1
fi
if ! centre_de 'avatar.apercu' >/dev/null 2>&1; then
  capturer "$lot-echec-apercu"
  echo "L'éditeur n'affiche pas l'aperçu de l'avatar." >&2
  exit 1
fi
echo '  éditeur ouvert, aperçu affiché.'
capturer_du_lot a5 'avatar'

# UNE PIÈCE VERROUILLÉE RESTE VISIBLE. Le catalogue de Recette en contient
# (les tresses s'ouvrent avec « premier-exercice », la cape avec « trois
# jours ») : si l'enfant ne les a pas gagnées, elles doivent être LÀ et
# désactivées, avec le nom du badge. Les cacher ferait disparaître l'objectif.
if vidage | grep -q 'resource-id="avatar\.piece\.[^"]*".*enabled="false"'; then
  echo '  au moins une pièce verrouillée est visible et désactivée.'
else
  echo '  aucune pièce verrouillée à ce stade (toutes gagnées, ou catalogue libre).'
fi

# CHOISIR UNE PIÈCE, ENREGISTRER, ET RELIRE CE QUE LA BASE A GARDÉ.
#
# Le choix porte sur une pièce LIBRE lue à l'écran, pas sur une clé écrite
# dans ce script : le catalogue est une donnée, et une recette qui nomme une
# pièce en dur ment le jour où Aïda la retire.
piece_libre=$(
  vidage \
    | grep 'resource-id="avatar\.piece\.[^"]*".*enabled="true"' \
    | grep -v 'avatar\.piece\.[a-z]*\.aucune"' \
    | sed -n 's/.*resource-id="\(avatar\.piece\.[^"]*\)".*/\1/p' \
    | head -1
)
if [ -z "${piece_libre:-}" ]; then
  capturer "$lot-echec-aucune-piece"
  echo "Aucune pièce d'avatar disponible : le catalogue de Recette est vide." >&2
  exit 1
fi
taper_sur "$piece_libre"
echo "  pièce choisie : ${piece_libre#avatar.piece.}"
taper_sur 'avatar.enregistrer'
sleep 2
if ! centre_de 'enfant.succes' >/dev/null 2>&1; then
  capturer "$lot-echec-enregistrement-avatar"
  echo "L'enregistrement de l'avatar n'a pas été confirmé." >&2
  exit 1
fi
echo '  avatar enregistré, et relu depuis la base.'
capturer_du_lot a5 'avatar-enregistre'

# LA RECRÉATION D'ACTIVITÉ PENDANT L'ÉDITION. Le thème sombre recrée
# l'activité : l'éditeur doit rester ouvert — un enfant renvoyé à l'accueil
# parce qu'il a changé de thème perdrait ses essais — et l'aperçu doit encore
# être là.
nuit yes
sleep 2
# ON VÉRIFIE CE QUI NE DÉFILE PAS : le bouton d'enregistrement vit dans la
# zone d'action, fixe en bas de l'écran. Le cadre et l'aperçu, eux, sont en
# haut d'une liste que la recette vient de parcourir — les chercher là où ils
# ne sont plus a fait crier trois fois à un défaut qui n'existait pas
# (2026-12-09).
if ! centre_de 'avatar.enregistrer' >/dev/null; then
  capturer "$lot-echec-avatar-recreation"
  nuit no
  echo "L'éditeur d'avatar n'a pas survécu à la recréation d'activité." >&2
  exit 1
fi
capturer "$lot-avatar-recreation-sombre"
nuit no
sleep 2
echo '  l'"'"'éditeur survit à la recréation d'"'"'activité.'

# RETOUR À L'ACCUEIL : l'avatar y est redessiné avec ce que la base a gardé.
adb shell input keyevent 4 >/dev/null
sleep 3
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-retour-avatar"
  echo "Le retour depuis l'éditeur n'a pas ramené à l'accueil." >&2
  exit 1
fi
capturer_du_lot a5 'accueil-apres-avatar'


# LE RETOUR ARRIÈRE NE FAIT PAS SORTIR DU MODE ENFANT (ADR 0072, règle 2).
#
# À la racine, il met l'application en arrière-plan, comme le bouton d'accueil.
# On la ramène ensuite : l'enfant doit retrouver SON écran, et surtout pas
# « Qui joue ? » ni l'espace parent.
echo 'Retour arrière système…'
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-retour-accueil"
  echo "Fermer le choix n'a pas ramené à l'accueil de l'élève." >&2
  exit 1
fi
adb shell input keyevent 4 >/dev/null
sleep 2
if centre_de 'parent.quiJoue' >/dev/null 2>&1 || centre_de 'parent.espace' >/dev/null 2>&1; then
  capturer "$lot-echec-retour-sort"
  echo "Le retour arrière a fait SORTIR du mode enfant." >&2
  exit 1
fi
adb shell am start -n "$paquet/fr.overlearn.app.MainActivity" >/dev/null
sleep 3
if ! centre_de 'enfant.accueil' >/dev/null; then
  capturer "$lot-echec-retour-revient"
  echo "Après le retour arrière, l'application n'est pas revenue en mode enfant." >&2
  exit 1
fi
echo '  le retour met en arrière-plan, et ne sort pas du mode enfant.'

echo 'Sortie du mode enfant…'
taper_sur 'enfant.sortir'
if ! centre_de 'parent.verrou.champ' >/dev/null; then
  capturer "$lot-echec-porte-de-sortie"
  echo "La sortie du mode enfant ne passe pas par le code parental." >&2
  exit 1
fi
capturer_du_lot a3a 'sortie-code'
taper_sur 'parent.verrou.champ'
shell_discret "input text $code_parental"
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.verrou.envoyer'

# LE BON CODE RAMÈNE À « QUI JOUE ? », PAS À L'ESPACE PARENT. C'est la
# différence qui compte : l'enfant qui a vu le code se taper arriverait sinon
# sur les réglages du compte et sur sa suppression.
if centre_de 'parent.espace' >/dev/null 2>&1; then
  capturer "$lot-echec-sortie-espace-parent"
  echo "Sortir du mode enfant a ouvert l'ESPACE PARENT au lieu de « Qui joue ? »." >&2
  exit 1
fi
if ! centre_de 'parent.quiJoue' >/dev/null; then
  capturer "$lot-echec-sortie"
  echo "Sortir du mode enfant n'a pas ramené à « Qui joue ? »." >&2
  exit 1
fi
capturer_du_lot a3a 'retour-qui-joue'
echo '  sorti par le code, et revenu à « Qui joue ? ».'

# ---------------------------------------------------------------------------
# A2 — L'ESPACE PARENT (la suite du parcours)
# ---------------------------------------------------------------------------
echo 'Verrou parental…'
taper_sur 'parent.espace.ouvrir'
if ! centre_de 'parent.verrou' >/dev/null; then
  capturer "$lot-echec-verrou"
  echo "L'espace parent n'est pas passé par le verrou." >&2
  exit 1
fi
capturer_du_lot a2 'verrou'

# UN CODE FAUX D'ABORD, ET C'EST VOULU : c'est le seul moment où l'on voit que
# la base compte les essais au lieu de lever. Un client qui ne lirait que
# « l'appel a-t-il levé ? » ouvrirait l'espace parent sur ce code-ci.
taper_sur 'parent.verrou.champ'
shell_discret "input text $code_faux"
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.verrou.envoyer'
if ! centre_de 'parent.erreur' >/dev/null; then
  capturer "$lot-echec-code-faux"
  echo "Un code faux n'a affiché aucun refus : le statut a été ignoré." >&2
  exit 1
fi
capturer "$lot-verrou-refus"
echo '  un code faux est refusé, et le refus est lisible.'

# Puis le bon.
adb shell input keyevent 67 67 67 67 >/dev/null  # efface les quatre chiffres
taper_sur 'parent.verrou.champ'
shell_discret "input text $code_parental"
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.verrou.envoyer'

if ! centre_de 'parent.espace' >/dev/null; then
  capturer "$lot-echec-espace"
  echo "Le bon code n'a pas ouvert l'espace parent." >&2
  exit 1
fi
echo '  espace parent ouvert.'

echo 'Espace parent…'
capturer_du_lot a2 'espace-parent'

if [ "$lot" = parite ]; then
  capturer_les_deux 'espace-parent'
  bouton_des_progres="$(vidage |
    sed -n 's/.*resource-id="\(parent\.progres\.ouvrir\.[^"]*\)".*/\1/p' | head -1)"
  parite_ecran "${bouton_des_progres:-parent.progres.ouvrir}" 'parent.progres' 'progression-enfant'
  parite_retour
  parite_ecran 'parent.messages.ouvrir' 'parent.messages' 'messages'
  parite_retour
fi

# C1 : les vides nommés (A11), provoqués par un second profil sans contenu.
if [ "$lot" = c1 ]; then
  c1_les_vides_nommes || exit 1
fi

# ---------------------------------------------------------------------------
# M — L'AVATAR SUR LES CARTES, PROUVÉ PAR LES PIXELS
# ---------------------------------------------------------------------------
#
# CE BLOC NE TOURNE QUE POUR SON LOT, et c'est volontaire : il CRÉE un second
# profil enfant, donc il change ce que les écrans suivants montrent. Les autres
# lots voient un parcours inchangé, au profil près.
#
# POURQUOI DEUX ENFANTS. À ce point du parcours, le seul enfant a composé son
# avatar (le lot A5 l'a fait passer par l'éditeur). Il faut donc un second
# profil, qui n'est passé par aucun éditeur, pour qu'une MÊME image porte une
# carte avec avatar et une carte sans. Les deux états côte à côte sont la seule
# preuve qui montre à la fois que l'avatar se dessine et que le repli reste
# soigné.
#
# L'ORDRE EST CELUI DE LA BASE : `children_for_device()` trie par `created_at`,
# donc le premier profil — celui qui a l'avatar — est la première carte.
if [ "$lot" = m ]; then
  echo 'M — un second profil, sans avatar…'
  if ! taper_sur 'parent.enfants.ajouter' 2>/dev/null; then
    capturer "$lot-echec-ajouter-absent"
    echo "Le bouton « Ajouter » est absent : le compte est peut-être déjà au maximum." >&2
    echo "Le lot M a besoin de DEUX profils pour montrer les deux états sur une image." >&2
    exit 1
  fi
  if ! centre_de 'parent.enfant.formulaire' >/dev/null; then
    capturer "$lot-echec-second-formulaire"
    echo "« Ajouter » n'ouvre pas le formulaire d'un profil." >&2
    exit 1
  fi
  taper_sur 'parent.enfant.prenom'
  shell_discret 'input text Noé'
  adb shell input keyevent 111 >/dev/null
  sleep 1
  fermer_le_clavier
  # N'IMPORTE QUEL NIVEAU CONVIENT ICI, et c'est la différence avec le premier
  # profil : celui-là devait avoir du contenu publié pour que le lecteur
  # d'exercice soit ouvert. Ce second profil n'existe que pour montrer le
  # repli d'une carte sans avatar — il ne joue à rien.
  niveau_du_second="$(premier_niveau)"
  if [ -z "$niveau_du_second" ]; then
    capturer "$lot-echec-niveaux-second"
    echo "Aucun niveau scolaire n'est affiché dans le formulaire du second profil." >&2
    exit 1
  fi
  taper_sur "$niveau_du_second"
  taper_sur 'parent.enfant.envoyer'
  sleep 2
  if ! centre_de 'parent.espace' >/dev/null; then
    capturer "$lot-echec-second-enfant"
    echo "La création du second profil n'a pas ramené à l'espace parent." >&2
    exit 1
  fi
  echo '  second profil créé : il n'"'"'a composé aucun avatar.'

  # LES DEUX CARTES DOIVENT ÊTRE LÀ, ET LEURS DEUX AVATARS AVEC.
  #
  # On EXIGE ce qu'on prétend montrer : une capture d'un écran à une seule
  # carte, ou d'un écran encore en chargement, échoue ici au lieu de passer
  # pour une preuve.
  cartes="$(vidage |
    sed -n 's/.*resource-id="\(parent\.carte\.[0-9a-f-]\{36\}\)".*/\1/p' | head -2)"
  if [ "$(printf '%s\n' "$cartes" | grep -c .)" -lt 2 ]; then
    capturer "$lot-echec-une-seule-carte"
    echo "L'espace parent ne montre pas deux cartes d'enfant." >&2
    exit 1
  fi
  carte_avec="$(printf '%s\n' "$cartes" | sed -n 1p)"
  carte_sans="$(printf '%s\n' "$cartes" | sed -n 2p)"
  echo "  cartes mesurées : $carte_avec (avec avatar) et $carte_sans (sans)"
  capturer_les_deux 'espace-parent-deux-enfants'
  prouver_l_avatar "$lot-espace-parent-deux-enfants" "$carte_avec" "$carte_sans"

  # « QUI JOUE ? », LE MÊME COUPLE SUR L'AUTRE ÉCRAN. Deux formes différentes
  # pour la même carte seraient deux dessinateurs à tenir.
  adb shell input keyevent 4 >/dev/null
  sleep 2
  if ! centre_de 'parent.quiJoue' >/dev/null; then
    capturer "$lot-echec-retour-qui-joue"
    echo "Le retour depuis l'espace parent ne ramène pas à « Qui joue ? »." >&2
    exit 1
  fi
  enfants_affiches="$(vidage |
    sed -n 's/.*resource-id="\(parent\.enfant\.[0-9a-f-]\{36\}\)".*/\1/p' | head -2)"
  if [ "$(printf '%s\n' "$enfants_affiches" | grep -c .)" -lt 2 ]; then
    capturer "$lot-echec-qui-joue-un-seul"
    echo "« Qui joue ? » ne montre pas les deux profils." >&2
    exit 1
  fi
  capturer_les_deux 'qui-joue-deux-enfants'
  prouver_l_avatar "$lot-qui-joue-deux-enfants" \
    "$(printf '%s\n' "$enfants_affiches" | sed -n 1p)" \
    "$(printf '%s\n' "$enfants_affiches" | sed -n 2p)"

  # On remet le parcours là où il était : la suite ouvre les réglages depuis
  # l'espace parent.
  ouvrir_l_espace_parent
fi

echo 'Réglages…'
taper_sur 'parent.reglages.ouvrir'
if ! centre_de 'parent.reglages' >/dev/null; then
  capturer "$lot-echec-reglages"
  echo "Les réglages ne s'ouvrent pas." >&2
  exit 1
fi
capturer_du_lot a2 'reglages'
parite_ecran 'parent.motDePasse.ouvrir' 'parent.motDePasse' 'changer-mot-de-passe'
parite_retour

# LES LICENCES DES POLICES, DANS L'APPLICATION (lot A4).
#
# L'OFL demande que son texte accompagne la fonte « in each copy » : l'APK est
# une copie. Un fichier dans le dépôt ne suffit donc pas, et c'est pour cela
# que l'écran existe. La recette vérifie qu'il s'ouvre et qu'il affiche
# vraiment un texte — un écran de licences vide serait pire qu'absent, il
# laisserait croire que la mention est là.
echo 'Licences des polices…'
taper_sur 'parent.licences.ouvrir'
if ! centre_de 'parent.licences' >/dev/null; then
  capturer "$lot-echec-licences"
  echo "L'écran des licences ne s'ouvre pas depuis les réglages." >&2
  exit 1
fi
if ! centre_de 'parent.licence.fraunces' >/dev/null; then
  capturer "$lot-echec-licence-vide"
  echo "L'écran des licences n'affiche aucun texte de licence." >&2
  exit 1
fi
capturer_du_lot a4 'licences'
# LES QUATRE, ET PAS SEULEMENT LA PREMIÈRE : une licence fait quatre pages, donc
# les suivantes sont hors de l'écran. On descend jusqu'à chacune — c'est
# exactement le geste qu'un parent ferait pour les lire.
for famille in lexend atkinsonhyperlegible opendyslexic; do
  # Quarante gestes : chaque licence fait quatre pages, et la recette
  # s'arrêtait à la troisième faute d'être descendue assez bas.
  if ! faire_apparaitre "parent.licence.$famille" 40; then
    capturer "$lot-echec-licence-$famille"
    echo "L'écran des licences n'affiche pas le texte de « $famille »." >&2
    exit 1
  fi
done
capturer "$lot-licences-opendyslexic"
echo '  les quatre licences sont affichées dans l'"'"'application.'
adb shell input keyevent 4 >/dev/null
sleep 2
if ! centre_de 'parent.reglages' >/dev/null; then
  capturer "$lot-echec-retour-licences"
  echo "Le retour depuis les licences ne ramène pas aux réglages." >&2
  exit 1
fi

# RECONNEXION AVANT LA SUPPRESSION — exigée par le SERVEUR, pas par le script.
#
# `delete_account` refuse une session trop vieille : « Par sécurité,
# reconnectez-vous pour faire cette action. » C'est la bonne règle — supprimer
# un compte sur un téléphone laissé déverrouillé ne doit pas tenir à une
# session ouverte le matin. Le parcours met maintenant un quart d'heure (le
# mode enfant s'est ajouté au milieu) et franchit donc cette limite : la
# recette fait ce que le message dit, au lieu de la contourner. Vu le
# 2026-12-09, sur la première exécution d'A3a de bout en bout.
#
# `pm clear` vide le coffre : la session suivante est neuve, et l'aiguillage
# repart de `account_state()` — un compte qui a consenti et qui a un enfant
# arrive sur « Qui joue ? », ce que l'on vérifie au passage.
echo 'Reconnexion (le serveur exige une session fraîche pour supprimer)…'
adb shell pm clear "$paquet" >/dev/null
adb shell am start -n "$paquet/fr.overlearn.app.MainActivity" >/dev/null
sleep 3
se_connecter
if ! centre_de 'parent.quiJoue' >/dev/null; then
  capturer "$lot-echec-reconnexion"
  echo "La reconnexion n'a pas ramené sur « Qui joue ? »." >&2
  exit 1
fi
echo '  reconnecté, et renvoyé sur « Qui joue ? » : le consentement reste acquis.'
if ! ouvrir_l_espace_parent; then
  capturer "$lot-echec-espace-apres-reconnexion"
  echo "L'espace parent ne s'ouvre pas après la reconnexion." >&2
  exit 1
fi
taper_sur 'parent.reglages.ouvrir'
if ! centre_de 'parent.reglages' >/dev/null; then
  capturer "$lot-echec-reglages-apres-reconnexion"
  echo "Les réglages ne s'ouvrent pas après la reconnexion." >&2
  exit 1
fi

# C1 : les deux derniers vides, qui demandent un compte sans aucun enfant.
if [ "$lot" = c1 ]; then
  c1_les_vides_sans_enfant || exit 1
fi

echo 'Suppression du compte…'
mot_attendu="$(mot_de_suppression)"
if [ -z "$mot_attendu" ]; then
  echo "Le mot de confirmation n'a pas pu être lu dans ui_strings." >&2
  exit 1
fi
taper_sur 'parent.suppression.ouvrir'
if ! centre_de 'parent.suppression' >/dev/null; then
  capturer "$lot-echec-suppression-ecran"
  echo "L'écran de suppression ne s'ouvre pas." >&2
  exit 1
fi
capturer_du_lot a2 'suppression'

# D2 : UN MOT MAL RECOPIÉ NE DOIT PAS OUVRIR LA BOÎTE. On le vérifie ici, sur
# l'appareil, parce que c'est le défaut qu'iOS a payé en recette.
taper_sur 'parent.suppression.compris'
taper_sur 'parent.suppression.mot'
shell_discret 'input text pasLeBonMot'
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.suppression.envoyer'
if centre_de 'parent.suppression.confirmer' >/dev/null 2>&1; then
  capturer "$lot-echec-garde-d2"
  echo "La boîte de confirmation s'est ouverte sur un mot faux (défaut D2)." >&2
  exit 1
fi
capturer "$lot-suppression-refus"
echo '  un mot mal recopié est refusé AVANT la boîte.'

# Puis pour de vrai.
taper_sur 'parent.suppression.mot'
adb shell input keyevent 123 >/dev/null  # fin de ligne
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  adb shell input keyevent 67 >/dev/null
done
shell_discret "input text $mot_attendu"
taper_sur 'parent.suppression.code'
shell_discret "input text $code_parental"
adb shell input keyevent 111 >/dev/null
sleep 1
taper_sur 'parent.suppression.envoyer'
if ! taper_sur 'parent.suppression.confirmer'; then
  capturer "$lot-echec-boite"
  echo "La boîte de confirmation ne s'est pas ouverte alors que tout était en règle." >&2
  exit 1
fi

# Le compte n'existe plus : la session non plus, donc l'application revient à
# l'écran de connexion. C'est la preuve que la suppression a été faite par le
# SERVEUR et que l'application a suivi — iOS restait dans l'espace parent d'un
# compte effacé.
if ! centre_de 'connexion.titre' >/dev/null; then
  capturer "$lot-echec-retour-connexion"
  echo "Après la suppression, l'application n'est pas revenue à la connexion." >&2
  exit 1
fi
capturer "$lot-apres-suppression"
echo '  compte supprimé depuis l'"'"'application, retour à la connexion.'

# LA CASCADE, VÉRIFIÉE CÔTÉ SERVEUR ET NON SUR PAROLE. Le compte doit avoir
# disparu : l'appel d'administration doit répondre « introuvable ».
reponse_verification="$(appel_admin GET "/admin/users/$identifiant" || true)"
if ! printf '%s' "$reponse_verification" | grep -q 'user_not_found\|User not found'; then
  echo "Le compte existe encore après la suppression : la cascade n'a pas eu lieu." >&2
  echo "$reponse_verification" >&2
  exit 1
fi
echo '  le serveur ne connaît plus ce compte : cascade confirmée.'

adb shell am force-stop "$paquet" >/dev/null 2>&1 || true

comparer_les_empreintes || exit 1

if [ "$parite_echecs" -gt 0 ]; then
  echo "PARITÉ : $parite_echecs écran(s) ne se sont pas ouverts." >&2
  exit 1
fi

echo ''
if [ "${serie_vue:-non}" != "oui" ]; then
  echo "À NOTER : aucun contenu publié au niveau de cet enfant en Recette."
  echo "Le lecteur d'exercice n'a donc PAS été exercé sur l'appareil."
fi
echo 'Recette terminée.'
