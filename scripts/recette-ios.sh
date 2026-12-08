#!/usr/bin/env bash
#
# UNE RECETTE iOS, ET PLUS UNE FRAPPE.
#
# Chemin A de `docs/ios/recette-compte-ephemere.md`, tranché par Ibrahima le
# 2026-12-08 : « Ibrahima types nothing anymore ». Le script crée un compte
# éphémère dans la Recette, l'amène à l'état « prêt à recetter » (consentement
# enregistré, code parental posé), lance l'application DÉJÀ CONNECTÉE sur un
# simulateur, puis EFFACE le compte — y compris si la recette échoue, et y
# compris sur Ctrl-C.
#
# Bâti sur le job `fumee` de `.github/workflows/deploy.yml` (ADR 0065), dont les
# formes ont été chèrement acquises et sont reprises telles quelles :
#
#   - UNE CLÉ SE RECONNAÎT À SON PRÉFIXE, jamais à son nom. Un nom est écrit par
#     un humain : une clé publiable nommée « secret » passerait un filtre sur le
#     nom, et c'est la clé secrète qu'on croirait tenir.
#   - `if ! x="$(…)"` PARTOUT. Sous `set -Eeuo pipefail`, un `curl` qui échoue
#     dans une substitution de commande tue l'étape AVANT la ligne qui explique
#     pourquoi. Le message d'erreur n'arrive jamais, et on cherche la panne
#     ailleurs.
#   - L'ADRESSE EST FIXÉE, ET LE NETTOYAGE ARMÉ, AVANT LA CRÉATION. Si la
#     création réussit côté serveur et échoue côté client — 502 après
#     l'écriture, corps sans identifiant —, le compte existe et nous n'avons pas
#     son identifiant. Le nettoyage retombe alors sur l'adresse. Sans cela, un
#     compte parent vivant resterait dans la Recette sans que rien ne le balaye.
#   - RIEN DE SENSIBLE DANS `argv`, qui est lisible par `ps` pour tout le monde.
#     Le mot de passe arrive à `jq` par un TUBE (`-Rs`), jamais par `--arg`.
#   - LE NETTOYAGE QUI ÉCHOUE NOMME LE COMPTE SURVIVANT. Un nettoyage muet
#     laisse un compte dont personne ne connaît le mot de passe, et personne ne
#     sait qu'il est là.
#
# CE QUI DIFFÈRE DU JOB `fumee`, ET POURQUOI
#
#   - Le jeton Management vient du TROUSSEAU macOS, et non d'un secret GitHub :
#     cette machine est celle d'Ibrahima, il l'y dépose une fois, à son clavier.
#     Le script ne le demande jamais à l'écran, ne l'affiche jamais, ne l'écrit
#     nulle part.
#   - Le runner de la CI est une machine jetable d'un seul locataire : y passer
#     un jeton sur la ligne de commande est acceptable. ICI, NON. Le jeton et
#     les clés voyagent donc dans des en-têtes lus sur l'ENTRÉE STANDARD
#     (`curl -H @-`), hors d'`argv`.
#   - GitHub masque une valeur sur demande (`::add-mask::`). Rien n'offre cela
#     dans un terminal : la seule parade est de N'AFFICHER AUCUNE valeur, ce que
#     le script tient ligne à ligne. Le mot de passe et le code sont tirés au
#     hasard, employés, et perdus avec le processus.
#
# AUCUNE ÉCRITURE DANS LA RECETTE HORS DE SON PROPRE COMPTE. Pas de `db push`,
# pas d'éditeur SQL, pas de migration : les appels de ce script portent tous sur
# le compte éphémère qu'il vient de créer (ADR 0064).
#
# Usage :  scripts/recette-ios.sh [udid-ou-nom-de-simulateur]
#          sans argument : le simulateur déjà démarré, sinon un jetable créé
#          pour l'occasion et supprimé à la fin.
set -Eeuo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
paquet='fr.overlearn.famille'
derive="${OL_DERIVED_DATA:-$(mktemp -d)}"
journal="${OL_JOURNAL:-$(mktemp -t recette-ios)}"

