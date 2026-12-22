#!/usr/bin/env bash
# =============================================================================
# LES BARRIÈRES DE LA SAUVEGARDE — on les voit REFUSER.
#
#   bash scripts/sauvegarde-base.test.sh
#
# Un contrôle de sécurité qu'on n'a jamais vu refuser n'est pas un contrôle :
# c'est une affirmation. `scripts/sauvegarde-base.sh` écrit un fichier qui
# porte les adresses des parents et les prénoms des enfants, et il efface des
# sauvegardes. Ses deux promesses — « jamais dans le dépôt ni dans un dossier
# synchronisé » et « rien n'est effacé tant que l'export n'est pas lisible » —
# sont donc mises à l'épreuve ici, une par une.
#
# AUCUNE CONNEXION, AUCUN MOT DE PASSE, AUCUNE BASE. `pg_dump`, `pg_restore`
# et `security` sont remplacés par des doublures sur le PATH, dont ce test
# décide la réponse. Le vrai `pg_dump` n'est jamais appelé, donc la base
# distante n'est jamais jointe — ce test tourne aussi bien en CI que sur une
# machine sans Postgres (et `security` n'existe pas sous Linux : c'est l'une
# des raisons des doublures).
#
# Ce que chaque cas prouve est écrit à côté de lui.
# =============================================================================
set -uo pipefail

ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$ici/sauvegarde-base.sh"
bac="$(mktemp -d)"
trap 'rm -rf "$bac"' EXIT

echecs=0
cas=0

# -----------------------------------------------------------------------------
# LES DOUBLURES
#
# `pg_dump`   : écrit ce que le cas lui demande d'écrire (variable DOUBLURE_
#               DUMP : `archive`, `vide`, ou `echec`).
# `pg_restore`: rend une table des matières complète, ou amputée, selon
#               DOUBLURE_RESTORE (`complete`, `ampute`, `illisible`).
# `security`  : rend un mot de passe, ou rien (DOUBLURE_TROUSSEAU).
#
# Les doublures ne reçoivent JAMAIS de mot de passe : il n'y en a pas dans ce
# test, et `PGPASSWORD` y vaut la chaîne que `security` a rendue — « bidon ».
# -----------------------------------------------------------------------------
doublures="$bac/bin"
mkdir -p "$doublures"

cat >"$doublures/pg_dump" <<'DOUBLURE'
#!/usr/bin/env bash
if [ "${1:-}" = '--version' ]; then
  echo "pg_dump (PostgreSQL) ${DOUBLURE_VERSION:-17.4}"
  exit 0
fi
cible=''
for argument in "$@"; do
  case "$argument" in
    --file=*) cible="${argument#--file=}" ;;
  esac
done
case "${DOUBLURE_DUMP:-archive}" in
  echec)
    echo 'pg_dump: error: connection to server failed' >&2
    exit 1
    ;;
  vide) : >"$cible" ;;
  *)
    # Un fichier au-dessus du plancher de 20 000 octets, pour que seul le
    # contrôle visé par le cas puisse refuser.
    head -c 40000 /dev/zero | tr '\0' 'x' >"$cible"
    ;;
esac
exit 0
DOUBLURE

cat >"$doublures/pg_restore" <<'DOUBLURE'
#!/usr/bin/env bash
if [ "${1:-}" = '--version' ]; then
  echo "pg_restore (PostgreSQL) ${DOUBLURE_VERSION:-17.4}"
  exit 0
fi
case "${DOUBLURE_RESTORE:-complete}" in
  illisible)
    echo 'pg_restore: error: did not find magic string in file header' >&2
    exit 1
    ;;
  ampute)
    echo '; Archive created at 2026-12-22'
    echo '201; 0 16500 TABLE DATA public school_levels postgres'
    ;;
  *)
    echo '; Archive created at 2026-12-22'
    echo '198; 0 16400 TABLE DATA auth users supabase_auth_admin'
    echo '199; 0 16450 TABLE DATA public parents postgres'
    echo '200; 0 16460 TABLE DATA public children postgres'
    echo '201; 0 16500 TABLE DATA public school_levels postgres'
    ;;
esac
exit 0
DOUBLURE

