#!/usr/bin/env bash
# =============================================================================
# LE GARDE-FOU DES MARCHES DE RECETTE, MONTRÉ EN TRAIN DE REFUSER.
#
#   bash scripts/garde-cible-recette.test.sh
#
# Pourquoi ce fichier existe. Trois marches de recette lisent la clé SECRÈTE
# d'un projet Supabase et y créent un compte parent. Le garde-fou qui les
# empêche de faire cela devant la production tenait, avant le lot P1, à une
# comparaison qu'on pouvait faire mentir de deux façons — et personne ne
# l'aurait vu, parce qu'un garde-fou qui dit oui ne dit rien.
#
# Un contrôle de sécurité qu'on n'a jamais vu refuser n'est pas un contrôle :
# c'est une affirmation. Ce fichier le fait refuser, cas par cas, sans réseau,
# sans simulateur, sans dépendance, et sans toucher au `Local.xcconfig`
# d'Ibrahima — chaque cas se joue dans un dossier de configuration jetable.
#
# Il tourne dans la CI (`ci.yml`, job `quality`) à côté de
# `.github/forme-des-workflows.test.sh`, pour la raison déjà apprise le
# 2026-12-02 : un test qui ne vit qu'en local ne garde rien.
# =============================================================================
set -uo pipefail

ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
racine="$(cd "$ici/.." && pwd)"
# shellcheck source=scripts/lib/cible-de-recette.sh
. "$ici/lib/cible-de-recette.sh"

recette='rpqlcqtzoeqyaajoxlrz'
# Une référence de la bonne FORME qui n'est pas celle de la recette. Elle ne
# désigne aucun projet réel : ce fichier n'appelle rien.
autre='zzzzproduction0000aa'

reussites=0
echecs=0

# Les dossiers jetables sont effacés en sortant, même sur Ctrl-C : ce fichier
# ne laisse rien derrière lui dans le TMPDIR.
jetables=()
nettoyer() {
  local d
  for d in "${jetables[@]:-}"; do
    [ -n "$d" ] && [ -d "$d" ] && rm -rf "$d"
  done
}
trap nettoyer EXIT INT TERM

# Un dossier de configuration jetable. $1 : la ligne du fichier VERSIONNÉ
# (vide = clé absente), $2 : le contenu du fichier LOCAL (vide = pas de
# fichier).
dossier_jetable() {
  local d
  d="$(mktemp -d)"
  jetables+=("$d")
  if [ -n "${1:-}" ]; then
    printf '%s\n' "$1" > "$d/Overlearn.xcconfig"
  else
    : > "$d/Overlearn.xcconfig"
  fi
  if [ -n "${2:-}" ]; then
    printf '%s\n' "$2" > "$d/Local.xcconfig"
  fi
  printf '%s' "$d"
}

# attendu_refus <titre> <dossier> <hôte effectif> <bout de message attendu>
attendu_refus() {
  local titre="$1" dossier="$2" hote="$3" motif="$4" sortie code
  sortie="$(ol_exiger_hote_de_recette "$dossier" "$hote" 2>&1)"
  code=$?
  if [ "$code" -eq 0 ]; then
    printf '  ACCEPTÉ  %s — le garde-fou a dit OUI, il devait dire non\n' "$titre"
    printf '           sortie : %s\n' "$sortie"
    echecs=$((echecs + 1))
    return
  fi
  if ! printf '%s' "$sortie" | grep -qF "$motif"; then
    printf '  MOTIF    %s — refusé, mais sans dire pourquoi (« %s » attendu)\n' "$titre" "$motif"
    printf '           sortie : %s\n' "$sortie"
    echecs=$((echecs + 1))
    return
  fi
  printf '  refus ok %s\n' "$titre"
  printf '           %s\n' "$(printf '%s' "$sortie" | head -1)"
  reussites=$((reussites + 1))
}

# attendu_accord <titre> <dossier> <hôte effectif>
attendu_accord() {
  local titre="$1" dossier="$2" hote="$3" sortie code
  sortie="$(ol_exiger_hote_de_recette "$dossier" "$hote" 2>&1)"
  code=$?
  if [ "$code" -ne 0 ]; then
    printf '  REFUSÉ   %s — le garde-fou a dit NON, il devait dire oui\n' "$titre"
    printf '           sortie : %s\n' "$sortie"
    echecs=$((echecs + 1))
    return
  fi
  printf '  accord   %s → %s\n' "$titre" "$sortie"
  reussites=$((reussites + 1))
}

echo 'Garde-fou des marches de recette'
echo

propre="$(dossier_jetable "OVERLEARN_RECETTE_PROJECT_REF = $recette" '')"

# --- 1. Le cas que le lot P1 avait pour consigne de rendre impossible.
attendu_refus "viser un autre projet que la recette" \
  "$propre" "$autre.supabase.co" \
  "une recette n'a le droit"