# ---------------------------------------------------------------------------
# LE JETON MANAGEMENT, DANS LE TROUSSEAU
#
# `-w` rend la seule valeur, sans les attributs. Elle est capturée dans une
# variable et ne passe par aucun fichier, aucun argument, aucun affichage.
# ---------------------------------------------------------------------------
service_du_jeton='overlearn-supabase-token'
if ! jeton_management="$(security find-generic-password -w -s "$service_du_jeton" 2>/dev/null)"; then
  cat >&2 <<AIDE
Le jeton Management n'est pas dans le trousseau (service « $service_du_jeton »).

À déposer UNE FOIS, par Ibrahima, à son clavier — le script ne le demande
jamais et ne l'écrit nulle part. Créer le jeton sur
https://supabase.com/dashboard/account/tokens (visible une seule fois), puis :

  security add-generic-password -a "\$USER" -s $service_du_jeton -w

La commande demande la valeur sans l'afficher ; coller le jeton, puis Entrée.
AIDE
  exit 1
fi
if [ -z "$jeton_management" ]; then
  echo "Le trousseau porte « $service_du_jeton », mais sa valeur est VIDE. À redéposer." >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# LE PROJET : CELUI QUE L'APPLICATION APPELLE, et pas un autre
#
# L'hôte est lu dans la configuration de l'application elle-même
# (`Overlearn.xcconfig`, écrasé par `Local.xcconfig` qui n'est pas versionné).
# C'est volontaire, et c'est ce qui rend le troisième clou de
# `RecetteAutoSignIn` vérifiable : le compte est créé sur le projet que
# l'application va appeler, donc un désaccord entre les deux ne peut venir que
# d'une variable posée à la main.
#
# Conséquence, écrite franchement : ce script suit l'application. Si
# l'application est configurée pour un autre projet, c'est là que le compte sera
# créé. Ce que ce dépôt ne sait pas faire aujourd'hui, c'est RECONNAÎTRE la
# Recette — il ne nomme aucun projet Supabase.
# ---------------------------------------------------------------------------
lire_hote() {
  local fichier valeur
  valeur=''
  for fichier in "$racine/apps/ios/Config/Overlearn.xcconfig" \
    "$racine/apps/ios/Config/Local.xcconfig"; do
    [ -f "$fichier" ] || continue
    # La DERNIÈRE affectation gagne, comme dans un xcconfig : `Local.xcconfig`
    # est inclus par la fin d'`Overlearn.xcconfig` et écrase ses valeurs vides.
    local trouve
    trouve="$(sed -n 's/^[[:space:]]*OVERLEARN_SUPABASE_HOST[[:space:]]*=[[:space:]]*//p' \
      "$fichier" | tail -1 | tr -d '[:space:]')"
    if [ -n "$trouve" ]; then valeur="$trouve"; fi
  done
  printf '%s' "$valeur"
}

hote_court="$(lire_hote)"
if [ -z "$hote_court" ]; then
  echo "OVERLEARN_SUPABASE_HOST est vide : compléter apps/ios/Config/Local.xcconfig." >&2
  exit 1
fi
hote="https://$hote_court"
# L'identifiant du projet est le premier label de l'hôte Supabase.
projet="${hote_court%%.*}"
echo "Projet : $projet (l'hôte que l'application appelle)."

# ---------------------------------------------------------------------------
# LES EN-TÊTES HORS D'`argv`
#
# `curl -H @-` lit les en-têtes sur l'entrée standard. Un corps de requête
# occupe déjà cette entrée dans les appels POST : les en-têtes passent alors par
# un descripteur de fichier dédié, via la substitution de processus. Dans les
# deux cas, ni le jeton ni les clés n'apparaissent dans la ligne de commande.
# ---------------------------------------------------------------------------
appel_management() {
  local chemin="$1"
  shift
  curl -sS --fail-with-body \
    -H @<(printf 'Authorization: Bearer %s\n' "$jeton_management") \
    "$@" "https://api.supabase.com/v1/projects/$projet$chemin"
}

# ---------------------------------------------------------------------------
# LES DEUX CLÉS DU PROJET, RECONNUES À LEUR VALEUR
#
# Reprise littérale du job `fumee` : le préfixe `sb_secret_` / `sb_publishable_`
# pour la génération courante, et seulement à défaut le nom historique, qui
# n'était pas modifiable.
# ---------------------------------------------------------------------------
choisir_cle() {
  jq -r --arg genre "$1" '
    ([.[] | select(.api_key | startswith("sb_" + $genre + "_"))] | first)
    // ([.[] | select(.name == (if $genre == "secret" then "service_role" else "anon" end))] | first)
    | .api_key // empty'
}

