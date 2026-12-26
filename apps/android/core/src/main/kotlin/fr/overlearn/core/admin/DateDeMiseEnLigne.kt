package fr.overlearn.core.admin

import fr.overlearn.core.enfant.horodatageDeBadge
import fr.overlearn.core.i18n.Dates
import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/**
 * LA DATE DE MISE EN LIGNE, ENTRE LE FORMULAIRE ET POSTGRES — port de
 * `apps/web/lib/publish-at.ts`.
 *
 * Le fuseau est celui du COMPTE, dans les deux sens, jamais celui du téléphone.
 * On envoie son NOM, pas un décalage : « +01:00 » calculé en novembre serait faux
 * en juillet, et Postgres connaît les règles. La visibilité, elle, se décide en
 * base ; ce fichier ne fait que mettre un instant en forme.
 */
public sealed interface DateDeMiseEnLigne {
    /** Le formulaire ne porte pas ce champ (création, traduction) : ne rien écrire. */
    public data object Absente : DateDeMiseEnLigne

    /** Le champ a été vidé : en ligne avec le statut. */
    public data object Vide : DateDeMiseEnLigne

    /** « 2026-12-01 08:00:00 Europe/Paris », prêt pour un `timestamptz`. */
    public data class Le(val valeur: String) : DateDeMiseEnLigne

    /** Une erreur de saisie. La confondre avec [Vide] effacerait une rentrée. */
    public data object Invalide : DateDeMiseEnLigne

    public companion object {
        /** La forme du champ : AAAA-MM-JJTHH:MM, sans fuseau. */
        private val FORME = Regex("""\d{4}-\d{2}-\d{2}T\d{2}:\d{2}""")
        private val ECRITURE = DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm")

        /** Ce que la personne a choisi. `null` : le formulaire n'a pas ce champ. */
        public fun lire(saisie: String?, fuseau: String?): DateDeMiseEnLigne {
            val texte = saisie?.trim() ?: return Absente
            if (texte.isEmpty()) return Vide
            val moment = moment(texte) ?: return Invalide
            val ecrit = ECRITURE.format(moment).replace('T', ' ')
            return Le("$ecrit:00 ${zone(fuseau).id}")
        }

        /** L'instant enregistré, écrit pour le champ dans le fuseau du compte. */
        public fun versLeChamp(instant: String?, fuseau: String?): String =
            horodatageDeBadge(instant)
                ?.atZoneSameInstant(zone(fuseau))
                ?.format(ECRITURE)
                .orEmpty()

        /** Le champ relu : `null` s'il est vide ou mal écrit. */
        public fun moment(saisie: String): LocalDateTime? {
            // `parse` refuse un 31 février ; la forme refuse les secondes.
            if (!FORME.matches(saisie)) return null
            return try {
                LocalDateTime.parse(saisie)
            } catch (_: DateTimeException) {
                null
            }
        }

        /** Le champ, tel que [Dates] sait l'écrire dans la langue de l'écran. */
        public fun versUnInstant(saisie: String, fuseau: String?): String? =
            moment(saisie)?.atZone(zone(fuseau))?.toOffsetDateTime()?.toString()

        /** Le calendrier de Material compte en millisecondes, à minuit UTC. */
        public fun versLeCalendrier(saisie: String): Long? =
            moment(saisie)?.toLocalDate()?.atStartOfDay(ZoneOffset.UTC)?.toInstant()?.toEpochMilli()

        public fun depuisLeCalendrier(millisecondes: Long, heure: Int, minute: Int): String {
            val jour: LocalDate =
                Instant.ofEpochMilli(millisecondes).atZone(ZoneOffset.UTC).toLocalDate()
            return ECRITURE.format(LocalDateTime.of(jour, LocalTime.of(heure, minute)))
        }

        /** Le fuseau du compte, ou celui que la base donne par défaut. */
        public fun zone(fuseau: String?): ZoneId = try {
            ZoneId.of(fuseau?.takeIf { it.isNotBlank() } ?: Dates.FUSEAU_PAR_DEFAUT)
        } catch (_: DateTimeException) {
            ZoneId.of(Dates.FUSEAU_PAR_DEFAUT)
        }
    }
}
