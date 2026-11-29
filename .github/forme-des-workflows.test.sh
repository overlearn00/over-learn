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
#      premier en silence) ;
#   5. dans `ci.yml` seulement : chaque job porte la garde de brouillon
#      (`github.event.pull_request.draft`). Mode gratuit, ADR 0057 — un job
#      ajouté sans elle tournerait sur chaque poussée d'un brouillon. Il ne
#      casserait rien de visible : il dépenserait, en silence, le quota du mois.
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

# -----------------------------------------------------------------------------
# 5. La garde de brouillon, dans `ci.yml` et seulement là.
#
# `deploy.yml` se déclenche sur `push: main` : il n'a pas de pull request, donc
# pas de brouillon, donc rien à garder.
#
# Les lignes de COMMENTAIRE sont écartées (`/^[[:space:]]*#/`) : le long
# commentaire qui explique la garde, et celui qui précède chaque job, parlent
# tous les deux de `pull_request.draft`. Comptés, ils feraient passer le
# contrôle sur un job qui ne porte rien.
# -----------------------------------------------------------------------------
fichier="$ici/workflows/ci.yml"
printf 'Garde de brouillon dans %s\n' "$(basename "$fichier")"

sortie="$(
  awk '
    function cloturer() {
      if (job != "" && !garde)
        printf "  MANQUE   ci.yml:%d  job `%s` sans garde `pull_request.draft`\n", ligne_job, job
    }

    /^jobs:[[:space:]]*$/ { dans_jobs = 1; next }

    dans_jobs && /^  [A-Za-z_][A-Za-z0-9_-]*:[[:space:]]*$/ {
      cloturer()
      gsub(/[: ]/, "", $0)
      job = $0
      ligne_job = NR
      garde = 0
      next
    }

    dans_jobs && /^[[:space:]]*#/ { next }
    dans_jobs && /pull_request\.draft/ { garde = 1 }

    END { cloturer() }
  ' "$fichier"
)"

sans_garde=0
if [ -n "$sortie" ]; then
  printf '%s\n' "$sortie"
  sans_garde=1
else
  gardes="$(grep -c 'pull_request\.draft' "$fichier")"
  printf '  ok   tous les jobs sautent sur un brouillon (%s mentions)\n' "$gardes"
fi

echo
if [ "$echecs" -eq 0 ] && [ "$sans_garde" -eq 0 ]; then
  echo 'Les deux workflows sont bien formés, et ci.yml garde ses brouillons.'
  exit 0
fi
if [ "$echecs" -gt 0 ]; then
  printf '%d fichier(s) mal formé(s). GitHub refuserait le workflow EN ENTIER.\n' "$echecs"
fi
if [ "$sans_garde" -gt 0 ]; then
  echo 'Un job sans garde de brouillon : il tournera sur chaque poussée, et'
  echo 'dépensera des minutes que le mode gratuit refuse de dépenser.'
fi
exit 1
