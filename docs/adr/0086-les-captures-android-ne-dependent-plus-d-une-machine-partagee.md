# ADR 0086 — Les captures Android ne dépendent plus d'une machine partagée

- **Date** : 2026-12-10
- **Statut** : accepté
- **Lot** : C2 (« Captures en CI »), brief dans
  [`docs/brief-c2-captures-en-ci.md`](../brief-c2-captures-en-ci.md)
- **Suite de** : [ADR 0065](0065-le-compte-de-fumee-est-ephemere.md) pour la
  lecture des clés par un runner, [ADR 0074](0074-ci-android-job-filtre-sur-linux.md)
  pour ce que la CI Android faisait jusqu'ici, et
  [ADR 0078](0078-une-commande-qui-attend-ne-mesure-pas.md) pour la forme de la
  preuve

## Le problème, et ce n'est pas celui qu'on croit

`scripts/recette-android.sh` est mûr. Quatre itérations : il crée un compte
parent éphémère, compile l'application avec l'URL et la clé publiable du projet,
l'installe sur l'émulateur, **tape dans les champs** comme un parent, trouve ses
éléments par leur nom et jamais par des coordonnées, gèle la barre d'état pour
que deux captures du même écran soient comparables, refuse une capture qui pèse
moins de la moitié de sa jumelle, refuse deux captures identiques à l'octet près,
et efface son compte — y compris sur échec, sur Ctrl-C, sur fermeture du
terminal.

Il n'a **jamais** produit une image.

**Cinq tentatives, cinq arrêts, zéro image.** Aucune n'a échoué sur son code.
Elles ont échoué parce qu'il n'y avait pas d'émulateur à emprunter :

- le seul Mac de l'équipe (M4, 16 Go) est partagé avec un autre projet, DIPTV,
  qui démarre et redémarre son propre émulateur Android **sans coordination** ;
- deux émulateurs Android simultanés ont déjà **gelé cette machine**, plusieurs
  soirs de suite ;
- le 2026-12-10, un `./gradlew :app:installDebug` lancé pendant une marche a
  installé l'APK de debug sur l'appareil de l'autre projet, qu'il a fallu
  désinstaller à la main.

**La contrainte n'est pas technique, elle est humaine : personne n'arbitre
l'ordre de passage.** C'est pour cela que la renforcer côté code ne menait
nulle part — épingler `ANDROID_SERIAL`, vérifier le disque, prévenir l'autre
session : chacune de ces mesures a été prise, et la sixième tentative aurait
quand même dépendu du moment où un tiers décide de démarrer son émulateur.

Une recette qui dépend d'une ressource qu'un tiers peut reprendre à tout moment
**n'est pas une recette, c'est un pari**. Un pari perdu cinq fois sur cinq, qui a
laissé fusionner une nuit entière de lots Android sans preuve visuelle et qui
tient deux pull requests ouvertes, #81 et #82, faute d'images.

## La décision

Décision d'Ibrahima, le 2026-12-10, citée en entier — deux mots, et c'est tout
ce qu'il a écrit :

> « Captures en CI »

**Les captures Android se prennent sur un émulateur hébergé par GitHub.** Le
Mac sort de l'équation : il n'est plus une ressource dont la recette dépend.

Trois choses, et pas une de plus :

1. **Le script perd sa dépendance au Mac, il ne se dédouble pas.** La source du
   jeton Management devient enfichable — le trousseau quand il existe,
   `SUPABASE_ACCESS_TOKEN` sinon. **Le trousseau passe d'abord**, pour que le
   comportement sur le poste d'Ibrahima soit identique à celui d'avant ce lot.
   Une copie Linux du script aurait divergé dès la première correction.
2. **Un workflow neuf**, `.github/workflows/captures-android.yml`, en
   `workflow_dispatch` **seul**. Un travail d'émulateur dure un quart d'heure :
   les captures se demandent, elles ne se subissent pas. `ubuntu-latest`, parce
   que c'est là qu'est KVM — les runners macOS n'ont pas de virtualisation
   imbriquée fiable, et on aurait déplacé le problème au lieu de le résoudre.
