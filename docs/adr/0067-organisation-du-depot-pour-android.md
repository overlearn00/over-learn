# ADR 0067 — `apps/android` et un module `core`, l'équivalent Kotlin d'`OverlearnKit`

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

## Contexte

Le dépôt est un monorepo pnpm + Turborepo. Il porte déjà deux clients :
`apps/web` (Next.js, espace pnpm) et `apps/ios`
([ADR 0045](0045-organisation-du-depot-pour-ios.md)), qui n'est **pas** un espace
pnpm — pas de `package.json`, donc absent du glob `apps/*` de
`pnpm-workspace.yaml` — et que Turborepo ne compile pas.

Android est le troisième client. Gradle ne connaît ni pnpm ni Node, exactement
comme Xcode. La question n'est donc pas « quelle organisation inventer » mais
« l'organisation d'iOS tient-elle une seconde fois ».

Trois options, les mêmes qu'en novembre et avec les mêmes conséquences :

1. **Un dépôt séparé.** `tokens.json` et `ui_strings` sont les sources uniques
   du style et des textes ([ADR 0003](0003-design-tokens-trois-couches.md),
   [ADR 0004](0004-textes-en-base.md)). Deux dépôts voudraient dire recopier les
   sorties générées, ou publier un artefact Maven à chaque changement de
   couleur. La barrière de dérive de la CI ne verrait plus rien.
2. **Un module Android dans `apps/web`.** Non : les deux n'ont en commun que les
   générateurs.
3. **`apps/android` dans ce dépôt, en deux modules Gradle.**

## Décision

**`apps/android`, dans ce dépôt**, en **deux modules Gradle** qui reprennent la
frontière d'`OverlearnKit` :

```
apps/android/
  settings.gradle.kts        racine Gradle du projet Android (pas la racine du dépôt)
  build.gradle.kts
  gradle/libs.versions.toml  catalogue de versions (une seule liste de versions)
  core/                      module Kotlin — l'équivalent d'OverlearnKit
    src/main/kotlin/fr/overlearn/core/
      api/                   client supabase-kt, appels de RPC, modèles, codes d'erreur
      i18n/                  ICU, typographie française, formats, traducteur
      tokens/                Tokens.kt (LIEN SYMBOLIQUE) + accès typés
    src/main/assets/
      fallback.fr.json       copie générée par `pnpm i18n:pull`
    src/test/kotlin/         JUnit 5, sur la JVM, sans appareil (ADR 0073)
  app/                       module d'application — Compose, écrans, navigation
    src/main/kotlin/fr/overlearn/app/
    src/androidTest/kotlin/  Compose UI tests, sur appareil ou émulateur (ADR 0073)
```

### Ce qui va dans `core`, et ce qui n'y va jamais

| Dans `core`                                                | Jamais dans `core`                                        |
| ---------------------------------------------------------- | --------------------------------------------------------- |
| Le client `supabase-kt` et **tous** les appels de RPC      | Un `@Composable`                                          |
| Les modèles de données (`kotlinx.serialization`)           | Une référence à `androidx.compose.*`                      |
| La table des codes d'erreur → clés `ui_strings` (ADR 0069) | Un `Activity`, un `Fragment`, un `Context` passé en champ |
| Le résolveur ICU, la typographie française, les formats    | Une décision de mise en page                              |
| Les tokens générés, exposés en types Kotlin                | Une règle métier (elle est en base)                       |

**Pourquoi deux modules et pas un seul.** Trois raisons, dans cet ordre, et ce
sont celles d'[ADR 0045](0045-organisation-du-depot-pour-ios.md) relues pour
Gradle :

1. **Les tests d'ICU et de typographie doivent tourner sans appareil.** Un
   module Kotlin pur (ou Android `library` sans dépendance Compose) se teste par
   `./gradlew :core:test` sur la JVM, en quelques secondes et sur un coureur
   Linux ([ADR 0074](0074-ci-android-job-filtre-sur-linux.md)). Un test logé
   dans le module d'application réclamerait un émulateur, c'est-à-dire la
   virtualisation imbriquée, c'est-à-dire des minutes et une fragilité qu'on
   n'a aucune raison de payer pour vérifier un pluriel.
2. **La frontière devient une règle lisible.** `core` ne connaît pas Compose ;
   le module d'application ne parle jamais directement à PostgREST. Une règle
   métier qui s'écrirait dans un écran se verrait à la relecture, parce qu'elle
   serait **du mauvais côté d'une frontière de module** et non simplement dans
   le mauvais fichier.
3. **La même forme sur les trois clients.** `packages/i18n` (TypeScript),
   `OverlearnKit` (Swift) et `core` (Kotlin) portent les mêmes quatre
   responsabilités. Ce n'est pas du code partagé : c'est une **forme** partagée,
   et c'est ce qui rend lisible l'écart entre deux plateformes natives.

### Le nom : `core`, et pas `OverlearnKit`

Le module Gradle s'appelle `:core`, son paquet Kotlin est `fr.overlearn.core`.
Reprendre le nom `OverlearnKit` aurait semblé élégant et aurait coûté cher à la
lecture : dans une conversation ou une trace de CI, « OverlearnKit » doit
désigner **un** objet. Deux paquets homonymes dans deux langages sont une source
d'erreur gratuite.

### Ce que Turborepo et pnpm savent, et ce qu'ils ne savent pas

