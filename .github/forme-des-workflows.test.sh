#!/usr/bin/env bash
# =============================================================================
# LA FORME DES WORKFLOWS — un contrôle mécanique, sans GitHub Actions.
#
#   bash .github/forme-des-workflows.test.sh
#
# Pourquoi ce fichier existe. Dans la PR qui a introduit le saut de
# vérification (ADR 0056), une ligne `run: supabase stop` a été PERDUE en
# recomposant `ci.yml` : l'étape gardait son `name` et son `if`, et rien
# d'autre. GitHub valide un fichier de workflow EN ENTIER et refuse une étape
# sans `run` ni `uses` (« Required property is missing: run ») : la CI aurait
# échoué au démarrage dès la reprise de la facturation, sur CHAQUE pull
# request, pas seulement sur celle-là. Personne ne l'avait vue en relisant,
# parce qu'une ligne manquante ne ressemble à rien.
#
# Le défaut a été trouvé par une passe mécanique sur les deux fichiers. Elle
# coûte une seconde, elle ne demande ni Actions ni dépendance, et c'est la
# seule validation disponible quand les minutes sont bloquées. Donc elle vit
# ici, à côté de `filtre-chemins.test.sh`.
#
# Ce qu'elle vérifie, et c'est tout — ce n'est pas un validateur de schéma :
#
#   1. toute étape (`- name:` / `- uses:` / `- run:`) a un `run` OU un `uses` ;
#   2. aucune étape n'a les deux (GitHub refuse) ;
#   3. tout job a un `runs-on` OU un `uses` (un job appelant un workflow) ;
#   4. aucun identifiant de job n'est en double (le second écraserait le
#      premier en silence).
#
# Portée : le contrôle suit l'indentation de ces deux fichiers — jobs à deux
# espaces, étapes à six — celle que `pnpm format:check` impose déjà. Un
# workflow écrit autrement passerait sans être vraiment contrôlé, ce qui est
# acceptable pour deux fichiers formatés par Prettier, et à savoir si un
# troisième arrive.
#
# Volontairement en `awk` et `grep` : ces fichiers décrivent les barrières du
# projet, et leur contrôle ne doit pas dépendre d'un `pnpm install`.
# =============================================================================
set -uo pipefail

ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echecs=0

# Deux repères pour lire le programme `awk` ci-dessous, dont les commentaires
# ne peuvent pas porter d'apostrophe (il est entre guillemets simples) :
#
# - `cloturer()` ferme l'étape courante et signale ses manques avant qu'une
#   nouvelle étape, ou un nouveau job, ne commence. Une étape commence à
#   « six espaces, un tiret » ;
# - les clés à deux espaces n'existent pas qu'en dessous de `jobs:` — `on:` a
#   les siennes (`pull_request:`, `push:`). D'où le drapeau `dans_jobs`, sans
#   lequel `pull_request` serait pris pour un job sans `runs-on`.
for fichier in "$ici"/workflows/*.yml; do
  nom="$(basename "$fichier")"
  printf 'Forme de %s\n' "$nom"

  sortie="$(
    awk -v nom="$nom" '
      function cloturer() {
        if (dans_etape) {
          if (!a_run && !a_uses)
            printf "  MANQUE   %s:%d  étape sans `run` ni `uses` (%s)\n", nom, ligne_etape, titre
          if (a_run && a_uses)
            printf "  LES DEUX %s:%d  étape avec `run` ET `uses` (%s)\n", nom, ligne_etape, titre
        }
        dans_etape = 0; a_run = 0; a_uses = 0; titre = ""
      }

      /^jobs:[[:space:]]*$/ { dans_jobs = 1; next }

      dans_jobs && /^  [A-Za-z_][A-Za-z0-9_-]*:[[:space:]]*$/ {
        cloturer()
        if (job != "") {
          if (!job_runs_on && !job_uses)
            printf "  MANQUE   %s:%d  job `%s` sans `runs-on` ni `uses`\n", nom, ligne_job, job
        }
        gsub(/[: ]/, "", $0)
        job = $0
        ligne_job = NR
        job_runs_on = 0; job_uses = 0
        if (job in vus)
          printf "  DOUBLON  %s:%d  identifiant de job `%s` déjà défini ligne %d\n", nom, NR, job, vus[job]
        else
          vus[job] = NR
        next
      }

      /^    runs-on:/ { job_runs_on = 1; next }
      /^    uses:/    { job_uses = 1; next }

      /^      - / {
        cloturer()
        dans_etape = 1
        ligne_etape = NR
        titre = $0
        sub(/^      - /, "", titre)
        if ($0 ~ /^      - uses:/) a_uses = 1
        if ($0 ~ /^      - run:/)  a_run  = 1
        next
      }

      dans_etape && /^        uses:/ { a_uses = 1; next }
      dans_etape && /^        run:/  { a_run  = 1; next }

      END {
        cloturer()
        if (job != "" && !job_runs_on && !job_uses)
          printf "  MANQUE   %s:%d  job `%s` sans `runs-on` ni `uses`\n", nom, ligne_job, job
      }
    ' "$fichier"
  )"

  if [ -n "$sortie" ]; then
    printf '%s\n' "$sortie"
    echecs=$((echecs + 1))
  else
    etapes="$(grep -cE '^      - ' "$fichier")"
    jobs="$(sed -n '/^jobs:/,$p' "$fichier" \
      | grep -cE '^  [A-Za-z_][A-Za-z0-9_-]*:[[:space:]]*$')"
    printf '  ok   %s jobs, %s étapes, toutes complètes\n' "$jobs" "$etapes"
  fi
done

echo
if [ "$echecs" -eq 0 ]; then
  echo 'Les deux workflows sont bien formés.'
  exit 0
fi
printf '%d fichier(s) mal formé(s). GitHub refuserait le workflow EN ENTIER.\n' "$echecs"
exit 1