3. **Les images sortent en artefact, jamais en commit.** Le projet dit « tout
   passe par une pull request, la documentation comprise » : une CI qui pousse
   sur une branche contourne cette règle sans rencontrer la moindre barrière.
   On télécharge l'artefact, on commite à la main, par PR.

## Ce que le script portait de macOS, et qui n'était pas le jeton

Le brief n'en nommait qu'un : le trousseau. La première exécution en aurait
trouvé trois autres, chacun fatal en une ligne, aucun visible à la lecture :

| Forme                             | macOS           | Linux                   |
| --------------------------------- | --------------- | ----------------------- |
| `mktemp -t gabarit-sans-X`        | ajoute le `.XXXX` | « too few X's in template » |
| l'empreinte d'un fichier          | `shasum -a 256` | `sha256sum`             |
| le poids d'un fichier             | `stat -f %z`    | `stat -c %s`            |

Le poids se lit maintenant avec `wc -c`, qui compte pareil partout, et
l'empreinte avec celui des deux outils qui est là. C'est la leçon à retenir de
ce lot : **un script « portable » ne l'est que sur la machine où il a tourné**.

## Les clés, et la mesure qui manquait

Le chemin est celui d'[ADR 0065](0065-le-compte-de-fumee-est-ephemere.md), sans
l'élargir d'un pouce : `SUPABASE_ACCESS_TOKEN` est posée dans **la seule étape
qui en a besoin**, jamais par `GITHUB_ENV` — une valeur qui y passe devient
visible dans toutes les étapes suivantes, y compris celles qui n'ont rien à en
faire.

Mais ADR 0065 dit aussi « `::add-mask::` **avant tout usage**, posé dès
l'extraction », et le script, écrit pour un terminal, ne masquait rien. Il le
fait désormais : dès que les deux clés sont triées, et seulement quand
`GITHUB_ACTIONS` vaut `true`. Sur le Mac, cette fonction ne fait rien.

**Le mot de passe du compte éphémère est masqué, le code parental ne l'est
pas** : quatre chiffres masqués effaceraient aussi des durées et des compteurs
dans tout le journal, et rendraient les échecs illisibles. Même raisonnement que
pour le code à six chiffres d'ADR 0065, conclusion inverse parce que celui-ci en
a quatre.

**La référence du projet n'est pas lue dans un secret.** Le script la prend dans
`apps/ios/Config/Overlearn.xcconfig`, versionnée et visible en revue : il n'y a
aucune façon de pointer cette recette sur la production sans changer un fichier
du dépôt. `SUPABASE_PROJECT_REF` existe sur le dépôt, ce workflow ne s'en sert
pas.

**L'artefact est vérifié avant d'être publié**, par une étape qui ne détient
aucun secret : elle refuse tout fichier qui ne soit pas un `.png`, et cherche
dans les octets des images les **formes** d'une clé (`sb_secret_`,
`sb_publishable_`, `sbp_…`, l'entête d'un JWT). Elle trie par forme, comme le
script trie ses clés par préfixe — un nom est écrit par un humain, une forme
non. La trace `OVERLEARN_TRACE`, elle, ne sort pas du journal : elle n'écrit que
des `resource-id` et des coordonnées, et aucun fichier.

## Le compte éphémère sur un runner qu'on peut annuler

Le `trap` du script couvre `EXIT`, `INT`, `TERM` et `HUP`, et il est armé
**avant** la création — l'adresse est fixée d'abord, pour que le nettoyage
retombe sur elle si la création réussit côté serveur et se perd côté client.
Une annulation de job envoie `SIGINT` puis `SIGTERM` au groupe de processus : le
nettoyage part, et il n'a qu'un `curl` à faire.

