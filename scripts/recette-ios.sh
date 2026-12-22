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
# LE JETON MANAGEMENT, S'IL EST DANS LE TROUSSEAU — ET IL N'EST PLUS EXIGÉ
#
# `-w` rend la seule valeur, sans les attributs. Elle est capturée dans une
# variable et ne passe par aucun fichier, aucun argument, aucun affichage.
#
# Son ABSENCE n'arrête plus rien : la CLI Supabase, si elle est connectée,
# détient déjà le jeton d'Ibrahima dans son propre trousseau, et `lire_les_cles`
# retombe dessus. Ibrahima n'a donc rien à déposer et rien à taper. L'ordre est
# volontaire : un élément de trousseau DÉDIÉ dit ce qu'il sert, là où la CLI
# porte le jeton de tout le reste.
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
# DEUX VALEURS, ET IL NE FAUT PAS LES CONFONDRE.
# `OVERLEARN_SUPABASE_HOST` dit où l'application VA ; il vit dans
# `Local.xcconfig`, hors du dépôt. `OVERLEARN_RECETTE_PROJECT_REF` dit où l'on a
# le DROIT d'aller ; elle est VERSIONNÉE, et ce n'est pas un secret —
# `docs/environnements.md` l'écrit en clair depuis le début.
#
# La première version de ce script déduisait l'attendu de l'effectif et
# comparait donc une valeur à elle-même. Elle ne gardait rien, et son
# commentaire affirmait pourtant que « ce dépôt ne nomme aucun projet
# Supabase ». C'était faux. Relevé par une relecture neuve le 2026-12-08.
#
# LE 2026-12-11 (lot P1), DEUX TROUS DE PLUS ONT ÉTÉ FERMÉS, et le contrôle a
# déménagé dans `scripts/lib/cible-de-recette.sh`, partagé par les trois
# marches : la référence attendue était lue à travers `Local.xcconfig`, qui
# pouvait donc la redéfinir hors de toute relecture, et l'hôte n'était comparé
# que sur son premier morceau — `<ref>.supabase.co.exemple-pirate.net` passait.
#
# CE QUE CE REFUS ÉVITE, concrètement : une configuration pointée sur la
# production, et un script qui y créerait un compte parent AVEC LA CLÉ SECRÈTE.
# Il tombe avant la moindre lecture de clé, donc avant tout appel.
# ---------------------------------------------------------------------------
lire_cle_xcconfig() {
  local clef="$1" fichier valeur trouve
  valeur=''
  for fichier in "$racine/apps/ios/Config/Overlearn.xcconfig" \
    "$racine/apps/ios/Config/Local.xcconfig"; do
    [ -f "$fichier" ] || continue
    # La DERNIÈRE affectation gagne, comme dans un xcconfig : `Local.xcconfig`
    # est inclus par la fin d'`Overlearn.xcconfig` et écrase ses valeurs vides.
    trouve="$(sed -n "s/^[[:space:]]*${clef}[[:space:]]*=[[:space:]]*//p" "$fichier" |
      tail -1 | tr -d '[:space:]')"
    if [ -n "$trouve" ]; then valeur="$trouve"; fi
  done
  printf '%s' "$valeur"
}

hote_court="$(lire_cle_xcconfig OVERLEARN_SUPABASE_HOST)"
if [ -z "$hote_court" ]; then
  echo "OVERLEARN_SUPABASE_HOST est vide : compléter apps/ios/Config/Local.xcconfig." >&2
  exit 1
fi

# Le garde-fou vit dans `scripts/lib/cible-de-recette.sh`, en UN exemplaire
# pour les trois marches de recette, et il est plus strict qu'avant le lot P1 :
# la référence attendue ne se lit QUE dans le fichier versionné, `Local.xcconfig`
# n'a plus le droit de la redéfinir, et l'hôte est comparé EN ENTIER. Il tombe
# avant la moindre lecture de clé, donc avant tout appel.
. "$racine/scripts/lib/cible-de-recette.sh"
if ! ol_exiger_hote_de_recette "$racine/apps/ios/Config" "$hote_court"; then
  exit 1
fi
attendu="$(ol_reference_de_recette "$racine/apps/ios/Config")"

# L'hôte employé ensuite est DÉDUIT de la référence versionnée, et non recopié
# depuis `Local.xcconfig`. Les deux valent la même chose, puisque le garde-fou
# vient de l'exiger — mais aucune forme bricolée ne peut plus atteindre `curl`.
hote="https://$attendu.supabase.co"

