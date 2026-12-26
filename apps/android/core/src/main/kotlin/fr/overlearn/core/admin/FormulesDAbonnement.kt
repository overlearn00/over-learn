package fr.overlearn.core.admin

import fr.overlearn.core.i18n.Numbers
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.TexteTraduit
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** Un montant tapé : en centimes, pas encore décidé, ou illisible. */
public sealed interface MontantLu {
    public data class Centimes(val valeur: Int) : MontantLu

    /** Vide : la formule attend son prix, et ne se met pas en vente. */
    public data object ADecider : MontantLu
    public data object Illisible : MontantLu
}

/**
 * « 9,90 », « 9.90 », « 12 » EN CENTIMES — port de `readAmount`.
 *
 * Aucun flottant n'y passe : les chiffres sont recollés, pas multipliés. Les espaces de
 * toute sorte sont ignorées, un tableur en glisse d'insécables dans un montant copié.
 */
public object Montant {
    /** `[0-9]` et non `\d`, qui accepte sur Android les chiffres de toutes les écritures. */
    private val FORME = Regex("([0-9]+)(?:\\.([0-9]{1,2}))?")
    private const val MARQUE_D_ORDRE = '\uFEFF'

    public fun lire(saisie: String): MontantLu {
        val net = saisie.filterNot { it.isWhitespace() || it == MARQUE_D_ORDRE }
        if (net.isEmpty()) return MontantLu.ADecider
        val (euros, decimales) = FORME.matchEntire(net.replaceFirst(',', '.'))?.destructured
            ?: return MontantLu.Illisible
        return (euros + decimales.padEnd(2, '0')).toIntOrNull()
            ?.let { MontantLu.Centimes(it) }
            ?: MontantLu.Illisible
    }
}

/** Les deux périodes de facturation. */
public enum class PeriodeDeFormule(
    public val code: String,
    public val cle: String,
    /** « {price} par mois », la phrase du site public. */
    public val cleDuPrix: String,
) {
    MOIS("month", "admin.plans.interval.month", "site.pricing.month"),
    AN("year", "admin.plans.interval.year", "site.pricing.year"),
}

/**
 * UNE FORMULE D'ABONNEMENT (lot A5) — port de `PlanRow`.
 *
 * C'est la gestion des prix par l'équipe, jamais un achat : rien de ce fichier n'est
 * atteignable depuis le côté famille.
 */
@Serializable
public data class FormuleDAbonnement(
    val id: String,
    val code: String,
    val name: TexteTraduit? = null,
    val features: Map<String, List<String>>? = null,
    @SerialName("amount_cents") val centimes: Int? = null,
    @SerialName("currency") val devise: String = DEVISE,
    @SerialName("billing_interval") val periode: String = PeriodeDeFormule.MOIS.code,
    @SerialName("trial_days") val joursDEssai: Int = 0,
    @SerialName("is_active") val enVente: Boolean = false,
    @SerialName("is_demo") val deDemonstration: Boolean = false,
    @SerialName("sort_order") val rang: Int = 0,
    @SerialName("stripe_lookup_key") val cleStripe: String? = null,
    @SerialName("stripe_price_id") val prixStripe: String? = null,
) {
    /** Le nom français, comme sur la page du site, à défaut le code. */
    public val nom: String get() = LangueDEdition.FRANCAIS.lire(name).ifEmpty { code }

    public val cleDuPrix: String
        get() = (PeriodeDeFormule.entries.firstOrNull { it.code == periode } ?: PeriodeDeFormule.MOIS)
            .cleDuPrix

    /** « 9,90 € », ou `null` tant que le montant n'est pas décidé. */
    public fun prix(locale: OverlearnLocale): String? =
        centimes?.let { Numbers.prix(it, devise, locale) }

    public companion object {
        public const val DEVISE: String = "EUR"

        public val LISTE: RequeteDeListe = RequeteDeListe(
            table = EntiteDeContenu.FORMULE.table,
            colonnes = listOf(
                "id", "code", "name", "features", "amount_cents", "currency",
                "billing_interval", "trial_days", "is_active", "is_demo", "sort_order",
                "stripe_lookup_key", "stripe_price_id",
            ),
            ordre = "sort_order",
            croissant = true,
            puis = "code",
        )

        public fun une(id: String): RequeteDeListe =
            LISTE.copy(filtres = mapOf("id" to id), plafond = 1)

        /**
         * MONTER OU DESCENDRE : les rangs à écrire, dans l'ordre. [formules] vient
         * d'être relue.
         *
         * Deux voisines échangent leur rang : le journal garde deux lignes. Des rangs
         * égaux n'ont pas d'échange possible, ils sont d'abord tous départagés par leur
         * place.
         */
        public fun deplacer(
            formules: List<FormuleDAbonnement>,
            id: String,
            versLeHaut: Boolean,
        ): List<Pair<String, Int>> {
            val place = formules.indexOfFirst { it.id == id }
            val voisine = if (versLeHaut) place - 1 else place + 1
            if (place < 0 || voisine !in formules.indices) return emptyList()
            val une = formules[place]
            val autre = formules[voisine]
            if (formules.distinctBy { it.rang }.size == formules.size) {
                return listOf(une.id to autre.rang, autre.id to une.rang)
            }
            val voulues = formules.toMutableList()
            voulues[place] = autre
            voulues[voisine] = une
            return voulues.withIndex()
                .filter { (rang, formule) -> formule.rang != rang }
                .map { (rang, formule) -> formule.id to rang }
        }
    }
}

