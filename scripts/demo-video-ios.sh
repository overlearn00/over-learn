#!/usr/bin/env bash
#
# UNE VIDÉO DE DÉMONSTRATION, PAS UNE TRACE D'EXÉCUTION.
#
# Lot V1, demandé le 2026-12-10 : Aïda a dessiné la charte v2 et n'a jamais vu
# l'application tourner. Ce script filme deux minutes muettes du parcours réel
# — arrivée, consentement, premier enfant, « qui joue ? », une lecture, un
# exercice AVEC SON EXPLICATION, les réglages de l'enfant, l'espace parent — sur
# la base de RECETTE, avec un compte éphémère créé puis effacé.
#
# CE QU'IL NE FAIT PAS, ET C'EST VOULU : il ne fabrique aucun contenu. La
# Recette ne publie qu'en **Quatrième** ; l'enfant de la marche est donc en
# Quatrième, et ce que la base rend ce soir-là est ce que la vidéo montre. Un
# écran vide se montre s'il est nommé, et se signale s'il est brut.
#
# ------------------------------------------------------------------------------
# POURQUOI CE SCRIPT RESSEMBLE À `recette-ios.sh` SANS L'APPELER
#
# `scripts/recette-ios.sh` fait tout le travail d'amorçage, et il le fait bien :
# lecture des clés, compte éphémère, nettoyage armé avant la création. Mais il
# amène le compte à l'état « prêt à recetter » — consentement ENREGISTRÉ, code
# parental POSÉ — et il rend la main sur un `read`. Or une démonstration doit
# montrer justement ces deux écrans, et ne doit pas attendre de clavier.
#
# Les formes chèrement acquises de `fumee` et de `recette-ios.sh` sont donc
# reprises telles quelles, et pas une de moins :
#
#   - UNE CLÉ SE RECONNAÎT À SON PRÉFIXE, jamais à son nom ;
#   - `if ! x="$(…)"` partout, sous `set -Eeuo pipefail` ;
#   - l'adresse fixée et le nettoyage armé AVANT la création ;
#   - rien de sensible dans `argv` (en-têtes lus sur l'entrée standard) ;
#   - le nettoyage qui échoue NOMME le compte survivant ;
#   - `trap … EXIT INT TERM HUP` : un terminal fermé envoie SIGHUP.
#
# La duplication est assumée pour ce lot : factoriser les trois cents lignes
# communes toucherait l'instrument de recette la veille d'une démonstration, et
# un refactor raté coûterait les deux. Le bon geste ensuite est un
# `scripts/lib/recette-compte.sh` partagé — il est noté comme suite, pas fait
# ici.
#
# ------------------------------------------------------------------------------
# CE QUI EST PROPRE À UNE VIDÉO
#
#   - LE RYTHME. `OL_DEMO_RYTHME` multiplie toutes les pauses de la marche
#     (`apps/ios/OverlearnUITests/DemoVideo.swift`). La durée visée est une
#     fourchette, et on ne la tient pas en devinant : on mesure le film, puis on
#     rejoue la marche avec un autre facteur SANS RECOMPILER
#     (`OL_DEMO_SAUTER_COMPILATION=1`).
#   - LES BORNES DU FILM SE MESURENT, ELLES NE SE DEVINENT PAS.
#     L'enregistrement commence avant le test (le lanceur s'installe, l'écran
#     montre encore le bureau d'iOS) et finit après. La marche imprime deux
#     marqueurs ; chaque ligne de la sortie de `xcodebuild` est horodatée à la
#     milliseconde, et le découpage se fait sur ces deux horodatages. Une avance
#     fixe écrite ici serait fausse dès que le cache de compilation change.
#     `NSUnbufferedIO=YES` pour que le marqueur arrive quand il est imprimé, et
#     non quand le tampon se vide.
#   - LA VIDÉO NE VA PAS DANS LE DÉPÔT. Quelques dizaines de mégaoctets dans
#     l'historique git y restent pour toujours, et ce dépôt est public. Elle est
#     déposée hors du dépôt, et son chemin est imprimé à la fin.
#
# ------------------------------------------------------------------------------
# LES LIMITES DE LA MACHINE SONT DES SEUILS, PAS DES INTENTIONS
#
# Ce Mac a gelé plusieurs soirs de suite (mémoire `mac-gel-ram-docker`). Donc :
# le disque est mesuré AVANT la compilation et REMESURÉ après — sous le
# plancher, on s'arrête et on le dit ; un émulateur Android qui tourne annule la
# marche (un seul appareil à la fois sur cette machine) ; et l'appareil est
# ÉTEINT à la fin s'il a été démarré ici.
#
# AUCUN SIMULATEUR N'EST CRÉÉ. Un appareil neuf coûte plusieurs gigaoctets ;
# trois iPhone existent déjà, on en réutilise un.
#
# ------------------------------------------------------------------------------
# AUCUN IDENTIFIANT N'EST VU, TAPÉ NI CONSERVÉ PAR UN AGENT (ADR 0065)
#
# L'adresse, le mot de passe et le code parental sont tirés au hasard ici,
# passés à la marche par des variables `TEST_RUNNER_…`, et meurent avec le
# processus. Aucun n'est affiché, aucun n'est écrit dans un fichier. Le compte
# est effacé à la fin, échec et interruption compris.
#
# Usage :  scripts/demo-video-ios.sh [udid-ou-nom-de-simulateur]
#
#   OL_DEMO_RYTHME=0.9              facteur appliqué à toutes les pauses
#   OL_DEMO_SAUTER_COMPILATION=1    rejouer la marche sur le binaire déjà bâti
#   OL_DEMO_DERIVE=<chemin>         où bâtir (par défaut : le dossier du jour)
#   OL_DEMO_SORTIE=<dossier>        où déposer la vidéo
#   OL_DEMO_PLANCHER_GO=18          disque libre minimum, en gigaoctets
#   OL_DEMO_PLANCHER_MEMOIRE=18     mémoire libre minimum, en pour-cent
set -Eeuo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
paquet='fr.overlearn.famille'
jour="$(date +%Y-%m-%d)"
sortie="${OL_DEMO_SORTIE:-$HOME/ClaudeScratch/over-learn/$jour}"
derive="${OL_DEMO_DERIVE:-$sortie/derive}"
journal="$sortie/xcodebuild-$(date +%H%M%S).log"
mkdir -p "$sortie"

