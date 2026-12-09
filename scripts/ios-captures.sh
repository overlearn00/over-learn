#!/usr/bin/env bash
#
# LES CAPTURES D'ÉCRAN DE L'APPLICATION iOS, en clair et en sombre.
#
# Pourquoi un script et non une marche à suivre : une capture prise à la main se
# refait mal, se refait rarement, et finit par montrer un écran qui n'existe
# plus. Celles-ci sont prises par `CaptureScreens` (cible OverlearnUITests), qui
# est IGNORÉ sauf si `OL_CAPTURE=1` — donc elles ne pèsent pas sur la CI.
#
# Le préfixe `TEST_RUNNER_` est ce qui fait passer une variable au processus de
# test : xcodebuild la transmet au lanceur en retirant le préfixe. Sans lui, le
# test ne verrait rien et se contenterait d'être ignoré.
#
# Usage :  scripts/ios-captures.sh [dossier de sortie]
#          (par défaut docs/screens/ios/i2)
set -euo pipefail

racine="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sortie="${1:-$racine/docs/screens/ios/i2}"
# UN CHEMIN RELATIF EST RÉSOLU TOUT DE SUITE, pas après le `cd` plus bas.
# Le script entre dans `apps/ios` pour appeler xcodebuild, et la copie finale
# cherchait alors « docs/screens/… » SOUS `apps/ios` : « Not a directory », après
# plusieurs minutes de simulateur. L'erreur arrivait à la fin, donc le plus tard
# possible.
mkdir -p "$sortie"
sortie="$(cd "$sortie" && pwd)"
appareil="${OL_SIMULATEUR:-iPhone 17 Pro}"
derive="${OL_DERIVED_DATA:-$(mktemp -d)}"
journal="${OL_JOURNAL:-$(mktemp -t captures)}"
# UNE SEULE ÉPREUVE, quand on ne veut qu'un jeu de captures : `OL_CAPTURE_TEST`
# porte le nom de la méthode (`testCapturesDeLaFiche`). Sans elle, les quinze
# parcours tournent, ce qui prend une douzaine de minutes PAR THÈME.
epreuve="${OL_CAPTURE_TEST:+/$OL_CAPTURE_TEST}"

# L'APPAREIL EST NOMMÉ PAR SON UDID, et démarré AVANT xcodebuild. Un simulateur
# que xcodebuild a démarré lui-même, il l'éteint en partant — et le conteneur du
# lanceur, où sont les captures, n'est plus lisible (« No devices are booted »).
udid="$(xcrun simctl list devices available -j \
  | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];print(next(x['udid'] for v in d.values() for x in v if x['name']=='$appareil'))")"
# L'APPAREIL EST ÉTEINT EN PARTANT SI, ET SEULEMENT SI, C'EST NOUS QUI L'AVONS
# DÉMARRÉ. Un simulateur démarré reste en mémoire sans fenêtre : tuer
# `Simulator.app` ne l'éteint pas, et sur une machine de 16 Go partagée avec une
# session Android, c'est de la RAM prise pour rien. Le relevé doit être pris
# AVANT le démarrage, et `bootstatus -b` ne peut pas servir à le prendre : son
# `-b` démarre l'appareil lui-même.
#
# « Si et seulement si » : un appareil qu'une autre session utilisait déjà n'est
# pas à nous, et l'éteindre lui couperait son travail.
if xcrun simctl list devices booted | grep -q "$udid"; then
  nous_lavons_demarre=non
else
  nous_lavons_demarre=oui
fi