public object ChampsDeFormule {
    public const val CODE: String = "code"
    public const val NOM: String = "name"
    public const val CONTENU: String = "features"
    public const val MONTANT: String = "amount"
    public const val DEVISE: String = "currency"
    public const val PERIODE: String = "interval"
    public const val ESSAI: String = "trial_days"
    public const val CLE_STRIPE: String = "stripe_lookup_key"
    public const val EN_VENTE: String = "is_active"

    public fun nom(langue: LangueDEdition): String = "${NOM}_${langue.code}"
    public fun contenu(langue: LangueDEdition): String = "${CONTENU}_${langue.code}"
}

/**
 * DU FORMULAIRE À L'ÉCRITURE — port de `savePlanAction`, dans le même ordre de refus. La
 * base refuse les mêmes choses ; ici, elles se disent avant d'écrire.
 */
public object RedactionDeFormule {
    private val CLE_STRIPE = Regex("[a-z0-9_]{3,64}")
    private const val ESSAI_MAXIMUM = 90

    /** [formule] à `null` : une création. */
    public fun formulaire(formule: FormuleDAbonnement?, locale: OverlearnLocale): FormulaireDEquipe =
        FormulaireDEquipe(
            buildMap {
                put(ChampsDeFormule.CODE, formule?.code.orEmpty())
                LangueDEdition.entries.forEach { langue ->
                    put(ChampsDeFormule.nom(langue), langue.lire(formule?.name))
                    put(
                        ChampsDeFormule.contenu(langue),
                        formule?.features?.get(langue.code).orEmpty().joinToString("\n"),
                    )
                }
                put(
                    ChampsDeFormule.MONTANT,
                    formule?.centimes?.let { Numbers.prixASaisir(it, locale) }.orEmpty(),
                )
                put(ChampsDeFormule.DEVISE, formule?.devise ?: FormuleDAbonnement.DEVISE)
                put(ChampsDeFormule.PERIODE, formule?.periode ?: PeriodeDeFormule.MOIS.code)
                put(ChampsDeFormule.ESSAI, (formule?.joursDEssai ?: 0).toString())
                put(ChampsDeFormule.CLE_STRIPE, formule?.cleStripe.orEmpty())
                put(ChampsDeFormule.EN_VENTE, ChampsDeReferentiel.coche(formule?.enVente == true))
            },
        )

