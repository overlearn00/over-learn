package fr.overlearn.core.admin

import fr.overlearn.core.enfant.ChoixDAvatar
import java.math.BigDecimal
import java.math.RoundingMode
import kotlin.math.roundToInt
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** Une adresse électronique plausible : le site et la base jugent le reste. */
internal object AdresseElectronique {
    private const val LONGUEUR = 254
    private val FORME = Regex("[^\\s@]+@[^\\s@]+")

    fun convient(adresse: String): Boolean = adresse.length <= LONGUEUR && FORME.matches(adresse)
}

// ------------------------------------------------------ assistance aux familles

/**
 * L'ÉTAT D'UN COMPTE FAMILLE (`find_family`) — port de `FamilyRecord`. Ni réponse, ni
 * message, ni avatar : la base ne les rend pas.
 */
@Serializable
public data class DossierDeFamille(
    @SerialName("display_name") val nom: String? = null,
    @SerialName("is_test_account") val estUnCompteDeTest: Boolean = false,
    @SerialName("created_at") val creeLe: String? = null,
    @SerialName("consent_is_current") val consentementAJour: Boolean = false,
    @SerialName("subscription_status") val abonnement: String = "none",
    @SerialName("children") val enfants: List<EnfantDuDossier>? = null,
) {
    public val cleDuConsentement: String
        get() = if (consentementAJour) "admin.families.consent.ok" else "admin.families.consent.stale"
    public val cleDeLAbonnement: String get() = "billing.status.$abonnement"
}

@Serializable
public data class EnfantDuDossier(
    @SerialName("first_name") val prenom: String,
    @SerialName("level_code") val niveau: String,
)

// ------------------------------------------------------------------- simulation

@Serializable
public data class EtatDeSimulation(
    @SerialName("enabled") val ouverte: Boolean = false,
    @SerialName("email_domains") private val domainesBruts: String? = null,
) {
    /** La virgule de la base n'est pas une virgule de phrase. */
    public val domaines: List<String>
        get() = domainesBruts.orEmpty().split(",").map { it.trim() }.filter { it.isNotEmpty() }
}

@Serializable
public data class EnfantDeTest(
    @SerialName("child_id") val id: String,
    @SerialName("first_name") val prenom: String,
    @SerialName("level_code") val niveau: String,
)

/** Une famille de test (`test_families()`). Les deux dates viennent de la base. */
@Serializable
public data class FamilleDeTest(
    @SerialName("parent_id") val id: String,
    @SerialName("display_name") val nomAffiche: String? = null,
    @SerialName("offset_seconds") val decalage: Long = 0,
    @SerialName("simulated_now") val dateSimulee: String? = null,
    @SerialName("real_now") val dateReelle: String? = null,
    @SerialName("children") val enfants: List<EnfantDeTest>? = null,
) {
    public val nom: String get() = nomAffiche ?: id
}

/** Ce que voit un enfant de test (`test_child_view`). Lecture seule. */
@Serializable
public data class VueDeLEnfant(
    @SerialName("first_name") val prenom: String,
    @SerialName("avatar") val avatar: ChoixDAvatar? = null,
    @SerialName("simulated_now") val dateSimulee: String? = null,
    @SerialName("answered") val repondues: Int = 0,
    @SerialName("correct") val justes: Int = 0,
    @SerialName("distinct_days") val jours: Int = 0,
    @SerialName("badges") val badges: List<BadgeDeLaVue>? = null,
)

@Serializable
public data class BadgeDeLaVue(
    val code: String,
    @SerialName("awarded_at") val gagneLe: String? = null,
)

/** Ce que `delete_demo_content()` a retiré. */
@Serializable
public data class ContenuDeDemoRetire(
    @SerialName("exercises") val exercices: Int = 0,
    @SerialName("texts") val textes: Int = 0,
    @SerialName("lessons") val lecons: Int = 0,
    val badges: Int = 0,
) {
    /** « Supprimé » sans chiffre laisserait croire que rien n'a bougé. */
    public val variables: Map<String, Any>
        get() = mapOf(
            "exercises" to exercices, "texts" to textes, "lessons" to lecons, "badges" to badges,
        )
}