# ---------------------------------------------------------------------------
# LES DEUX CLÉS DU PROJET, RECONNUES À LEUR VALEUR ET À RIEN D'AUTRE
#
# PLUS DE REPLI SUR LE NOM. Le job `fumee` garde `service_role` / `anon` comme
# second choix pour la génération PRÉCÉDENTE de clés, qui sont des JWT sans
# préfixe. Ce script ne l'a pas : un nom est écrit par un humain, il peut
# mentir, et une clé publiable nommée « service_role » passerait pour la clé
# secrète. Pas de `sb_secret_` ou de `sb_publishable_` → sortie 1, et rien
# d'autre. (Mesuré le 2026-12-08 : ce projet porte bien les deux clés de la
# génération courante, donc ce refus ne coûte rien aujourd'hui.)
#
# DEUX SOURCES, DANS CET ORDRE, et Ibrahima n'a rien à déposer pour la seconde.
#   1. le jeton Management du trousseau, s'il y est : l'API Management ;
#   2. sinon la CLI Supabase, qui détient DÉJÀ son jeton dans son propre
#      trousseau — `supabase projects api-keys --reveal`. Sa sortie est
#      capturée dans une variable, jamais affichée, et `--remote` vise la
#      référence ATTENDUE pour ne pas dépendre du projet lié par hasard.
#
# Les deux rendent une forme différente : l'API un tableau, la CLI un objet qui
# porte `keys`. Le filtre accepte les deux plutôt que de parier sur l'une.
# ---------------------------------------------------------------------------
choisir_cle() {
  jq -r --arg genre "$1" '
    (if type == "object" then .keys else . end)
    | [.[] | select(.api_key | startswith("sb_" + $genre + "_"))] | first
    | .api_key // empty'
}

# ---------------------------------------------------------------------------
# N'EXTRAIRE QUE LE JSON, SANS PARIER SUR LE BRUIT AUTOUR
#
# MESURÉ le 2026-12-09 avec la CLI 3.0.0, qui n'est pas la dernière :
#
#   - sur la SORTIE STANDARD seule, `--output-format json` rend du JSON pur,
#     sur une ligne, valide pour `jq` ;
#   - l'avis de mise à jour (« A new version of Supabase CLI is available »,
#     deux lignes) part sur la SORTIE D'ERREUR ;
#   - `--log-level none` NE L'ÉTEINT PAS : fusionnées, les deux sorties font
#     trois lignes et `jq` meurt dessus. Ce drapeau n'est donc pas la ceinture
#     espérée, et il risquerait d'étouffer le message d'erreur qui sert au
#     diagnostic : il n'est pas employé.
#
# D'où deux corrections plutôt qu'une. 1) La sortie d'erreur ne tombe plus dans
# la variable qu'on analyse : elle va dans un journal, lu SEULEMENT si la
# commande échoue. 2) Le texte capturé passe quand même par ce filtre, parce
# qu'on ne parie ni sur le nombre de lignes de bruit, ni sur leur place : une
# version suivante de la CLI peut écrire ailleurs. Le filtre cherche le premier
# bloc qui soit du JSON valide, en partant de chaque ligne qui commence par
# « { » ou « [ » et en raccourcissant la fin jusqu'à ce que `jq` accepte. Ni
# `head -1` ni `tail -1` : les deux parient sur la place du bruit.
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# LES ÉPREUVES DE L'EXTRACTION, REJOUÉES À CHAQUE EXÉCUTION
#
# Même leçon que la barrière « connexion automatique de recette » : ce qui n'est
# pas rejoué se remet à mentir. Cinq formes, sur des clés FACTICES, dont une où
# la clé publiable s'appelle « service_role » — le tri par valeur doit tenir.
# Si une épreuve tombe, le script refuse de lire une vraie clé.
# ---------------------------------------------------------------------------
faux_publiable='sb_publishable_FAUSSE_VALEUR_D_EPREUVE'
faux_secret='sb_secret_FAUSSE_VALEUR_D_EPREUVE'
epreuves_en_defaut=0

