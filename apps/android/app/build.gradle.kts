// =============================================================================
// :app — L'APPLICATION. Compose, écrans, navigation, client Supabase.
//
// Ce module ne porte AUCUNE règle métier : elles vivent dans Postgres (RLS,
// fonctions SQL, triggers) et sont les mêmes pour les trois clients. Android
// appelle et affiche.
// =============================================================================
import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

/**
 * LA CONFIGURATION D'ENVIRONNEMENT — hors du code source.
 *
 * L'URL du projet Supabase et la clé **publiable** (`anon`) ne sont pas des
 * secrets : la clé publiable est déjà dans le navigateur de chaque visiteur du
 * site. Elles ne sont pour autant pas écrites dans le code, pour une raison
 * pratique : la recette et la production n'ont pas la même adresse, et un
 * fichier versionné obligerait à modifier le code pour changer de cible.
 *
 * Trois sources, dans cet ordre : `local.properties` (poste de travail, non
 * versionné), l'environnement (CI), puis le vide — qui compile et refuse de
 * se connecter, avec un message lisible. `local.properties.example` montre la
 * forme attendue.
 *
 * LA CLÉ `service_role` N'APPROCHE JAMAIS CE FICHIER (CLAUDE.md, ADR 0069).
 */
val locales = Properties().apply {
    val fichier = rootProject.file("local.properties")
    if (fichier.exists()) fichier.inputStream().use { load(it) }
}

fun reglage(cle: String, variable: String): String =
    (locales.getProperty(cle) ?: System.getenv(variable) ?: "").trim()