**Ils ne compilent rien d'Android.** `apps/android` ne reçoit pas de
`package.json`, n'entre donc pas dans `pnpm-workspace.yaml`, et `turbo.json` ne
gagne aucune tâche. Raison : Gradle tourne bien sur Linux — c'est la différence
avec `xcodebuild` — mais il réclame le **SDK Android**, que ni la machine
d'Ibrahima aujourd'hui ni le coureur de `quality` n'ont. Une tâche Turborepo qui
échoue partout sauf là où le SDK est installé n'est pas une tâche, c'est un
piège. La compilation Android est un job à part, filtré par chemin
([ADR 0074](0074-ci-android-job-filtre-sur-linux.md)).

**Ce qu'ils savent quand même, par les générateurs** :

- `pnpm tokens:build` écrit déjà
  `packages/design-tokens/generated/Tokens.kt` (679 lignes, à jour), et
  `pnpm tokens:check` refuse une PR où la sortie aurait dérivé ;
- `pnpm i18n:pull` devra écrire une **seconde copie** de `fallback.fr.json` dans
  `core/src/main/assets/`, avec la même garde de dérive que la copie iOS
  (`pnpm ios:sync`, étape « Repli français - dérive » de `ci.yml`). C'est le même
  arbitrage que `docs/ios/etat-des-generateurs.md` §2 et il se tranche de la même
  façon : un fichier généré de plus ne coûte rien ; un module qui lit hors de
  son dossier coûte un jour de débogage. **À livrer en A1**, avec sa garde.

### `Tokens.kt` est lu par lien symbolique, comme `Tokens.swift`

`core/src/main/kotlin/fr/overlearn/core/tokens/Tokens.kt` est un **lien
symbolique** vers `packages/design-tokens/generated/Tokens.kt`. Un seul fichier,
donc aucune copie à garder à jour, et la garde de dérive existante le couvre
déjà.

L'autre voie — déclarer un `kotlin.srcDir("../../packages/design-tokens/generated")`
dans `core/build.gradle.kts` — a été écartée : elle fonctionne, mais le fichier
cesse d'apparaître dans l'arborescence du module, et une racine de sources
invisible se découvre le jour où quelqu'un cherche d'où vient une couleur. Le
lien symbolique, lui, se voit avec un `ls`, et c'est **déjà le mécanisme d'iOS** :
un seul mécanisme pour deux plateformes.

Conséquence assumée, la même qu'iOS : un clone sur un système de fichiers sans
liens symboliques (Windows sans `core.symlinks`) ne compile pas. Le dépôt a
déjà fait ce choix en I1.

### La palette Material 3 est remplacée, pas étendue

`Tokens.kt` expose `OverLearnTheme.Light` / `.Dark`. Le thème Compose de
l'application construit son `ColorScheme` **uniquement** à partir de ces
valeurs ; aucune couleur de `androidx.compose.material3` n'est conservée, et
aucun `Color(0xFF…)` n'est écrit dans le code applicatif. C'est la règle 2 de
`CLAUDE.md`, transposée telle quelle depuis ce qui a été fait pour Tailwind :
remplacer, jamais étendre. Le dire ici parce qu'un `MaterialTheme` par défaut
compile parfaitement et peint violet.

## Conséquences

- `.gitignore` gagne les sorties Gradle et Android Studio :
  `apps/android/.gradle/`, `apps/android/build/`, `apps/android/*/build/`,
  `local.properties`, `.idea/`, `*.iml`, `.cxx/`. **À faire en A1.**
  `local.properties` est le fichier à ne surtout pas versionner : il porte le
  chemin du SDK, donc un chemin de machine.
- **Le catalogue de versions (`gradle/libs.versions.toml`) est obligatoire dès
  A1.** Une version écrite dans deux `build.gradle.kts` divergera, et c'est la
  plus permissive qui décidera — le même raisonnement que pour
  `.github/filtre-chemins.sh`.
- `apps/android` est un **projet Gradle autonome** : sa racine est
  `apps/android/settings.gradle.kts`, pas la racine du dépôt. Un
  `settings.gradle.kts` à la racine ferait croire à Gradle que `apps/web` et
  `packages/` lui appartiennent.
- L'**`applicationId`** et la signature n'appartiennent pas à cette ADR. Un
  `applicationId` se change très mal après le premier téléversement sur Play, et
  il se propose avec le projet sous les yeux : **ADR d'A1**, exactement comme
  l'identifiant de paquet iOS ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md),
  section « L'identifiant de paquet »).
- Les secrets d'environnement (URL du projet Supabase, clé publiable) ne vivent
  **pas** dans le code Kotlin. Ils arrivent par `local.properties` (non
  versionné) ou par une variable d'environnement, et sont exposés au code par
  `buildConfigField`. Un `local.properties.example` est versionné, à l'image de
  `apps/web/.env.example` et de l'`xcconfig.example` d'iOS. **À livrer en A1.**
  La clé `service_role` n'approche jamais ce fichier
  ([ADR 0048](0048-supabase-swift-comme-client.md), et c'est une règle de
  `CLAUDE.md`).

## Voir aussi

- [ADR 0045](0045-organisation-du-depot-pour-ios.md) — la même découpe pour iOS,
  dont celle-ci est la relecture
- [ADR 0073](0073-tests-android.md) — ce que `:core:test` attrape, et ce qu'il
  faut un appareil pour voir
- [ADR 0074](0074-ci-android-job-filtre-sur-linux.md) — où ce projet Gradle est
  compilé
