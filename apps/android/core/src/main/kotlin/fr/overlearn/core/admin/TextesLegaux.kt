package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.visiteur.TypeDeTexteLegal
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

public object ChampsDeTexteLegal {
    public const val TYPE: String = "doc_type"
    public const val VERSION: String = "version"
    public const val TITRE: String = "title"
    public const val CORPS: String = "body"
}

/**
 * UNE VERSION DES CONDITIONS OU DE LA CONFIDENTIALITÉ (lot A5) — port de la page
 * « Conditions et confidentialité ».
 *
 * Un consentement garde la VERSION acceptée, pas le texte. Une version publiée est donc
 * figée : ni champ, ni bouton. La base le tient (OL037), l'écran ne fait que l'annoncer.
 */
@Serializable
public data class VersionLegale(
    val id: String,
    @SerialName("doc_type") val type: String,
    val version: String,
    val title: TexteTraduit? = null,
    val body: TexteTraduit? = null,
    @SerialName("published_at") val publieeLe: String? = null,
) {
    public val estPubliee: Boolean get() = publieeLe != null
    public val cleDuType: String get() = cleDe(type)

    /** Même texte, dans toutes les langues, et toujours à publier. */
    public fun estEncore(autre: VersionLegale): Boolean =
        title == autre.title && body == autre.body && publieeLe == autre.publieeLe

    public companion object {
        public fun cleDe(type: String): String = "admin.legal.type.$type"

        private val COLONNES =
            listOf("id", "doc_type", "version", "title", "body", "published_at")

        /** Par type, la plus récente d'abord, comme `listLegalDocuments`. */
        public val LISTE: RequeteDeListe = RequeteDeListe(
            table = EntiteDeContenu.TEXTE_LEGAL.table,
            colonnes = COLONNES,
            ordre = "created_at",
        )

        public fun une(id: String): RequeteDeListe =
            LISTE.copy(filtres = mapOf("id" to id), plafond = 1)

        /** Le tri par type garde l'ordre des dates : `sortedBy` est stable. */
        public fun ranger(versions: List<VersionLegale>): List<VersionLegale> {
            val rang = TypeDeTexteLegal.entries.map { it.code }
            return versions.sortedBy { rang.indexOf(it.type).takeIf { place -> place >= 0 } ?: rang.size }
        }
    }
}

public object RedactionDeTexteLegal {
    private val FR = LangueDEdition.FRANCAIS

    /** [version] à `null` : une création, avec son type et son identifiant. */
    public fun formulaire(version: VersionLegale?): FormulaireDEquipe = FormulaireDEquipe(
        buildMap {
            if (version == null) {
                put(ChampsDeTexteLegal.TYPE, TypeDeTexteLegal.entries.first().code)
                put(ChampsDeTexteLegal.VERSION, "")
            }
            put(ChampsDeTexteLegal.TITRE, FR.lire(version?.title))
            put(ChampsDeTexteLegal.CORPS, FR.lire(version?.body))
        },
    )

    /** [actuel] est la ligne RELUE juste avant : ses autres langues restent. */
    public fun rediger(formulaire: FormulaireDEquipe, actuel: VersionLegale?): Redaction {
        val creation = actuel == null
        val identifiant = formulaire[ChampsDeTexteLegal.VERSION].trim()
        if (creation && !RedactionDeContenu.slugValide(identifiant)) {
            return Redaction.Refusee("admin.error.slug", listOf(ChampsDeTexteLegal.VERSION))
        }
        val manquants = listOf(ChampsDeTexteLegal.TITRE, ChampsDeTexteLegal.CORPS)
            .filter { formulaire[it].isBlank() }
        if (manquants.isNotEmpty()) return Redaction.Refusee("admin.error.frRequired", manquants)

        return Redaction.Prete(
            JsonObject(
                buildMap {
                    if (creation) {
                        put("doc_type", JsonPrimitive(formulaire[ChampsDeTexteLegal.TYPE]))
                        put("version", JsonPrimitive(identifiant))
                    }
                    put("title", FR.ecrire(actuel?.title, formulaire[ChampsDeTexteLegal.TITRE]).enJson())
                    put("body", FR.ecrire(actuel?.body, formulaire[ChampsDeTexteLegal.CORPS]).enJson())
                },
            ),
        )
    }
}

internal fun TexteTraduit.enJson(): JsonObject =
    JsonObject(mapValues { (_, valeur) -> JsonPrimitive(valeur) })
