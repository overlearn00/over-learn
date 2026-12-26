package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject

/**
 * LES LISTES DE RÉFÉRENCE DU LOT A3 : matières, niveaux, thèmes, badges, pièces
 * d'avatar et questions fréquentes. Port de `lib/pilotage.ts`, `lib/levels.ts` et
 * `lib/faq.ts`.
 *
 * Six écrans, une seule forme : une liste courte, et une fiche. Ce qui les
 * distingue est écrit ici et dans [RedactionDeReferentiel].
 */
public enum class Referentiel(
    public val entree: EntreeDAdministration,
    public val table: String,
    public val colonneId: String,
    private val colonnes: List<String>,
    /** Ce qui a un circuit de publication. */
    public val entite: EntiteDeContenu? = null,
    /** Une matière, un niveau ou une pièce d'avatar ne se crée pas d'un clic. */
    public val seCree: Boolean = false,
    /** Une pièce d'avatar ne change que de statut. */
    public val seModifie: Boolean = true,
    private val ordre: String = "sort_order",
    private val puis: String? = null,
) {
    MATIERE(
        entree = EntreeDAdministration.MATIERES,
        table = "subjects",
        colonneId = "code",
        colonnes = listOf("code", "label", "short_label", "sort_order", "is_active"),
    ),
    NIVEAU(
        entree = EntreeDAdministration.NIVEAUX,
        table = "school_levels",
        colonneId = "code",
        colonnes = listOf("code", "label", "cycle", "sort_order", "is_active"),
    ),
    THEME(
        entree = EntreeDAdministration.THEMES,
        table = "themes",
        colonneId = "slug",
        colonnes = listOf("slug", "label", "description", "sort_order", "is_active", "status"),
        entite = EntiteDeContenu.THEME,
        seCree = true,
    ),
    BADGE(
        entree = EntreeDAdministration.BADGES,
        table = "badges",
        colonneId = "code",
        colonnes = listOf(
            "code", "label", "description", "icon_name", "status", "sort_order", "rule",
        ),
        entite = EntiteDeContenu.BADGE,
        seCree = true,
    ),
    AVATAR(
        entree = EntreeDAdministration.AVATAR,
        table = "avatar_items",
        colonneId = "key",
        colonnes = listOf(
            "key", "category", "label", "shape_key", "unlock_badge_code", "sort_order", "status",
        ),
        entite = EntiteDeContenu.ELEMENT_D_AVATAR,
        seModifie = false,
        ordre = "category",
        puis = "sort_order",
    ),
    QUESTION(
        entree = EntreeDAdministration.QUESTIONS,
        table = "faq_items",
        colonneId = "id",
        colonnes = listOf("id", "question", "answer", "sort_order", "status"),
        entite = EntiteDeContenu.QUESTION_FREQUENTE,
        seCree = true,
        puis = "id",
    ),
    ;

    /** `content_publish_check` ne connaît pas les questions fréquentes. */
    public val ditPourquoiPublier: Boolean get() = this == THEME || this == BADGE

    public val liste: RequeteDeListe
        get() = RequeteDeListe(
            table = table,
            colonnes = colonnes,
            ordre = ordre,
            croissant = true,
            puis = puis,
        )

    public fun une(cle: String): RequeteDeListe =
        liste.copy(filtres = mapOf(colonneId to cle), plafond = 1)

    /** La ligne du rang le plus haut : une nouvelle question se pose après elle. */
    public val derniere: RequeteDeListe
        get() = liste.copy(ordre = "sort_order", croissant = false, puis = null, plafond = 1)
}

/**
 * UNE LIGNE D'UNE LISTE DE RÉFÉRENCE. Un seul type pour les six : un champ que sa
 * table n'a pas garde sa valeur de repli, et l'écran ne le montre pas.
 */
@Serializable
public data class FicheDeReferentiel(
    val code: String? = null,
    val slug: String? = null,
    val key: String? = null,
    val id: String? = null,
    val label: TexteTraduit? = null,
    @SerialName("short_label") val libelleCourt: TexteTraduit? = null,
    val description: TexteTraduit? = null,
    val question: TexteTraduit? = null,
    val answer: TexteTraduit? = null,
    val cycle: String? = null,
    val category: String? = null,
    @SerialName("shape_key") val forme: String? = null,
    @SerialName("icon_name") val icone: String? = null,
    @SerialName("unlock_badge_code") val badgeQuiDebloque: String? = null,
    val rule: JsonObject? = null,
    @SerialName("sort_order") val rang: Int = 0,
    @SerialName("is_active") val estPropose: Boolean = true,
    val status: String? = null,
) {
    public val cle: String get() = code ?: slug ?: key ?: id.orEmpty()

    public val statut: StatutDeContenu?
        get() = StatutDeContenu.entries.firstOrNull { it.code == status }

    public fun titre(langue: String): String = traduire(question ?: label, langue, cle)
}

// ------------------------------------------------------------------- niveaux

/** Ce qu'un niveau contient, toutes matières confondues. */
public data class ContenuDuNiveau(
    val exercices: Int = 0,
    val ressources: Int = 0,
    val enAttente: Int = 0,
) {
    public val publie: Int get() = exercices + ressources
}

@Serializable
public data class EnfantsDuNiveau(
    @SerialName("level_code") val niveau: String,
    @SerialName("children") val nombre: Int,
)

/**
 * LES DEUX COMPTES D'UN NIVEAU. Chacun est `null` quand la base n'a pas répondu :
 * fermer un niveau en lisant « 0 enfant » à tort serait la pire des erreurs.
 */
public data class ComptesDesNiveaux(
    private val contenus: Map<String, ContenuDuNiveau>? = null,
    private val enfants: Map<String, Int>? = null,
) {
    public fun contenu(niveau: String): ContenuDuNiveau? =
        contenus?.let { it[niveau] ?: ContenuDuNiveau() }

    public fun enfants(niveau: String): Int? = enfants?.let { it[niveau] ?: 0 }

    /** Fermé alors qu'il a du contenu en ligne : le dire, sans l'empêcher. */
    public fun publiePourPersonne(niveau: FicheDeReferentiel): Boolean =
        !niveau.estPropose && (contenu(niveau.cle)?.publie ?: 0) > 0

    public companion object {
        public fun depuis(
            couverture: List<LigneDeCouverture>?,
            enfants: List<EnfantsDuNiveau>?,
        ): ComptesDesNiveaux = ComptesDesNiveaux(
            contenus = couverture?.groupBy { it.niveau }?.mapValues { (_, lignes) ->
                ContenuDuNiveau(
                    exercices = lignes.sumOf { it.exercicesPublies },
                    ressources = lignes.sumOf { it.ressourcesPubliees },
                    enAttente = lignes.sumOf { it.enAttente },
                )
            },
            enfants = enfants?.associate { it.niveau to it.nombre },
        )
    }
}