/** L'écran parle en jours, la base en secondes. Le décalage est ABSOLU. */
public object DecalageDeTest {
    private val UN_JOUR = BigDecimal(86_400)
    private const val PRECISION = 8

    /** Ce que le champ montre : « 7 », « 0.5 ». */
    public fun enJours(secondes: Long): String {
        val jours = BigDecimal(secondes).divide(UN_JOUR, PRECISION, RoundingMode.HALF_UP)
        return if (jours.signum() == 0) "0" else jours.stripTrailingZeros().toPlainString()
    }

    /** Ce que la phrase dit, deux décimales au plus. */
    public fun arrondi(secondes: Long): Double =
        BigDecimal(secondes).divide(UN_JOUR, 2, RoundingMode.HALF_UP).toDouble()

    /**
     * La saisie en secondes, virgule acceptée. `null` si elle ne veut rien dire : un
     * champ vidé n'est pas une demande de revenir à l'heure réelle, qui a son bouton.
     */
    public fun enSecondes(jours: String): Int? {
        val lus = jours.trim().replaceFirst(',', '.').toBigDecimalOrNull() ?: return null
        val secondes = lus.toDouble() * UN_JOUR.toDouble()
        if (secondes < Int.MIN_VALUE || secondes > Int.MAX_VALUE) return null
        return secondes.roundToInt()
    }
}

// ----------------------------------------------------- créer une famille de test

public object ChampsDeFamilleDeTest {
    public const val NOM: String = "display_name"
    public const val ADRESSE: String = "email"
    public const val MOT_DE_PASSE: String = "password"
    public const val CODE_PARENTAL: String = "pin"

    public fun prenom(rang: Int): String = "child_${rang}_name"
    public fun niveau(rang: Int): String = "child_${rang}_level"
}

/**
 * LA DEMANDE DE FAMILLE DE TEST (`/api/admin/famille-test`).
 *
 * LE MOT DE PASSE ET LE CODE PARENTAL NE SONT PAS DANS LE FORMULAIRE : un formulaire se
 * garde et se relit, un secret non. Ils traversent [rediger] et vont dans le corps.
 */
public object RedactionDeFamilleDeTest {
    private const val NOM_MAXIMUM = 80
    private const val MOT_DE_PASSE_MINIMUM = 10

    /** Au-delà, le service d'authentification ignorerait la fin. */
    private const val MOT_DE_PASSE_MAXIMUM = 72
    private val CODE_PARENTAL = Regex("[0-9]{4,6}")

    /** Une fratrie de test, pas une classe : le site n'en prend pas plus de trois. */
    private const val ENFANTS_MAXIMUM = 3
    private const val ENFANTS_PAR_DEFAUT = 2

    /** Autant de lignes que l'offre permet d'enfants (`max_children_per_account`). */
    public fun lignes(limite: Int?): Int =
        (limite ?: ENFANTS_PAR_DEFAUT).coerceIn(1, ENFANTS_MAXIMUM)

    public fun formulaire(lignes: Int): FormulaireDEquipe = FormulaireDEquipe(
        buildMap {
            put(ChampsDeFamilleDeTest.NOM, "")
            put(ChampsDeFamilleDeTest.ADRESSE, "")
            for (rang in 1..lignes) {
                put(ChampsDeFamilleDeTest.prenom(rang), "")
                put(ChampsDeFamilleDeTest.niveau(rang), "")
            }
        },
    )

