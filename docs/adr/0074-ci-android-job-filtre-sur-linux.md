# ADR 0074 — Un job Android chez GitHub, sur Linux, filtré par chemin, avec son cache Gradle

**Date :** 2026-12-09 · **Statut :** accepté, **amendé le 2026-12-09 (A1)** et
**le 2026-12-27 ([ADR 0094](0094-les-tests-d-interface-android-se-jouent-chez-github.md))** ·
**Phase :** A0

> **Amendement du 2026-12-27.** « Aucun émulateur, aucun test instrumenté » n'est plus
> vrai : le dépôt est public, et un job à part, `emulateur`, joue toute la suite. Le job
> `android` décrit ici ne change pas. Raisons et temps mesurés dans l'ADR 0094.

> **Amendement d'A1 — le JDK du démon et la cible du bytecode sont DEUX
> décisions.** Cet ADR écrivait « JDK 17 » et `jvmToolchain(17)` comme si c'était
> la même chose. La mesure, en montant le projet, a montré que non :
>
> - **le JDK qui fait tourner le démon Gradle et le compilateur Kotlin est le 21.** AGP 8.13 ne lit ni le JDK 26 (celui du `PATH` sur le poste
>   d'Ibrahima, par Homebrew) ni le 19 (Oracle, également installé). Android
>   Studio embarque un JBR 21 : c'est celui-là. Et aucun JDK 17 n'existe sur ce
>   poste — `jvmToolchain(17)` échouait donc à la résolution, avec « Cannot find
>   a Java installation on your machine matching {languageVersion=17} ». La CI,
>   elle, prend `java-version: 21` par `setup-java` ;
> - **le bytecode produit reste de classe 17** (`jvmTarget = JVM_17`,
>   `sourceCompatibility`/`targetCompatibility = 17`), parce qu'il passe par D8
>   et finit sur un appareil qui peut être sous API 26
>   ([ADR 0068](0068-version-minimale-android-api-26.md)). Viser 21 ferait
>   dépendre la compilation d'un désucrage dont nous n'avons aucun besoin.
>
> Autrement dit : `jvmToolchain(21)` + `jvmTarget(17)`, et un commentaire dans
> chaque fichier de build qui dit pourquoi les deux diffèrent. Les écrire égaux
> — dans un sens ou dans l'autre — casse soit la résolution du JDK, soit le
> support d'API 26.
>
> **Le niveau d'API de l'image du coureur**, que cet ADR laissait « à vérifier
> en A1 » : la vérification se fait à la première exécution verte du job, et le
> résultat est à écrire ici. Le poste, lui, porte les plates-formes 35 et 36 ; le
> projet compile contre 36.

## Contexte

`.github/workflows/ci.yml` tourne aujourd'hui en **cinq jobs, tous sur
`ubuntu-latest`** : `changes` (le filtre de chemins), `quality` (générateurs,
dérive, barrières, format, lint, types, build web), `database` (migrations +
pgTAP), `e2e` (Playwright) et `marqueur` (l'artefact « suite complète passée »).
Chaque job porte la **garde de brouillon** (`pull_request.draft != true`,
[ADR 0057](0057-mode-gratuit-brouillon-d-abord.md)), et
`.github/forme-des-workflows.test.sh` vérifie qu'aucun ne l'oublie.

[ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) a refusé **tout** job iOS
chez GitHub : une minute de coureur macOS compte dix fois une minute Linux, et
le projet travaille sur le quota gratuit. Sa dernière conséquence annonce
celle-ci : « **Android**, plus tard, ajoutera un job sur **Linux** (Gradle y
tourne) : pas ce dilemme, et pas cette révision. »

C'est exact, et c'est toute la différence : **Gradle tourne sur Linux.** Il n'y a
donc aucune raison de déporter la compilation Android ailleurs, et aucun
équivalent Xcode Cloud à attendre.

Il reste un dilemme, plus petit : **l'émulateur**. Un test instrumenté demande un
appareil, donc un émulateur, donc de la virtualisation imbriquée sur le coureur —
plusieurs minutes de démarrage et une source d'échecs intermittents qui apprend à
relancer les jobs au hasard.

## Décision

**Un seul job Android, `android`, sur `ubuntu-latest`, filtré par chemin, qui ne
démarre aucun émulateur.**

### Ce que le job fait, et dans cet ordre

```
checkout
setup-java (JDK 21, distribution temurin)  ← voir l'amendement en tête
gradle/actions/setup-gradle   ← le cache, dès le premier jour
./gradlew :core:test          ← JUnit 5, les vecteurs ICU, la typographie,
                                 les codes d'erreur, la machine d'états
./gradlew :app:assembleDebug  ← la preuve que ça compile
```

Trois précisions qui comptent :

- **Le JDK est déclaré, pas emprunté au coureur**, et la version de compilation
  est fixée dans le build par une _toolchain_ Gradle (`jvmToolchain(21)`), tandis
  que le bytecode visé reste **17** (`jvmTarget`). Sans la toolchain, une mise à
  jour de l'image du coureur change le compilateur sous nos pieds, et le symptôme
  est une erreur qui n'existait pas la veille. Sans la cible 17, D8 et les
  appareils sous API 26 deviennent un pari. Voir l'amendement en tête.
- **Le cache Gradle est posé dès A1, pas « quand ce sera lent ».** Une
  compilation Android sans cache télécharge l'ordre de deux cents mégaoctets de
  dépendances **à chaque exécution** ; c'est de la minute facturée et de la
  bande passante pour rien. `gradle/actions/setup-gradle` met en cache les
  dépendances et les sorties de tâches, et sait écrire le cache seulement depuis
  la branche par défaut.
- **Le SDK Android** est préinstallé sur les images Ubuntu de GitHub. Ce qui
  reste à vérifier en A1, et à écrire dans la PR : **quels niveaux d'API** sont
  présents, et si le `compileSdk` choisi en fait partie. Un `compileSdk` absent
  de l'image déclenche un téléchargement de SDK à chaque exécution — et, avec
  certaines versions du plugin, une acceptation de licence qui échoue en silence.

### Ce que le job ne fait pas

- **Aucun émulateur, aucun test instrumenté.** Les tests Compose instrumentés et
  les parcours ([ADR 0073](0073-tests-android.md)) tournent **en local**, sur le
  Mac ou sur un appareil, et leur sortie réelle est **collée dans la description
  de la pull request** — exactement le régime iOS et le régime web depuis que la
  facturation est bloquée ([ADR 0057](0057-mode-gratuit-brouillon-d-abord.md)).
  **Ce que cela coûte, et il faut le dire** : une barrière locale n'est pas une
  barrière, elle dépend de quelqu'un qui la lance. Une PR Android peut arriver
  avec un parcours cassé si personne ne joue les commandes. C'est le prix du
  quota gratuit, et il est assumé — à la différence d'iOS, il n'y a **pas** de
  « temps 2 » qui arrive dans quelques semaines pour rattraper : le jour où un
  émulateur en CI devient nécessaire, ce sera une ADR, avec les minutes sous les
  yeux.
- **Pas d'Android Lint dans le premier jet.** Lint sur un projet neuf sort des
  dizaines d'avertissements hérités des gabarits, et une barrière qui rougit dès
  la première PR s'apprend à ignorer. Il s'ajoute **avec sa ligne de base**,
  quand il y a du code à mesurer. Les barrières qui comptent — couleur en dur,
  texte en dur, règles dys — sont celles de `pnpm guards`, et c'est A1 qui les
  étend au Kotlin ([ADR 0073](0073-tests-android.md), conséquences).
- **Pas de signature, pas de `bundleRelease`, pas de téléversement.** La
  signature et la Play Console sont la phase **A7**, bloquée par Ibrahima. Ce qui
  reste hors du dépôt pour toujours : le magasin de clés (`.jks`), son mot de
  passe, et la clé d'API de la Play Console.

### Où le job s'accroche, fichier par fichier

C'est la partie demandée par le brief, et elle n'écrit rien : elle dit où écrire.

**1. `.github/filtre-chemins.sh` — une troisième sortie.**
Le script écrit aujourd'hui deux lignes (`web=`, `ios=`). Il écrira trois
(`android=`). Les motifs à toucher, dans l'ordre existant — **et l'ordre EST la
règle, le premier motif qui correspond gagne** :

| Motif                                                                | `web` | `ios` | `android` |
| -------------------------------------------------------------------- | ----- | ----- | --------- |
| `.github/workflows/*` · `.github/filtre-chemins*`                    | vrai  | vrai  | **vrai**  |
| `apps/ios/*`                                                         | —     | vrai  | —         |
| **`apps/android/*`** (nouveau motif, après celui d'iOS)              | —     | —     | **vrai**  |
| `packages/design-tokens/*` · `packages/i18n/*` · `packages/avatar/*` | vrai  | vrai  | **vrai**  |
| `supabase/*` · `packages/*`                                          | vrai  | —     | —         |
| `docs/*` · `*.md`                                                    | —     | —     | —         |
| tout le reste                                                        | vrai  | —     | —         |

Le motif des paquets partagés gagne une troisième colonne pour la raison qui lui
a donné les deux premières : ils **produisent** `Tokens.kt` et les vecteurs de
test.

**2. `.github/filtre-chemins.test.sh` — dix-neuf cas à rallonger.**
Chaque cas attend aujourd'hui deux lignes ; il en attendra trois. Le fichier de
test change donc **dans la même PR** que le filtre, sinon il rougit — et c'est
bien ce qu'on veut : ce test tourne sur un Mac en une seconde, sans GitHub
Actions, et c'est la seule façon de relire ce filtre quand les minutes sont
bloquées.

**3. `ci.yml`, job `changes` — une sortie de plus.**
`outputs:` gagne `android: ${{ steps.filter.outputs.android }}`. L'étape qui
appelle le filtre n'a rien à changer : elle écrit déjà ce que le script lui
donne.

**4. `ci.yml`, un job `android` — après `e2e`, avant `marqueur`.**
Sa condition reprend **mot pour mot** la forme de celle d'`e2e`, et pour la même
raison :

```yaml
needs: changes
if: >-
  ${{ !cancelled()
  && github.event_name == 'pull_request'
  && github.event.pull_request.draft != true
  && needs.changes.outputs.android != 'false' }}
```

- **`!= 'false'` et non `== 'true'`** : si le job `changes` **tombe**, sa sortie
  est vide, et `== 'true'` ferait sauter le job en silence — une panne de la
  détection désarmerait la vérification. Écrit ainsi, un `changes` perdu fait
  **tourner** le job. C'est le raisonnement du commentaire d'`e2e` dans `ci.yml`,
  tiré de l'exécution 46222497306.
- **`github.event_name == 'pull_request'`**, et c'est le point à ne pas rater.
  `ci.yml` est aussi appelée par `deploy.yml` (`workflow_call`) après une fusion
  dans `main`, et `deploy.yml` enchaîne : `migrate` ne part que si
  `needs.ci.result` vaut `success` ou `skipped`. Or `ci` est **un seul résultat
  pour tous ses jobs** : un job Android rouge sur `main` **bloquerait la
  migration et le déploiement web**. Ce serait une régression franche par rapport
  à [ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md), dont la conséquence
  dit : « Un échec iOS ne peut pas empêcher un déploiement web. » On tient la
  même règle pour Android, et le moyen est que le job ne tourne **que sur les
  pull requests**. Il n'y a d'ailleurs rien à y apprendre sur `main` : c'est le
  même arbre, vérifié une minute plus tôt sur la PR
  ([ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md)).
- La **garde de brouillon** est obligatoire, et
  `.github/forme-des-workflows.test.sh` la réclame : un job de `ci.yml` sans
  `pull_request.draft` fait rougir ce test. C'est une barrière gratuite, et elle
  travaille pour nous.

**5. `ci.yml`, job `marqueur` — la question qu'il faut poser, pas trancher
seul.**

`marqueur` exige aujourd'hui `quality`, `database` **et** `e2e` en `success`. Y
ajouter `android` sous la même règle stricte aurait un effet qu'une lecture
rapide ne voit pas : **plus aucune pull request ne poserait de marqueur**, sauf
celles qui touchent à la fois au web et à Android. Un job sauté par le filtre
rend `result == 'skipped'`, pas `success`. Le marqueur — dont tout l'objet est
d'éviter de rejouer la CI sur un arbre déjà vérifié
([ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md)) — deviendrait
inutilisable.

**Décision pour A1 : `android` n'entre PAS dans les `needs` de `marqueur`.** Le
marqueur garde exactement le sens qu'il a aujourd'hui — « `quality`, `database`
et `e2e` sont passés sur cet arbre » — et il ne prétend rien sur Android. Ce
n'est pas un mensonge, c'est une portée.

**La limite assumée, écrite franchement** : un arbre peut donc porter un marqueur
alors que son job Android était rouge. Ce que `deja-verifie` saute alors sur
`main`, c'est la CI **web**, et le déploiement **web** — qui est bien ce que
`deploy.yml` déploie. Ce qui empêche la fusion d'une PR Android rouge n'est pas le
marqueur : c'est la relecture, et c'est la règle du projet (« tout passe par une
pull request »).

**La question pour Ibrahima**, posée ici et non tranchée : faut-il que `marqueur`
tienne un job **sauté par le filtre de chemins** pour acceptable (`skipped` aussi
bien que `success`), pour `e2e` comme pour `android` ? Cela rendrait le marqueur
plus souvent posé, et cela **amende [ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md)**,
dont le commentaire dans `ci.yml` refuse explicitement cette lecture (« un
marqueur veut dire "la suite complète est passée sur cet arbre", jamais "on a
regardé ce qu'il y avait à regarder" »). Un amendement d'ADR ne se glisse pas
dans un lot : il a sa propre ADR, en A1, si Ibrahima le veut.

**6. `deploy.yml` — rien à changer.** Grâce au point 4, il n'y a pas de job
Android à échouer sur `main`.

## Conséquences

- `ci.yml` passe de cinq à **six jobs, tous sur Linux**. Le poste macOS reste à
  **zéro minute** ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)).
- La sortie `ios` du filtre n'allume toujours **rien** (Xcode Cloud lit ses
  propres conditions chez Apple) ; la sortie `android`, elle, **allume un job**.
  Le filtre a donc désormais une sortie consommée et une sortie documentaire, et
  c'est à dire dans son en-tête pour qu'on ne « nettoie » pas la seconde.
- **A1 livre** : `filtre-chemins.sh` + son test, la sortie `android` de
  `changes`, le job `android`, et dans la description de la PR la sortie réelle
  de `./gradlew :core:test` et des tests instrumentés joués en local.
- La facturation reste à **regarder** (`docs/environnements.md`, section
  « Budget de minutes »). Un job Gradle avec cache coûte quelques minutes Linux ;
  c'est le premier poste Android, et il est à mesurer après trois PR, pas à
  estimer ici.
- Le jour où un émulateur en CI devient nécessaire — un parcours qui ne se
  vérifie pas autrement, ou un défaut qui revient — c'est une ADR, avec le coût
  réel en minutes sous les yeux.

## Voir aussi

- [ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) — pourquoi il n'y a
  aucun job iOS ici, et pourquoi Android, lui, en a un
- [ADR 0056](0056-ne-pas-reverifier-un-arbre-deja-verifie.md) — le marqueur, son
  sens exact, et la question posée ci-dessus
- [ADR 0057](0057-mode-gratuit-brouillon-d-abord.md) — brouillon d'abord, une
  seule exécution par pull request
- [ADR 0073](0073-tests-android.md) — ce que `:core:test` attrape, et ce qu'il
  faut un appareil pour voir
