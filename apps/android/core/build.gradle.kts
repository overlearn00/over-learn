// =============================================================================
// :core — KOTLIN PUR. Aucun Android, aucun Compose.
//
// Pourquoi pur et non une bibliothèque Android (ADR 0073) : les tests d'ICU et
// de typographie doivent tourner en quelques secondes, sans appareil et sans
// greffon supplémentaire. Un module `kotlin-jvm` câble JUnit 5 nativement ;
// une bibliothèque Android demanderait le greffon `android-junit5`, parce que
// le greffon d'Android câble ses tâches de test sur JUnit 4.
//
// CE QUI N'EST PAS ENCORE ICI, ET CE N'EST PAS UN OUBLI : le client Supabase et
// `Tokens.kt`. L'ADR 0067 les y plaçait ; ils vivent en A1 dans `:app`, parce
// que les deux dépendent d'Android (Ktor/OkHttp d'un côté, les types Compose
// `Color`, `dp` et `sp` de l'autre) et les faire entrer ici obligerait à faire
// de ce module une bibliothèque Android — donc à perdre ce que le paragraphe
// ci-dessus vient d'acheter. La frontière qui compte est tenue : pas un
// `@Composable` ici, pas une règle métier nulle part. L'extraction d'un module
// `:data` se fera quand il y aura de quoi extraire.
// =============================================================================
plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

kotlin {
    // LE JDK QUI COMPILE : 21. C'est celui qu'AGP accepte et c'est le JBR
    // d'Android Studio, donc il est déjà là — rien à installer. Le JDK 26 d'un
    // Homebrew récent et le JDK 19 d'Oracle, tous deux présents sur le poste,
    // ne conviennent ni à Gradle ni à AGP.
    jvmToolchain(21)

    // LE BYTECODE PRODUIT : 17, et c'est une AUTRE décision. Ce module est
    // consommé par `:app`, donc son bytecode passe par D8 et finit sur un
    // appareil qui peut être sous API 26 (ADR 0068). La classe 17 est ce que
    // D8 digère sans surprise ; viser 21 ferait dépendre la compilation d'un
    // désucrage dont nous n'avons aucun besoin.
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }

    // Mode API explicite, activé maintenant qu'il n'y a presque rien à
    // corriger (ADR 0070). L'activer sur une application écrite coûte dix fois
    // plus. Tout symbole public de ce module porte donc sa visibilité et son
    // type de retour, écrits à la main.
    explicitApi()
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

dependencies {
    implementation(libs.kotlinx.serialization.json)

    testImplementation(libs.junit.jupiter)
    testRuntimeOnly(libs.junit.platform.launcher)
}

tasks.withType<Test>().configureEach {
    useJUnitPlatform()
    // Les vecteurs partagés sont lus par un chemin relatif au dépôt
    // (ADR 0053) : le test doit savoir où est la racine, quel que soit le
    // répertoire depuis lequel Gradle est lancé.
    systemProperty("overlearn.repoRoot", rootProject.projectDir.parentFile.parentFile.absolutePath)
    testLogging {
        events("passed", "failed", "skipped")
        showStandardStreams = false
    }
}
