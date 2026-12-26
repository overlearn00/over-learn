#!/usr/bin/env bash
# =============================================================================
# SAUVEGARDE DE LA BASE — sur le Mac d'Ibrahima, et nulle part ailleurs.
#
#   bash scripts/sauvegarde-base.sh
#
# POURQUOI CE SCRIPT EXISTE. Le projet Supabase est sur le PLAN GRATUIT, et la
# documentation de Supabase est claire (lue le 2026-12-22,
# https://supabase.com/docs/guides/platform/backups) :
#
#   « We automatically back up all Pro, Team, and Enterprise Plan projects on a
#     daily basis. »
#   « We recommend that free tier plan projects regularly export their data
#     using the Supabase CLI db dump command […] and maintain off-site
#     backups. »
#
# Et sur https://supabase.com/docs/guides/platform/going-into-prod :
#
#   « Database backups are not available for download for Free Plan projects. »
#
# Il n'y a donc AUCUNE sauvegarde du côté de Supabase. Celle-ci est la seule.
#
# CE QU'ELLE NE PROTÈGE PAS, écrit ici et pas seulement dans la documentation :
#
#   1. JUSQU'À 24 HEURES DE DONNÉES PERDUES. Une sauvegarde par nuit, et pas de
#      restauration à l'instant près (« Pro, Team and Enterprise Plan projects
#      can enable PITR as an add-on », même page). Une base perdue à 23 h, ce
#      sont les réponses, les séries et les profils enfants de la journée.
#   2. CE N'EST PAS UNE SAUVEGARDE HORS SITE. Elle vit sur le même Mac que tout
#      le reste. Un vol, un incendie, un disque mort emportent la base et sa
#      copie. Supabase recommande explicitement « off-site backups » ; ce
#      script n'en fait pas, et le dire est tout ce qu'il peut faire.
#   3. LES FICHIERS DU STOCKAGE N'EN SONT PAS. Un export SQL porte les LIGNES
#      de `storage.objects`, pas les octets des fichiers. Les illustrations
#      téléversées depuis l'administration ne sont pas dans ce fichier.
#
# POURQUOI `pg_dump` ET NON `supabase db dump`, ALORS QUE LE BRIEF DEMANDAIT
# `supabase db dump`. Parce que `supabase db dump` EXIGE DOCKER : vérifié le
# 2026-12-22 avec le démon arrêté, la CLI 3.0.0 répond
# « DockerRunError: failed to connect to the docker API ». Le CLAUDE.md de ce
# projet dit que Docker ne sert qu'à WebODM, jamais au démarrage, jamais laissé
# ouvert — une sauvegarde nocturne qui réveille Docker Desktop chaque nuit est
# exactement ce que cette règle interdit. `pg_dump` fait la même chose, sans
# démon, et c'est d'ailleurs ce que `supabase db dump` appelle sous le capot.
#
# Deuxième raison, et elle compte autant : `supabase db dump` EXCLUT le schéma
# `auth` (vu dans sa sortie `--dry-run` : `--exclude-schema "…|auth|…"`). Un
# export sans `auth` n'est pas une sauvegarde — les comptes parents n'y sont
# pas, et `public.parents.id` référence `auth.users (id)`, donc la restauration
# échouerait sur la clé étrangère. Ce script dump `auth` AUSSI, et c'est
# précisément pour cela que le fichier produit est ce que ce dépôt a de plus
# sensible (voir « CE QUE CONTIENT LE FICHIER » plus bas).
#
# CE QUI N'EST PAS AUTOMATIQUE, ET POURQUOI. Ce script est versionné, mais
# personne ne l'installe à la place d'Ibrahima : ni agent `launchd`, ni cron,
# ni clé dans le Trousseau. `docs/sauvegarde.md` donne le `plist` d'exemple et
# la commande de chargement, à jouer par lui. Un agent `launchd` cassé écrit un
# rapport de plantage à chaque tentative et occupe la machine toute la nuit : ce
# n'est pas une chose qu'un agent pose sur l'ordinateur de quelqu'un d'autre.
#
# CE QUE CONTIENT LE FICHIER PRODUIT, nommément, parce qu'il faut le savoir
# avant de le déplacer quelque part :
#
#   - `auth.users` : les adresses électroniques des parents et les EMPREINTES
#     de leurs mots de passe ;
#   - `public.children` : les PRÉNOMS des enfants et leur niveau scolaire ;
#   - `public.consents` : qui a accepté quelles CGU, et quand ;
#   - tout le travail des enfants : tentatives, séries, badges.
#
# Ce fichier ne doit donc JAMAIS entrer dans le dépôt (`overlearn00/over-learn`
# est PUBLIC), ni dans iCloud, Dropbox ou un autre dossier synchronisé. Les
# deux barrières du § « REFUS » ci-dessous sont là pour cela, et le script
# refuse de tourner plutôt que d'écrire au mauvais endroit.
#
# LE MOT DE PASSE. Il est lu dans le TROUSSEAU à chaque exécution, jamais écrit
# dans un fichier, jamais dans ce dépôt, et aucun agent ne le connaît. Sans
# Trousseau, le script s'arrête : il n'a aucun repli, ni variable, ni fichier,
# ni invite.
#
#   LA SEULE CONCESSION, ÉCRITE ICI PLUTÔT QUE CACHÉE. Le brief demandait que
#   le mot de passe ne soit « jamais dans l'environnement d'un autre
#   processus ». `pg_dump` n'offre que trois entrées : `PGPASSWORD`
#   (environnement), une URL de connexion (ligne de commande, donc visible par
#   `ps` de toute la machine), ou `PGPASSFILE` (un fichier). libpq REFUSE un
#   `PGPASSFILE` qui n'est pas un fichier ordinaire — un tube nommé, qui
#   n'aurait rien laissé sur le disque, est ignoré en silence. Des trois,
#   `PGPASSWORD` est la moins mauvaise : rien sur le disque, et sur macOS
#   l'environnement d'un processus n'est pas lisible par un autre processus du
#   même utilisateur. Elle n'est posée que pour la commande `pg_dump`, pas
#   exportée dans le shell. C'est une concession, pas une conformité, et elle
#   est écrite en toutes lettres ici pour qu'on puisse la discuter.
#
# REFUS — ce script s'arrête AVANT d'écrire quoi que ce soit si :
#
#   - le dossier de destination est dans un dépôt Git, quel qu'il soit ;
#   - il est dans un dossier synchronisé (iCloud, Dropbox, Google Drive,
#     OneDrive) ;
#   - le Trousseau ne rend pas le mot de passe ;
#   - `pg_dump` est absent, ou trop ancien pour le serveur ;
#   - les cibles de `.github/cibles.json` ne visent plus la même base (il ne
#     saurait plus laquelle sauvegarder).
#
# ET IL N'EFFACE RIEN TANT QUE L'EXPORT DU JOUR N'EST PAS LISIBLE. La rotation
# ne tourne qu'après un contrôle qui ouvre vraiment le fichier (`pg_restore
# --list`) et y cherche les tables attendues. Une rotation qui tourne sur des
# exports vides détruit la seule copie valable — c'est le mode de panne le plus
# cruel d'une sauvegarde, et il arrive en silence.
# =============================================================================
set -Eeuo pipefail