une_epreuve_extraction() {
  local nom="$1" texte="$2" extrait publiable secret
  if ! extrait="$(extraire_json "$texte")"; then
    echo "Épreuve d'extraction « $nom » : aucun bloc JSON trouvé." >&2
    epreuves_en_defaut=$((epreuves_en_defaut + 1))
    return 0
  fi
  # `if ! x="$(…)"`, ici comme partout : `jq` sort 5 sur un texte illisible, et
  # sous `set -Eeuo pipefail` cela tuerait le script AVANT que l'épreuve puisse
  # dire laquelle est tombée.
  if ! publiable="$(printf '%s' "$extrait" | choisir_cle publishable)" ||
    ! secret="$(printf '%s' "$extrait" | choisir_cle secret)"; then
    echo "Épreuve d'extraction « $nom » : le bloc extrait n'est pas du JSON lisible." >&2
    epreuves_en_defaut=$((epreuves_en_defaut + 1))
    return 0
  fi
  if [ "$publiable" != "$faux_publiable" ] || [ "$secret" != "$faux_secret" ]; then
    echo "Épreuve d'extraction « $nom » : la paire factice attendue n'est pas ressortie." >&2
    epreuves_en_defaut=$((epreuves_en_defaut + 1))
  fi
}

epreuves_extraction() {
  local avis_1 avis_2 compact indente
  avis_1='A new version of Supabase CLI is available: v3.5.0 (currently installed v3.0.0)'
  avis_2='We recommend updating regularly for new features and bug fixes: https://exemple.invalid'
  compact="$(jq -cn --arg p "$faux_publiable" --arg s "$faux_secret" \
    '{keys: [{name: "service_role", api_key: $p}, {name: "anon", api_key: $s}]}')"
  indente="$(printf '%s' "$compact" | jq .)"

  une_epreuve_extraction 'JSON seul' "$compact"
  une_epreuve_extraction 'JSON puis avis' "$compact"$'\n'"$avis_1"$'\n'"$avis_2"
  une_epreuve_extraction 'avis puis JSON' "$avis_1"$'\n'"$avis_2"$'\n'"$compact"
  une_epreuve_extraction 'avis des deux côtés' "$avis_1"$'\n'"$compact"$'\n'"$avis_2"
  une_epreuve_extraction 'JSON indenté entre deux avis' "$avis_1"$'\n'"$indente"$'\n'"$avis_2"

  if [ "$epreuves_en_defaut" -ne 0 ]; then
    echo "$epreuves_en_defaut épreuve(s) d'extraction en défaut : le filtre ne sait plus" >&2
    echo "prouver qu'il marche. Refus de lire une vraie clé avec lui." >&2
    return 1
  fi
  echo "Lecture des clés : 5 épreuves d'extraction rejouées, toutes passées."
}

lire_les_cles() {
  local brut='' reponse='' journal_cli=''
  if [ -n "$jeton_management" ]; then
    if ! brut="$(curl -sS --fail-with-body \
      -H @<(printf 'Authorization: Bearer %s\n' "$jeton_management") \
      "https://api.supabase.com/v1/projects/$attendu/api-keys?reveal=true")"; then
      echo "L'API Management a refusé la lecture des clés de $attendu : $brut" >&2
      return 1
    fi
  else
    journal_cli="$(mktemp "${TMPDIR:-/tmp}/recette-cli-journal.XXXXXX")"
    if ! brut="$(supabase projects api-keys --reveal --remote="$attendu" \
      --output-format json 2>"$journal_cli")"; then
      cat >&2 <<AIDE
Ni jeton dans le trousseau, ni CLI Supabase utilisable.

La CLI a répondu : $(cat "$journal_cli")

DEUX FAÇONS D'EN SORTIR, au choix :

  1. connecter la CLI, ce qui sert aussi à tout le reste :

       supabase login

  2. ou déposer un jeton Management dans le trousseau, UNE FOIS. Le script ne
     le demande jamais et ne l'écrit nulle part. Le créer sur
     https://supabase.com/dashboard/account/tokens (visible une seule fois) :

       security add-generic-password -a "\$USER" -s $service_du_jeton -w

     La commande demande la valeur sans l'afficher ; coller, puis Entrée.
AIDE
      rm -f "$journal_cli"
      return 1
    fi
    rm -f "$journal_cli"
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
    echo "Le projet $attendu n'a pas rendu ses deux clés « sb_ ». Un manque est une" >&2
    echo "erreur, jamais un saut : refus de continuer." >&2
    return 1
  fi
  if [ "$cle_secrete" = "$cle_publiable" ]; then
    echo "Les deux clés lues sont IDENTIQUES : le tri a échoué. Refus d'agir avec la mauvaise." >&2
    return 1
  fi
}

