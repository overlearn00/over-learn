# Le projet Android

Client Android d'Over'Learn (Kotlin + Compose). Le backend est le **même** que
celui du site et de l'application iOS : un projet Supabase en région EU. Rien de
métier ne vit ici — les règles sont dans Postgres (RLS, fonctions SQL,
triggers), parce qu'une règle écrite dans un client ne s'appliquerait qu'à un
client sur trois.

## Ce qu'il faut sur la machine

| Outil        | Version                | Pourquoi celle-là                                                         |
| ------------ | ---------------------- | ------------------------------------------------------------------------- |
| JDK du démon | **21**                 | AGP 8.13 ne lit ni le JDK 26 ni le 19. Le JBR d'Android Studio en est un. |
| Gradle       | 8.14.3, par le wrapper | `./gradlew`, jamais le `gradle` du `PATH`                                 |
| SDK Android  | plates-formes 35 et 36 | `compileSdk`/`targetSdk` = 36 (ADR 0068)                                  |

**DEUX VERSIONS DE JAVA, ET CE N'EST PAS UNE ERREUR.**

- Le **démon Gradle** tourne sur le **JDK 21**. C'est ce qu'AGP accepte, et ce
  que fournit Android Studio (`.../Contents/jbr/Contents/Home`). Il se pose par
  `org.gradle.java.home` dans `local.properties`, ou par `JAVA_HOME`. Il n'est
  PAS dans `gradle.properties` : ce chemin est propre à la machine, et
  l'écrire là casserait le projet sur tout autre poste, coureur de CI compris.
- Le **bytecode produit** cible **Java 17**, et c'est une décision distincte :
  ce code passe par D8 et finit sur un appareil qui peut être sous API 26
  (ADR 0068). Elle est versionnée, dans chaque module (`jvmTarget`,
  `compileOptions`).

Le `java` du `PATH` de ce poste est un JDK 26 : il ne doit jamais servir ici.

```bash
cd apps/android
cp local.properties.example local.properties   # puis remplir
JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ./gradlew :core:test
```

## Les deux modules

- **`:core`** — Kotlin **pur**. i18n (pluriels, nombres, typographie française),
  codes d'erreur. Aucun Android, aucun Compose, aucune règle métier. Ses tests
  tournent en quelques secondes, sans appareil, sur un coureur Linux (ADR 0073).
- **`:app`** — l'application. Compose, écrans, navigation, client Supabase,
  coffre de session.

## Deux fichiers qui n'en sont pas

`Tokens.kt` et `fallback.fr.json` sont des **liens symboliques** vers les
fichiers générés du monorepo (`pnpm tokens:build`, `pnpm i18n:pull`). Une copie
aurait divergé ; un lien ne peut pas (ADR 0067).

- `app/src/main/kotlin/fr/overlearn/app/tokens/Tokens.kt` →
  `packages/design-tokens/generated/Tokens.kt`
- `app/src/main/assets/fallback.fr.json` → `packages/i18n/fallback.fr.json`

## Les sorties de build peuvent sortir du dépôt

Si le chemin du dépôt contient une **apostrophe** — c'est le cas sur le poste
d'Ibrahima (`~/Desktop/Over'Learn`) — les sorties de build vont dans
`~/.overlearn/build-android/<dossier>-<empreinte>/`, et une ligne le dit au
démarrage.

La raison est une propriété de la JVM, pas un défaut du projet : Gradle passe le
classpath de chaque processus de test par un **fichier d'arguments**
(`java @fichier`), et le lecteur de ces fichiers traite l'apostrophe comme un
**guillemet**. Le classpath est coupé en deux, et chaque classe de test devient
introuvable — `ClassNotFoundException` sur toutes, alors que les `.class` sont
bien là. Le commentaire de `settings.gradle.kts` détaille la mesure.
`overlearn.buildDir` (dans `local.properties`) force un autre emplacement.
Les coureurs de CI travaillent dans `/home/runner/...` : ils n'ont jamais vu ce
problème.

## Ce qui tourne où

| Quoi                         | Où                  | Commande                                   |
| ---------------------------- | ------------------- | ------------------------------------------ |
| Tests de `:core` (JUnit 5)   | CI **et** local     | `./gradlew :core:test`                     |
| Tests de `:app` (JUnit 4)    | CI **et** local     | `./gradlew :app:testDebugUnitTest`         |
| Assemblage debug             | CI **et** local     | `./gradlew :app:assembleDebug`             |
| Tests Compose instrumentés   | CI **et** local     | `./gradlew :app:connectedDebugAndroidTest` |
| Recette avec compte éphémère | **local seulement** | `bash scripts/recette-android.sh`          |

Les tests instrumentés tournent sur un émulateur de GitHub, dans le job `emulateur`
(ADR 0094). Il joue toute la suite et photographie l'administration : captures, rapport
et journaux sont dans l'artefact `captures-android`, gardé sept jours. Le job `android`
ne les attend pas.

## Ce qui n'est pas là, et pourquoi

- **Fraunces et Lexend.** Le dépôt ne porte que des `.woff2`, que le chargeur de
  polices d'Android ne lit pas (CoreText, sur iOS, le lit). La conversion
  demande un outil absent du poste, et télécharger les `.ttf` d'origine n'est
  pas une décision de Claude. En attendant, la famille système — voir
  `ui/theme/Polices.kt`, qui est le seul fichier à changer le jour où les TTF
  arrivent.
- **Icône de lancement.** Travail de charte, avec Aïda, en A7.
- **Room, offline-first, Hilt.** Refusés, avec les raisons, dans l'ADR 0070.