if ! reponse="$(appel_management '/api-keys?reveal=true')"; then
  echo "L'API Management a refusé la lecture des clés du projet $projet : $reponse" >&2
  exit 1
fi
cle_secrete="$(printf '%s' "$reponse" | choisir_cle secret)"
cle_publiable="$(printf '%s' "$reponse" | choisir_cle publishable)"
unset reponse

if [ -z "$cle_secrete" ] || [ -z "$cle_publiable" ]; then
  echo "L'API Management n'a pas rendu les deux clés du projet $projet. Un manque est une erreur, jamais un saut." >&2
  exit 1
fi
if [ "$cle_secrete" = "$cle_publiable" ]; then
  echo "Les deux clés lues sont IDENTIQUES : le tri a échoué. Refus de continuer plutôt que d'agir avec la mauvaise." >&2
  exit 1
fi
echo "Clés du projet lues (aucune n'est affichée)."

# ---------------------------------------------------------------------------
# LE COMPTE ÉPHÉMÈRE
#
# Mot de passe en hexadécimal : aucun caractère à échapper, ni pour le shell ni
# pour JSON. Code de SIX chiffres, comme dans `fumee`.
#
# L'ADRESSE PORTE LA FORME QUE `RecetteAutoSignIn` EXIGE
# (`ios-recette+…@example.com`) : c'est le clou qui empêche ce chemin de
# connecter l'application au compte d'une vraie famille. La changer ici sans la
# changer là-bas fait échouer la connexion automatique, et c'est voulu.
# `example.com` est réservé par la RFC 2606 : il ne reçoit rien.
# ---------------------------------------------------------------------------
mot_de_passe="$(openssl rand -hex 24)"
code="$(printf '%06d' "$(( $(od -An -N4 -tu4 < /dev/urandom | tr -d ' ') % 1000000 ))")"
adresse="ios-recette+$(date -u +%Y%m%d%H%M%S)-$$@example.com"

identifiant=''
simulateur_jetable=''
simulateur=''

# ---------------------------------------------------------------------------
# LE NETTOYAGE, QUOI QU'IL ARRIVE — ARMÉ AVANT LA CRÉATION
#
# `EXIT INT TERM` : un Ctrl-C au milieu de la recette doit effacer le compte
# comme une sortie normale. `parents.id` référence `auth.users (id) on delete
# cascade`, donc effacer l'utilisateur efface le parent, ses enfants et tout ce
# qui pend dessous.
#
# DEUX CHEMINS, comme dans `fumee` : par identifiant s'il est connu, sinon par
# l'ADRESSE, qui est fixée ci-dessus, donc avant la création.
# ---------------------------------------------------------------------------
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
  trap - EXIT INT TERM

  if [ -n "$simulateur_jetable" ]; then
    xcrun simctl shutdown "$simulateur_jetable" >/dev/null 2>&1 || true
    xcrun simctl delete "$simulateur_jetable" >/dev/null 2>&1 || true
  fi

  echo ''
  echo 'Effacement du compte éphémère…'
  if [ -z "$identifiant" ]; then
    echo "  identifiant inconnu : recherche de « $adresse »…"
    local liste
    if ! liste="$(appel_admin GET /admin/users -G --data-urlencode "filter=$adresse")"; then
      laisse "la recherche par adresse a échoué ($liste)"
      exit 1
    fi
    # Le filtre de l'API d'administration cherche large : on compare l'adresse
    # EXACTEMENT avant d'effacer quoi que ce soit.
    identifiant="$(printf '%s' "$liste" |
      jq -r --arg a "$adresse" 'first(.users[]? | select(.email == $a) | .id) // empty')"
    if [ -z "$identifiant" ]; then
      echo "  aucun compte ne porte « $adresse » : la création n'avait rien laissé."
      exit "$etat"
    fi
    echo "  trouvé : $identifiant"
  fi

  local sortie
  if ! sortie="$(appel_admin DELETE "/admin/users/$identifiant")"; then
    laisse "la suppression a échoué ($sortie)"
    exit 1
  fi
  echo "  compte $identifiant effacé, en cascade."
  exit "$etat"
}
trap nettoyer EXIT INT TERM