if ! epreuves_extraction; then exit 1; fi
if ! lire_les_cles; then exit 1; fi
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
# Les seize chiffres hexadécimaux tirés au hasard sont du lot P2 : depuis
# l'ADR 0091, cette base porte les FAMILLES. Un horodatage et un numéro de
# processus se devinent ; quelqu'un qui inscrirait d'avance une adresse de
# cette forme ferait échouer la création, et le nettoyage — qui cherche alors
# par adresse — trouverait SON compte. Une adresse qu'on ne peut pas prévoir
# ferme cela.
adresse="ios-recette+$(date -u +%Y%m%d%H%M%S)-$$-$(openssl rand -hex 8)@example.com"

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
    #
    # `if ! x="$(…)"` ET PAS UNE AFFECTATION NUE. Sous `pipefail`, un `jq` qui
    # échoue — réponse tronquée, corps qui n'est pas du JSON — rend non nul,
    # et `set -e` tuerait la fonction ICI, EN SILENCE : le compte survivant ne
    # serait jamais nommé. C'est très exactement le cas pour lequel ce `trap`
    # existe, donc le seul endroit du script où l'avaler coûterait tout.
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

  local sortie
  if ! sortie="$(appel_admin DELETE "/admin/users/$identifiant")"; then
    # DÉJÀ SUPPRIMÉ N'EST PAS UN ÉCHEC.
    #
    # Le geste 11 de la recette supprime le compte DEPUIS L'APPLICATION, par
    # `delete_account`. Quand il a réussi, la ligne `auth.users` n'existe
    # plus, GoTrue répond 404 `user_not_found`, `--fail-with-body` fait sortir
    # `curl` en 22 — et ce nettoyage criait « N'A PAS ÉTÉ EFFACÉ … à
    # supprimer à la main » pour le cas le plus normal qui soit. Relevé le
    # 2026-12-09 (défaut D6).
    #
    # Toute AUTRE erreur continue d'alarmer : la garde ne se relâche que sur
    # ce code précis, et seulement sur lui.
    local code_erreur=''
    code_erreur="$(printf '%s' "$sortie" | jq -r '.error_code // empty' 2>/dev/null || true)"
    if [ "$code_erreur" = 'user_not_found' ]; then
      echo "  compte $identifiant déjà absent : la suppression depuis l'application a abouti."
      exit "$etat"
    fi
    laisse "la suppression a échoué ($sortie)"
    exit 1
  fi
  echo "  compte $identifiant effacé, en cascade."
  exit "$etat"
}
# `HUP` EN PLUS DES TROIS AUTRES. Un terminal qu'on ferme envoie SIGHUP, pas
# SIGINT : sans cette ligne, le script meurt sans passer par `nettoyer` et le
# compte éphémère survit dans le projet de recette. C'est arrivé le
# 2026-12-09, et le compte a dû être effacé à la main.
trap nettoyer EXIT INT TERM HUP

# --- Rattrapage : effacer un compte qu'une exécution précédente a laissé.
#
#     `RECETTE_COMPTE_A_EFFACER=<uuid> bash scripts/recette-ios.sh` lit les
#     clés du projet comme d'habitude, efface ce compte, et s'arrête : aucun
#     simulateur, aucune compilation, aucun nouveau compte. L'identifiant est
#     celui que l'exécution perdue a affiché à sa ligne « créé : … ».
if [ -n "${RECETTE_COMPTE_A_EFFACER:-}" ]; then
  identifiant="$RECETTE_COMPTE_A_EFFACER"
  echo "Rattrapage : effacement du compte $identifiant."
  nettoyer
fi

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