# ---------------------------------------------------------------------------
# POURQUOI LE RYTHME PAR DÉFAUT EST 0,9 ET NON 1
#
# Les pauses de lecture de la marche font environ 112 secondes bout à bout à
# rythme 1 (comptées dans `DemoVideo.swift`). S'y ajoute ce qui ne se règle
# pas : la frappe, les attentes de la base, les animations, et les glissements
# lents — de l'ordre de trente secondes. Le total visé étant 1 min 45 – 2 min 15,
# rythme 1 pointe vers le haut de la fourchette et peut la dépasser.
#
# 0,9 vise le milieu. CE N'EST PAS UN RÉGLAGE FIN, c'est un point de départ
# raisonné : la seule mesure qui tranche est la durée du fichier rendu, et le
# second passage se fait sans recompiler. On ne rattrape pas une vidéo trop
# longue en coupant la fin — ce serait couper l'espace parent.
# ---------------------------------------------------------------------------
rythme="${OL_DEMO_RYTHME:-0.9}"
prenom="${OL_DEMO_PRENOM:-Lina}"
niveau="${OL_DEMO_NIVEAU:-Quatrième}"

# ---------------------------------------------------------------------------
# LES DEUX PLANCHERS, ET POURQUOI CELUI DU DISQUE EST À 18 ET NON À 25
#
# Le plancher ordinaire du projet est de 25 Go. Ibrahima l'a DESSERRÉ le
# 2026-12-10, chiffres en main (26 Go libres, 29 % de mémoire, swap presque
# plein), pour que cette vidéo puisse se faire ce soir-là : « tu peux lancer
# exceptionnellement ». Le seuil n'a pas été supprimé, il a été REMPLACÉ — 18 Go
# de disque, 18 % de mémoire — et c'est pour cela qu'il est écrit ici plutôt que
# contourné à la main.
#
# LE SWAP VIT SUR CE DISQUE. Quand macOS n'a plus de place pour l'agrandir, il
# ne ralentit pas : il tue des processus, et une compilation Xcode est la plus
# grosse cible de la machine. `DerivedData` grossit sans prévenir, d'où une
# mesure JUSTE AVANT la compilation et une autre juste après.
#
# AUCUN CACHE N'EST PURGÉ POUR SE FAIRE DE LA PLACE. Les gros postes de ce
# disque appartiennent à Ibrahima ou à l'autre projet : sous le plancher, ce
# script s'arrête et le dit. Il ne nettoie pas chez les autres.
# ---------------------------------------------------------------------------
plancher_go="${OL_DEMO_PLANCHER_GO:-18}"
plancher_memoire="${OL_DEMO_PLANCHER_MEMOIRE:-18}"

maintenant() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }

go_libres() {
  df -g /System/Volumes/Data | awk 'NR==2 {print $4}'
}

# `memory_pressure` rend « System-wide memory free percentage: 29% ». C'est la
# jauge du système, et non une soustraction faite ici sur `vm_stat` : une page
# « inactive » n'est pas libre de la même façon qu'une page libre, et un calcul
# maison se tromperait dans le sens rassurant.
pourcent_memoire_libre() {
  memory_pressure 2>/dev/null |
    sed -n 's/.*free percentage: \([0-9]*\)%.*/\1/p' | tail -1
}

