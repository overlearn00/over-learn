#!/usr/bin/env bash
#
# LE GARDE-FOU DES MARCHES DE RECETTE — à SOURCER, jamais à exécuter.
#
# Trois marches lisent la clé SECRÈTE d'un projet Supabase et y créent un
# compte parent éphémère : `scripts/recette-ios.sh`,
# `scripts/recette-android.sh`, `scripts/demo-video-ios.sh`. Elles n'ont le
# droit de faire cela QUE devant le projet de recette. Devant la production, ce
# serait un compte parent fabriqué dans la base des vraies familles, avec la
# clé qui contourne la RLS.
#
# Chacune portait sa propre copie du contrôle, et deux des trois avaient le
# MÊME TROU. Ce fichier est la copie unique, et elle est plus stricte.
#
# CE QUI A CHANGÉ LE 2026-12-11 (lot P1), ET POURQUOI
#
#   1. LA RÉFÉRENCE ATTENDUE NE SE LIT PLUS QUE DANS LE FICHIER VERSIONNÉ.
#      `recette-ios.sh` et `demo-video-ios.sh` la lisaient par la même
#      fonction que tout le reste : `Overlearn.xcconfig` PUIS
#      `Local.xcconfig`, la dernière affectation gagnant. Or `Local.xcconfig`
#      est hors du dépôt, donc hors de toute relecture. Une ligne de plus dans
#      ce fichier — `OVERLEARN_RECETTE_PROJECT_REF = <ref de production>` —
#      faisait comparer la production à elle-même, et le garde-fou disait oui.
#      Il ne gardait donc que contre la DISTRACTION, pas contre l'intention,
#      et c'est ce que le lot P1 avait pour consigne de corriger.
#
#      Désormais : la valeur attendue vient du fichier versionné, et si le
#      fichier local PRÉTEND la redéfinir, la marche s'arrête — même si la
#      valeur proposée est la bonne. Ce n'est pas une valeur qu'on redéfinit
#      chez soi.
#
#   2. L'HÔTE EST COMPARÉ EN ENTIER, PLUS SUR SON PREMIER MORCEAU.
#      Le contrôle était `projet="${hote%%.*}"`, puis `projet = attendu`. Donc
#      `rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net` PASSAIT : premier
#      morceau identique, et la clé secrète partait ensuite vers
#      `exemple-pirate.net`. L'hôte doit maintenant valoir EXACTEMENT
#      `<attendu>.supabase.co`, caractère pour caractère.
#
#   3. LA FORME DE LA RÉFÉRENCE EST CONTRÔLÉE. Minuscules et chiffres
#      seulement, de 16 à 40 caractères : ni point, ni barre, ni arobase, ni
#      espace. Sans cela, une référence bricolée pourrait fabriquer un hôte
#      quelconque par la concaténation de la règle 2.
#
# Aucune de ces fonctions n'affiche de clé, de jeton ni de mot de passe : elles
# ne voient que des noms de projet, qui ne sont pas des secrets
# (`docs/environnements.md` écrit celui de la recette en clair).

# La référence attendue du projet de recette, lue dans le SEUL fichier
# versionné. Écrit la valeur sur la sortie standard, les refus sur l'erreur.
#
#   $1 — le dossier de configuration (normalement `apps/ios/Config`)
ol_reference_de_recette() {
  local dossier="$1" versionne local_ valeur

  if [ -z "$dossier" ]; then
    echo 'ol_reference_de_recette : dossier de configuration non fourni.' >&2
    return 1
  fi

  versionne="$dossier/Overlearn.xcconfig"
  local_="$dossier/Local.xcconfig"

  if [ ! -f "$versionne" ]; then
    echo "REFUS : $versionne est absent. C'est lui qui porte la référence du" >&2
    echo 'projet de recette ; sans lui, rien ne dit devant quel projet on est.' >&2
    return 1
  fi

  # Le fichier local n'a pas le droit de parler de cette clé. On regarde même
  # les lignes commentées : une ligne commentée est une ligne qu'on décommente.
  if [ -f "$local_" ] &&
    grep -qE '^[[:space:]]*#?[[:space:]]*OVERLEARN_RECETTE_PROJECT_REF[[:space:]]*=' "$local_"; then
    echo "REFUS : $local_ mentionne OVERLEARN_RECETTE_PROJECT_REF." >&2
    echo 'Cette valeur dit devant quel projet une recette a le DROIT de tourner :' >&2
    echo "elle ne se règle pas dans un fichier hors du dépôt, que personne ne relit." >&2
    echo 'Retirer cette ligne. La référence vit dans Overlearn.xcconfig, versionné.' >&2
    return 1
  fi

  valeur="$(sed -n 's/^[[:space:]]*OVERLEARN_RECETTE_PROJECT_REF[[:space:]]*=[[:space:]]*//p' \
    "$versionne" | tail -1 | tr -d '[:space:]')"

  if [ -z "$valeur" ]; then
    echo "REFUS : OVERLEARN_RECETTE_PROJECT_REF est vide dans $versionne." >&2
    echo 'Sans référence attendue, rien ne dit devant quel projet on se trouve.' >&2
    return 1
  fi

  case "$valeur" in
    *[^a-z0-9]*)
      echo "REFUS : « $valeur » n'est pas une référence de projet Supabase" >&2
      echo '(minuscules et chiffres seulement). Un point ou une barre dans cette' >&2
      echo "valeur fabriquerait un hôte quelconque." >&2
      return 1
      ;;
  esac
  if [ "${#valeur}" -lt 16 ] || [ "${#valeur}" -gt 40 ]; then
    echo "REFUS : « $valeur » ne fait pas la taille d'une référence de projet" >&2
    echo "Supabase (${#valeur} caractères, attendu entre 16 et 40)." >&2
    return 1
  fi

  printf '%s' "$valeur"
}

# Exige que l'hôte effectif soit EXACTEMENT celui du projet de recette.
# Rend 0 en écrivant une ligne de confirmation, 1 en expliquant le refus.
#
#   $1 — le dossier de configuration
#   $2 — l'hôte effectif, sans schéma (par exemple `abc….supabase.co`)
ol_exiger_hote_de_recette() {
  local dossier="$1" effectif="$2" attendu

  if ! attendu="$(ol_reference_de_recette "$dossier")"; then
    return 1
  fi

  if [ -z "$effectif" ]; then
    echo 'REFUS : aucun hôte effectif à vérifier. Compléter' >&2
    echo "OVERLEARN_SUPABASE_HOST dans $dossier/Local.xcconfig." >&2
    return 1
  fi

  if [ "$effectif" != "$attendu.supabase.co" ]; then
    echo "REFUS : l'hôte configuré est « $effectif », et une recette n'a le droit" >&2
    echo "de s'exécuter que contre « $attendu.supabase.co »" >&2
    echo "(OVERLEARN_RECETTE_PROJECT_REF, $dossier/Overlearn.xcconfig)." >&2
    echo "La comparaison porte sur l'hôte ENTIER : un suffixe ajouté après" >&2
    echo '« .supabase.co » enverrait la clé secrète ailleurs.' >&2
    echo "Aucune clé n'a été lue, aucun compte n'a été créé." >&2
    return 1
  fi

  echo "Projet : $attendu, qui est bien la référence de recette attendue."
}