echo "Compte éphémère : $adresse"

# --- Création, confirmée d'office : « example.com » ne reçoit rien.
corps="$(printf '%s' "$mot_de_passe" |
  jq -Rsc --arg a "$adresse" '{email: $a, password: ., email_confirm: true}')"
if ! utilisateur="$(printf '%s' "$corps" |
  appel_admin POST /admin/users -H 'Content-Type: application/json' --data @-)"; then
  echo "La création du compte éphémère a échoué : $utilisateur" >&2
  exit 1
fi
identifiant="$(printf '%s' "$utilisateur" | jq -r '.id // empty')"
if [ -z "$identifiant" ]; then
  echo "La création a répondu sans identifiant. Un compte a peut-être été créé : le nettoyage cherchera $adresse." >&2
  exit 1
fi
echo "  créé : $identifiant"

# --- Connexion, avec la clé PUBLIABLE : à partir d'ici le script n'a que les
#     droits d'un parent devant son téléphone.
corps="$(printf '%s' "$mot_de_passe" | jq -Rsc --arg a "$adresse" '{email: $a, password: .}')"
if ! reponse="$(printf '%s' "$corps" | curl -sS --fail-with-body -X POST \
  -H @<(printf 'apikey: %s\n' "$cle_publiable") \
  -H 'Content-Type: application/json' --data @- \
  "$hote/auth/v1/token?grant_type=password")"; then
  echo "La connexion du compte éphémère a échoué : $reponse" >&2
  exit 1
fi
jeton="$(printf '%s' "$reponse" | jq -r '.access_token // empty')"
if [ -z "$jeton" ]; then
  echo 'La connexion a réussi sans rendre de jeton.' >&2
  exit 1
fi

# Un appel de parent. Un échec dit POURQUOI : sans cela, un refus de la base
# (OL005, par exemple) se perdrait dans un code de sortie de curl.
parent() {
  local fonction="$1" sortie
  if ! sortie="$(curl -sS --fail-with-body -X POST \
    -H @<(printf 'apikey: %s\nAuthorization: Bearer %s\n' "$cle_publiable" "$jeton") \
    -H 'Content-Type: application/json' --data @- \
    "$hote/rest/v1/rpc/$fonction")"; then
    echo "$fonction a refusé : $sortie" >&2
    return 1
  fi
  printf '%s' "$sortie"
}

# --- Consentement, aux versions COURANTES : `record_consent` refuse toute autre
#     (OL005), donc on les LIT plutôt que de les écrire.
version() {
  printf '{"p_type":"%s"}' "$1" | parent current_legal_version |
    jq -r 'if . == null then "" else . end'
}
cgu="$(version terms)"
confidentialite="$(version privacy)"
if [ -z "$cgu" ] || [ -z "$confidentialite" ]; then
  echo 'Aucun texte juridique publié dans la Recette : le consentement ne peut pas être recueilli.' >&2
  exit 1
fi
jq -cn --arg t "$cgu" --arg p "$confidentialite" \
  '{p_terms_version: $t, p_privacy_version: $p}' | parent record_consent >/dev/null
echo "  consentement enregistré (CGU $cgu, confidentialité $confidentialite)."

# --- Code parental. `reset_parent_pin` et non `set_parent_pin` : il n'exige pas
#     d'ancien code tant que la connexion par mot de passe a moins de cinq
#     minutes, ce qui est le cas ici.
printf '%s' "$code" | jq -Rsc '{p_new_pin: .}' | parent reset_parent_pin >/dev/null
echo '  code parental posé.'

# ---------------------------------------------------------------------------
# LE SIMULATEUR
# ---------------------------------------------------------------------------
if [ $# -ge 1 ]; then
  simulateur="$1"
else
  simulateur="$(xcrun simctl list devices -j |
    jq -r 'first(.devices[][] | select(.state == "Booted") | .udid) // empty')"
  if [ -z "$simulateur" ]; then
    echo "Aucun simulateur démarré : création d'un appareil jetable…"
    runtime="$(xcrun simctl list runtimes -j |
      jq -r 'first(.runtimes[] | select(.isAvailable and (.name | contains("iOS"))) | .identifier)')"
    simulateur_jetable="$(xcrun simctl create 'OL recette' \
      com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro "$runtime")"
    simulateur="$simulateur_jetable"
  fi