exige_la_machine() {
  local disque memoire swap
  disque="$(go_libres)"
  memoire="$(pourcent_memoire_libre)"
  swap="$(sysctl -n vm.swapusage 2>/dev/null | sed -n 's/.*free = \([0-9.]*\)M.*/\1/p')"
  echo "Machine : ${disque} Go libres, ${memoire:-?} % de mémoire, ${swap:-?} Mo de swap libre — $1"

  if [ "$disque" -lt "$plancher_go" ]; then
    echo '' >&2
    echo "ARRÊT : ${disque} Go libres, sous le plancher de ${plancher_go} Go ($1)." >&2
    echo "Rien de plus n'a été filmé. Le dire plutôt que de continuer : le swap vit" >&2
    echo "sur ce disque, et sans place macOS tue des processus." >&2
    exit 1
  fi
  # Une jauge illisible ne vaut pas un feu vert, mais elle ne vaut pas non plus
  # un arrêt : on le dit, et on continue sur le disque, qui est mesurable.
  if [ -z "$memoire" ]; then
    echo "  (mémoire illisible : seul le disque a été vérifié)" >&2
  elif [ "$memoire" -lt "$plancher_memoire" ]; then
    echo '' >&2
    echo "ARRÊT : ${memoire} % de mémoire libre, sous le plancher de ${plancher_memoire} % ($1)." >&2
    exit 1
  fi
}

# ---------------------------------------------------------------------------
# LA PENTE, ET PAS SEULEMENT L'INSTANTANÉ
#
# RELEVÉ LE 2026-12-10, ET C'EST CE QUI A FAILLI COÛTER LE FILM. Le disque est
# passé de 26 à 19 Go en dix minutes — environ 0,7 Go par minute — parce que la
# session d'un autre projet faisait tourner son `xcodebuild test` sur le même
# disque. Un instantané à 19 Go passe le plancher de 18 et autorise la
# compilation ; une minute plus tard, le plancher est franchi, et macOS tue le
# plus gros processus de la machine — c'est-à-dire la nôtre, au milieu du film.
#
# Un seuil répond donc à « y a-t-il la place ? », jamais à « la place tient-elle
# le temps qu'il faut ? ». D'où cette seconde lecture, à une minute d'écart :
#
#   - elle n'est faite QUE si la marge est mince (le plancher plus 6 Go), pour
#     ne pas ajouter une minute à chaque exécution ;
#   - un disque qui DESCEND refuse, même s'il est encore au-dessus du plancher.
#     La projection est explicite : à cette pente, dans combien de minutes
#     touche-t-on le plancher ? Sous cinq, on ne part pas.
#   - un disque STABLE ou qui remonte laisse passer. « Remonte » veut souvent
#     dire qu'un build voisin vient de finir, ce qui est exactement le moment
#     qu'on attendait.
# ---------------------------------------------------------------------------
exige_une_pente_tenable() {
  local depart arrivee marge pente minutes
  depart="$(go_libres)"
  marge=$((plancher_go + 6))
  if [ "$depart" -ge "$marge" ]; then
    echo "Pente : non mesurée, ${depart} Go laissent plus de ${marge} Go de marge."
    return 0
  fi

  echo "Marge mince (${depart} Go) : seconde mesure dans 60 s pour lire la pente…"
  sleep 60
  arrivee="$(go_libres)"
  pente=$((depart - arrivee))
  echo "Pente : ${depart} → ${arrivee} Go en une minute (${pente} Go/min)."

  if [ "$pente" -le 0 ]; then
    echo '  stable ou en hausse : on peut compiler.'
    return 0
  fi
  minutes=$(((arrivee - plancher_go) / pente))
  if [ "$minutes" -lt 5 ]; then
    echo '' >&2
    echo "ARRÊT : à ${pente} Go par minute, le plancher de ${plancher_go} Go est atteint" >&2
    echo "dans ${minutes} minute(s). Une compilation Xcode dure plus longtemps que cela :" >&2
    echo "elle serait tuée en cours de film, et il ne resterait ni vidéo ni disque." >&2
    echo "Quelqu'un d'autre écrit sur ce disque — attendre qu'il ait fini." >&2
    exit 1
  fi
  echo "  ${minutes} minutes avant le plancher à cette pente : on peut compiler."
}

# Le nom d'avant, gardé pour que les appels se lisent comme des phrases.
exige_du_disque() { exige_la_machine "$1"; }

# UN SEUL APPAREIL À LA FOIS SUR CETTE MACHINE. Un autre projet partage ce Mac
# et son émulateur Android a déjà gelé la machine : vérifié avant ET entre les
# étapes, pas seulement au départ.
exige_pas_d_emulateur() {
  if pgrep -f 'qemu-system-aarch64' >/dev/null 2>&1 ||
    pgrep -f '/emulator/emulator' >/dev/null 2>&1; then
    echo '' >&2
    echo "ARRÊT : un émulateur Android tourne sur cette machine ($1)." >&2
    echo "Deux appareils à la fois ont déjà gelé ce Mac. Rien n'a été filmé." >&2
    exit 1
  fi
}

exige_pas_d_emulateur 'au départ'
exige_du_disque 'au départ'

