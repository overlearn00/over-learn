package fr.overlearn.core.i18n

import java.math.BigDecimal
import java.math.RoundingMode

/**
 * LES NOMBRES SE FORMATENT ICI, PAS PAR L'ICU DE L'APPAREIL.
 *
 * Règle du projet : « Dates, nombres, prix : `Intl` avec la locale. Jamais de
 * format écrit à la main. » Cette classe N'EST PAS une exception à cette règle :
 * elle en est la seule mise en œuvre possible sur Android, et il faut dire
 * pourquoi, parce que le réflexe sera de la remplacer par
 * `NumberFormat.getInstance(Locale.FRENCH)`.
 *
 * Le séparateur de milliers du français **a changé** dans le CLDR : l'espace
 * insécable ordinaire (U+00A0) est devenue une espace fine insécable (U+202F).
 * Les vecteurs partagés (`packages/i18n/test-vectors/icu.json`) exigent
 * U+202F — c'est ce que rend `Intl` dans le navigateur, et ce que rend
 * `Foundation` sur iOS.
 *
 * Or sur Android, **ICU est embarqué dans le système et sa version suit celle
 * d'Android.** Un appareil sous API 26 (notre cible minimale, ADR 0068 — la
 * tablette familiale ancienne) porte un CLDR antérieur à ce changement et
 * écrirait « 1 000 » avec U+00A0. Deux appareils de la même famille
 * afficheraient donc deux caractères différents pour le même nombre, et le web
 * un troisième. Déléguer au système, ici, c'est accepter une divergence qu'on
 * ne verra qu'en recette, sur un vieil appareil, et jamais sur l'émulateur
 * récent.
 *
 * Donc : un groupement explicite, une table par langue, le même résultat sur
 * tous les appareils et sur les trois clients. La contrepartie est qu'une
 * langue ajoutée apporte sa ligne ici — comme pour [PluralRules], et pour la
 * même raison.
 */
public object Numbers {
    /** Espace fine insécable (U+202F) — le séparateur de milliers du français. */
    public const val NARROW_NBSP: Char = ' '

    /** Espace insécable (U+00A0), entre un montant et sa devise. */
    private const val NBSP = "\u00A0"
    private const val EURO = "\u20AC"

    private data class Symbols(val group: Char, val decimal: Char)

    private val SYMBOLS: Map<OverlearnLocale, Symbols> = mapOf(
        OverlearnLocale.FR to Symbols(group = NARROW_NBSP, decimal = ','),
        OverlearnLocale.EN to Symbols(group = ',', decimal = '.'),
    )

    /**
     * Le nombre, écrit dans la langue.
     *
     * Au plus trois décimales, et les zéros de queue retirés : c'est le
     * comportement par défaut d'`Intl.NumberFormat`, donc celui du web.
     */
    public fun format(value: Double, locale: OverlearnLocale): String {
        if (value.isNaN()) return "NaN"
        if (value.isInfinite()) return if (value > 0) "∞" else "-∞"

        val symbols = SYMBOLS.getValue(locale)
        val negative = value < 0 || (value == 0.0 && 1.0 / value < 0)
        val text = plain(kotlin.math.abs(value))

        val dot = text.indexOf('.')
        val integerPart = if (dot < 0) text else text.substring(0, dot)
        val fractionPart = if (dot < 0) "" else text.substring(dot + 1)

        val grouped = group(integerPart, symbols.group)
        val body =
            if (fractionPart.isEmpty()) grouped
            else "$grouped${symbols.decimal}$fractionPart"

        return if (negative) "-$body" else body
    }

    public fun format(value: Long, locale: OverlearnLocale): String =
        format(value.toDouble(), locale)

    /**
     * UN PRIX, DEPUIS DES CENTIMES ENTIERS — `formatPriceFromCents` du web. Toujours
     * deux décimales, et jamais de flottant : un prix ne s'arrondit pas.
     *
     * L'euro est la seule devise que la base accepte. Une autre s'écrirait par son code.
     */
    public fun prix(centimes: Int, devise: String, locale: OverlearnLocale): String {
        val symboles = SYMBOLS.getValue(locale)
        val montant = group((centimes / 100).toString(), symboles.group) +
            symboles.decimal + decimales(centimes)
        val euro = devise.equals("EUR", ignoreCase = true)
        return when (locale) {
            OverlearnLocale.FR -> montant + NBSP + if (euro) EURO else devise
            OverlearnLocale.EN -> if (euro) EURO + montant else devise + NBSP + montant
        }
    }

    /** Le même montant tel qu'il se tape : « 9,90 », sans séparateur ni devise. */
    public fun prixASaisir(centimes: Int, locale: OverlearnLocale): String =
        "${centimes / 100}${SYMBOLS.getValue(locale).decimal}${decimales(centimes)}"

    private fun decimales(centimes: Int): String = (centimes % 100).toString().padStart(2, '0')

    /**
     * La représentation décimale « nue » d'un nombre : pas de notation
     * scientifique, au plus trois décimales, zéros de queue retirés.
     *
     * `Double.toString()` écrit « 1.0E7 » au-delà de dix millions, et un
     * million deviendrait « 1.0E6 » — illisible, et `#` doit rendre
     * « 1 000 000 » (c'est la catégorie `many` du français). D'où `BigDecimal`.
     */
    internal fun plain(value: Double): String {
        if (value.isNaN() || value.isInfinite()) return value.toString()
        return BigDecimal(value)
            .setScale(3, RoundingMode.HALF_EVEN)
            .stripTrailingZeros()
            .toPlainString()
    }

    private fun group(digits: String, separator: Char): String {
        if (digits.length <= 3) return digits
        val out = StringBuilder()
        val firstGroup = digits.length % 3
        if (firstGroup > 0) out.append(digits, 0, firstGroup)
        var i = firstGroup
        while (i < digits.length) {
            if (out.isNotEmpty()) out.append(separator)
            out.append(digits, i, i + 3)
            i += 3
        }
        return out.toString()
    }
}