# Le fichier produit n'est lisible que par son propriétaire, dès sa création :
# un `chmod` après coup laisse une fenêtre.
umask 077

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# -----------------------------------------------------------------------------
# RÉGLAGES — tous surchargeables par l'environnement, aucun n'est un secret.
#
# La destination par défaut est hors du dépôt, hors du Bureau et hors de tout
# dossier synchronisé. Le disque est chiffré par FileVault ; ce script ne sait
# pas le vérifier, et ne prétend pas le faire.
# -----------------------------------------------------------------------------
destination="${OL_SAUVEGARDE_DIR:-$HOME/Sauvegardes/over-learn}"
service_trousseau="${OL_TROUSSEAU_SERVICE:-over-learn-db}"
compte_trousseau="${OL_TROUSSEAU_COMPTE:-postgres}"
# Nombre de copies gardées. Ce ne sont pas des réglages de ménage : voir
# § CONSERVATION plus bas.
garder_quotidiennes="${OL_GARDER_QUOTIDIENNES:-7}"
garder_hebdomadaires="${OL_GARDER_HEBDOMADAIRES:-4}"

refus() {
  printf 'REFUS : %s\n' "$1" >&2
  shift || true
  for ligne in "$@"; do printf '        %s\n' "$ligne" >&2; done
  exit 1
}

# -----------------------------------------------------------------------------
# 1. LES OUTILS
# -----------------------------------------------------------------------------
command -v jq >/dev/null 2>&1 ||
  refus "jq est absent." "Il lit la référence du projet dans .github/cibles.json." 'brew install jq'

