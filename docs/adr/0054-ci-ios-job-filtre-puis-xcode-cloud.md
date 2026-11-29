# ADR 0054 — Pas de coureur macOS chez GitHub : local d'abord, puis Xcode Cloud

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I0
**Révisé le 2026-11-29** (brief « mode gratuit et compte Apple »,
`docs/brief-mode-gratuit-et-apple.md`) : la décision a changé le jour même de
son écriture, parce que ses deux prémisses ont changé. Le titre d'origine était
« Un job macOS filtré par chemins, puis Xcode Cloud ».

## Contexte

La CI actuelle (`.github/workflows/ci.yml`) tourne sur `ubuntu-latest` en trois
jobs : `quality` (générateurs, dérive, barrières, format, lint, types, build),
`database` (migrations + pgTAP sur une base jetable) et `e2e` (Playwright). Un
job préalable, `changes`, répond à une seule question — « y a-t-il du code dans
ce changement ? » — et fait **sauter `e2e`** quand la PR ne touche que de la
documentation. Le commentaire du fichier dit pourquoi : « le quota d'Actions d'un
dépôt privé n'est pas infini ».

Le dépôt est **privé**. Sur GitHub Actions, une minute de coureur macOS est
facturée bien plus cher qu'une minute Linux — l'ordre de grandeur est **dix
fois**. Et `xcodebuild` n'existe que sur macOS : il n'y a pas d'échappatoire.

### Les deux prémisses qui ont changé le même jour

1. **Le compte Apple Developer payant existe déjà.** La première version de cet
   ADR tenait son absence pour acquise (« le plan iOS place son achat en phase
   I7 »). C'est faux : Ibrahima l'a. Donc Xcode Cloud et ses **heures de calcul
   incluses** sont disponibles dès maintenant, et non après I7.
2. **La facturation d'Actions ne repart pas tout de suite**, et le projet
   travaille sur le **quota gratuit**. Dans ce régime, une minute macOS chez
   GitHub compte pour **dix** minutes du quota : un seul job iOS mangerait le
   quota du mois à lui seul.

Les deux pointent dans la même direction, et elle n'est plus celle du « temps 1 »
d'origine.

## Décision

**Aucun job iOS chez GitHub Actions. Jamais, à aucun moment du plan.**
La vérification d'iOS se fait en deux temps, et le second attend une seule
chose : qu'un projet Xcode existe et compile.

### Temps 1 (I1, et tout de suite) — en local, sur le Mac d'Ibrahima

La barrière iOS de I1 à I6 est une **exécution locale, collée dans la PR** :

```bash
swift test --package-path apps/ios/OverlearnKit
xcodebuild test -scheme Overlearn \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO
```

La sortie réelle de ces deux commandes est recopiée dans la description de la
pull request, comme l'est déjà la suite web depuis que la facturation est
bloquée (`docs/brief-sql-avant-swift.md`, deuxième texte). C'est exactement le
régime du **mode gratuit** ([ADR 0057](0057-mode-gratuit-brouillon-d-abord.md)) :
on prouve en local, on marque la PR prête, GitHub ne tourne qu'une fois — et sur
Linux uniquement.

**Ce que cela coûte, et il faut le dire.** Une barrière locale n'est pas une
barrière : elle dépend de quelqu'un qui la lance. Une PR iOS peut arriver non
compilée si personne ne joue les deux commandes. C'est le prix du quota gratuit,
et il est assumé **parce que le temps 2 arrive en semaines, pas en phases**.

### Temps 2 (dès que I1 compile) — Xcode Cloud prend la compilation iOS

Xcode Cloud est **inclus dans l'abonnement Apple Developer** avec un quota
d'heures de calcul. Il fait ce que GitHub Actions ferait mal et cher :

- il construit et teste sur **plusieurs simulateurs**, sur les heures d'Apple ;
- il **distribue sur TestFlight** sans que nous ayons à gérer certificats et
  profils — c'est-à-dire sans poser de secret de signature dans le dépôt ;
- il se déclenche sur les branches et les pull requests du dépôt, avec ses
  propres conditions de départ, configurées dans App Store Connect et **non dans
  `ci.yml`**.

**Brancher Xcode Cloud sur le dépôt est une décision d'Ibrahima**, pas une étape
de I1 : cela donne à Apple un accès en lecture au dépôt `overlearn00/over-learn`
par l'application GitHub d'Xcode Cloud. La question lui est posée **à la fin de
I1**, quand il y aura un projet qui compile à lui montrer — pas avant, parce
qu'un workflow qui ne compile rien ne se vérifie pas.

### Signature : Ibrahima se connecte, Claude ne tape aucun identifiant Apple

