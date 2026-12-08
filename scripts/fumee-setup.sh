#!/usr/bin/env bash
#
# Prépare le compte de fumée et pose les trois secrets du job `fumee`.
#
# À lancer UNE FOIS, par Ibrahima, dans son terminal :
#
#     bash scripts/fumee-setup.sh
#
# ----------------------------------------------------------------------------
# AUCUN AGENT NE VOIT, NE TAPE, NE FABRIQUE NI NE STOCKE LE MOT DE PASSE
#
# C'est la règle de `CLAUDE.md`, et ce script est écrit pour la tenir :
#
#   - le mot de passe et le code sont lus par `read -rs`. Rien ne s'affiche,
#     rien ne part dans l'historique du shell (`read` ne l'alimente pas), rien
#     n'est écrit sur le disque — pas de fichier temporaire, pas de « heredoc »,
#     qui en crée un ;
#   - rien de sensible ne passe en ARGUMENT de commande. Les arguments sont
#     visibles dans `ps` pour tout processus de la session. Mot de passe, code,
#     jeton et clé voyagent donc par l'ENTRÉE STANDARD, dans un fichier de
#     configuration que `curl` lit avec `--config -`, ou dans un tube vers
#     `gh secret set` ;
#   - les variables sont effacées à la sortie, même en cas d'erreur (`trap`) ;
#   - le script refuse de tourner avec la trace du shell allumée (`set -x`),
#     qui recopierait tout sur le terminal.
#
# Ce que le script NE FAIT PAS : il ne crée aucun compte, n'invente aucun mot
# de passe, n'utilise jamais la clé `service_role`, et n'ouvre jamais l'éditeur
# SQL. Tout passe par les fonctions déjà en place, appelées avec la clé
# publiable et le jeton du parent — exactement les droits d'un parent devant
# son navigateur (ADR 0064).
# ----------------------------------------------------------------------------

set -Eeuo pipefail

# La trace du shell recopierait le mot de passe sur le terminal.
case "$-" in
*x*)
  echo "Refus : la trace du shell (set -x) est allumée. Relancer sans." >&2
  exit 1
  ;;
esac

# ----------------------------------------------------------------------------
# CE QUI EST PUBLIC, ET POURQUOI C'EST ÉCRIT ICI
#
# L'identifiant du projet de Recette est déjà dans `docs/environnements.md` et
# dans `TACHES.md` : ce n'est pas un secret, et le fixer ici empêche le script
# de viser une autre base par accident — une base locale, par exemple.
#
# La clé publiable, elle, n'est PAS dans le dépôt. Elle est publique par
# construction (c'est la RLS qui protège les données, pas elle), mais on ne la
# recopie pas dans un fichier suivi : elle est lue dans l'environnement.
# ----------------------------------------------------------------------------
readonly PROJET='rpqlcqtzoeqyaajoxlrz'
readonly HOTE="https://${PROJET}.supabase.co"
readonly DEPOT='overlearn00/over-learn'
readonly ADRESSE="${1:-fumee.recette@example.com}"

mot_de_passe=''
code=''
jeton=''
cle=''

nettoyer() {
  unset mot_de_passe code jeton cle
}
trap nettoyer EXIT

echec() {
  echo >&2
  echo "ÉCHEC — $1" >&2
  exit 1
}

# ----------------------------------------------------------------------------
# 1. Les outils, et la clé publiable
# ----------------------------------------------------------------------------
for outil in curl jq gh; do
  command -v "$outil" >/dev/null 2>&1 || echec "« $outil » est introuvable. Installer : brew install $outil"
done

gh auth status >/dev/null 2>&1 || echec 'gh n'\''est pas connecté. Lancer : gh auth login'

gh repo view "$DEPOT" >/dev/null 2>&1 ||
  echec "Le compte gh connecté ne voit pas $DEPOT. Vérifier avec : gh auth status"