for outil in xcodebuild xcodegen jq ffmpeg ffprobe perl; do
  if ! command -v "$outil" >/dev/null 2>&1; then
    echo "REFUS : « $outil » manque." >&2
    exit 1
  fi
done

# ---------------------------------------------------------------------------
# LES CLÉS DU PROJET DE RECETTE — forme reprise de `recette-ios.sh`
# ---------------------------------------------------------------------------
service_du_jeton='overlearn-supabase-token'
jeton_management=''
if jeton_management="$(security find-generic-password -w -s "$service_du_jeton" 2>/dev/null)"; then
  [ -n "$jeton_management" ] || jeton_management=''
else
  jeton_management=''
fi

lire_cle_xcconfig() {
  local clef="$1" fichier valeur trouve
  valeur=''
  for fichier in "$racine/apps/ios/Config/Overlearn.xcconfig" \
    "$racine/apps/ios/Config/Local.xcconfig"; do
    [ -f "$fichier" ] || continue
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

choisir_cle() {
  jq -r --arg genre "$1" '
    (if type == "object" then .keys else . end)
    | [.[] | select(.api_key | startswith("sb_" + $genre + "_"))] | first
    | .api_key // empty'
}

# N'extraire que le JSON, sans parier sur le bruit autour (avis de mise à jour
# de la CLI, et sa place dans le flux).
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
    journal_cli="$(mktemp "${TMPDIR:-/tmp}/demo-cli-journal.XXXXXX")"
    if ! brut="$(supabase projects api-keys --reveal --remote="$attendu" \
      --output-format json 2>"$journal_cli")"; then
      echo "Ni jeton dans le trousseau, ni CLI Supabase utilisable." >&2
      echo "La CLI a répondu : $(cat "$journal_cli")" >&2
      echo "Sortir par « supabase login », ou déposer un jeton Management :" >&2
      echo "  security add-generic-password -a \"\$USER\" -s $service_du_jeton -w" >&2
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
    echo "Le projet $attendu n'a pas rendu ses deux clés « sb_ ». Refus de continuer." >&2
    return 1
  fi
  if [ "$cle_secrete" = "$cle_publiable" ]; then
    echo "Les deux clés lues sont IDENTIQUES : le tri a échoué. Refus." >&2
    return 1
  fi
}

if ! lire_les_cles; then exit 1; fi
echo 'Clés du projet lues (aucune n'"'"'est affichée).'

# ---------------------------------------------------------------------------
# LE COMPTE ÉPHÉMÈRE — ET CE QU'IL N'A PAS
#
# Ni consentement enregistré, ni code parental posé : ce sont deux ÉCRANS de la
# démonstration. `recette-ios.sh` les pose parce qu'une recette veut arriver
# vite derrière la porte ; ici ils sont le sujet.
#
# L'adresse garde la forme des comptes éphémères de recette
# (`ios-recette+…@example.com`, réservé par la RFC 2606) : un compte qui
# survivrait à un plantage se reconnaît ainsi au premier coup d'œil dans le
# tableau de bord. La marche la TAPE dans l'écran de connexion — la connexion
# automatique (`RecetteAutoSignIn`) irait trop vite pour qu'on voie l'écran.
#
# Le mot de passe est en hexadécimal (rien à échapper), le code à quatre
# chiffres (ce que l'écran demande). Les deux sont tirés ici et ne sont connus
# de personne, pas même de ce script après sa mort.
# ---------------------------------------------------------------------------
mot_de_passe="$(openssl rand -hex 10)"
code="$(printf '%04d' "$(($(od -An -N4 -tu4 </dev/urandom | tr -d ' ') % 10000))")"
# Les seize chiffres hexadécimaux tirés au hasard sont du lot P2 : depuis
# l'ADR 0091, cette base porte les FAMILLES. Un horodatage et un numéro de
# processus se devinent ; quelqu'un qui inscrirait d'avance une adresse de
# cette forme ferait échouer la création, et le nettoyage — qui cherche alors
# par adresse — trouverait SON compte. Une adresse qu'on ne peut pas prévoir
# ferme cela.
adresse="ios-recette+demo-$(date -u +%Y%m%d%H%M%S)-$$-$(openssl rand -hex 8)@example.com"