- **Claude ne saisit jamais d'identifiant Apple**, ni mot de passe, ni code à
  usage unique. La connexion du compte dans Xcode (Settings → Accounts) est
  faite **par Ibrahima, à son clavier**.
- Le **Team ID** (dix caractères, visible dans App Store Connect → Membership)
  **n'est pas un secret** : il figure dans chaque application signée distribuée
  sur l'App Store. Il vit donc dans l'`xcconfig` du dépôt, en clair, à côté de
  l'URL Supabase et de la clé publiable. **À demander à Ibrahima** : I1 pose la
  clé (`DEVELOPMENT_TEAM`), la valeur suit.
- Tant que la valeur manque, les compilations de simulateur tournent avec
  `CODE_SIGNING_ALLOWED=NO` : la signature n'est nécessaire qu'à partir d'un
  appareil réel et de TestFlight.
- Ce qui reste **hors du dépôt pour toujours** : certificats (`.p12`), clés API
  App Store Connect (`.p8`), profils de provisionnement. Règle globale du poste
  de travail : une clé téléchargée est importée là où elle sert, puis mise à la
  Corbeille dans la même session.

### L'identifiant de paquet (bundle identifier)

**Proposé dans l'ADR de I1**, pas ici : il engage le nom de l'application sur
l'App Store et dans App Store Connect, et il se change très mal après le premier
téléversement. La proposition se fait avec le projet Xcode sous les yeux.

### Ce que devient la sortie `ios` du filtre de chemins

Le filtre `.github/filtre-chemins.sh` expose deux sorties, `web` et `ios`.
Celle d'origine devait allumer le job macOS ; ce job n'existera pas. `ios`
**reste**, pour deux raisons honnêtes :

- elle sert déjà, indirectement : c'est elle qui rend lisible, dans la trace du
  job `changes`, pourquoi `e2e` a été sauté sur une PR qui ne touche que
  `apps/ios/` ;
- la retirer ferait tomber des cas du test `filtre-chemins.test.sh`, pour ne rien
  gagner en minutes — une sortie non consommée coûte zéro.

Elle n'allume **rien** : Xcode Cloud lit ses propres conditions chez Apple.

## Ce que disait la première version, et pourquoi elle est caduque

Elle prévoyait un quatrième job, `ios`, sur `macos-latest`, filtré par chemins,
qui aurait joué `swift test` puis `xcodebuild build-for-testing` +
`test-without-building` sur un seul simulateur. L'argument était : « I1 à I6
écrivent tout le code, et une PR non compilée est une PR non relisible. Six
phases sans barrière, c'est six phases de dette. »

L'argument tient toujours ; c'est la **réponse** qui a changé. La dette ne se
paie plus en minutes macOS chez GitHub mais :

- en local, tout de suite, avec la sortie collée dans la PR ;
- chez Apple, dans quelques semaines, sur des heures déjà payées.

Garder le job macOS « en attendant » reviendrait à payer dix fois le prix pour
deux ou trois semaines de couverture, sur un quota gratuit qu'une seule
exécution épuiserait.

## Conséquences

- **`ci.yml` ne gagne aucun job.** Le fichier reste à quatre jobs Linux
  (`changes`, `quality`, `database`, `e2e`) plus le marqueur. Ce qui règle du
  même coup le point que la première version demandait de vérifier en I1 : le
  `needs` de la chaîne de déploiement ne peut pas inclure `ios`, puisqu'`ios`
  n'existe pas.
- **`deploy.yml` n'est pas touché.** Un échec iOS ne peut pas empêcher un
  déploiement web : il n'y a plus de job iOS pour échouer chez GitHub.
- **I1 ne livre pas de workflow iOS.** Il livre le projet Xcode, le paquet
  `OverlearnKit`, l'`xcconfig` (clé `DEVELOPMENT_TEAM` posée, valeur à venir),
  et dans sa description la sortie réelle de `swift test` et de
  `xcodebuild test`.
- **Deux questions pour Ibrahima à la fin de I1** : brancher Xcode Cloud sur le
  dépôt (oui / plus tard), et son Team ID.
- **Android**, plus tard, ajoutera un job sur **Linux** (Gradle y tourne) : pas
  ce dilemme, et pas cette révision.
- La facturation reste à **regarder** (page « Billing » du dépôt,
  `docs/environnements.md`, section « Budget de minutes »). Avec zéro minute
  macOS, le poste iOS y vaut désormais **zéro**.

## Voir aussi

- [ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) — ce que
  `swift test` sur `OverlearnKit` attrape vraiment
- [ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md) — ne pas rejouer
  la CI sur un arbre déjà vérifié
- [ADR 0057](0057-mode-gratuit-brouillon-d-abord.md) — brouillon d'abord, une
  seule exécution par PR