    public fun rediger(
        formulaire: FormulaireDEquipe,
        lignes: Int,
        motDePasse: String,
        codeParental: String,
    ): Redaction {
        fun refus(cle: String, champ: String) = Redaction.Refusee(cle, listOf(champ))
        val nom = formulaire[ChampsDeFamilleDeTest.NOM].trim()
        val adresse = formulaire[ChampsDeFamilleDeTest.ADRESSE].trim()
        val code = codeParental.trim()
        val remplies = (1..lignes).filter { formulaire[ChampsDeFamilleDeTest.prenom(it)].isNotBlank() }
        val sansNiveau = remplies.firstOrNull { formulaire[ChampsDeFamilleDeTest.niveau(it)].isBlank() }
        val tropLong = remplies.firstOrNull {
            formulaire[ChampsDeFamilleDeTest.prenom(it)].trim().length > NOM_MAXIMUM
        }
        return when {
            nom.isEmpty() -> refus("common.required", ChampsDeFamilleDeTest.NOM)
            nom.length > NOM_MAXIMUM -> refus("error.generic", ChampsDeFamilleDeTest.NOM)
            !AdresseElectronique.convient(adresse) ->
                refus("auth.error.invalidEmail", ChampsDeFamilleDeTest.ADRESSE)
            motDePasse.length < MOT_DE_PASSE_MINIMUM ->
                refus("auth.error.weakPassword", ChampsDeFamilleDeTest.MOT_DE_PASSE)
            motDePasse.toByteArray(Charsets.UTF_8).size > MOT_DE_PASSE_MAXIMUM ->
                refus("error.generic", ChampsDeFamilleDeTest.MOT_DE_PASSE)
            !CODE_PARENTAL.matches(code) ->
                refus("admin.simulation.create.pin.hint", ChampsDeFamilleDeTest.CODE_PARENTAL)
            remplies.isEmpty() ->
                refus("admin.simulation.noChild", ChampsDeFamilleDeTest.prenom(1))
            tropLong != null -> refus("error.generic", ChampsDeFamilleDeTest.prenom(tropLong))
            sansNiveau != null -> refus("common.required", ChampsDeFamilleDeTest.niveau(sansNiveau))
            else -> Redaction.Prete(
                JsonObject(
                    mapOf(
                        "display_name" to JsonPrimitive(nom),
                        "email" to JsonPrimitive(adresse),
                        "password" to JsonPrimitive(motDePasse),
                        "pin" to JsonPrimitive(code),
                        "children" to JsonArray(remplies.map { enfant(formulaire, it) }),
                    ),
                ),
            )
        }
    }

    private fun enfant(formulaire: FormulaireDEquipe, rang: Int) = JsonObject(
        mapOf(
            "first_name" to JsonPrimitive(formulaire[ChampsDeFamilleDeTest.prenom(rang)].trim()),
            "level_code" to JsonPrimitive(formulaire[ChampsDeFamilleDeTest.niveau(rang)]),
        ),
    )
}

// ----------------------------------------------------------------- l'équipe

public object ChampsDInvitation {
    public const val ADRESSE: String = "email"
    public const val ROLE: String = "role"
}

/** L'invitation d'un membre (`/api/admin/invitation`), et ce que sa liste annonce. */
public object RedactionDInvitation {
    /** Dans l'ordre du site. */
    public val ROLES: List<RoleDEquipe> = listOf(
        RoleDEquipe.ADMIN, RoleDEquipe.EDITEUR, RoleDEquipe.ASSISTANCE, RoleDEquipe.TUTEUR,
    )

    /** Aucun rôle choisi d'avance : le premier de la liste ouvre tout. */
    public val VIDE: FormulaireDEquipe = FormulaireDEquipe(
        mapOf(ChampsDInvitation.ADRESSE to "", ChampsDInvitation.ROLE to ""),
    )

    public fun rediger(formulaire: FormulaireDEquipe): Redaction {
        val adresse = formulaire[ChampsDInvitation.ADRESSE].trim()
        val role = RoleDEquipe.depuis(formulaire[ChampsDInvitation.ROLE])
        return when {
            !AdresseElectronique.convient(adresse) ->
                Redaction.Refusee("auth.error.invalidEmail", listOf(ChampsDInvitation.ADRESSE))
            role == null -> Redaction.Refusee("common.required", listOf(ChampsDInvitation.ROLE))
            else -> Redaction.Prete(
                JsonObject(
                    mapOf("email" to JsonPrimitive(adresse), "role" to JsonPrimitive(role.code)),
                ),
            )
        }
    }

    /** Il reste un administrateur, ou aucun : l'avertissement se montre. */
    public fun dernierAdministrateur(membres: List<MembreDEquipe>): Boolean =
        membres.count { it.role == RoleDEquipe.ADMIN.code } <= 1
}
