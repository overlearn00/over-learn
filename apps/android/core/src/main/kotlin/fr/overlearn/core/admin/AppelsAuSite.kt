package fr.overlearn.core.admin

import fr.overlearn.core.api.ErrorKeys
import java.net.URI
import java.net.URISyntaxException
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/**
 * CE QUE L'APPLICATION DEMANDE AU SITE (ADR 0093, lot A5).
 *
 * Trois gestes et une lecture exigent une clé secrète, qui n'entre jamais dans une
 * application. Tout le reste va droit à la base. Le contrat est dans
 * `docs/admin-natif-briques.md`.
 */
public enum class PointDEntree(public val chemin: String) {
    INVITATION("/api/admin/invitation"),
    FAMILLE_DE_TEST("/api/admin/famille-test"),
    FORMULE("/api/admin/formule-stripe"),
    ETATS_DES_FORMULES("/api/admin/formules-etat"),
}

/** L'adresse du site, telle que la construction de l'application la donne. */
public object AdresseDuSite {
    /**
     * L'adresse, sans barre finale, ou `null` si elle ne peut pas servir. Le jeton de
     * la session part avec chaque appel : il ne sort donc qu'en HTTPS.
     */
    public fun lire(reglage: String): String? {
        val adresse = reglage.trim().trimEnd('/')
        val lue = try {
            URI(adresse)
        } catch (_: URISyntaxException) {
            return null
        }
        val convient = lue.scheme.equals("https", ignoreCase = true) &&
            !lue.host.isNullOrEmpty() &&
            lue.userInfo == null && lue.query == null && lue.fragment == null
        return adresse.takeIf { convient }
    }
}

/** La réponse du site. Rien n'y porte ce qui a été envoyé. */
public sealed interface ReponseDuSite {
    /** `{"ok": "<clé>"}` */
    public data class Faite(val cle: String) : ReponseDuSite

    /** Une lecture : le corps, à décoder par qui l'a demandée. */
    public data class Donnees(val corps: JsonObject) : ReponseDuSite

    /** `{"error": "<clé>"}`, une réponse illisible, ou pas de réponse du tout. */
    public data class Refusee(val cle: String) : ReponseDuSite

    public companion object {
        public const val SESSION_REFUSEE: Int = 401
        private const val REUSSITE = 200
        private val CLE = Regex("[A-Za-z][A-Za-z0-9]*(?:\\.[A-Za-z0-9_]+)+")

        /** Le geste a pu avoir lieu ou non : personne ne l'a dit. */
        public val PERDUE: Refusee = Refusee(ErrorKeys.GENERIC)

        public fun lire(statut: Int, corps: String): ReponseDuSite {
            val objet = try {
                Json.parseToJsonElement(corps) as? JsonObject
            } catch (_: SerializationException) {
                null
            } ?: return PERDUE
            if (statut != REUSSITE) return cle(objet, "error")?.let { Refusee(it) } ?: PERDUE
            return if ("ok" in objet) {
                cle(objet, "ok")?.let { Faite(it) } ?: PERDUE
            } else {
                Donnees(objet)
            }
        }

        /** Une page d'erreur ou un message brut n'est pas une clé : rien n'en est montré. */
        private fun cle(objet: JsonObject, champ: String): String? =
            (objet[champ] as? JsonPrimitive)
                ?.takeIf { it.isString && CLE.matches(it.content) }
                ?.content
    }
}

/** Une formule face à Stripe : son étiquette, ou `null` si elle n'en a pas. */
public enum class EtatStripe(public val cle: String?) {
    ALIGNEE("admin.plans.state.synced"),
    A_ALIGNER("admin.plans.state.unsynced"),

    /** Sans montant ni clé, il n'y a rien à aligner. */
    SANS_OBJET(null),

    /** Le site n'a pas répondu pour cette formule. */
    INCONNU("admin.plans.state.unknown"),
}

/**
 * L'ÉTAT STRIPE DE CHAQUE FORMULE. Ce qui n'a pas été lu est INCONNU, jamais
 * « synchronisée » : le paiement de cette formule est peut-être refusé.
 */
public data class EtatsDesFormules(
    /** Stripe est réglé sur le site. `null` : pas lu. */
    val stripe: Boolean? = null,
    private val parCode: Map<String, EtatStripe> = emptyMap(),
) {
    public fun etat(code: String): EtatStripe = parCode[code] ?: EtatStripe.INCONNU

    public companion object {
        public fun depuis(reponse: ReponseDuSite): EtatsDesFormules {
            val corps = (reponse as? ReponseDuSite.Donnees)?.corps
            val stripe = (corps?.get("stripe") as? JsonPrimitive)
                ?.takeIf { !it.isString }?.booleanOrNull
            val formules = corps?.get("plans") as? JsonObject
            if (stripe == null || formules == null) return EtatsDesFormules()
            return EtatsDesFormules(
                stripe,
                formules.mapValues { (_, valeur) ->
                    when ((valeur as? JsonPrimitive)?.content) {
                        "synced" -> EtatStripe.ALIGNEE
                        "unsynced" -> EtatStripe.A_ALIGNER
                        "null" -> EtatStripe.SANS_OBJET
                        else -> EtatStripe.INCONNU
                    }
                },
            )
        }
    }
}
