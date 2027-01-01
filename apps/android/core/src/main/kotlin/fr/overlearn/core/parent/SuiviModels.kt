package fr.overlearn.core.parent

import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * LE SUIVI D'UN ENFANT, CÔTÉ PARENT — ce que la base rend, rangé pour l'écran.
 *
 * Aucun nombre n'est calculé ici : `child_metrics` compte, `child_streak`
 * compte les jours, et le parent lit donc les mêmes chiffres que son enfant.
 */

/** Une ligne de `attempt_sessions` : quand la dernière série a commencé. */
@Serializable
public data class LigneDActivite(@SerialName("started_at") val debut: String? = null)

/** Le dernier test de positionnement terminé : son résultat et sa date de fin. */
@Serializable
public data class LigneDePositionnement(
    val result: JsonElement? = null,
    @SerialName("ended_at") val termineLe: String? = null,
) {
    /** Le CODE du niveau suggéré, ou `null` si le test n'en a rendu aucun. */
    public val niveauSuggere: String?
        get() = ((result as? JsonObject)?.get("suggested_level") as? JsonPrimitive)
            ?.contentOrNull
            ?.takeIf { it.isNotBlank() }
}

/**
 * LES QUATRE RÉPONSES DE LA CARTE D'UN ENFANT.
 *
 * `null` veut dire « pas de réponse », et la carte n'écrit alors RIEN : un zéro
 * affiché pour une lecture qui a échoué serait un mensonge sur un enfant qui
 * travaille. [derniereActivite] a besoin de [activiteLue] pour la même raison —
 * sans date, il faut savoir si l'enfant n'a rien fait ou si la lecture a raté.
 */
public data class ApercuDEnfant(
    val chiffres: ChiffresDeLEnfant? = null,
    val serie: Int? = null,
    val activiteLue: Boolean = false,
    val derniereActivite: String? = null,
    val badges: List<BadgeDeLEnfant> = emptyList(),
) {
    /** Les derniers gagnés, dans l'ordre déjà rangé par `badgesDeLEnfant`. */
    public val derniersBadges: List<BadgeDeLEnfant>
        get() = badges.filter { it.gagne }.take(DERNIERS_BADGES)

    public companion object {
        /** Trois, comme la carte du web. */
        public const val DERNIERS_BADGES: Int = 3
    }
}

/** Une ligne de `notifications`. */
@Serializable
public data class MessageAuParent(
    val id: String,
    val kind: String,
    val payload: JsonElement? = null,
    @SerialName("created_at") val creeLe: String? = null,
    @SerialName("read_at") val luLe: String? = null,
) {
    public val cleDuTexte: String get() = "notifications.$kind"

    public val idDeLEnfant: String?
        get() = ((payload as? JsonObject)?.get("child_id") as? JsonPrimitive)?.contentOrNull

    public val nonLu: Boolean get() = luLe == null
}

/** `parents.notification_prefs`. */
@Serializable
public data class LigneDePreferences(
    @SerialName("notification_prefs") val preferences: JsonElement? = null,
) {
    /** Reçus par défaut : seul un `false` écrit les coupe, comme sur le web. */
    public val dansLApplication: Boolean
        get() = ((preferences as? JsonObject)?.get("in_app") as? JsonPrimitive)
            ?.contentOrNull != "false"
}

/** Une ligne de `app_settings`. */
@Serializable
public data class LigneDeReglage(val key: String, val value: JsonElement? = null) {
    public val texte: String? get() = (value as? JsonPrimitive)?.contentOrNull
}

/**
 * LES HEURES CALMES ET LE PLAFOND, pour les DIRE au parent. La base les tient ;
 * les valeurs ci-dessous sont celles de la migration, montrées si le réglage
 * manque.
 */
public data class ReglesDesMessages(
    val debutDuCalme: String = "21",
    val finDuCalme: String = "8",
    val maximumParSemaine: String = "3",
) {
    public companion object {
        public const val CLE_DEBUT: String = "notifications_quiet_hours_start"
        public const val CLE_FIN: String = "notifications_quiet_hours_end"
        public const val CLE_MAXIMUM: String = "notifications_max_per_week"

        public fun depuis(lignes: List<LigneDeReglage>): ReglesDesMessages {
            val defaut = ReglesDesMessages()
            fun lire(cle: String, repli: String): String =
                lignes.firstOrNull { it.key == cle }?.texte ?: repli
            return ReglesDesMessages(
                debutDuCalme = lire(CLE_DEBUT, defaut.debutDuCalme),
                finDuCalme = lire(CLE_FIN, defaut.finDuCalme),
                maximumParSemaine = lire(CLE_MAXIMUM, defaut.maximumParSemaine),
            )
        }
    }
}

/**
 * LES NIVEAUX PROPOSÉS DANS LE FORMULAIRE D'UN ENFANT.
 *
 * Les niveaux ouverts, PLUS celui que l'enfant porte déjà quand il a été fermé.
 * Sans ce second cas, la liste s'ouvrait sans rien de coché, et corriger une
 * faute dans le prénom obligeait à changer de niveau — donc de contenu.
 */
public fun niveauxProposes(
    niveaux: List<NiveauScolaire>,
    codeActuel: String = "",
): List<NiveauScolaire> = niveaux.filter { it.actif || it.code == codeActuel }

/** Le niveau actuel de l'enfant est-il fermé aux nouvelles inscriptions ? */
public fun niveauFerme(niveaux: List<NiveauScolaire>, codeActuel: String): Boolean =
    niveaux.any { it.code == codeActuel && !it.actif }
