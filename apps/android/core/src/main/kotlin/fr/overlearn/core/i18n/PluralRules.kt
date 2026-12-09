package fr.overlearn.core.i18n

/**
 * LES CATÉGORIES DE PLURIEL, ÉCRITES À LA MAIN — et c'est un choix, pas un
 * pis-aller.
 *
 * Le web emploie `Intl.PluralRules`, iOS emploie les règles de `Foundation`.
 * Android **ne peut pas** employer `android.icu.text.PluralRules` ici, pour
 * deux raisons qui vont dans le même sens :
 *
 * 1. ce module est du Kotlin pur, testable sans appareil (ADR 0073), et
 *    `android.icu` n'existe pas sur la JVM ;
 * 2. surtout : **la version d'ICU embarquée dépend de la version d'Android.**
 *    Une tablette sous API 26 ne porte pas le même CLDR qu'un téléphone sous
 *    API 36. Déléguer la grammaire à l'appareil, c'est accepter que deux
 *    appareils de la même famille n'accordent pas la même phrase — et c'est
 *    exactement le défaut que les vecteurs partagés existent pour interdire.
 *
 * La contrepartie est écrite franchement : **une langue ajoutée demain apporte
 * sa règle ICI**, à la main, alors que le web la reçoit gratuitement. C'est le
 * prix de la reproductibilité, et il se paie une fois par langue.
 *
 * Les règles sont celles du CLDR, recopiées avec leur notation : `i` = partie
 * entière, `v` = nombre de décimales affichées, `e` = exposant.
 */
public enum class PluralCategory { ZERO, ONE, TWO, FEW, MANY, OTHER }

public object PluralRules {
    /** La catégorie de [value] dans [locale]. */
    public fun select(value: Double, locale: OverlearnLocale): PluralCategory {
        val i = kotlin.math.abs(value).toLong()
        val v = fractionDigits(value)

        return when (locale) {
            // CLDR, français :
            //   one  : i = 0,1
            //   many : e = 0 et i ≠ 0 et i % 1000000 = 0 et v = 0
            //   other: le reste
            OverlearnLocale.FR -> when {
                i == 0L || i == 1L -> PluralCategory.ONE
                i != 0L && i % 1_000_000L == 0L && v == 0 -> PluralCategory.MANY
                else -> PluralCategory.OTHER
            }
            // CLDR, anglais : one : i = 1 et v = 0. Donc 0 est au PLURIEL.
            OverlearnLocale.EN ->
                if (i == 1L && v == 0) PluralCategory.ONE else PluralCategory.OTHER
        }
    }

    /** Le sélecteur ICU correspondant à une catégorie (`one`, `many`, …). */
    public fun selector(category: PluralCategory): String = category.name.lowercase()

    /**
     * Le nombre de décimales réellement affichées, borné comme `Intl` le fait
     * par défaut : au plus trois.
     */
    private fun fractionDigits(value: Double): Int {
        if (value.isNaN() || value.isInfinite()) return 0
        val text = Numbers.plain(value)
        val dot = text.indexOf('.')
        return if (dot < 0) 0 else text.length - dot - 1
    }
}
