package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * LES TEXTES D'INTERFACE ET LE SITE PUBLIC (lot A3) — port de `searchUiStrings` et
 * ses sœurs (`lib/pilotage.ts`), de `lib/site-content.ts` et du bandeau d'accueil.
 */

@Serializable
public data class LibelleDInterface(
    val key: String,
    val value: String,
    /** Où ce texte apparaît, pour qui le corrige. */
    val context: String? = null,
)

/** Ce qu'un texte valait avant une modification. */
@Serializable
public data class VersionDeLibelle(
    val id: String,
    @SerialName("previous_value") val avant: String? = null,
    @SerialName("changed_at") val quand: String? = null,
)

/** Une clé qui existe en français et pas dans la langue demandée. */
@Serializable
public data class LibelleManquant(val key: String)

public object RequetesDeLibelles {
    public const val TABLE: String = "ui_strings"

    /** La page du site n'en montre pas plus. */
    public const val PLAFOND_MANQUANTS: Int = 40

    private const val PLAFOND_VERSIONS = 20
    private const val TRANCHE = 500

    /** La recherche porte sur la clé et sur le texte, dans une langue. */
    public fun recherche(langue: LangueDEdition, texte: String): RequeteDeListe = RequeteDeListe(
        table = TABLE,
        colonnes = listOf("key", "value", "context"),
        filtres = mapOf("lang" to langue.code),
        ordre = "key",
        croissant = true,
        plafond = RequeteDeListe.PLAFOND_LIBELLES,
        recherche = texte.trim().takeIf { it.isNotEmpty() }
            ?.let { RechercheDeListe(listOf("key", "value"), it) },
    )

    public fun un(cle: String, langue: LangueDEdition): RequeteDeListe = RequeteDeListe(
        table = TABLE,
        colonnes = listOf("key", "value", "context"),
        filtres = mapOf("key" to cle, "lang" to langue.code),
        ordre = "key",
        plafond = 1,
    )

    public fun versions(cle: String, langue: LangueDEdition): RequeteDeListe = RequeteDeListe(
        table = "ui_string_revisions",
        colonnes = listOf("id", "previous_value", "changed_at"),
        filtres = mapOf("key" to cle, "lang" to langue.code),
        ordre = "revision",
        plafond = PLAFOND_VERSIONS,
    )

    /** Une tranche de TOUS les textes d'une langue. À lire par [toutesLesLignes]. */
    public fun tous(langue: LangueDEdition): RequeteDeListe = RequeteDeListe(
        table = TABLE,
        colonnes = listOf("key", "value"),
        filtres = mapOf("lang" to langue.code),
        ordre = "key",
        croissant = true,
        plafond = TRANCHE,
    )
}

/**
 * Les pages du site, et les débuts de clés qui s'y écrivent. Copie de
 * `SITE_GROUPS` : la structure du site, pas du texte.
 */
public enum class GroupeDuSite(public val code: String, private val prefixes: List<String>) {
    BANDEAU(
        "hero",
        listOf("welcome.tagline", "welcome.intro", "welcome.cta.", "site.hero.", "site.cta."),
    ),
    ACCUEIL("landing", listOf("welcome.promise.", "site.how.", "site.parents.", "site.sample.")),
    ETABLISSEMENTS("schools", listOf("site.schools.", "schools.page.")),
    TARIFS("pricing", listOf("site.pricing.")),
    NAVIGATION("nav", listOf("site.nav.", "site.footer.", "nav.", "legal.")),
    DEMONSTRATION("demo", listOf("demo.")),
    CONNEXION(
        "auth",
        listOf("auth.signIn", "auth.signUp", "auth.reset", "auth.confirm", "signup."),
    ),
    ;

    public val cle: String get() = "admin.site.group.$code"

    public fun textes(tous: List<LibelleDInterface>): List<LibelleDInterface> =
        tous.filter { libelle -> prefixes.any { libelle.key.startsWith(it) } }
}

@Serializable
public data class ImageDuSite(
    val id: String,
    val path: String,
    val alt: TexteTraduit? = null,
    val status: String,
) {
    public val estPubliee: Boolean get() = status == StatutDeContenu.PUBLIE.code
    public fun nom(langue: String): String = traduire(alt, langue, path)
}

/** Le visuel du bandeau d'accueil : un réglage, vide ou l'identifiant d'une image. */
public object BandeauDuSite {
    public const val REGLAGE: String = "site_hero_media_id"

    /**
     * Le réglage ne s'écrit que par un administrateur, et la base le vérifie. Un
     * éditeur voit le choix en place, sans bouton qui refuserait.
     */
    public fun peutChoisir(role: RoleDEquipe): Boolean = role == RoleDEquipe.ADMIN

    /** Ce qui empêche de choisir [id], ou `null`. Vide est un vrai choix. */
    public fun reproche(id: String, images: List<ImageDuSite>): String? = when {
        id.isEmpty() -> null
        else -> when (images.firstOrNull { it.id == id }?.estPubliee) {
            null -> "error.OL034"
            false -> "admin.site.error.heroDraft"
            true -> null
        }
    }
}
