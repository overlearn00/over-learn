package fr.overlearn.core

import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.ApercuDEnfant
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.LigneDePreferences
import fr.overlearn.core.parent.LigneDeReglage
import fr.overlearn.core.parent.MessageAuParent
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ReglesDesMessages
import fr.overlearn.core.parent.niveauFerme
import fr.overlearn.core.parent.niveauxProposes
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** Le suivi côté parent : ce que la base rend, lu sans rien inventer. */
class SuiviTest {

    private val json = Json { ignoreUnknownKeys = true }

    private val niveaux = json.decodeFromString<List<NiveauScolaire>>(
        """[
          {"code":"cm1","label":{"fr":"CM1"},"is_active":true},
          {"code":"cm2","label":{"fr":"CM2"},"is_active":false},
          {"code":"6e","label":{"fr":"Sixième"},"is_active":false}
        ]""",
    )

    @Test
    fun `un nouveau profil ne voit que les niveaux ouverts`() {
        assertEquals(listOf("cm1"), niveauxProposes(niveaux).map { it.code })
    }

    @Test
    fun `l'enfant garde son niveau ferme, et lui seul`() {
        assertEquals(listOf("cm1", "cm2"), niveauxProposes(niveaux, "cm2").map { it.code })
        assertTrue(niveauFerme(niveaux, "cm2"))
        assertFalse(niveauFerme(niveaux, "cm1"))
        assertFalse(niveauFerme(niveaux, ""))
    }

    @Test
    fun `le niveau suggere se lit, et son absence aussi`() {
        fun lire(brut: String) = json.decodeFromString<LigneDePositionnement>(brut).niveauSuggere
        assertEquals("5e", lire("""{"result":{"suggested_level":"5e","score":3}}"""))
        assertNull(lire("""{"result":{}}"""))
        assertNull(lire("""{"result":{"suggested_level":null}}"""))
        assertNull(lire("""{"result":null}"""))
    }

    @Test
    fun `un test termine sans niveau garde sa date`() {
        val ligne = json.decodeFromString<LigneDePositionnement>(
            """{"result":{},"ended_at":"2027-01-14T23:30:00+00:00"}""",
        )
        assertNull(ligne.niveauSuggere)
        assertEquals(
            "15 janvier 2027",
            Dates.jourLong(ligne.termineLe, OverlearnLocale.FR, "Europe/Paris"),
        )
    }

    @Test
    fun `un message porte sa cle, son enfant et son etat de lecture`() {
        val messages = json.decodeFromString<List<MessageAuParent>>(
            """[
              {"id":"m1","kind":"badge","payload":{"child_id":"e1","badge":"x"},
               "created_at":"2026-12-22T17:05:00+00:00","read_at":null},
              {"id":"m2","kind":"badge","payload":{},
               "created_at":"2026-12-21 17:05:00+00","read_at":"2026-12-22T00:00:00+00:00"}
            ]""",
        )
        assertEquals("notifications.badge", messages[0].cleDuTexte)
        assertEquals("e1", messages[0].idDeLEnfant)
        assertTrue(messages[0].nonLu)
        assertNull(messages[1].idDeLEnfant)
        assertFalse(messages[1].nonLu)
    }

    @Test
    fun `les messages sont recus sauf si false est ecrit`() {
        fun lire(brut: String) = json.decodeFromString<LigneDePreferences>(brut).dansLApplication
        assertTrue(lire("""{"notification_prefs":{"in_app":true,"email":false}}"""))
        assertFalse(lire("""{"notification_prefs":{"in_app":false,"email":false}}"""))
        assertTrue(lire("""{"notification_prefs":{}}"""))
        assertTrue(lire("""{"notification_prefs":null}"""))
    }

    @Test
    fun `les heures calmes viennent de la base, avec le repli de la migration`() {
        val lignes = json.decodeFromString<List<LigneDeReglage>>(
            """[{"key":"notifications_quiet_hours_start","value":20},
                {"key":"notifications_max_per_week","value":5}]""",
        )
        assertEquals(ReglesDesMessages("20", "8", "5"), ReglesDesMessages.depuis(lignes))
        assertEquals(ReglesDesMessages("21", "8", "3"), ReglesDesMessages.depuis(emptyList()))
    }

    @Test
    fun `la carte montre trois badges gagnes au plus`() {
        fun badge(code: String, gagne: Boolean) = BadgeDeLEnfant(
            code = code,
            nom = code,
            condition = "",
            nomDIcone = "award",
            gagne = gagne,
            gagneLe = null,
        )
        val apercu = ApercuDEnfant(
            badges = listOf("a", "b", "c", "d").map { badge(it, true) } + badge("e", false),
        )
        assertEquals(listOf("a", "b", "c"), apercu.derniersBadges.map { it.code })
        assertTrue(ApercuDEnfant(badges = listOf(badge("e", false))).derniersBadges.isEmpty())
    }

    @Test
    fun `une date s'ecrit dans le fuseau de la famille`() {
        // 23 h 30 en temps universel : c'est déjà le lendemain à Paris.
        val instant = "2026-12-22T23:30:00+00:00"
        val paris = Dates.jour(instant, OverlearnLocale.FR, "Europe/Paris")
        val utc = Dates.jour(instant, OverlearnLocale.FR, "UTC")
        assertTrue(paris.startsWith("23"), paris)
        assertTrue(utc.startsWith("22"), utc)
        assertTrue(paris.contains("2026"), paris)
    }

    @Test
    fun `une date illisible ou un fuseau inconnu ne cassent rien`() {
        assertEquals("", Dates.jour(null, OverlearnLocale.FR, "Europe/Paris"))
        assertEquals("", Dates.jourEtHeure("hier", OverlearnLocale.FR, null))
        assertTrue(
            Dates.jour("2026-12-22T12:00:00Z", OverlearnLocale.FR, "Mars/Olympus")
                .startsWith("22"),
        )
    }
}
