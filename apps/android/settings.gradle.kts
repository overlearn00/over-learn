// =============================================================================
// LA RACINE GRADLE DU PROJET ANDROID — et c'est bien ICI, pas à la racine du
// dépôt (ADR 0067).
//
// Un `settings.gradle.kts` à la racine du dépôt ferait croire à Gradle que
// `apps/web` et `packages/` lui appartiennent. Le monorepo est tenu par pnpm +
// Turborepo, qui ne compilent rien d'Android : `apps/android` n'est pas un
// espace pnpm (pas de `package.json`).
// =============================================================================
pluginManagement {
    repositories {
        google {
            content {
                includeGroupAndSubgroups("com.android")
                includeGroupAndSubgroups("com.google")
                includeGroupAndSubgroups("androidx")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    // Un dépôt déclaré dans un `build.gradle.kts` échapperait à cette liste.
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google {
            content {
                includeGroupAndSubgroups("com.android")
                includeGroupAndSubgroups("com.google")
                includeGroupAndSubgroups("androidx")
            }
        }
        mavenCentral()
    }
}

rootProject.name = "overlearn-android"

// Deux modules, et la frontière est une règle lisible (ADR 0067) :
//   :core — Kotlin PUR. i18n, formats, codes d'erreur. Aucun Android, aucun
//           Compose, aucune règle métier. Se teste par `:core:test` en
//           quelques secondes, sur un coureur Linux, sans appareil (ADR 0073).
//   :app  — l'application. Compose, écrans, navigation, client Supabase.
include(":core")
include(":app")

// =============================================================================
// LE RÉPERTOIRE DE BUILD, ET POURQUOI IL PEUT SORTIR DU DÉPÔT.
//
// Un apostrophe dans le chemin du dépôt casse TOUS les tests Gradle, et
// l'erreur ne dit pas pourquoi : `ClassNotFoundException` sur chaque classe de
// test, alors que les `.class` sont bien là. La cause est la suivante.
//
// Gradle lance chaque exécuteur de tests dans un processus séparé et lui passe
// son classpath par un fichier d'arguments (`java @fichier`), pas sur la ligne
// de commande. Or le lecteur de fichiers d'arguments de la JVM traite
// l'apostrophe comme un GUILLEMET : un chemin tel que
// `/Users/…/Over'Learn/…/core/build/classes/kotlin/test` est coupé en deux,
// le classpath est mutilé, et le processus de test ne trouve plus rien.
// Vérifié sur place : la même classe se charge avec `-cp` et échoue avec
// `@fichier`. Ce n'est pas un défaut de Gradle à proprement parler, c'est le
// format de la JVM — rien à corriger côté projet.
//
// Le dossier du poste d'Ibrahima s'appelle `Over'Learn`. Les coureurs de CI
// travaillent dans `/home/runner/work/...`, sans apostrophe : la CI n'a jamais
// vu ce problème et ne le verra pas. Déplacer le dépôt n'est pas une décision
// de Claude.
//
// Donc : quand le chemin porte un caractère qui casse un fichier d'arguments,
// les sorties de build vont ailleurs, et une ligne le dit. Les `.class` et les
// jars quittent le chemin fautif, le classpath redevient lisible, les tests
// passent. Rien ne change là où le chemin est sain, CI comprise.
//
// `overlearn.buildDir` (dans `local.properties`) ou `OVERLEARN_BUILD_DIR`
// (environnement) forcent l'emplacement, pour qui veut choisir le sien.
// =============================================================================
val proprietesLocales = java.util.Properties().apply {
    val fichier = file("local.properties")
    if (fichier.exists()) fichier.inputStream().use { load(it) }
}

val buildDirDemande = (
    proprietesLocales.getProperty("overlearn.buildDir")
        ?: System.getenv("OVERLEARN_BUILD_DIR")
        ?: ""
    ).trim()

// Les deux caractères de citation reconnus par le lecteur de fichiers
// d'arguments de la JVM. Un espace, lui, ne pose pas de problème : le fichier
// est écrit une entrée par ligne.
val cheminHostile = rootDir.absolutePath.any { it == '\'' || it == '"' }

val racineDeBuild: File? = when {
    buildDirDemande.isNotEmpty() -> File(buildDirDemande)
    cheminHostile -> {
        // Un nom stable et propre à CE dossier : deux arbres de travail
        // (`.claude/worktrees/...`) ne doivent pas se marcher dessus.
        val empreinte = Integer.toHexString(rootDir.absolutePath.hashCode())
        // ET LE NOM DU DOSSIER DE SECOURS EST ASSAINI, sinon l'évasion ne mène
        // nulle part : le nom du dépôt est `Over'Learn`, donc le chemin de
        // secours portait l'apostrophe qu'il fuyait et les 185 épreuves de
        // `:core` échouaient encore, toutes en `ClassNotFoundException`
        // (relevé au lot A11, le 2026-12-10). Les deux caractères de citation
        // du lecteur de fichiers d'arguments disparaissent du nom ;
        // l'empreinte, elle, garde deux dossiers distincts.
        val nom = rootDir.parentFile.parentFile.name.filterNot { it == '\'' || it == '"' }
        File(
            File(System.getProperty("user.home"), ".overlearn/build-android"),
            "$nom-$empreinte",
        )
    }
    else -> null
}

if (racineDeBuild != null) {
    if (buildDirDemande.isEmpty()) {
        logger.lifecycle(
            "Over'Learn : le chemin du dépôt contient une apostrophe, " +
                "qui casse le fichier d'arguments des processus de test de la JVM. " +
                "Les sorties de build vont dans ${racineDeBuild.absolutePath} " +
                "(voir le commentaire de apps/android/settings.gradle.kts).",
        )
    }
    gradle.beforeProject {
        val sousDossier = path.replace(":", "_").removePrefix("_").ifEmpty { "racine" }
        layout.buildDirectory.set(File(racineDeBuild, sousDossier))
    }
}
