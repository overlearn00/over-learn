package fr.overlearn.core.admin

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.longOrNull

/** Les sept natures de réglage que l'écran sait dessiner (`SettingKind`). */
public enum class GenreDeReglage(public val code: String) {
    ENTIER("int"),
    BOOLEEN("bool"),
    CHOIX("enum"),
    TEXTE("text"),
    ROLES("roles"),
    IMAGE("media"),
    ADRESSE("email"),
    ;

    public companion object {
        public fun depuis(code: String?): GenreDeReglage? =
            entries.firstOrNull { it.code == code }
    }
}

/**
 * UN RÉGLAGE, ET CE QUE LA BASE DIT DE SON CHAMP (lot A5) — port de `SettingRow` et de
 * `toJson`, page « Réglages ».
 *
 * RIEN N'EST CONNU D'AVANCE ICI : ni une clé, ni une borne. `app_settings.editor` dit
 * quel champ dessiner, et le déclencheur de la base refuse une valeur hors borne. Un
 * réglage ajouté par migration apparaît donc sans nouvelle version de l'application.
 */
@Serializable
public data class ReglageDuProduit(
    val key: String,
    val value: JsonElement? = null,
    val description: String? = null,
    /** Brut : une forme nouvelle ne doit pas rendre toute la liste illisible. */
    val editor: JsonElement? = null,
) {
    private val champ: JsonObject? get() = editor as? JsonObject

    private fun texteDuChamp(nom: String): String? =
        (champ?.get(nom) as? JsonPrimitive)?.contentOrNull

    /** La base décrit-elle ce réglage ? Sinon, le site refuse de l'écrire. */
    public val estDecrit: Boolean get() = champ != null

    /** `null` : une nature que cette version ne connaît pas. */
    public val genre: GenreDeReglage? get() = GenreDeReglage.depuis(texteDuChamp("kind"))

    public val lectureSeule: Boolean
        get() = (champ?.get("readonly") as? JsonPrimitive)?.booleanOrNull == true

    public val minimum: Long? get() = (champ?.get("min") as? JsonPrimitive)?.longOrNull
    public val maximum: Long? get() = (champ?.get("max") as? JsonPrimitive)?.longOrNull

    public val options: List<String>
        get() = (champ?.get("options") as? JsonArray).orEmpty()
            .mapNotNull { (it as? JsonPrimitive)?.contentOrNull }

    public val groupe: String get() = texteDuChamp("group") ?: GROUPE_PAR_DEFAUT

    /** Une image se choisit là où on les voit, sur « Contenu du site ». */
    public val seModifie: Boolean
        get() = genre != null && genre != GenreDeReglage.IMAGE && !lectureSeule

    /** La valeur, en mots simples. */
    public val texte: String get() = value.enTexte()

    /** Ce que le formulaire porte. Les rôles y sont séparés par des virgules. */
    public val saisie: String
        get() = when (genre) {
            GenreDeReglage.BOOLEEN ->
                ChampsDeReferentiel.coche((value as? JsonPrimitive)?.booleanOrNull == true)
            GenreDeReglage.ROLES -> (value as? JsonArray).orEmpty()
                .mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                .filter { it != RoleDEquipe.ADMIN.code }
                .sorted()
                .joinToString(SEPARATEUR)
            else -> texte
        }

    /** Les rôles que l'écran propose : `admin` n'est pas une case, il y est toujours. */
    public val rolesProposes: List<String> get() = options.filter { it != RoleDEquipe.ADMIN.code }

    /**
     * La saisie dans le type de la base, ou `null` si elle ne veut rien dire. Une
     * adresse vide est une valeur, « ne rien afficher » ; un texte vide n'en est pas une.
     */
    public fun lire(saisie: String): JsonElement? = when (genre) {
        GenreDeReglage.BOOLEEN -> JsonPrimitive(saisie.isNotEmpty())
        GenreDeReglage.ENTIER -> saisie.trim().toBigDecimalOrNull()?.toDouble()
            ?.takeIf { it.isFinite() }
            ?.let { JsonPrimitive(it.toLong()) }
        GenreDeReglage.ROLES -> {
            val choisis = roles(saisie)
            JsonArray(
                (listOf(RoleDEquipe.ADMIN.code) + rolesProposes.filter { it in choisis })
                    .map { JsonPrimitive(it) },
            )
        }
        GenreDeReglage.ADRESSE -> JsonPrimitive(saisie.trim())
        GenreDeReglage.CHOIX, GenreDeReglage.TEXTE ->
            saisie.trim().takeIf { it.isNotEmpty() }?.let { JsonPrimitive(it) }
        GenreDeReglage.IMAGE, null -> null
    }

    public companion object {
        private const val GROUPE_PAR_DEFAUT = "contenu"
        private const val SEPARATEUR = ","

        public fun roles(saisie: String): Set<String> =
            saisie.split(SEPARATEUR).filter { it.isNotEmpty() }.toSet()

        public fun avecRole(saisie: String, role: String, oui: Boolean): String {
            val choisis = roles(saisie)
            return (if (oui) choisis + role else choisis - role).sorted().joinToString(SEPARATEUR)
        }

        /** Les groupes dans l'ordre où ils apparaissent, chacun avec ses réglages. */
        public fun parGroupe(
            reglages: List<ReglageDuProduit>,
        ): Map<String, List<ReglageDuProduit>> = reglages.groupBy { it.groupe }

        /** Un champ par réglage modifiable. */
        public fun formulaire(reglages: List<ReglageDuProduit>): FormulaireDEquipe =
            FormulaireDEquipe(reglages.filter { it.seModifie }.associate { it.key to it.saisie })

        private val COLONNES = listOf("key", "value", "description", "editor")

        public val LISTE: RequeteDeListe = RequeteDeListe(
            table = "app_settings", colonnes = COLONNES, ordre = "key", croissant = true,
        )

        public fun un(cle: String): RequeteDeListe =
            LISTE.copy(filtres = mapOf("key" to cle), plafond = 1)
    }
}

/** Une valeur de `jsonb` en mots simples, vide quand elle ne dit rien. */
internal fun JsonElement?.enTexte(): String = when (this) {
    null, JsonNull -> ""
    is JsonPrimitive -> content
    is JsonArray -> joinToString(", ") { it.enTexte() }
    is JsonObject -> toString()
}
