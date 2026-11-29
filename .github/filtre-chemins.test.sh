#!/usr/bin/env bash
# =============================================================================
# LE TEST DU FILTRE — il tourne sur un Mac, sans GitHub Actions.
#
#   bash .github/filtre-chemins.test.sh
#
# Pourquoi ce fichier existe : la pull request qui a introduit ce filtre n'a pu
# être vérifiée par AUCUNE exécution d'Actions (facturation bloquée le
# 2026-11-29). Un filtre de chemins qui se trompe ne casse rien de visible — il
# saute silencieusement une vérification. Il fallait donc pouvoir le relire
# autrement qu'en le lisant.
#
# Chaque cas est un changement plausible, pas une combinaison inventée. Deux
# viennent de vraies pull requests du dépôt.
# =============================================================================
set -uo pipefail

ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
filtre="$ici/filtre-chemins.sh"

echecs=0
total=0

verifier() {
  local titre="$1" chemins="$2" attendu="$3" obtenu
  total=$((total + 1))
  obtenu="$(printf '%s\n' "$chemins" | bash "$filtre")"
  obtenu="${obtenu//$'\n'/ }"
  if [ "$obtenu" = "$attendu" ]; then
    printf '  ok   %-44s %s\n' "$titre" "$obtenu"
  else
    printf '  NON  %-44s %s  (attendu : %s)\n' "$titre" "$obtenu" "$attendu"
    echecs=$((echecs + 1))
  fi
}

echo "Filtre de chemins — ce qu'un changement déclenche"
echo

echo 'Ce qui doit SAUTER le navigateur :'
verifier 'documentation seule' \
  $'docs/adr/0056-moins-de-minutes.md\nTACHES.md' \
  'web=false ios=false'
verifier 'un .md ailleurs que dans docs/' \
  $'apps/web/README.md' \
  'web=false ios=false'
verifier 'gabarit de pull request' \
  $'.github/PULL_REQUEST_TEMPLATE.md' \
  'web=false ios=false'
verifier 'apps/ios seul (non testé : pas de dossier)' \
  $'apps/ios/Overlearn/OverlearnApp.swift' \
  'web=false ios=true'
verifier 'apps/ios + sa documentation' \
  $'apps/ios/Overlearn/Reglages.swift\ndocs/plan-ios.md' \
  'web=false ios=true'

echo
echo 'Ce qui doit TOUT faire tourner :'
verifier 'les workflows eux-mêmes' \
  $'.github/workflows/ci.yml' \
  'web=true ios=true'
verifier 'un .md DANS .github/workflows/' \
  $'.github/workflows/README.md' \
  'web=true ios=true'
verifier 'le filtre lui-même' \
  $'.github/filtre-chemins.sh' \
  'web=true ios=true'
verifier 'les tokens (ils produisent Tokens.swift)' \
  $'packages/design-tokens/tokens.json' \
  'web=true ios=true'
verifier 'le repli français' \
  $'packages/i18n/fallback.fr.json' \
  'web=true ios=true'

echo
echo 'Ce qui n'\''est JAMAIS de la documentation :'
verifier 'une migration' \
  $'supabase/migrations/20261129000000_x.sql' \
  'web=true ios=false'
verifier 'un README sous supabase/' \
  $'supabase/README.md' \
  'web=true ios=false'
verifier 'un README sous packages/' \
  $'packages/db/README.md' \
  'web=true ios=false'
verifier 'un paquet partagé' \
  $'packages/db/src/database.types.ts' \
  'web=true ios=false'

echo
echo 'Code web ordinaire :'
verifier 'une page' \
  $'apps/web/app/(famille)/cours/page.tsx' \
  'web=true ios=false'
verifier 'la configuration de la racine' \
  $'pnpm-workspace.yaml' \
  'web=true ios=false'
verifier '.github hors workflows' \
  $'.github/CODEOWNERS' \
  'web=true ios=false'

echo
echo 'Deux vraies pull requests du dépôt :'
# Exécution 46211577025 (PR #31, phase I0) : « documentation » en apparence,
# mais `.prettierignore` a bougé, donc `e2e` a tourné — neuf minutes facturées.
# Le filtre le refait, et c'est le bon comportement : un fichier de
# configuration n'est pas un texte.
verifier 'PR #31 — docs iOS + .prettierignore' \
  $'docs/adr/0054-ci-ios-job-filtre-puis-xcode-cloud.md\ndocs/plan-ios.md\nTACHES.md\n.prettierignore' \
  'web=true ios=false'
# Exécution 43036020152 (recette manuelle) : documentation seule, `e2e` sauté.
verifier 'docs/recette-manuelle — documentation seule' \
  $'docs/recette-manuelle-2026-11-11.md\nTACHES.md' \
  'web=false ios=false'

echo
if [ "$echecs" -eq 0 ]; then
  printf '%d cas, tous conformes.\n' "$total"
  exit 0
fi
printf '%d cas, %d NON conformes.\n' "$total" "$echecs"
exit 1