identifiant=''
simulateur=''
demarre_ici=''
enregistreur=''
brut=''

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

  # L'enregistreur d'abord : un `simctl io` orphelin continue d'écrire.
  if [ -n "$enregistreur" ] && kill -0 "$enregistreur" 2>/dev/null; then
    kill -INT "$enregistreur" 2>/dev/null || true
    wait "$enregistreur" 2>/dev/null || true
  fi
  # L'APPAREIL N'EST ÉTEINT QUE S'IL A ÉTÉ DÉMARRÉ ICI : une autre session
  # travaille peut-être sur le simulateur qui tournait déjà.
  if [ -n "$demarre_ici" ] && [ -n "$simulateur" ]; then
    echo "Extinction du simulateur $simulateur…"
    xcrun simctl shutdown "$simulateur" >/dev/null 2>&1 || true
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
    if ! identifiant="$(printf '%s' "$liste" |
      jq -r --arg a "$adresse" 'first(.users[]? | select(.email == $a) | .id) // empty')"; then
      laisse "la réponse de la recherche par adresse est illisible"
      exit 1
    fi
    if [ -z "$identifiant" ]; then
      echo "  aucun compte ne porte « $adresse » : la création n'avait rien laissé."
      exit "$etat"
    fi
  fi

  local reponse_suppression
  if ! reponse_suppression="$(appel_admin DELETE "/admin/users/$identifiant")"; then
    local code_erreur=''
    code_erreur="$(printf '%s' "$reponse_suppression" |
      jq -r '.error_code // empty' 2>/dev/null || true)"
    if [ "$code_erreur" = 'user_not_found' ]; then
      echo "  compte $identifiant déjà absent."
      exit "$etat"
    fi
    laisse "la suppression a échoué ($reponse_suppression)"
    exit 1
  fi
  echo "  compte $identifiant effacé, en cascade."
  exit "$etat"
}
trap nettoyer EXIT INT TERM HUP

if [ -n "${DEMO_COMPTE_A_EFFACER:-}" ]; then
  identifiant="$DEMO_COMPTE_A_EFFACER"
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
identifiant="$(printf '%s' "$utilisateur" | jq -r '.id // empty')"
if [ -z "$identifiant" ]; then
  echo "La création a répondu sans identifiant. Le nettoyage cherchera $adresse." >&2
  exit 1
fi
echo "  créé : $identifiant (sans consentement et sans code : ce sont deux écrans du film)"

# ---------------------------------------------------------------------------
# L'APPAREIL — RÉUTILISÉ, JAMAIS CRÉÉ
# ---------------------------------------------------------------------------
devices="$(xcrun simctl list devices -j)"
booted="$(printf '%s' "$devices" |
  jq -r '[.devices[][] | select(.state == "Booted") | .udid] | join(" ")')"
nb_booted="$(printf '%s' "$booted" | wc -w | tr -d ' ')"

if [ $# -ge 1 ]; then
  simulateur="$(printf '%s' "$devices" |
    jq -r --arg q "$1" 'first(.devices[][] | select(.isAvailable and (.udid == $q or .name == $q)) | .udid) // empty')"
  if [ -z "$simulateur" ]; then
    echo "REFUS : aucun simulateur disponible ne répond à « $1 »." >&2
    exit 1
  fi
elif [ "$nb_booted" -ge 1 ]; then
  if [ "$nb_booted" -gt 1 ]; then
    echo "REFUS : $nb_booted simulateurs sont démarrés. Un seul appareil à la fois sur" >&2
    echo "cette machine : en éteindre, ou nommer celui à filmer." >&2
    exit 1
  fi
  simulateur="$booted"
  echo "Simulateur déjà démarré, réutilisé : $simulateur"
else
  # AUCUNE CRÉATION D'APPAREIL : un iPhone neuf coûte plusieurs gigaoctets, et
  # trois existent déjà. L'iPhone 17 Pro d'abord — c'est l'appareil de
  # référence des recettes de ce dépôt — puis n'importe quel iPhone.
  simulateur="$(printf '%s' "$devices" |
    jq -r 'first(.devices[][] | select(.isAvailable and .name == "iPhone 17 Pro") | .udid) // empty')"
  if [ -z "$simulateur" ]; then
    simulateur="$(printf '%s' "$devices" |
      jq -r 'first(.devices[][] | select(.isAvailable and (.name | startswith("iPhone"))) | .udid) // empty')"
  fi
  if [ -z "$simulateur" ]; then
    echo "REFUS : aucun iPhone disponible, et ce script n'en crée pas." >&2
    exit 1
  fi
fi