cat >"$doublures/security" <<'DOUBLURE'
#!/usr/bin/env bash
case "${DOUBLURE_TROUSSEAU:-present}" in
  absent) exit 44 ;;
  vide) printf '' ;;
  *) printf 'bidon' ;;
esac
exit 0
DOUBLURE

chmod +x "$doublures/pg_dump" "$doublures/pg_restore" "$doublures/security"

# Une table de cibles normale : une seule base, les deux cibles d'accord.
table_normale="$bac/cibles-normales.json"
cat >"$table_normale" <<'TABLE'
{
  "recette": { "ref_supabase": "rpqlcqtzoeqyaajoxlrz" },
  "production": { "ref_supabase": "rpqlcqtzoeqyaajoxlrz" }
}
TABLE

# Et une table où les cibles ne visent plus la même base.
table_divergente="$bac/cibles-divergentes.json"
cat >"$table_divergente" <<'TABLE'
{
  "recette": { "ref_supabase": "rpqlcqtzoeqyaajoxlrz" },
  "production": { "ref_supabase": "zzzzzzzzzzzzzzzzzzzz" }
}
TABLE

# -----------------------------------------------------------------------------
# jouer <attendu-dans-la-sortie> <destination> [VARIABLE=valeur ...]
#
# Lance le script avec les doublures en tête du PATH et vérifie qu'il REFUSE en
# le disant. Un refus muet, ou un succès, est un échec du test.
# -----------------------------------------------------------------------------
jouer_refus() {
  local titre="$1" attendu="$2" destination="$3"
  shift 3
  cas=$((cas + 1))
  local sortie code
  sortie="$(env "PATH=$doublures:$PATH" \
    OL_SAUVEGARDE_DIR="$destination" \
    OL_TABLE_CIBLES="$table_normale" \
    "$@" bash "$script" 2>&1)"
  code=$?
  if [ "$code" -eq 0 ]; then
    printf '  RATÉ     %s : le script a RÉUSSI alors qu-il devait refuser\n' "$titre"
    echecs=$((echecs + 1))
    return
  fi
  if ! printf '%s' "$sortie" | grep -q -- "$attendu"; then
    printf '  MESSAGE  %s : refus (code %s), mais sans dire « %s »\n' "$titre" "$code" "$attendu"
    printf '%s\n' "$sortie" | sed 's/^/           /'
    echecs=$((echecs + 1))
    return
  fi
  printf '  refus    %s\n' "$titre"
}

printf 'Les barrières de scripts/sauvegarde-base.sh\n'

# ------------------------------------------------------------------- barrière 1
# LE DÉPÔT. C'est le pire accident possible : overlearn00/over-learn est public,
# et un export porte `auth.users`. On essaie le dépôt lui-même, puis un dépôt
# quelconque fabriqué pour l'occasion — la barrière remonte la hiérarchie, elle
# ne compare pas au dépôt courant.
depot_bidon="$bac/un-autre-depot"
mkdir -p "$depot_bidon/.git" "$depot_bidon/sauvegardes/dedans"
jouer_refus 'destination dans CE dépôt' 'dépôt Git' "$ici/../sauvegardes-test"
jouer_refus "destination dans un AUTRE dépôt" 'dépôt Git' "$depot_bidon/sauvegardes/dedans"

# ------------------------------------------------------------------- barrière 2
# LES DOSSIERS SYNCHRONISÉS. iCloud recopie chez un tiers et sur chaque appareil
# du compte. Les quatre formes rencontrées sur un Mac sont essayées.
jouer_refus 'iCloud (Mobile Documents)' 'dossier synchronisé' \
  "$bac/Library/Mobile Documents/com~apple~CloudDocs/sauvegardes"
jouer_refus 'CloudStorage (Dropbox, Drive, OneDrive montés par macOS)' 'dossier synchronisé' \
  "$bac/Library/CloudStorage/Dropbox/sauvegardes"
jouer_refus 'un dossier Dropbox classique' 'dossier synchronisé' "$bac/Dropbox/over-learn"
jouer_refus 'un dossier OneDrive' 'dossier synchronisé' "$bac/OneDrive/over-learn"