command -v security >/dev/null 2>&1 ||
  refus "la commande « security » est absente : ce script ne sait lire le mot de passe que dans le Trousseau de macOS."

command -v pg_dump >/dev/null 2>&1 ||
  refus "pg_dump est absent." \
    'Installer les outils clients PostgreSQL, par exemple :' \
    '  brew install postgresql@17' \
    "puis vérifier que pg_dump est sur le PATH de l'agent launchd (voir docs/sauvegarde.md)."

command -v pg_restore >/dev/null 2>&1 ||
  refus "pg_restore est absent : sans lui, impossible de CONTRÔLER l'export avant la rotation." \
    'Il vient avec les mêmes outils clients que pg_dump.'

# Le serveur est en Postgres 17 (`supabase/config.toml`, `major_version`). Un
# `pg_dump` plus ANCIEN que le serveur refuse de travailler ; un plus récent
# est la situation normale et recommandée.
version_pg_dump="$(pg_dump --version | sed -n 's/.*PostgreSQL) \([0-9]*\).*/\1/p')"
if [ -z "$version_pg_dump" ] || [ "$version_pg_dump" -lt 17 ]; then
  refus "pg_dump est en version « ${version_pg_dump:-inconnue} », et le serveur est en Postgres 17." \
    'pg_dump refuse de sauvegarder un serveur plus récent que lui : la sauvegarde serait vide ou tronquée.' \
    'Installer au moins la version 17 des outils clients.'
fi

# -----------------------------------------------------------------------------
# 2. QUELLE BASE
#
# La référence vient de la TABLE VERSIONNÉE des cibles, celle qui se relit en
# revue, et pas d'une variable d'environnement : une sauvegarde qui vise la
# mauvaise base est une sauvegarde qui n'existe pas. Si un jour les cibles ne
# partagent plus la même base, ce script s'arrête — il ne devinera pas laquelle
# porte les familles.
# -----------------------------------------------------------------------------
# `OL_TABLE_CIBLES` n'existe que pour `scripts/sauvegarde-base.test.sh`, qui a
# besoin de tables fabriquées. Ce n'est pas un secret, et une table bricolée ne
# change que la BASE VISÉE, jamais les barrières ci-dessous.
table="${OL_TABLE_CIBLES:-$racine/.github/cibles.json}"
[ -f "$table" ] || refus "$table est absent : rien ne dit quelle base sauvegarder."

ref="$(jq -r '.recette.ref_supabase // empty' "$table")"
[ -n "$ref" ] || refus "$table ne déclare aucune ref_supabase."

divergentes="$(jq -r --arg ref "$ref" '
  to_entries
  | map(select(.key | startswith("_") | not))
  | map(select(.value.ref_supabase != $ref))
  | map(.key) | join(", ")' "$table")"
if [ -n "$divergentes" ]; then
  refus "les cibles « $divergentes » ne visent plus la même base que la recette." \
    "Ce script ne sauvegarde QU'UNE base. Nommer ici celle qui porte les familles," \
    'ou le lancer une fois par base — mais ne pas le laisser en sauvegarder une au hasard.'
fi

case "$ref" in
  *[^a-z0-9]*) refus "« $ref » n'est pas une référence de projet Supabase (minuscules et chiffres)." ;;
esac

# L'hôte de connexion DIRECTE. Surchargeable, parce qu'une connexion directe
# chez Supabase est en IPv6 seulement : sur un réseau sans IPv6, il faut passer
# par le « session pooler » (port 5432), dont l'hôte se lit dans le tableau de
# bord → Connect. Voir docs/sauvegarde.md.
hote="${OL_PG_HOTE:-db.$ref.supabase.co}"
port="${OL_PG_PORT:-5432}"
utilisateur="${OL_PG_UTILISATEUR:-postgres}"

# -----------------------------------------------------------------------------
# 3. OÙ ÉCRIRE — LES DEUX BARRIÈRES
#
# Elles tournent AVANT la lecture du mot de passe et avant toute écriture —
# `mkdir` compris : un dossier de sauvegarde créé dans le dépôt, même vide,
# serait déjà une invitation. D'où le chemin absolu calculé SANS créer quoi que
# ce soit, et les contrôles joués une première fois dessus. Un export de
# `auth.users` commité dans un dépôt public est le pire accident possible de ce
# projet ; un export déposé dans iCloud en est la version lente.
# -----------------------------------------------------------------------------