# LA BARRE D'ÉTAT EST FIGÉE, et ce n'est pas de la coquetterie.
#
# Deux raisons, dans cet ordre :
#
#   1. SANS CELA, LE CONTRÔLE D'EMPREINTES PLUS BAS NE TIENT PAS. L'horloge du
#      simulateur avance pendant le parcours — les captures du lot K portent
#      9:20, 9:21, 9:23, 9:24… Deux prises du même écran séparées par une
#      minute donnent alors deux fichiers différents, et un doublon passerait
#      inaperçu une fois sur deux, selon l'instant. Un contrôle qui dépend de
#      l'heure qu'il est n'est pas un contrôle.
#   2. Une capture destinée à l'App Store ne montre ni « 9:27 » ni une batterie
#      à 38 % (`docs/screens/ios/i7-store`). 9:41 est l'heure qu'Apple emploie
#      dans ses propres visuels.
#
# L'ÉTAT EST RENDU EN PARTANT, quoi qu'il arrive — y compris si xcodebuild
# échoue au milieu : le simulateur est partagé avec les autres sessions de la
# machine, et lui laisser une barre figée serait lui laisser un réglage qu'on
# n'a pas demandé.
# LE TRAP N'APPELLE AUCUNE FONCTION, ET C'EST VOULU. Bash lit les définitions
# dans l'ordre : une fonction écrite plus bas dans le fichier n'existe pas
# encore quand une sortie précoce déclenche le trap, et sous `set -e` le
# « command not found » tue le nettoyage au milieu. La session Android a perdu
# l'effacement d'un compte éphémère sur exactement ce chemin. Ici tout est en
# clair dans la chaîne du trap, donc le piège ne peut pas se poser.
#
# Le trap est posé AVANT le démarrage et avant le gel, pour couvrir les deux.
#
# IL N'EFFACE QUE CE QUE NOUS AVONS ÉCRIT. `status_bar clear` effacerait aussi
# bien un gel posé par une autre session, et une sortie précoce arrive AVANT
# notre propre gel : le trap détruirait alors un réglage qu'on n'a jamais posé,
# sur un appareil qui n'est pas à nous. Les deux drapeaux disent ce que ce
# passage a vraiment changé, et le nettoyage s'arrête là.
nous_avons_gele=non
trap 'if [ "$nous_avons_gele" = oui ]; then
        xcrun simctl status_bar "$udid" clear >/dev/null 2>&1 || true
      fi
      if [ "$nous_lavons_demarre" = oui ]; then
        xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
      fi' EXIT

xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || xcrun simctl boot "$udid" || true

# UN GEL DÉJÀ EN PLACE EST DIT À VOIX HAUTE. On écrase forcément : les captures
# ont besoin de 9:41. Mais le lecteur doit savoir que la barre d'état de ces
# images n'est pas celle qu'une autre session avait réglée, et qu'elle sera
# rendue au système en partant, pas remise à sa valeur d'avant.
if [ -n "$(xcrun simctl status_bar "$udid" list 2>/dev/null \
  | sed -n '3,$p' | tr -d '[:space:]')" ]; then
  echo "! la barre d'état était déjà figée par quelqu'un d'autre : ce passage"
  echo "  l'écrase avec la sienne, et la rend au système en partant."
fi

if xcrun simctl status_bar "$udid" override \
  --time "9:41" --cellularBars 4 --wifiBars 3 \
  --batteryState charged --batteryLevel 100 >/dev/null 2>&1; then
  nous_avons_gele=oui
fi

mkdir -p "$sortie"

# LE CONTENEUR DU LANCEUR EST VIDÉ AVANT DE COMMENCER.
#
# Il survit d'une exécution à l'autre : une capture renommée ou supprimée dans
# le code restait là, et `cp` la recopiait dans le dépôt à chaque passage comme
# si elle venait d'être prise. C'est ainsi que « mode-enfant-light.png » est
# revenu deux fois après le renommage du 2026-12-09. Une capture doit venir de
# CETTE exécution, sinon elle ment sur ce que l'écran montre aujourd'hui.
conteneur_initial="$(xcrun simctl get_app_container "$udid" \
  fr.overlearn.famille.uitests.xctrunner data 2>/dev/null || true)"
if [ -n "$conteneur_initial" ] && [ -d "$conteneur_initial/Documents/captures" ]; then
  rm -f "$conteneur_initial/Documents/captures/"*.png \
        "$conteneur_initial/Documents/captures/"*.txt