# --- 2. LE TROU DE LA COMPARAISON SUR LE PREMIER MORCEAU.
#
# Avant le lot P1, le contrôle était `projet="${hote%%.*}"` puis
# `projet = attendu`. L'hôte ci-dessous a donc le même PREMIER morceau que la
# recette, et il passait — la clé secrète partait vers le suffixe ajouté.
pirate="$recette.supabase.co.exemple-pirate.net"
if [ "${pirate%%.*}" = "$recette" ]; then
  printf "  constat  l'ancien contrôle (premier morceau) aurait ACCEPTÉ « %s »\n" "$pirate"
else
  printf "  SURPRISE le cas de suffixe ajouté ne reproduit plus l'ancien trou\n"
  echecs=$((echecs + 1))
fi
attendu_refus "un suffixe ajouté après .supabase.co" \
  "$propre" "$pirate" \
  "l'hôte ENTIER"

# --- 3. LE TROU DU FICHIER HORS DÉPÔT.
#
# `Local.xcconfig` n'est pas versionné, donc pas relu. Il pouvait redéfinir la
# référence ATTENDUE et faire comparer la production à elle-même. Le refus
# porte sur la MENTION, pas sur la valeur : même la bonne valeur est refusée,
# parce que ce n'est pas une valeur qu'on règle chez soi.
avec_local="$(dossier_jetable "OVERLEARN_RECETTE_PROJECT_REF = $recette" \
  "OVERLEARN_RECETTE_PROJECT_REF = $autre")"
attendu_refus "Local.xcconfig redéfinit la référence attendue" \
  "$avec_local" "$autre.supabase.co" \
  'mentionne OVERLEARN_RECETTE_PROJECT_REF'

bonne_valeur="$(dossier_jetable "OVERLEARN_RECETTE_PROJECT_REF = $recette" \
  "OVERLEARN_RECETTE_PROJECT_REF = $recette")"
attendu_refus "Local.xcconfig la redéfinit à la BONNE valeur" \
  "$bonne_valeur" "$recette.supabase.co" \
  'mentionne OVERLEARN_RECETTE_PROJECT_REF'

commentee="$(dossier_jetable "OVERLEARN_RECETTE_PROJECT_REF = $recette" \
  "# OVERLEARN_RECETTE_PROJECT_REF = $autre")"
attendu_refus "Local.xcconfig la mentionne en commentaire" \
  "$commentee" "$recette.supabase.co" \
  'mentionne OVERLEARN_RECETTE_PROJECT_REF'

# --- 4. La référence elle-même doit être une référence.
vide="$(dossier_jetable '' '')"
attendu_refus 'référence absente du fichier versionné' \
  "$vide" "$recette.supabase.co" \
  'est vide dans'

malformee="$(dossier_jetable 'OVERLEARN_RECETTE_PROJECT_REF = exemple.pirate.net' '')"
attendu_refus 'référence qui contient un point' \
  "$malformee" 'exemple.pirate.net.supabase.co' \
  "n'est pas une référence de projet Supabase"

courte="$(dossier_jetable 'OVERLEARN_RECETTE_PROJECT_REF = abc' '')"
attendu_refus 'référence trop courte' \
  "$courte" 'abc.supabase.co' \
  "ne fait pas la taille"

absent="$(mktemp -d)"
jetables+=("$absent")
attendu_refus 'fichier versionné absent' \
  "$absent" "$recette.supabase.co" \
  'est absent'

# --- 5. ET LA RECETTE PASSE TOUJOURS. Un garde-fou qui refuse tout ne garde
#        rien non plus : il arrête juste le travail.
attendu_accord "l'hôte exact de la recette" "$propre" "$recette.supabase.co"

# --- 6. Le dépôt RÉEL déclare bien une référence lisible et bien formée.
#        Lecture seule, aucun fichier touché.
if reelle="$(ol_reference_de_recette "$racine/apps/ios/Config" 2>&1)"; then
  printf '  dépôt    apps/ios/Config déclare la référence de recette « %s »\n' "$reelle"
  reussites=$((reussites + 1))
else
  printf '  DÉPÔT    apps/ios/Config ne rend aucune référence de recette :\n'
  printf '           %s\n' "$reelle"
  echecs=$((echecs + 1))
fi

echo
if [ "$echecs" -eq 0 ]; then
  printf '%d cas, tous conformes. Viser autre chose que la recette depuis une\n' "$reussites"
  echo 'marche de recette est refusé avant la moindre lecture de clé.'
  exit 0
fi
printf '%d cas en échec sur %d.\n' "$echecs" "$((reussites + echecs))"
echo 'Un garde-fou qui ne refuse plus laisse une marche de test créer un compte'
echo 'parent dans la base des vraies familles, avec la clé qui contourne la RLS.'
exit 1