# La clé publiable : l'environnement d'abord, puis les fichiers que lisent déjà
# `scripts/env.mjs` et Next.js. Jamais le dépôt.
#
# ET LA CLÉ N'EST RETENUE QUE SI L'URL DU MÊME FICHIER EST CELLE DE LA RECETTE.
# `apps/web/.env.local` sert au développement et pointe normalement sur
# `http://127.0.0.1:54321`, avec la clé de la base LOCALE. Prise pour la
# Recette, cette clé fait répondre 401 — et le script annoncerait « mot de
# passe refusé », ce qui serait faux. On préfère ne rien trouver.
valeur_de() {
  sed -n "s/^$1=//p" "$2" | tail -n 1 | tr -d '"'\''' | tr -d '\r'
}

cle="${NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY:-}"
if [ -z "$cle" ]; then
  for fichier in apps/web/.env.local .env.local .env; do
    [ -f "$fichier" ] || continue
    url_du_fichier="$(valeur_de NEXT_PUBLIC_SUPABASE_URL "$fichier")"
    if [ "$url_du_fichier" != "$HOTE" ]; then
      echo "  $fichier ignoré : il vise « ${url_du_fichier:-rien} », pas la Recette."
      continue
    fi
    cle="$(valeur_de NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY "$fichier")"
    [ -n "$cle" ] && break
  done
fi

case "$cle" in
sb_publishable_*) : ;;
'')
  echec "La clé publiable du projet de Recette est introuvable.
  La copier depuis le tableau de bord Supabase (projet over-learn →
  Project Settings → API keys → clé « publishable »), puis relancer ainsi,
  sans la laisser dans l'historique :

      read -rs NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY
      export NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY
      bash scripts/fumee-setup.sh"
  ;;
*)
  echec "La valeur trouvée ne ressemble pas à une clé publiable (elle devrait commencer par « sb_publishable_ »).
  Une clé « secret » ne doit JAMAIS servir ici : elle contourne la RLS."
  ;;
esac

# ----------------------------------------------------------------------------
# UN APPEL À L'API, SANS RIEN METTRE EN ARGUMENT
#
# `curl --config -` lit son url, ses en-têtes et son corps sur l'entrée
# standard. Le fichier de configuration est construit dans une variable du
# shell et envoyé par un `printf` INTÉGRÉ à bash : aucun processus n'est créé,
# donc aucun argument n'existe, donc `ps` ne montre rien.
#
# Rend « code_http<RS>corps ».
# ----------------------------------------------------------------------------
appeler() {
  local url="$1" avec_jeton="$2" corps="${3-}" echappe config

  # UNE VALEUR DE CONFIGURATION CURL NE FRANCHIT PAS LA LIGNE.
  #
  # Un `jq` sans `-c` rend du JSON indenté, et curl refuse alors tout le
  # fichier avec « error encountered when reading a file » — un message qui ne
  # dit rien du vrai défaut. Le garde-fou est ici pour que le prochain appel
  # qui oublierait `-c` l'apprenne tout de suite.
  case "$corps" in
  *$'\n'*) echec 'Appel interne mal formé : le corps JSON doit tenir sur une seule ligne (jq -c).' ;;
  esac

  # Format d'un fichier de configuration curl : la valeur est entre
  # guillemets, et `\` comme `"` s'y échappent par un `\`.
  echappe="${corps//\\/\\\\}"
  echappe="${echappe//\"/\\\"}"

  config="url = \"${url}\"
header = \"apikey: ${cle}\"
header = \"Content-Type: application/json\"
header = \"Accept: application/json\"
silent
show-error
write-out = \"\\n%{http_code}\""

  if [ "$avec_jeton" = 'oui' ]; then
    config="${config}
header = \"Authorization: Bearer ${jeton}\""
  fi

  if [ -n "$corps" ]; then
    config="${config}
data = \"${echappe}\""
  fi

  local sortie
  sortie="$(printf '%s\n' "$config" | curl --config - || true)"

  # La dernière ligne est le code HTTP, le reste est le corps.
  printf '%s\x1e%s' "${sortie##*$'\n'}" "${sortie%$'\n'*}"
}

code_http() { printf '%s' "${1%%$'\x1e'*}"; }
reponse() { printf '%s' "${1#*$'\x1e'}"; }

# ----------------------------------------------------------------------------
# 2. Les deux valeurs qu'aucun agent ne connaîtra
# ----------------------------------------------------------------------------
echo "Compte de fumée : $ADRESSE"
echo "Base            : $HOTE"
echo "Dépôt           : $DEPOT"
echo
echo 'Rien de ce que vous tapez ne s'\''affiche, ne touche le disque, ni n'\''entre dans l'\''historique.'
echo

read -rsp 'Mot de passe du compte de fumée : ' mot_de_passe || true
echo
[ -n "$mot_de_passe" ] || echec 'Mot de passe vide — rien n'\''a été lu. Ce script se lance dans un terminal, pas dans un tube.'

read -rsp 'Code parental à poser (4 chiffres)  : ' code || true
echo
read -rsp 'Le même, pour éviter une faute       : ' code_bis || true
echo
if [ "$code" != "$code_bis" ]; then
  unset code_bis
  echec 'Les deux saisies du code diffèrent.'
fi
unset code_bis

case "$code" in
[0-9][0-9][0-9][0-9]) : ;;
*) echec 'Le code doit faire exactement 4 chiffres. La base en accepte 4 à 6 ; le test de fumée en attend 4.' ;;
esac

# ----------------------------------------------------------------------------
# 3. Connexion, par mot de passe, avec la clé publiable
# ----------------------------------------------------------------------------
echo
echo '— Connexion…'

# `jq -Rs` : l'entrée brute est AVALÉE puis rendue comme une chaîne JSON, donc
# correctement échappée quels que soient les caractères du mot de passe. Il
# arrive par un tube, jamais en argument.
identifiants="$(printf '%s' "$mot_de_passe" |
  jq -Rsc --arg courriel "$ADRESSE" '{email: $courriel, password: .}')" ||
  echec 'Impossible de construire la requête de connexion.'

resultat="$(appeler "${HOTE}/auth/v1/token?grant_type=password" non "$identifiants")"
unset identifiants
statut="$(code_http "$resultat")"
corps="$(reponse "$resultat")"

if [ "$statut" != '200' ]; then
  erreur="$(printf '%s' "$corps" | jq -r '.error_code // .error // .msg // .message // "inconnue"' 2>/dev/null || echo inconnue)"
  case "$erreur" in
  email_not_confirmed)
    echec "Le compte existe mais son adresse n'est pas confirmée, et « example.com » ne reçoit aucun courriel.
  Tableau de bord Supabase → Authentication → Users → $ADRESSE → confirmer l'adresse. Puis relancer."
    ;;
  invalid_credentials | invalid_grant)
    echec "Mot de passe refusé, ou compte inexistant (HTTP $statut).
  S'il existe : tableau de bord Supabase → Authentication → Users → $ADRESSE
  → « Reset password » ou « Send magic link », et choisissez le mot de passe.
  S'il n'existe pas : « Add user » → « Create new user », en cochant
  « Auto Confirm User ! », puisque « example.com » ne reçoit rien.
  Aucun agent ne fait cela pour vous : le mot de passe est à vous seul."
    ;;
  *)
    echec "La connexion a échoué (HTTP $statut, « $erreur »)."
    ;;
  esac
fi

jeton="$(printf '%s' "$corps" | jq -r '.access_token // empty')"
[ -n "$jeton" ] || echec 'La connexion a réussi mais aucun jeton n'\''est revenu.'
unset corps resultat
echo '  connecté.'

# ----------------------------------------------------------------------------
# 4. Le consentement, aux versions COURANTES
#
# `record_consent` refuse une version obsolète (OL005) : on lit donc les
# versions en base plutôt que d'en écrire une à la main.
# ----------------------------------------------------------------------------
echo '— Versions des textes juridiques…'

version_legale() {
  local type="$1" r s
  r="$(appeler "${HOTE}/rest/v1/rpc/current_legal_version" oui "{\"p_type\":\"${type}\"}")"
  s="$(code_http "$r")"
  [ "$s" = '200' ] || echec "Lecture de la version « $type » refusée (HTTP $s)."
  printf '%s' "$(reponse "$r")" | jq -r 'if . == null then "" else . end'
}

version_cgu="$(version_legale terms)"
version_vie_privee="$(version_legale privacy)"

if [ -z "$version_cgu" ] || [ -z "$version_vie_privee" ]; then
  echec 'Aucun texte juridique publié dans la Recette : le consentement ne peut pas être recueilli.
  Publier les CGU et la politique de confidentialité depuis l'\''admin, puis relancer.'
fi
echo "  CGU $version_cgu · confidentialité $version_vie_privee"

echo '— Consentement parental…'
consentement="$(jq -cn --arg t "$version_cgu" --arg p "$version_vie_privee" '{p_terms_version: $t, p_privacy_version: $p}')"
resultat="$(appeler "${HOTE}/rest/v1/rpc/record_consent" oui "$consentement")"
statut="$(code_http "$resultat")"
[ "$statut" = '200' ] || echec "Le consentement a été refusé (HTTP $statut) : $(reponse "$resultat")"
echo '  enregistré, horodaté sur l'\''horloge réelle.'

# ----------------------------------------------------------------------------
# 5. Le code parental
#
# `reset_parent_pin` et non `set_parent_pin` : il pose le code SANS demander
# l'ancien, à condition que la connexion par mot de passe ait moins de cinq
# minutes — c'est le cas, elle date de quelques secondes. `set_parent_pin`
# exigerait l'ancien code, et une erreur y compterait comme un essai manqué,
# jusqu'au verrou de quinze minutes.
# ----------------------------------------------------------------------------
echo '— Code parental…'

charge="$(printf '%s' "$code" | jq -Rsc '{p_new_pin: .}')" ||
  echec 'Impossible de construire la requête du code.'

resultat="$(appeler "${HOTE}/rest/v1/rpc/reset_parent_pin" oui "$charge")"
unset charge
statut="$(code_http "$resultat")"
if [ "$statut" != '200' ]; then
  echec "Le code parental a été refusé (HTTP $statut) : $(reponse "$resultat")"
fi
echo '  posé.'

# ----------------------------------------------------------------------------
# 6. La place libre, que le test exige
# ----------------------------------------------------------------------------
echo '— Profils enfants déjà présents…'
resultat="$(appeler "${HOTE}/rest/v1/children?select=id,first_name" oui)"
statut="$(code_http "$resultat")"
if [ "$statut" = '200' ]; then
  nombre="$(reponse "$resultat" | jq 'length')"
  echo "  $nombre profil(s)."
  if [ "$nombre" -ge 2 ]; then
    echo >&2
    echo "  ATTENTION : la limite est de deux profils. Sans place libre, le bouton" >&2
    echo "  « Ajouter un enfant » n'existe pas et le job échouera en le disant." >&2
    echo "  Supprimer un profil depuis le site avant de relancer le test." >&2
  fi
else
  echo "  lecture impossible (HTTP $statut) — à vérifier à la main."
fi

# ----------------------------------------------------------------------------
# 7. Les trois secrets, par un tube — jamais sur la ligne de commande
# ----------------------------------------------------------------------------
echo
echo '— Secrets GitHub…'

poser_secret() {
  # $1 = nom ; la valeur arrive sur l'entrée standard.
  gh secret set "$1" --repo "$DEPOT" >/dev/null ||
    echec "La pose du secret $1 a échoué."
  echo "  $1 posé."
}

printf '%s' "$ADRESSE" | poser_secret FUMEE_PARENT_EMAIL
printf '%s' "$mot_de_passe" | poser_secret FUMEE_PARENT_PASSWORD
printf '%s' "$code" | poser_secret FUMEE_PARENT_PIN

unset mot_de_passe code jeton

# ----------------------------------------------------------------------------
# 8. Relancer la dernière exécution de Recette, et dire si `fumee` est vert
# ----------------------------------------------------------------------------
echo
echo '— Relance de la dernière exécution de Recette…'

execution="$(gh run list --repo "$DEPOT" --workflow deploy.yml --branch main --limit 1 --json databaseId,conclusion --jq '.[0].databaseId')"
[ -n "$execution" ] || echec 'Aucune exécution de Recette trouvée sur main.'

if ! gh run rerun "$execution" --repo "$DEPOT" --failed >/dev/null 2>&1; then
  gh run rerun "$execution" --repo "$DEPOT" >/dev/null ||
    echec "Impossible de relancer l'exécution $execution."
fi
echo "  exécution $execution relancée."
echo '  (jusqu'\''à une quinzaine de minutes : installation, navigateur, un parcours)'

fin=$((SECONDS + 1500))
etat=''
while [ "$SECONDS" -lt "$fin" ]; do
  etat="$(gh run view "$execution" --repo "$DEPOT" --json jobs \
    --jq '.jobs[] | select(.name=="fumee") | "\(.status)/\(.conclusion // "—")"' 2>/dev/null || true)"
  case "$etat" in
  completed/*) break ;;
  esac
  sleep 20
done

echo
case "$etat" in
completed/success)
  echo 'fumee : VERT. Les deux parcours ont été joués sur le site en ligne.'
  ;;
completed/*)
  echo "fumee : ROUGE (${etat#completed/}). Le journal, et le rapport Playwright en pièce jointe :"
  echo "  gh run view $execution --repo $DEPOT --log-failed"
  exit 1
  ;;
*)
  echo "fumee : toujours en cours après vingt-cinq minutes (« ${etat:-inconnu} »). À suivre :"
  echo "  gh run view $execution --repo $DEPOT"
  exit 1
  ;;
esac