fi

cd "$racine/apps/ios"

for theme in light dark; do
  echo "→ captures en $theme"
  TEST_RUNNER_OL_CAPTURE=1 \
  TEST_RUNNER_OL_CAPTURE_SCHEME="$theme" \
  xcodebuild test \
    -project Overlearn.xcodeproj \
    -scheme Overlearn \
    -destination "id=$udid" \
    -derivedDataPath "$derive" \
    -only-testing:"OverlearnUITests/CaptureScreens$epreuve" \
    CODE_SIGNING_ALLOWED=NO \
    >"$journal" 2>&1 \
    || { grep -E "error:|failed|Executed" "$journal" | tail -20; echo "journal : $journal"; exit 1; }

  # Le lanceur écrit dans SON conteneur ; on le retrouve par son identifiant.
  conteneur="$(xcrun simctl get_app_container "$udid" \
    fr.overlearn.famille.uitests.xctrunner data)"
  cp "$conteneur/Documents/captures/"*.png "$sortie/"
  # LES RELEVÉS AUSSI, et pas seulement les images.
  #
  # `CaptureScreens.note(...)` écrit des relevés texte à côté des captures, pour
  # ce qu'une image ne peut pas montrer : le clavier qu'iOS expose sans le
  # dessiner, et depuis le lot K le compte de couleurs qui distingue un avatar
  # dessiné d'un rond. Ils restaient dans le conteneur du simulateur, donc
  # illisibles pour une revue — la preuve existait et personne ne pouvait la
  # lire. `|| true` : toutes les épreuves n'en écrivent pas.
  cp "$conteneur/Documents/captures/"*.txt "$sortie/" 2>/dev/null || true

  # -------------------------------------------------------------------------
  # DEUX ÉCRANS DIFFÉRENTS NE PEUVENT PAS AVOIR LA MÊME EMPREINTE.
  #
  # Le lot K a livré « modifier-un-enfant » et « supprimer-un-profil »
  # identiques à l'octet près, dans les deux thèmes. Personne ne l'a vu en
  # regardant les images — elles étaient justes toutes les deux, simplement
  # c'était la même. L'œil ne compare pas deux fichiers ; `shasum`, si.
  #
  # CE CONTRÔLE N'EST PAS CELUI D'ANDROID, et les deux sont à garder. Android
  # compare le POIDS des deux captures d'une même paire clair/sombre et avertit
  # quand la plus légère fait moins de 40 % de l'autre : il attrape une capture
  # prise PENDANT UN RECHARGEMENT (une roue sur fond uni se compresse bien mieux
  # qu'un écran plein). Celui-ci attrape autre chose : un geste qui n'a pas
  # atteint sa cible, donc un écran qui n'a jamais changé. Aucun des deux ne
  # voit le défaut de l'autre.
  #
  # CE QUI LE REND FIABLE, et sans quoi il ne le serait pas : la barre d'état
  # est FIGÉE plus haut. L'horloge du simulateur avance de minute en minute, et
  # deux captures du même écran prises de part et d'autre d'une minute auraient
  # des empreintes différentes — le contrôle se serait tu sur le défaut qu'il
  # cherche. Le reste du PNG, lui, est déterministe : la preuve en est que les
  # deux captures du lot K, prises par deux appels distincts, étaient
  # rigoureusement identiques.
  #
  # LE FAUX POSITIF POSSIBLE : deux écrans légitimement vides et identiques
  # (« rien à afficher » deux fois). Le message nomme les deux fichiers, ce qui
  # se tranche d'un coup d'œil.
  #
  # Les deux causes possibles ont la même signature, et le message les nomme
  # toutes les deux : soit la marche n'atteint pas le second écran et
  # rephotographie le premier (défaut de parcours), soit les deux noms
  # désignent un seul écran (un nom de trop). Les distinguer demande de
  # regarder l'image ; les DÉTECTER n'en demande pas.
  #
  # La comparaison se fait THÈME PAR THÈME : la jumelle claire et la jumelle
  # sombre d'un même écran diffèrent évidemment, et ce n'est pas ce qu'on
  # cherche.
  #
  # ET ELLE SE FAIT DANS LE CONTENEUR, non dans le dossier de sortie. Celui-ci
  # peut porter des captures d'un passage antérieur — une marche renommée laisse
  # son ancien fichier au dépôt, et c'est déjà arrivé. Comparer là-bas ferait
  # échouer un lot sur un fichier périmé qu'il n'a pas produit. Le conteneur,
  # lui, est vidé au début : ce qu'il contient vient de CETTE exécution.
  # -------------------------------------------------------------------------
  empreintes="$(cd "$conteneur/Documents/captures" && shasum -a 256 ./*-"$theme".png)"
  repetees="$(printf '%s\n' "$empreintes" | awk '{print $1}' | sort | uniq -d)"
  if [ -n "$repetees" ]; then
    echo "✗ captures identiques en $theme — deux noms pour une seule image :"
    printf '%s\n' "$repetees" | while read -r empreinte; do
      printf '%s\n' "$empreintes" \
        | awk -v e="$empreinte" '$1 == e { printf "    %s\n", $2 }'
    done
    echo "  Soit la marche n'atteint pas le second écran, soit un des noms est de trop."
    echo "  journal : $journal"
    exit 1
  fi