# ------------------------------------------------------------------- barrière 3
# LE TROUSSEAU. Sans lui, pas de sauvegarde : c'est voulu. Aucun repli par
# variable, par fichier ni par invite.
jouer_refus 'Trousseau sans la clé' 'Trousseau ne contient pas' "$bac/ok-trousseau-absent" \
  DOUBLURE_TROUSSEAU=absent
jouer_refus 'Trousseau qui rend une valeur vide' 'mot de passe est VIDE' "$bac/ok-trousseau-vide" \
  DOUBLURE_TROUSSEAU=vide

# ------------------------------------------------------------------- barrière 4
# UN pg_dump TROP ANCIEN. Il refuserait le serveur, ou rendrait un export
# tronqué — et un export tronqué passe pour une sauvegarde.
jouer_refus 'pg_dump plus ancien que le serveur' 'version' "$bac/ok-vieux-pg-dump" \
  DOUBLURE_VERSION=15.6

# ------------------------------------------------------------------- barrière 5
# DEUX BASES. Le script en sauvegarde une : il doit s'arrêter plutôt que d'en
# choisir une au hasard.
cas=$((cas + 1))
sortie="$(env "PATH=$doublures:$PATH" \
  OL_SAUVEGARDE_DIR="$bac/ok-deux-bases" \
  OL_TABLE_CIBLES="$table_divergente" \
  bash "$script" 2>&1)"
if [ $? -eq 0 ] || ! printf '%s' "$sortie" | grep -q 'ne visent plus la même base'; then
  printf '  RATÉ     deux cibles sur deux bases : pas refusé, ou sans le dire\n'
  echecs=$((echecs + 1))
else
  printf '  refus    deux cibles sur deux bases différentes\n'
fi

# =============================================================================
# LA ROTATION NE TOURNE PAS SUR UN EXPORT DOUTEUX
#
# C'est le mode de panne le plus cruel d'une sauvegarde : l'export du jour est
# vide ou illisible, la rotation tourne quand même, et au bout de sept nuits la
# dernière copie valable a disparu — en vert, sans une ligne d'erreur. Les trois
# cas ci-dessous partent tous d'un dossier qui contient DÉJÀ huit quotidiennes,
# donc une de trop : si la rotation tournait, elle en effacerait une.
# =============================================================================
printf '\nLa rotation ne touche à rien tant que l-export n-est pas contrôlé\n'

preparer_huit() {
  local dossier="$1" i
  rm -rf "$dossier"
  mkdir -p "$dossier/quotidiennes" "$dossier/hebdomadaires"
  for i in 1 2 3 4 5 6 7 8; do
    printf 'ancienne sauvegarde %s' "$i" >"$dossier/quotidiennes/over-learn-2026120$i-000000.dump"
  done
}