    /**
     * [actuelle] est la ligne RELUE juste avant, `null` à la création : ses langues que
     * l'écran ne montre pas restent. [rang] ne sert qu'à une création.
     */
    public fun rediger(
        formulaire: FormulaireDEquipe,
        actuelle: FormuleDAbonnement?,
        rang: Int = 0,
    ): Redaction {
        val montant = Montant.lire(formulaire[ChampsDeFormule.MONTANT])
        val essai = essai(formulaire[ChampsDeFormule.ESSAI])
        reproche(formulaire, montant, essai)?.let { return it }
        val cleStripe = formulaire[ChampsDeFormule.CLE_STRIPE].trim()

        return Redaction.Prete(
            JsonObject(
                buildMap {
                    put("code", JsonPrimitive(formulaire[ChampsDeFormule.CODE].trim()))
                    put(
                        "name",
                        LangueDEdition.entries.fold(actuelle?.name.orEmpty()) { nom, langue ->
                            langue.ecrire(nom, formulaire[ChampsDeFormule.nom(langue)])
                        }.enJson(),
                    )
                    put("features", contenus(formulaire, actuelle))
                    put(
                        "amount_cents",
                        (montant as? MontantLu.Centimes)?.let { JsonPrimitive(it.valeur) } ?: JsonNull,
                    )
                    put("currency", JsonPrimitive(formulaire[ChampsDeFormule.DEVISE]))
                    put("billing_interval", JsonPrimitive(formulaire[ChampsDeFormule.PERIODE]))
                    put("trial_days", JsonPrimitive(essai))
                    put(
                        "stripe_lookup_key",
                        if (cleStripe.isEmpty()) JsonNull else JsonPrimitive(cleStripe),
                    )
                    put("is_active", JsonPrimitive(formulaire.estCoche(ChampsDeFormule.EN_VENTE)))
                    if (actuelle == null) put("sort_order", JsonPrimitive(rang))
                },
            ),
        )
    }

    private fun reproche(
        formulaire: FormulaireDEquipe,
        montant: MontantLu,
        essai: Int?,
    ): Redaction.Refusee? {
        fun refus(cle: String, champ: String) = Redaction.Refusee(cle, listOf(champ))
        val nomFrancais = ChampsDeFormule.nom(LangueDEdition.FRANCAIS)
        val cleStripe = formulaire[ChampsDeFormule.CLE_STRIPE].trim()
        return when {
            !RedactionDeContenu.slugValide(formulaire[ChampsDeFormule.CODE].trim()) ->
                refus("admin.error.slug", ChampsDeFormule.CODE)
            formulaire[nomFrancais].isBlank() -> refus("admin.error.frRequired", nomFrancais)
            montant == MontantLu.Illisible ->
                refus("admin.plans.error.amount", ChampsDeFormule.MONTANT)
            essai == null -> refus("admin.plans.error.trial", ChampsDeFormule.ESSAI)
            cleStripe.isNotEmpty() && !CLE_STRIPE.matches(cleStripe) ->
                refus("admin.plans.error.lookup", ChampsDeFormule.CLE_STRIPE)
            formulaire.estCoche(ChampsDeFormule.EN_VENTE) && montant == MontantLu.ADecider ->
                refus("admin.plans.error.activeNeedsAmount", ChampsDeFormule.MONTANT)
            else -> null
        }
    }

    /** De zéro à quatre-vingt-dix ; vide vaut zéro, comme sur le site. */
    private fun essai(saisie: String): Int? {
        if (saisie.isBlank()) return 0
        val jours = saisie.trim().toBigDecimalOrNull()?.toDouble() ?: return null
        return if (jours > -1 && jours < ESSAI_MAXIMUM + 1) jours.toInt() else null
    }

    /** Une ligne par point, les lignes vides ne comptent pas. */
    private fun contenus(
        formulaire: FormulaireDEquipe,
        actuelle: FormuleDAbonnement?,
    ): JsonObject {
        val tous = actuelle?.features.orEmpty().toMutableMap()
        LangueDEdition.entries.forEach { langue ->
            val points = formulaire[ChampsDeFormule.contenu(langue)].lines()
                .map { it.trim() }.filter { it.isNotEmpty() }
            if (points.isEmpty() && !langue.exigee) tous.remove(langue.code) else tous[langue.code] = points
        }
        return JsonObject(tous.mapValues { (_, points) -> JsonArray(points.map { JsonPrimitive(it) }) })
    }
}