android {
    namespace = "fr.overlearn.app"
    // compileSdk suit targetSdk ; les deux sont une contrainte de la boutique,
    // pas un choix de produit (ADR 0068).
    compileSdk = 36

    defaultConfig {
        // L'`applicationId` définitif engage le nom sur Play et ne se change
        // PLUS après le premier téléversement. Ibrahima l'a tranché le
        // 2026-12-10 : `fr.overlearn.app` (ADR 0084).
        //
        // Le suffixe `.dev` n'a pas disparu, il a changé de place : il est
        // désormais porté par le seul type `debug` (voir `buildTypes`). La
        // protection reste donc entière — un téléversement accidentel part
        // d'une compilation `release`, qui porte le bon nom — et elle gagne
        // ceci : une installation de développement et une installation du
        // magasin peuvent vivre côte à côte sur le même téléphone, ce qui
        // est exactement ce dont Aïda aura besoin pour comparer.
        applicationId = "fr.overlearn.app"
        // API 26 : la part d'appareils des familles visées, et deux API dont
        // nous avons besoin — `java.time` et le cadre d'autofill, qui est ce
        // qui permet au code parental de REFUSER d'être enregistré (ADR 0068).
        minSdk = 26
        targetSdk = 36
        // Play exige un numéro strictement croissant à chaque envoi :
        // `scripts/android-bundle.sh` donne ici le nombre de commits, comme
        // `scripts/ios-archive.sh`. Hors magasin, 1 suffit.
        versionCode = reglage("overlearn.versionCode", "OVERLEARN_VERSION_CODE").toIntOrNull() ?: 1
        versionName = "0.1.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"

        buildConfigField(
            "String",
            "SUPABASE_URL",
            "\"${reglage("overlearn.supabaseUrl", "OVERLEARN_SUPABASE_URL")}\"",
        )
        buildConfigField(
            "String",
            "SUPABASE_PUBLISHABLE_KEY",
            "\"${reglage("overlearn.supabasePublishableKey", "OVERLEARN_SUPABASE_PUBLISHABLE_KEY")}\"",
        )
        // L'adresse du SITE, pour les liens envoyés par courriel. Vide, elle
        // laisse GoTrue employer l'adresse de son projet.
        buildConfigField(
            "String",
            "WEB_URL",
            "\"${reglage("overlearn.webUrl", "OVERLEARN_WEB_URL")}\"",
        )
    }

    buildTypes {
        debug {
            // Le nom de développement vit ICI, et nulle part ailleurs :
            // `scripts/recette-android.sh` pilote une compilation `debug` et
            // continue donc de viser `fr.overlearn.app.dev`.
            applicationIdSuffix = ".dev"
        }

        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    testOptions {
        // Le journal de supabase-kt passe par `android.util.Log`, qui n'existe
        // pas hors d'un appareil : ses appels ne font rien au lieu de lever.
        unitTests.isReturnDefaultValues = true
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

kotlin {
    // Le JDK qui compile (21, le JBR d'Android Studio) et le bytecode produit
    // (17, ce que D8 et un appareil sous API 26 digèrent) sont deux décisions
    // distinctes. Voir `core/build.gradle.kts` et `LISEZ-MOI.md`.
    jvmToolchain(21)
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

/**
 * LA FAMILLE `androidx.lifecycle` ÉPINGLÉE — et ce n'est pas du zèle.
 *
 * `androidx.lifecycle` est un « atomic group » : Gradle impose la MÊME version
 * à ses quinze artefacts. Il suffit donc qu'une dépendance transitive demande
 * un seul membre en 2.11.0 pour que les quinze y montent, y compris ceux que
 * nous déclarons en 2.9.4. Et les AAR de 2.11.0 exigent « Android Gradle plugin
 * 9.1.0 or higher » : le contrôle des métadonnées refuse la compilation, avec
 * quatre refus et aucun rapport apparent avec notre catalogue.
 *
 * Toutes les demandes EXPLICITES que nous avons mesurées sont inférieures ou
 * égales à 2.9.2 (navigation 2.9.6 demande 2.9.0, activity 1.11.0 demande
 * 2.6.1, compose ui 1.11.4 demande 2.9.2) : la montée à 2.11.0 vient de
 * l'alignement du groupe, pas d'un besoin d'API. Redescendre à 2.9.4 ne prive
 * donc personne de rien.
 *
 * CE QU'IL FAUDRA FAIRE LE JOUR DE LA MONTÉE D'AGP : enlever ce bloc, et
 * laisser l'alignement faire son travail. Il est écrit ici, et non caché dans
 * une stratégie globale, pour qu'on le retrouve.
 */
configurations.configureEach {
    resolutionStrategy.eachDependency {
        if (requested.group == "androidx.lifecycle") {
            useVersion(libs.versions.lifecycle.get())
            because("AGP 8.13.2 ne lit pas les AAR de lifecycle 2.11 (voir le commentaire ci-dessus)")
        }
    }
}

dependencies {
    implementation(project(":core"))

    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.lifecycle.process)
    implementation(libs.androidx.navigation.compose)
    implementation(libs.androidx.datastore.preferences)

    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.material3)
    debugImplementation(libs.compose.ui.tooling)

    // ADR 0069 : trois modules de supabase-kt, et rien d'autre. Ni Realtime ni
    // Functions — ils ne sont même pas nommés dans le catalogue de versions.
    implementation(platform(libs.supabase.bom))
    implementation(libs.supabase.auth)
    implementation(libs.supabase.postgrest)
    implementation(libs.supabase.storage)
    implementation(libs.ktor.okhttp)

    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.serialization.json)

    // Tests instrumentés : JUnit 4, parce que le lanceur d'AndroidX en est un
    // (ADR 0073). `:core` est en JUnit 5, et ce n'est pas une incohérence :
    // deux modules, deux outils, chacun le meilleur de son côté.
    // Tests sur la machine, sans appareil. JUnit 4 : c'est ce que le greffon
    // d'Android câble ; `:core`, module Kotlin pur, reste en JUnit 5.
    testImplementation(libs.junit4)
    testImplementation(libs.kotlinx.coroutines.test)
    testImplementation(libs.ktor.client.mock)

    androidTestImplementation(libs.androidx.test.junit)
    // Le modèle de vue travaille sur `viewModelScope` : sans répartiteur de
    // test, un test ne saurait pas quand l'écriture et la relecture sont
    // finies, et attendrait en tapant du doigt sur la table.
    androidTestImplementation(libs.kotlinx.coroutines.test)
    androidTestImplementation(libs.androidx.test.espresso.core)
    androidTestImplementation(platform(libs.compose.bom))
    androidTestImplementation(libs.compose.ui.test.junit4)
    debugImplementation(libs.compose.ui.test.manifest)
}