# ---------------------------------------------------------------------------
# DÉMARRER L'APPAREIL — ET `bootstatus -b` N'EST PAS UN `boot` QUI ATTEND
#
# DEUX DÉFAUTS RELEVÉS LE 2026-12-10, l'un derrière l'autre, et c'est le second
# qui apprend quelque chose.
#
# 1. Le démarrage était écrit DANS la branche « aucun appareil démarré ».
#    Lancé avec un nom en argument — ce que fait la marche quand l'appareil de
#    référence est occupé par un autre projet —, le script ne démarrait rien du
#    tout : il attendait trois minutes un amorçage que personne n'avait
#    demandé, puis renonçait. Le démarrage est donc sorti des branches : on
#    décide QUEL appareil au-dessus, on le démarre ICI, quel que soit le chemin.
#
# 2. `xcrun simctl boot` est ACCEPTÉ sans rien faire sur un appareil qui n'a
#    jamais démarré. Mesuré : l'iPhone 17 Pro Max est resté « Shutdown » — pas
#    même « Booting » — pendant les cent quatre-vingts secondes, sans une
#    erreur. `xcrun simctl bootstatus -b` l'a démarré en 38 secondes, et son
#    journal dit pourquoi : il PILOTE la migration de données du premier
#    démarrage (« Waiting on Data Migration … AddressBookLegacy.migrator »).
#
#    La leçon du dépôt était « une commande qui attend ne mesure pas »
#    (`bootstatus` attend, `list devices booted` mesure). Elle est juste, et
#    incomplète : sur un appareil FROID, mesurer seul ne réussit jamais, parce
#    qu'il n'y a rien à mesurer — rien ne progresse. On emploie donc les deux,
#    chacun pour ce qu'il sait faire : `bootstatus -b` pour FAIRE démarrer,
#    `list devices booted` ensuite pour PROUVER que c'est démarré.
#
# `|| true` sur `bootstatus` : il rend un état terminal non nul même quand
# l'appareil est bien démarré (vu le 2026-12-10 : « Status=4294967295,
# isTerminal=YES » suivi d'un appareil « Booted »). C'est la mesure qui tranche,
# pas son code de sortie.
# ---------------------------------------------------------------------------
if xcrun simctl list devices booted | grep -q "$simulateur"; then
  echo "Appareil déjà démarré : $simulateur"
else
  echo "Démarrage de $simulateur (bootstatus pilote le premier amorçage)…"
  demarre_ici='oui'
  xcrun simctl bootstatus "$simulateur" -b 2>&1 | tail -3 || true
fi

# ---------------------------------------------------------------------------
# ATTENDRE LE DÉMARRAGE — TROIS MINUTES, ET NON UNE
#
# `list devices booted` MESURE, là où `bootstatus` ATTEND : on veut savoir, pas
# patienter sur une commande qui rend la main quand elle veut. Un appareil en
# cours d'amorçage est à l'état « Booting », que cette liste ne montre pas.
#
# MESURÉ LE 2026-12-10 : soixante secondes ne suffisent pas. Le premier
# démarrage d'un iPhone 17 Pro Max qui n'avait jamais servi a dépassé la minute
# sur une machine encore chargée, le script a renoncé — et son `trap` a effacé
# le compte éphémère, ce qui est son travail, mais la marche était perdue pour
# une attente trop courte. Un appareil déjà démarré dix fois répond en vingt
# secondes ; un appareil froid prépare son disque de données.
#
# Trois minutes, donc, avec un mot toutes les trente secondes : sans cela,
# l'attente ressemble à un blocage et quelqu'un coupe.
# ---------------------------------------------------------------------------
attente_max=180
for seconde in $(seq 1 "$attente_max"); do
  if xcrun simctl list devices booted | grep -q "$simulateur"; then break; fi
  if [ $((seconde % 30)) -eq 0 ]; then
    echo "  … toujours en amorçage après ${seconde} s (jusqu'à ${attente_max} s)"
  fi
  sleep 1
done
if ! xcrun simctl list devices booted | grep -q "$simulateur"; then
  echo "Le simulateur $simulateur n'est pas démarré après ${attente_max} s." >&2
  echo "État rendu par simctl :" >&2
  xcrun simctl list devices | grep "$simulateur" >&2 || true
  exit 1
fi
echo "Simulateur démarré."

# ---------------------------------------------------------------------------
# LA COMPILATION, SIGNÉE — surtout pas `CODE_SIGNING_ALLOWED=NO` : sans
# signature, le trousseau rend -34018 à chaque lecture et l'application se
# croit déconnectée en permanence. Debug, parce que la marche en a besoin.
# ---------------------------------------------------------------------------
if [ "${OL_DEMO_SAUTER_COMPILATION:-}" = '1' ]; then
  echo "Compilation sautée (OL_DEMO_SAUTER_COMPILATION=1), binaire de $derive."
else
  exige_du_disque 'avant la compilation'
  exige_pas_d_emulateur 'avant la compilation'
  exige_une_pente_tenable
  echo 'Génération du projet Xcode…'
  (cd "$racine/apps/ios" && xcodegen generate >/dev/null)
  echo 'Compilation de la marche (build-for-testing)…'
  if ! (cd "$racine/apps/ios" && xcodebuild build-for-testing \
    -project Overlearn.xcodeproj \
    -scheme Overlearn \
    -destination "id=$simulateur" \
    -configuration Debug \
    -derivedDataPath "$derive" \
    >"$journal.compilation" 2>&1); then
    grep -E 'error:|FAILED' "$journal.compilation" | tail -20 >&2 || true
    echo "journal : $journal.compilation" >&2
    exit 1
  fi
  exige_du_disque 'après la compilation'
fi