done

# ---------------------------------------------------------------------------
# UNE JUMELLE BEAUCOUP PLUS LÉGÈRE QUE L'AUTRE A ÉTÉ PRISE TROP TÔT.
#
# Le second contrôle, et il ne recouvre pas le premier. Celui des empreintes
# voit un écran photographié deux fois ; celui-ci voit un écran photographié
# AVANT d'avoir fini de se dessiner. Une roue de chargement sur fond uni se
# compresse bien mieux qu'un écran plein : la session Android a mesuré 22 ko
# contre 136 ko sur un cas réel, et c'est ainsi qu'elle a démasqué le sien.
#
# LE SEUIL EST LARGE À DESSEIN. Les paires saines de ce dépôt tiennent dans
# 8,3 % d'écart ; le cas réel d'Android était à 16 %. Refuser sous 40 % laisse
# donc une marge de plus du double, et un contrôle qui crie au loup serait
# désarmé en une semaine. Le but n'est pas de mesurer un écart clair/sombre,
# c'est d'attraper un écran vide.
#
# Il s'exécute APRÈS les deux thèmes, puisqu'il lui faut les deux, et dans le
# conteneur pour la même raison que le premier : ne comparer que les captures
# de CETTE exécution.
# ---------------------------------------------------------------------------
depareillees=""
for clair in "$conteneur/Documents/captures/"*-light.png; do
  [ -e "$clair" ] || continue
  nom="$(basename "$clair" -light.png)"
  sombre="$conteneur/Documents/captures/$nom-dark.png"
  [ -f "$sombre" ] || continue
  a="$(stat -f%z "$clair")"
  b="$(stat -f%z "$sombre")"
  if [ "$a" -le "$b" ]; then petit="$a"; grand="$b"; else petit="$b"; grand="$a"; fi
  [ "$grand" -gt 0 ] || continue
  part=$((petit * 100 / grand))
  if [ "$part" -lt 40 ]; then
    depareillees="$depareillees    $nom : clair $a o, sombre $b o (la plus légère fait $part %)
"
  fi
done
if [ -n "$depareillees" ]; then
  echo "✗ jumelles trop dépareillées — une capture a sans doute été prise trop tôt :"
  printf '%s' "$depareillees"
  echo "  Ouvre les deux : la plus légère montre probablement un écran en cours de chargement."
  echo "  journal : $journal"
  exit 1
fi

echo "→ $(ls -1 "$sortie"/*.png | wc -l | tr -d ' ') fichiers dans $sortie"
