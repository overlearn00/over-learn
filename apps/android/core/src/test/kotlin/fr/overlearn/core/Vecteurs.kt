package fr.overlearn.core

import java.io.File
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * LES VECTEURS PARTAGÉS — troisième consommateur (ADR 0053).
 *
 * Les fichiers de `packages/i18n/test-vectors/` (`icu.json`, `typographie.json`)
 * sont lus par la suite web (TypeScript), par
 * `OverlearnKitTests` (Swift) et par celle-ci. Un cas s'ajoute TOUJOURS dans le
 * fichier, jamais dans une seule des trois suites : un pluriel corrigé sur
 * Android doit faire échouer le web et iOS s'ils ont le même défaut — c'est
 * tout l'intérêt.
 *
 * Le chemin vient de la propriété système posée par `core/build.gradle.kts` :
 * un test ne doit pas deviner depuis quel répertoire Gradle a été lancé.
 */
internal object Vecteurs {
    private val json = Json { ignoreUnknownKeys = true }

    private val repoRoot: File
        get() {
            val property = System.getProperty("overlearn.repoRoot")
                ?: error(
                    "La propriété système `overlearn.repoRoot` manque : " +
                        "elle est posée par core/build.gradle.kts.",
                )
            return File(property)
        }

    fun cas(fichier: String): List<JsonObject> {
        val file = File(repoRoot, "packages/i18n/test-vectors/$fichier")
        require(file.isFile) { "Vecteurs introuvables : ${file.absolutePath}" }
        val root = json.parseToJsonElement(file.readText()).jsonObject
        return root.getValue("cas").jsonArray.map { it.jsonObject }
    }

    fun texte(objet: JsonObject, champ: String): String =
        objet.getValue(champ).jsonPrimitive.content

    /**
     * Les variables d'un cas, converties comme un écran les passerait.
     *
     * Un nombre JSON devient un nombre, une chaîne reste une chaîne : la
     * distinction est le sujet de deux cas (« une version n'est pas une
     * quantité », « # est TOUJOURS une quantité, même reçu en chaîne »).
     */
    fun variables(objet: JsonObject): Map<String, Any> {
        val brut = objet["variables"] as? JsonObject ?: return emptyMap()
        return brut.mapValues { (_, valeur) ->
            val primitive = valeur as? JsonPrimitive
                ?: error("Variable non primitive dans un vecteur : $valeur")
            when {
                primitive.isString -> primitive.content
                primitive.content.contains('.') -> primitive.content.toDouble()
                else -> primitive.content.toLong()
            }
        }
    }

    @Suppress("unused")
    fun tableau(objet: JsonObject, champ: String): JsonArray = objet.getValue(champ).jsonArray
}