# ---------------------------------------------------------------------------
# NE PAS REMETTRE À PLAT L'APPAREIL DE QUELQU'UN D'AUTRE
#
# RELEVÉ LE 2026-12-10, ET C'EST POUR CELA QUE CE CONTRÔLE EXISTE. La session
# du projet DIPTV a arrêté son émulateur Android puis démarré, trois minutes
# plus tard, l'iPhone 17 Pro — c'est-à-dire l'appareil de référence des
# recettes de ce dépôt — et y a lancé son application. Ce script, qui
# RÉUTILISE volontiers un simulateur déjà démarré, s'apprêtait donc à faire
# deux gestes destructeurs sur le téléphone d'un autre projet : `simctl
# uninstall` et surtout `simctl keychain reset`, qui ne vide pas le trousseau
# de notre paquet mais celui de l'APPAREIL — donc aussi la session, les jetons
# et les comptes de l'application voisine.
#
# « Un seul appareil à la fois » protège la mémoire de la machine. Ce
# contrôle-ci protège le travail d'autrui, ce qui n'est pas la même chose et ne
# se déduit pas de l'autre.
#
# LA PREUVE EST LUE SUR LES PROCESSUS, pas sur une intention : une application
# qui tourne dans ce simulateur s'exécute depuis
# `Devices/<udid>/data/Containers/Bundle/…/<Nom>.app`, et son nom est dans
# `argv`. Tout ce qui n'est pas `Overlearn.app` appartient à quelqu'un d'autre.
# `OL_DEMO_PARTAGER=1` passe outre, pour le cas où l'on SAIT que l'appareil est
# à nous — un drapeau qu'on tape à la main, jamais un défaut.
# ---------------------------------------------------------------------------
applications_etrangeres() {
  ps -Ao args= |
    sed -n "s|.*/Devices/$simulateur/data/Containers/Bundle/Application/[^/]*/\([^/]*\.app\)/.*|\1|p" |
    sort -u | grep -v '^Overlearn\.app$' || true
}
etrangeres="$(applications_etrangeres)"
if [ -n "$etrangeres" ] && [ "${OL_DEMO_PARTAGER:-}" != '1' ]; then
  echo '' >&2
  echo "REFUS : une application étrangère tourne sur le simulateur $simulateur :" >&2
  printf '  %s\n' $etrangeres >&2
  echo "La remise à plat de cet appareil effacerait son trousseau, donc la session" >&2
  echo "d'un autre projet. Éteindre cet appareil n'est pas à nous non plus : le dire" >&2
  echo "à son propriétaire, ou filmer sur un autre iPhone —" >&2
  echo "  scripts/demo-video-ios.sh 'iPhone 17 Pro Max'" >&2
  echo "Rien n'a été filmé, rien n'a été effacé." >&2
  exit 1
fi

# Remise à plat de l'appareil : un jeton laissé dans le trousseau du simulateur
# par une exécution précédente est relu au démarrage, et la marche s'ouvrirait
# sur un écran déjà connecté — c'est-à-dire sans son premier écran.
echo 'Remise à plat du simulateur (application et trousseau)…'
xcrun simctl terminate "$simulateur" "$paquet" >/dev/null 2>&1 || true
xcrun simctl uninstall "$simulateur" "$paquet" >/dev/null 2>&1 || true
xcrun simctl keychain "$simulateur" reset >/dev/null 2>&1 || true

# ---------------------------------------------------------------------------
# LE TOURNAGE
# ---------------------------------------------------------------------------
# Une dernière mesure avant le tournage : la compilation vient de passer, c'est
# le moment où le disque a le plus bougé — et un émulateur peut être apparu
# pendant qu'elle tournait.
exige_pas_d_emulateur 'avant le tournage'
exige_la_machine 'avant le tournage'

brut="$sortie/brut-$(date +%H%M%S).mp4"
echo "Enregistrement : $brut"
xcrun simctl io "$simulateur" recordVideo --codec h264 --force "$brut" \
  >/dev/null 2>&1 &
enregistreur=$!
# L'enregistreur met un instant à ouvrir son fichier : une demi-seconde d'avance
# est reprise au découpage (pré-rouleau), elle n'est pas perdue.
sleep 1
depart="$(maintenant)"

echo "Marche filmée (rythme ${rythme})…"
etat_marche=0
set +e
(
  cd "$racine/apps/ios" &&
    NSUnbufferedIO=YES \
      TEST_RUNNER_OL_DEMO=1 \
      TEST_RUNNER_OL_DEMO_RYTHME="$rythme" \
      TEST_RUNNER_OL_DEMO_EMAIL="$adresse" \
      TEST_RUNNER_OL_DEMO_PASSWORD="$mot_de_passe" \
      TEST_RUNNER_OL_DEMO_PIN="$code" \
      TEST_RUNNER_OL_DEMO_PRENOM="$prenom" \
      TEST_RUNNER_OL_DEMO_NIVEAU="$niveau" \
      TEST_RUNNER_OL_DEMO_URL="$hote" \
      TEST_RUNNER_OL_DEMO_CLE="$cle_publiable" \
      xcodebuild test-without-building \
      -project Overlearn.xcodeproj \
      -scheme Overlearn \
      -destination "id=$simulateur" \
      -configuration Debug \
      -derivedDataPath "$derive" \
      -only-testing:OverlearnUITests/DemoVideo/testLaMarcheFilmee 2>&1
) | perl -MTime::HiRes=time -ne 'BEGIN { $| = 1 } printf "%.3f %s", time, $_' >"$journal"
etat_marche=${PIPESTATUS[0]}
set -e