**Le risque résiduel, nommé plutôt que nié** : GitHub laisse quelques secondes
avant de tuer le runner. Une annulation au pire moment peut laisser un compte
`android-recette+…@example.com` dans la Recette. Deux choses le réduisent, aucune
ne l'annule : `concurrency` avec `cancel-in-progress: false`, pour qu'une
nouvelle demande n'annule jamais celle qui tourne, et le rattrapage
`RECETTE_COMPTE_A_EFFACER=<uuid>` qui existe déjà dans le script. Le journal
écrit l'identifiant du compte dès sa création, donc il est toujours récupérable.

## Ce que l'émulateur hébergé ne saura PAS faire

Cet ADR ne serait pas honnête sans cette section.

- **La voix hors ligne : la crainte était fondée, la mesure la dément.**
  Le lot C1 photographie l'écran « aucune voix installée » en **retirant** le
  moteur de synthèse ; sans moteur à retirer, il n'aurait rien prouvé. Mesuré
  sur l'exécution du 2026-12-10 : l'image `system-images;android-36;google_apis;x86_64`
  **porte `com.google.android.tts`**. Le chemin est donc exerçable en CI comme
  sur le poste. Le workflow garde néanmoins l'étape qui relève ce que porte
  l'appareil : une image système change sans prévenir, et le jour où le moteur
  disparaîtra, l'absence se **lira** au lieu de se deviner dans un « cas non
  couvert ».
- **La locale de l'appareil.** L'application prend sa langue d'interface dans
  son propre réglage, mais ses dates et ses nombres passent par `Intl` avec la
  locale du téléphone. `emulator -prop persist.sys.locale=fr-FR` **ne suffit
  pas** — mesuré : la propriété ressort vide. Le workflow la pose depuis
  l'appareil (`adb root`, `setprop`) puis **redémarre**. Si `adb root` est
  refusé un jour, le job continue et le dit : les écrans datés sortiraient en
  anglais, ce qui se voit, plutôt qu'un job rouge qui ne rend rien.
- **Le Play Store.** L'AVD du poste porte le Play Store, dont la facturation
  (A7) aura besoin. Les images `google_apis_playstore` ne se créent pas en CI
  sans contrainte, et un écran de facturation ne se photographiera donc pas ici.
- **Le lanceur du téléphone.** Les icônes adaptatives se regardent sur un
  lanceur réel ; un émulateur sans fenêtre n'en montre pas plus que ce que la
  recette ouvre elle-même.
- **Un dispatch avant la fusion.** GitHub refuse de dispatcher un workflow qui
  n'est pas encore sur la branche par défaut. La première exécution « sur
  demande » n'est donc possible qu'**après** la fusion de cette PR ; la preuve
  qui l'accompagne a été obtenue avec un déclencheur `push` provisoire, limité à
  cette branche et retiré avant la livraison.

## Ce que ça coûte en minutes

Mesuré sur l'exécution verte du 2026-12-10 (lot A2, cache Gradle froid) :

| Étape                                         | Durée      |
| --------------------------------------------- | ---------- |
| Image système, AVD, démarrage de l'émulateur  | ~2 min     |
| Appareil prêt (`sys.boot_completed` + `pm`)   | **56 s**   |
| Passage en français, redémarrage et remesure  | ~2 min     |
| Compilation et installation de l'APK           | ~7 min     |
| Le parcours complet, 24 captures               | ~37 min    |
| **Total du job**                               | **51 min** |

C'est long, et c'est précisément pourquoi ce workflow ne se déclenche ni sur
`push` ni sur `pull_request`. Le parcours est le même qu'en local : il va de la
connexion à la suppression du compte, et chaque lot n'en garde que ses écrans.

## Ce qu'on perd, et ce qu'on gagne

On perd le coup d'œil : plus personne ne regarde l'émulateur avancer, et un
parcours qui se bloque se lit dans un journal plutôt que sur un écran. C'est ce
que `OVERLEARN_TRACE` compense, en option.

On gagne ce qui manquait depuis cinq tentatives : **une recette qui ne demande la
permission de personne**.