compter() { ls -1 "$1"/*.dump 2>/dev/null | wc -l | tr -d ' '; }

rotation_intouchee() {
  local titre="$1" attendu="$2" dossier="$bac/rotation-$3"
  shift 3
  cas=$((cas + 1))
  preparer_huit "$dossier"
  local avant sortie
  avant="$(compter "$dossier/quotidiennes")"
  sortie="$(env "PATH=$doublures:$PATH" \
    OL_SAUVEGARDE_DIR="$dossier" \
    OL_TABLE_CIBLES="$table_normale" \
    "$@" bash "$script" 2>&1)"
  local apres
  # Les anciennes seules comptent : l-export du jour, s-il a été écrit, est
  # gardé pour examen et s-ajoute au compte.
  apres="$(ls -1 "$dossier"/quotidiennes/over-learn-2026120*.dump 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$apres" != "$avant" ]; then
    printf '  EFFACÉ   %s : %s anciennes avant, %s après. La rotation a tourné sur un export douteux.\n' \
      "$titre" "$avant" "$apres"
    echecs=$((echecs + 1))
    return
  fi
  if ! printf '%s' "$sortie" | grep -q -- "$attendu"; then
    printf '  MESSAGE  %s : rien effacé, mais le script ne dit pas « %s »\n' "$titre" "$attendu"
    printf '%s\n' "$sortie" | sed 's/^/           /'
    echecs=$((echecs + 1))
    return
  fi
  printf '  intact   %s (8 anciennes, toujours 8)\n' "$titre"
}

rotation_intouchee 'pg_dump échoue' "AUCUNE SAUVEGARDE N'A ÉTÉ EFFACÉE" echec DOUBLURE_DUMP=echec
rotation_intouchee 'export de zéro octet' "n'est pas une base" vide DOUBLURE_DUMP=vide
rotation_intouchee 'archive illisible' "pg_restore n'arrive pas à lire" illisible DOUBLURE_RESTORE=illisible
rotation_intouchee 'archive amputée (auth.users absent)' 'ne contient pas les tables attendues' ampute DOUBLURE_RESTORE=ampute

# =============================================================================
# ET QUAND TOUT VA BIEN : LA RÈGLE DE CONSERVATION S'APPLIQUE
#
# Sept quotidiennes, quatre hebdomadaires, le reste effacé. On part de huit
# anciennes : avec celle du jour, neuf — il doit en rester sept.
# =============================================================================
printf '\nLa règle de conservation, quand l-export est bon\n'

cas=$((cas + 1))
bon="$bac/rotation-nominale"
preparer_huit "$bon"
sortie="$(env "PATH=$doublures:$PATH" \
  OL_SAUVEGARDE_DIR="$bon" \
  OL_TABLE_CIBLES="$table_normale" \
  bash "$script" 2>&1)"
code=$?
restantes="$(compter "$bon/quotidiennes")"
hebdos="$(compter "$bon/hebdomadaires")"
if [ "$code" -ne 0 ]; then
  printf '  RATÉ     export correct : le script a échoué (code %s)\n' "$code"
  printf '%s\n' "$sortie" | sed 's/^/           /'
  echecs=$((echecs + 1))
elif [ "$restantes" != '7' ]; then
  printf '  RATÉ     export correct : %s quotidiennes gardées au lieu de 7\n' "$restantes"
  echecs=$((echecs + 1))
elif [ "$hebdos" != '1' ]; then
  printf "  RATÉ     export correct : %s hebdomadaire(s) au lieu d'une\n" "$hebdos"
  echecs=$((echecs + 1))
else
  printf '  ok       9 exports, 7 gardés, 1 hebdomadaire promue\n'
fi

# L'hebdomadaire est un LIEN DUR : elle survit à l'effacement de la quotidienne
# dont elle vient, sans occuper un octet de plus. On le vérifie par le nombre de
# liens du fichier, et par le fait que son contenu reste lisible après.
cas=$((cas + 1))
hebdo="$(ls -1 "$bon"/hebdomadaires/*.dump 2>/dev/null | head -1)"
if [ -z "$hebdo" ]; then
  printf '  RATÉ     aucune hebdomadaire à vérifier\n'
  echecs=$((echecs + 1))
else
  liens="$(stat -f '%l' "$hebdo" 2>/dev/null || stat -c '%h' "$hebdo")"
  taille_hebdo="$(wc -c <"$hebdo" | tr -d ' ')"
  rm -f "$bon"/quotidiennes/*.dump
  taille_apres="$(wc -c <"$hebdo" | tr -d ' ')"
  if [ "$liens" -lt 2 ]; then
    printf "  RATÉ     l'hebdomadaire n'est pas un lien dur (%s lien)\n" "$liens"
    echecs=$((echecs + 1))
  elif [ "$taille_apres" != "$taille_hebdo" ]; then
    printf '  RATÉ     %s octets avant effacement des quotidiennes, %s après\n' \
      "$taille_hebdo" "$taille_apres"
    echecs=$((echecs + 1))
  else
    printf '  ok       hebdomadaire = lien dur, intacte après effacement des quotidiennes\n'
  fi
fi

printf '\n'
if [ "$echecs" -eq 0 ]; then
  printf '%s cas, tous conformes. La sauvegarde refuse le dépôt, les dossiers\n' "$cas"
  printf "synchronisés et l'absence de Trousseau, et elle n'efface rien tant que\n"
  printf "l'export du jour n'a pas été ouvert et reconnu.\n"
  exit 0
fi
printf '%s cas, %s échec(s).\n' "$cas" "$echecs"
printf "Tant que c'est le cas, la sauvegarde peut écrire dans un dépôt public ou\n"
printf 'effacer la dernière copie valable. Ne pas fusionner.\n'
exit 1
