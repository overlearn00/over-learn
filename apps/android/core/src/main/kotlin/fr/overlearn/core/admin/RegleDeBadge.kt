package fr.overlearn.core.admin

import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.put

/**
 * Les trois conditions que la base sait évaluer (`badge_rule_is_met`), et rien
 * d'autre : un badge d'un genre inconnu existerait sans que personne le gagne.
 */
public enum class GenreDeRegle(public val code: String) {
    BONNES_REPONSES("correct_answers"),
    JOURS_D_AFFILEE("streak_days"),
    MAITRISE("subject_mastery"),
    ;

    public val cle: String get() = "admin.badge.rule.$code"

    public companion object {
        public fun depuis(code: String?): GenreDeRegle? = entries.firstOrNull { it.code == code }
    }
}

/** Une phrase à écrire : sa clé, et ses valeurs. */
public data class PhraseDeRegle(val cle: String, val variables: Map<String, Any>)

/**
 * LA CONDITION D'UN BADGE — port de `buildBadgeRule` et `describeBadgeRule`. Le
 * schéma `badge-rule` de la base refuse tout champ de trop et toute valeur hors
 * bornes : ses bornes ne sont pas recopiées ici.
 */
public object RegleDeBadge {
    /** Les valeurs que le site propose pour une nouvelle condition. */
    private const val COMBIEN = 1
    private const val TAUX = 80
    private const val MINIMUM = 10

    private fun JsonObject.texte(champ: String): String? =
        (this[champ] as? JsonPrimitive)?.contentOrNull

    private fun JsonObject.nombre(champ: String): Int? = (this[champ] as? JsonPrimitive)?.intOrNull

    public fun genre(regle: JsonObject?): GenreDeRegle? = GenreDeRegle.depuis(regle?.texte("type"))

    /** La matière d'un compte de bonnes réponses, que la phrase ne dit pas. */
    public fun matiereNonDite(regle: JsonObject?): String? = regle
        ?.takeIf { genre(it) == GenreDeRegle.BONNES_REPONSES }
        ?.texte("subject_code")

    public fun phrase(regle: JsonObject?, matiere: (String) -> String): PhraseDeRegle? {
        if (regle == null) return null
        val compte = mapOf("count" to (regle.nombre("count") ?: 0))
        return when (genre(regle)) {
            GenreDeRegle.JOURS_D_AFFILEE -> PhraseDeRegle("badge.rule.streak", compte)
            GenreDeRegle.MAITRISE -> PhraseDeRegle(
                "badge.rule.mastery",
                mapOf(
                    "pct" to (regle.nombre("threshold_pct") ?: 0),
                    "subject" to matiere(regle.texte("subject_code").orEmpty()),
                    "min" to (regle.nombre("min_answers") ?: 0),
                ),
            )
            GenreDeRegle.BONNES_REPONSES -> PhraseDeRegle(
                if (sansIndice(regle)) "badge.rule.correctNoHints" else "badge.rule.correct",
                compte,
            )
            null -> null
        }
    }

    private fun sansIndice(regle: JsonObject): Boolean =
        (regle["without_hints"] as? JsonPrimitive)?.booleanOrNull == true

    /**
     * Les champs du formulaire. Un badge déjà là, sans condition ou d'un genre que
     * l'application ne connaît pas, n'en présélectionne aucune : enregistrer un
     * nouveau nom lui en donnerait une sans prévenir.
     */
    public fun champs(regle: JsonObject?, creation: Boolean): Map<String, String> = mapOf(
        ChampsDeReferentiel.GENRE to when {
            creation -> GenreDeRegle.BONNES_REPONSES.code
            else -> genre(regle)?.code.orEmpty()
        },
        ChampsDeReferentiel.COMBIEN to (regle?.nombre("count") ?: COMBIEN).toString(),
        ChampsDeReferentiel.SANS_INDICE to
            ChampsDeReferentiel.coche(regle != null && sansIndice(regle)),
        ChampsDeReferentiel.MATIERE to regle?.texte("subject_code").orEmpty(),
        ChampsDeReferentiel.TAUX to (regle?.nombre("threshold_pct") ?: TAUX).toString(),
        ChampsDeReferentiel.MINIMUM to (regle?.nombre("min_answers") ?: MINIMUM).toString(),
    )

    /** Seuls les champs du genre choisi partent : la base refuse les autres. */
    public fun ecrire(genre: GenreDeRegle, formulaire: FormulaireDEquipe): JsonObject {
        val matiere = formulaire[ChampsDeReferentiel.MATIERE].trim()
        val combien = entier(formulaire[ChampsDeReferentiel.COMBIEN])
        return buildJsonObject {
            put("type", genre.code)
            when (genre) {
                GenreDeRegle.JOURS_D_AFFILEE -> put("count", combien)
                GenreDeRegle.MAITRISE -> {
                    put("subject_code", matiere)
                    put("threshold_pct", entier(formulaire[ChampsDeReferentiel.TAUX]))
                    put("min_answers", entier(formulaire[ChampsDeReferentiel.MINIMUM]))
                }
                GenreDeRegle.BONNES_REPONSES -> {
                    put("count", combien)
                    if (formulaire.estCoche(ChampsDeReferentiel.SANS_INDICE)) {
                        put("without_hints", true)
                    }
                    if (matiere.isNotEmpty()) put("subject_code", matiere)
                }
            }
        }
    }
}
