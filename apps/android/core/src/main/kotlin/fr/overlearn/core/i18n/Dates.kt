package fr.overlearn.core.i18n

import fr.overlearn.core.enfant.horodatageDeBadge
import java.time.DateTimeException
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/**
 * LES DATES, ÉCRITES PAR LA LANGUE — jamais par un motif « jj/mm/aaaa ».
 *
 * Le pendant de `formatDate` et `formatDateTime` du web : un style (moyen,
 * long), et la langue décide du reste. Le FUSEAU est celui du compte
 * (`account_state().timezone`), pas celui du téléphone : une série faite à
 * 23 h à Paris ne doit pas passer au lendemain parce que l'appareil voyage.
 *
 * Une date illisible rend une chaîne vide, que l'appelant n'affiche pas.
 */
public object Dates {
    public const val FUSEAU_PAR_DEFAUT: String = "Europe/Paris"

    /** « 23 déc. 2026 » — `dateStyle: 'medium'` du web. */
    public fun jour(texte: String?, locale: OverlearnLocale, fuseau: String?): String =
        ecrire(texte, locale, fuseau, DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM))

    /** « 23 décembre 2026 » — `formatDate` du web, sans option. */
    public fun jourLong(texte: String?, locale: OverlearnLocale, fuseau: String?): String =
        ecrire(texte, locale, fuseau, DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG))

    /** Date longue et heure courte — `formatDateTime` du web. */
    public fun jourEtHeure(texte: String?, locale: OverlearnLocale, fuseau: String?): String =
        ecrire(
            texte,
            locale,
            fuseau,
            DateTimeFormatter.ofLocalizedDateTime(FormatStyle.LONG, FormatStyle.SHORT),
        )

    private fun ecrire(
        texte: String?,
        locale: OverlearnLocale,
        fuseau: String?,
        style: DateTimeFormatter,
    ): String {
        val instant = horodatageDeBadge(texte) ?: return ""
        return instant.atZoneSameInstant(zone(fuseau))
            .format(style.withLocale(Locale.forLanguageTag(locale.code)))
    }

    private fun zone(fuseau: String?): ZoneId = try {
        ZoneId.of(fuseau?.takeIf { it.isNotBlank() } ?: FUSEAU_PAR_DEFAUT)
    } catch (_: DateTimeException) {
        ZoneId.of(FUSEAU_PAR_DEFAUT)
    }
}