fi
xcrun simctl bootstatus "$simulateur" -b >/dev/null 2>&1 || xcrun simctl boot "$simulateur" || true
open -a Simulator

# ---------------------------------------------------------------------------
# LA COMPILATION, SIGNÉE — SURTOUT PAS `CODE_SIGNING_ALLOWED=NO`
#
# Mesuré le 2026-12-08 (`docs/ios/i2-seconde-recette.md`, « Avant de
# commencer ») : sans signature, le trousseau est injoignable, chaque lecture
# rend `-34018` (`errSecMissingEntitlement`), la session n'est ni écrite ni
# relue, et l'application se croit déconnectée en permanence. Les défauts qu'on
# croirait voir seraient ceux de la compilation, pas du code.
#
# Sans drapeau, Xcode signe en « Sign to Run Locally », qui ne demande AUCUN
# Team ID — et `DEVELOPMENT_TEAM` est justement vide dans ce dépôt.
#
# Debug et non Release, pour deux raisons qui vont ensemble : le journal de
# diagnostic n'existe qu'en Debug, et la connexion automatique non plus.
# ---------------------------------------------------------------------------
echo 'Génération du projet Xcode…'
(cd "$racine/apps/ios" && xcodegen generate >/dev/null)

echo 'Compilation (signée « Sign to Run Locally »)…'
if ! (cd "$racine/apps/ios" && xcodebuild build \
  -project Overlearn.xcodeproj \
  -scheme Overlearn \
  -destination "id=$simulateur" \
  -configuration Debug \
  -derivedDataPath "$derive" \
  >"$journal" 2>&1); then
  grep -E 'error:|FAILED' "$journal" | tail -20 >&2
  echo "journal : $journal" >&2
  exit 1
fi

application="$(find "$derive/Build/Products" -maxdepth 2 -name 'Overlearn.app' -print -quit)"
if [ -z "$application" ]; then
  echo "La compilation a réussi sans produire d'Overlearn.app sous $derive." >&2
  exit 1
fi

echo 'Installation…'
xcrun simctl install "$simulateur" "$application"

# ---------------------------------------------------------------------------
# LE LANCEMENT, DÉJÀ CONNECTÉ
#
# `SIMCTL_CHILD_…` est le mécanisme que `scripts/ios-parite.sh` emploie déjà
# pour `TEST_RUNNER_OL_CAPTURE` : rien de nouveau à comprendre.
#
# EXPORTÉES, ET NON PASSÉES EN ARGUMENT. `env VAR=valeur xcrun …` mettrait le
# mot de passe dans `argv`, lisible par n'importe quel `ps` de la machine. Dans
# l'environnement il reste visible par `ps -E`, mais seulement pour le
# propriétaire du processus et root — et le compte vit dix minutes. C'est le
# compromis que le chemin A assume par écrit.
# ---------------------------------------------------------------------------
export SIMCTL_CHILD_OL_RECETTE_EMAIL="$adresse"
export SIMCTL_CHILD_OL_RECETTE_PASSWORD="$mot_de_passe"
export SIMCTL_CHILD_OL_RECETTE_HOST="$hote_court"

xcrun simctl terminate "$simulateur" "$paquet" >/dev/null 2>&1 || true
echo 'Lancement…'
xcrun simctl launch "$simulateur" "$paquet" >/dev/null

cat <<PRET

L'application est lancée et se connecte toute seule. Le code parental a été
posé, mais il n'est PAS AFFICHÉ : si un écran le demande, c'est un défaut à
noter — l'espace parent doit s'ouvrir sans le redemander après la connexion.

Le journal de la session, dans un autre terminal :

  xcrun simctl spawn $simulateur log stream \\
    --predicate 'subsystem == "fr.overlearn.diagnostic" AND category == "session"' \\
    --info --style compact

Quand la recette est finie : Entrée (ou Ctrl-C). Le compte sera effacé dans les
deux cas.
PRET

read -r _ || true