# Chemin absolu d'un dossier qui n'existe pas encore : on remonte jusqu'au
# premier ancêtre existant, on le résout (`pwd -P` suit les liens symboliques,
# et c'est voulu — un lien vers iCloud ne doit pas passer la barrière), puis on
# recolle ce qui manquait.
chemin_absolu() {
  local vise="$1" existant reste=''
  case "$vise" in /*) ;; *) vise="$PWD/$vise" ;; esac
  existant="$vise"
  while [ ! -d "$existant" ]; do
    reste="$(basename "$existant")${reste:+/$reste}"
    existant="$(dirname "$existant")"
    [ "$existant" != '/' ] || break
  done
  printf '%s' "$(cd "$existant" && pwd -P)${reste:+/$reste}"
}

# (a) AUCUN DÉPÔT GIT SUR LE CHEMIN. On ne compare pas au dépôt courant : on
# remonte la hiérarchie et on refuse le moindre `.git` rencontré. Un dossier de
# sauvegarde dans un AUTRE dépôt serait tout aussi public un jour.
#
# (b) AUCUN DOSSIER SYNCHRONISÉ. Déposer ce fichier dans iCloud, c'est l'envoyer
# chez un tiers et le recopier sur chaque appareil connecté au même compte.
verifier_destination() {
  local vise="$1" dossier parent

  dossier="$vise"
  while :; do
    if [ -e "$dossier/.git" ]; then
      refus "« $vise » est dans un dépôt Git (« $dossier »)." \
        'Un export porte les adresses des parents et les prénoms des enfants, et' \
        'overlearn00/over-learn est un dépôt PUBLIC. Même dans un dépôt privé,' \
        "l'historique Git rendrait impossible l'effacement qu'un parent peut demander." \
        'Choisir un dossier hors de tout dépôt, par exemple ~/Sauvegardes/over-learn.'
    fi
    parent="$(dirname "$dossier")"
    [ "$parent" != "$dossier" ] || break
    dossier="$parent"
  done

  case "$vise" in
    */Library/Mobile\ Documents/* | */Library/CloudStorage/* | *iCloud* | *Dropbox* | *Google\ Drive* | *OneDrive*)
      refus "« $vise » est dans un dossier synchronisé." \
        'Une sauvegarde de données de mineurs ne part pas chez un tiers par recopie automatique.' \
        'Choisir un dossier local, par exemple ~/Sauvegardes/over-learn.'
      ;;
  esac
}

# Une fois sur le chemin VISÉ, avant d'exister…
verifier_destination "$(chemin_absolu "$destination")"

mkdir -p "$destination"
chmod 700 "$destination" 2>/dev/null || true
destination="$(cd "$destination" && pwd -P)"

# … et une seconde fois sur le chemin RÉSOLU, parce que la résolution peut
# révéler autre chose que ce qui était écrit (un lien symbolique posé entre les
# deux, un montage).
verifier_destination "$destination"

quotidiennes="$destination/quotidiennes"
hebdomadaires="$destination/hebdomadaires"
mkdir -p "$quotidiennes" "$hebdomadaires"
chmod 700 "$quotidiennes" "$hebdomadaires" 2>/dev/null || true

# -----------------------------------------------------------------------------
# 4. LE MOT DE PASSE, LU DANS LE TROUSSEAU
#
# `security find-generic-password -w` écrit le mot de passe sur la sortie
# standard et rien d'autre. Il n'est jamais affiché, jamais journalisé, jamais
# écrit : il vit dans une variable de CE shell, et dans l'environnement de la
# seule commande `pg_dump`.
#
# Pas de repli. Si le Trousseau ne répond pas, le script s'arrête : c'est le
# sens de « le script ne doit pas pouvoir être lancé sans Trousseau ».
# -----------------------------------------------------------------------------
if ! mot_de_passe="$(security find-generic-password \
  -s "$service_trousseau" -a "$compte_trousseau" -w 2>/dev/null)"; then
  refus "le Trousseau ne contient pas le mot de passe de la base." \
    "Attendu : service « $service_trousseau », compte « $compte_trousseau »." \
    'À poser UNE FOIS, par Ibrahima lui-même, avec cette commande — elle demande' \
    "le mot de passe sans le laisser dans l'historique du shell :" \
    "  security add-generic-password -s '$service_trousseau' -a '$compte_trousseau' -T /usr/bin/security -U -w" \
    'docs/sauvegarde.md § Étape 1 dit ce que « -T /usr/bin/security » autorise au juste.' \
    'Aucun agent ne connaît ce mot de passe, et aucun ne doit le connaître.'
fi
[ -n "$mot_de_passe" ] ||
  refus "le Trousseau a répondu, mais le mot de passe est VIDE pour « $service_trousseau »."

# -----------------------------------------------------------------------------
# 5. L'EXPORT
#
# Format `custom` (`-Fc`) : un seul fichier, compressé, et surtout RELISIBLE
# par `pg_restore --list` — c'est ce qui permet de contrôler l'export avant
# d'effacer quoi que ce soit. Un `.sql` en texte ne se contrôle qu'à l'œil.
#
# Les schémas pris, et pourquoi chacun :
#   public              le contenu, les familles, le travail des enfants ;
#   auth                les comptes parents. SANS LUI, LA RESTAURATION ÉCHOUE :
#                       public.parents.id référence auth.users (id) ;
#   storage             les LIGNES d'objets (pas les octets des fichiers) ;
#   supabase_migrations l'historique des migrations réellement appliquées,
#                       c'est-à-dire ce que cette base est au juste.
#
# Les schémas d'extension et d'infrastructure (`extensions`, `realtime`,
# `vault`, `pgsodium`…) ne sont pas pris : ils appartiennent à la plateforme,
# sont recréés par un projet neuf, et `pgsodium` porte des clés qu'on ne
# recopie pas sur un disque.
# -----------------------------------------------------------------------------
horodatage="$(date -u +%Y%m%d-%H%M%S)"
fichier="$quotidiennes/over-learn-$horodatage.dump"
journal="$(mktemp)"
nettoyer() { rm -f "$journal"; }
trap nettoyer EXIT

printf 'Sauvegarde de %s vers %s\n' "$ref" "$fichier"
printf '  hôte : %s:%s, utilisateur %s\n' "$hote" "$port" "$utilisateur"

# PGPASSWORD n'est posée que pour CETTE commande (affectation en tête de
# commande), pas exportée dans le shell.
if ! PGPASSWORD="$mot_de_passe" pg_dump \
  --host="$hote" \
  --port="$port" \
  --username="$utilisateur" \
  --dbname=postgres \
  --format=custom \
  --compress=6 \
  --no-password \
  --schema=public \
  --schema=auth \
  --schema=storage \
  --schema=supabase_migrations \
  --file="$fichier" \
  2>"$journal"; then
  # Le journal de pg_dump ne porte pas le mot de passe (il n'est jamais sur la
  # ligne de commande), mais il peut porter des noms de table : on l'affiche
  # parce qu'un échec sans sa raison ne se répare pas.
  printf 'ÉCHEC : pg_dump a refusé.\n' >&2
  sed 's/^/  /' "$journal" >&2
  rm -f "$fichier"
  cat >&2 <<'AIDE'

  Deux causes fréquentes :

    - « no route to host » ou « could not connect » : la connexion DIRECTE
      d'un projet Supabase est en IPv6 SEULEMENT. Sur un réseau sans IPv6,
      passer par le « session pooler » :
        OL_PG_HOTE=<hôte du pooler> OL_PG_UTILISATEUR=postgres.<ref> \
          bash scripts/sauvegarde-base.sh
      L'hôte se lit dans le tableau de bord Supabase → Connect → Session pooler.

    - « password authentication failed » : le mot de passe du Trousseau n'est
      plus celui de la base. Le remettre à jour dans Trousseau d'accès, jamais
      dans un fichier.

  AUCUNE SAUVEGARDE N'A ÉTÉ EFFACÉE : la rotation ne tourne qu'après un export
  contrôlé.
AIDE
  exit 1
fi

chmod 600 "$fichier"

# -----------------------------------------------------------------------------
# 6. LE CONTRÔLE, AVANT TOUTE SUPPRESSION
#
# Trois dents, de la plus grossière à la plus parlante :
#   - une taille plancher, qui attrape le fichier de zéro octet ;
#   - `pg_restore --list`, qui OUVRE vraiment l'archive : un fichier tronqué ou
#     corrompu échoue ici, et c'est le seul contrôle qui le voie ;
#   - la présence des tables attendues dans la table des matières. Un export
#     qui aurait réussi en ne prenant que `storage` serait vert pour les deux
#     premiers contrôles.
# -----------------------------------------------------------------------------
taille="$(wc -c <"$fichier" | tr -d ' ')"
if [ "$taille" -lt 20000 ]; then
  refus "l'export fait $taille octets, ce qui n'est pas une base." \
    "Le fichier est gardé pour examen : $fichier" \
    "AUCUNE sauvegarde ancienne n'a été effacée."
fi

if ! matieres="$(pg_restore --list "$fichier" 2>"$journal")"; then
  printf "REFUS : pg_restore n'arrive pas à lire l'archive qui vient d'être écrite.\n" >&2
  sed 's/^/  /' "$journal" >&2
  printf '        Le fichier est gardé pour examen : %s\n' "$fichier" >&2
  printf "        AUCUNE sauvegarde ancienne n'a été effacée.\n" >&2
  exit 1
fi

manquantes=''
for attendue in 'auth users' 'public children' 'public parents' 'public school_levels'; do
  set -- $attendue
  if ! printf '%s' "$matieres" | grep -qE "TABLE DATA $1 $2 "; then
    manquantes="$manquantes $1.$2"
  fi
done
if [ -n "$manquantes" ]; then
  refus "l'archive ne contient pas les tables attendues :$manquantes" \
    "Un export amputé est pire qu'une absence d'export : il passe pour une sauvegarde." \
    "Le fichier est gardé pour examen : $fichier" \
    "AUCUNE sauvegarde ancienne n'a été effacée."
fi

entrees="$(printf '%s' "$matieres" | grep -c ';' || true)"
printf '  export contrôlé : %s octets, %s entrées dans la table des matières\n' "$taille" "$entrees"

# -----------------------------------------------------------------------------
# 7. CONSERVATION — une règle, pas un ménage de disque
#
# Ces exports portent les prénoms d'enfants et les adresses de leurs parents.
# Les garder sans limite serait un manquement en soi : plus une copie vit
# longtemps, plus elle survit à l'effacement qu'un parent a le droit de
# demander, et plus elle a de chances de finir ailleurs. La règle tenue ici :
#
#   SEPT QUOTIDIENNES — une semaine pour s'apercevoir d'un dégât ;
#   QUATRE HEBDOMADAIRES — un mois pour un dégât qu'on n'a pas vu tout de suite ;
#   LE RESTE EST EFFACÉ, sans exception et sans archive « au cas où ».
#
# L'hebdomadaire est un LIEN DUR vers la quotidienne du jour : même contenu,
# aucun octet de plus sur le disque, et l'effacement de la quotidienne ne
# touche pas à l'hebdomadaire. Une copie est promue le lundi, ou dès qu'une
# semaine ISO n'a pas encore la sienne (une machine éteinte le lundi ne doit
# pas faire sauter un mois d'hebdomadaires).
# -----------------------------------------------------------------------------
semaine="$(date -u +%G-S%V)"
hebdo="$hebdomadaires/over-learn-$semaine.dump"
if [ ! -e "$hebdo" ]; then
  ln "$fichier" "$hebdo"
  printf '  promue hebdomadaire de la semaine %s\n' "$semaine"
fi

# `ls -t` puis `tail -n +N` : les plus récentes d'abord, on efface la queue.
# Les noms sont horodatés en UTC et ne portent ni espace ni accent.
effacer_au_dela() {
  local dossier="$1" garder="$2" nom="$3" trop
  trop="$(cd "$dossier" && ls -t -- *.dump 2>/dev/null | tail -n "+$((garder + 1))" || true)"
  if [ -z "$trop" ]; then
    printf '  %s : rien à effacer (au plus %s gardées)\n' "$nom" "$garder"
    return
  fi
  printf '%s\n' "$trop" | while IFS= read -r vieille; do
    [ -n "$vieille" ] || continue
    rm -f -- "$dossier/$vieille"
    printf '  %s : effacé %s (hors de la règle de conservation)\n' "$nom" "$vieille"
  done
}

effacer_au_dela "$quotidiennes" "$garder_quotidiennes" quotidiennes
effacer_au_dela "$hebdomadaires" "$garder_hebdomadaires" hebdomadaires

printf 'Sauvegarde terminée : %s\n' "$fichier"
printf "Rappel : jusqu'à 24 h de données peuvent manquer, et cette copie n'est PAS hors site.\n"