# ---------------------------------------------------------------------------
# LA FENÊTRE DU SIMULATEUR : UN AGRÉMENT, JAMAIS UNE CAUSE D'ÉCHEC
#
# Mesuré le 2026-12-09 : Xcode n'est pas dans `/Applications` sur cette machine
# (`xcode-select -p` rend `~/Downloads/Xcode.app/Contents/Developer`).
# `open -a Simulator` cherche par NOM dans les emplacements d'applications, ne
# trouve rien, sort non nul — et sous `set -Eeuo pipefail` la recette mourait
# LÀ, après avoir créé un compte dans la Recette. Le `trap` l'a bien effacé,
# c'est son travail, mais une ligne de confort ne doit pas déclencher ce
# travail.
#
# ET RÉSOUDRE LE CHEMIN NE SUFFIT PAS : cherché le 2026-12-09, il n'y a AUCUN
# `Simulator.app` sur cette machine — ni sous `Contents/Developer/Applications`
# (ce dossier n'existe pas), ni ailleurs dans `Xcode.app` (3,6 Gio parcourus),
# ni dans `/Applications`, et LaunchServices ne connaît pas
# `com.apple.iphonesimulator`. Xcode y livre `DeviceHub.app`
# (`com.apple.dt.Devices`), qui est la fenêtre des appareils, pas l'écran du
# simulateur. La fenêtre est donc à essayer, jamais à exiger.
#
# DEUX CORRECTIONS, parce que chacune seule laisse une fragilité : le chemin
# est RÉSOLU depuis `xcode-select -p` — à trois emplacements, puis par
# identifiant de paquet — et la ligne est de toute façon non fatale. `simctl` installe, lance et pilote un
# appareil démarré sans que `Simulator.app` soit au premier plan ; la recette se
# regarde aussi bien dans le panneau du simulateur de Claude. C'est la seule
# ligne d'agrément du script : vérifié le 2026-12-09, il n'y a ni `osascript`,
# ni autre `open`, et tout le reste est soit nécessaire, soit déjà suivi d'un
# `|| true` explicite.
# ---------------------------------------------------------------------------
ouvrir_la_fenetre() {
  local racine='' xcode='' chemin=''
  racine="$(xcode-select -p 2>/dev/null || true)"
  xcode="${racine%/Contents/Developer}"
  for chemin in \
    "$racine/Applications/Simulator.app" \
    "$xcode/Contents/Applications/Simulator.app" \
    '/Applications/Simulator.app'; do
    [ -n "$racine" ] || break
    if [ -d "$chemin" ]; then
      if open -a "$chemin"; then return 0; fi
      echo "La fenêtre $chemin n'a pas voulu s'ouvrir." >&2
    fi
  done
  # Dernier essai, par identifiant de paquet plutôt que par chemin : il attrape
  # un emplacement qu'on n'a pas prévu, si LaunchServices le connaît.
  if open -b com.apple.iphonesimulator >/dev/null 2>&1; then return 0; fi
  echo "Pas de fenêtre de simulateur sur cette machine : la recette continue" >&2
  echo "sans elle (simctl pilote un appareil démarré sans elle)." >&2
  return 0
}
ouvrir_la_fenetre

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
  # `|| true` : `grep` rend 1 quand RIEN ne correspond, et sous `pipefail` le
  # script mourrait alors avant d'imprimer le chemin du journal — un échec de
  # compilation perdrait son pointeur, c'est-à-dire la seule chose utile.
  grep -E 'error:|FAILED' "$journal" | tail -20 >&2 || true
  echo "journal : $journal" >&2
  exit 1
fi

application="$(find "$derive/Build/Products" -maxdepth 2 -name 'Overlearn.app' -print -quit)"
if [ -z "$application" ]; then
  echo "La compilation a réussi sans produire d'Overlearn.app sous $derive." >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# REMETTRE L'APPAREIL À PLAT AVANT D'INSTALLER
#
# NE PAS RETIRER CES DEUX LIGNES. Un jeton laissé dans le trousseau du
# simulateur par une exécution précédente est relu au démarrage : la connexion
# automatique se désarme elle-même (journal : `recette-connexion-auto
# issue=ignoree detail=session-deja-relue`) et la recette commence sur un
# refus, avec un compte pourtant neuf. Une passe entière du 2026-12-09 y est
# passée avant qu'on comprenne (défaut D7).
#
# UNIQUEMENT SUR LE SIMULATEUR QUE CE SCRIPT PILOTE, jamais sur « all » :
# plusieurs sessions travaillent sur cette machine, et le trousseau d'un
# appareil voisin ne nous regarde pas.
# ---------------------------------------------------------------------------
echo 'Remise à plat du simulateur (application et trousseau)…'
xcrun simctl uninstall "$simulateur" "$paquet" >/dev/null 2>&1 || true
xcrun simctl keychain "$simulateur" reset >/dev/null 2>&1 || true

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
posé, mais il n'est PAS AFFICHÉ : si un écran le demande à l'ouverture de
l'espace parent, c'est un défaut à noter — il doit s'ouvrir sans le redemander
après la connexion.

LE CODE N'EST PAS RÉCUPÉRABLE : personne ne le connaît, pas même ce script.
Le geste qui le demande légitimement est la SUPPRESSION du compte (geste 11 de
docs/ios/i2-seconde-recette.md) : passer alors par « Code oublié » à la porte
du code, qui repose un code neuf par reset_parent_pin.

Le journal de la session, dans un autre terminal :

  xcrun simctl spawn $simulateur log stream \\
    --predicate 'subsystem == "fr.overlearn.diagnostic" AND category == "session"' \\
    --info --style compact

Quand la recette est finie : Entrée (ou Ctrl-C). Le compte sera effacé dans les
deux cas.
PRET

read -r _ || true