sleep 1
kill -INT "$enregistreur" 2>/dev/null || true
wait "$enregistreur" 2>/dev/null || true
enregistreur=''

if [ "$etat_marche" -ne 0 ]; then
  echo '' >&2
  echo "La marche a échoué (code $etat_marche). Les lignes utiles :" >&2
  grep -E 'error:|XCTAssert|failed|Failing|n.apparaît pas' "$journal" | tail -25 >&2 || true
  echo "journal complet : $journal" >&2
  echo "vidéo brute conservée pour diagnostic : $brut" >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# LE DÉCOUPAGE, SUR LES MARQUEURS ET NON SUR UNE AVANCE DEVINÉE
# ---------------------------------------------------------------------------
horodatage_du_marqueur() {
  awk -v nom="$1" '$0 ~ ("OL-DEMO-MARQUEUR " nom) { print $1; exit }' "$journal"
}
t_debut="$(horodatage_du_marqueur debut)"
t_fin="$(horodatage_du_marqueur fin)"
if [ -z "$t_debut" ] || [ -z "$t_fin" ]; then
  echo "Les marqueurs de la marche manquent dans $journal : rien à découper." >&2
  echo "vidéo brute : $brut" >&2
  exit 1
fi

final="$sortie/overlearn-ios-demo.mp4"
# LA QUEUE EST COUPÉE AVANT LE MARQUEUR, PAS APRÈS (le `- 2.0` ci-dessous).
# Mesuré le 2026-12-10 : le film finissait sur l'écran d'accueil d'iOS. `fin`
# est imprimé par le test, mais sa ligne traverse le relais de xcodebuild avant
# d'être horodatée ici ; pendant ce temps, XCTest a déjà fermé l'application.
# Deux secondes de moins : on perd la dernière respiration, jamais un écran.
decoupe="$(
  awk -v d="$depart" -v a="$t_debut" -v b="$t_fin" 'BEGIN {
    debut = a - d - 0.6; if (debut < 0) debut = 0
    printf "%.3f %.3f", debut, (b - d - 2.0) - debut
  }'
)"
avance="${decoupe% *}"
duree="${decoupe#* }"
echo "Découpage : à partir de ${avance} s, sur ${duree} s."

# Ré-encodage et non copie de flux : une coupe hors image-clé laisse un début
# gris en copie. La hauteur est ramenée à 1280 — le texte reste lisible, le
# fichier tient dans un courriel.
ffmpeg -y -hide_banner -loglevel error \
  -ss "$avance" -t "$duree" -i "$brut" \
  -vf 'scale=-2:1280' -c:v libx264 -crf 26 -preset veryfast -pix_fmt yuv420p -an \
  "$final"

duree_reelle="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$final")"
poids="$(du -h "$final" | cut -f1)"

# ---------------------------------------------------------------------------
# LE FILM EST-IL À LA BONNE VITESSE ? — LA SEULE QUESTION QUI NE SE VOIT PAS
#
# MESURÉ LE 2026-12-10, ET C'EST LE PIÈGE LE PLUS SOURNOIS DE CE SCRIPT. Une
# marche de 258 secondes a rendu un fichier de 136 secondes, sans une erreur
# nulle part : `simctl recordVideo` perd des images quand la machine est
# chargée, le ré-encodage les recompose à cadence régulière, et le film sort
# ACCÉLÉRÉ — deux fois trop vite. Il avait l'air parfait, et il tenait même
# dans la durée visée. Un écran que personne n'a le temps de lire n'a pas été
# montré : ce film-là ne montrait rien, et rien ne le disait.
#
# La vitesse ne se voit pas sur une image, elle se mesure : la durée rendue
# doit valoir la durée demandée. Au-delà de 5 % d'écart, on le dit en toutes
# lettres, avec la seule parade utile — refaire la prise sur une machine moins
# chargée, puisque les images perdues ne se rattrapent pas.
# ---------------------------------------------------------------------------
ecart="$(awk -v r="$duree_reelle" -v v="$duree" 'BEGIN { printf "%d", (v - r) * 100 / v }')"
if [ "${ecart#-}" -gt 5 ]; then
  echo
  echo "ATTENTION : le film dure ${duree_reelle} s pour ${duree} s filmées (${ecart} % d'écart)."
  echo "  simctl a perdu des images : le film est ACCÉLÉRÉ et ne se lit pas."
  echo "  Refaire la prise quand la machine est moins chargée."
fi

# La vidéo brute part : elle pèse plusieurs fois le film et ne sert plus.
rm -f "$brut"

cat <<FINI

VIDÉO : $final
  durée : $duree_reelle s
  poids : $poids
  journal de la marche : $journal

FINI
exige_du_disque 'à la fin'
