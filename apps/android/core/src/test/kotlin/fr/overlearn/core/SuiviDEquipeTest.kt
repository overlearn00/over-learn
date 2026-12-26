package fr.overlearn.core

import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.ChampsDInvitation
import fr.overlearn.core.admin.ChampsDeFamilleDeTest
import fr.overlearn.core.admin.DecalageDeTest
import fr.overlearn.core.admin.DetailDuJournal
import fr.overlearn.core.admin.DossierDeFamille
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatDeSimulation
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDInvitation
import fr.overlearn.core.admin.RedactionDeFamilleDeTest
import fr.overlearn.core.i18n.Lists
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** Familles, journal, équipe et simulation (lot A5). */
class SuiviDEquipeTest {
    private val json = Json { ignoreUnknownKeys = true }

    @Test
    fun `sept entrees de suivi, qui repartent du debut`() {
        val suivis = EntreeDAdministration.entries.filter { it.estUnSuivi }
        assertEquals(7, suivis.size)
        assertTrue(suivis.all { it.repartDuDebut })
    }

    // ---------------------------------------------------------------- journal

    private fun detail(details: String): DetailDuJournal? =
        json.decodeFromString<ActionDuJournal>(
            """{"id":"1","action":"x","details":$details}""",
        ).detail

    @Test
    fun `le detail d'une action, dans l'ordre du site`() {
        assertEquals(
            DetailDuJournal.Phrase("admin.journal.change", mapOf("from" to "draft", "to" to "published")),
            detail("""{"from":"draft","to":"published","role":"admin"}"""),
        )
        assertEquals(
            DetailDuJournal.Phrase("admin.journal.change", mapOf("from" to "5", "to" to "admin, editor")),
            detail("""{"from":5,"to":["admin","editor"]}"""),
        )
        assertEquals(DetailDuJournal.Valeur("editor"), detail("""{"role":"editor"}"""))
        assertEquals(DetailDuJournal.Valeur("cgu-2"), detail("""{"version":"cgu-2"}"""))
        assertEquals(
            DetailDuJournal.Phrase("admin.journal.revision", mapOf("n" to 3)),
            detail("""{"revision":3}"""),
        )
        assertNull(detail("""{"title":"Un titre"}"""))
        assertNull(detail("null"))
    }

    // --------------------------------------------------------------- familles

    @Test
    fun `un dossier de famille se lit, avec ou sans enfant`() {
        val dossier = json.decodeFromString<DossierDeFamille>(
            """
            {"parent_id":"p","display_name":null,"locale":"fr","is_test_account":false,
             "created_at":"2026-01-02T03:04:05Z","consent_is_current":true,
             "subscription_status":"trialing",
             "children":[{"first_name":"Prénom","level_code":"cm1"}]}
            """,
        )
        assertEquals("billing.status.trialing", dossier.cleDeLAbonnement)
        assertEquals("admin.families.consent.ok", dossier.cleDuConsentement)
        assertEquals("cm1", dossier.enfants?.single()?.niveau)
    }

    // ----------------------------------------------------------------- équipe

    @Test
    fun `une invitation nomme un role, jamais choisi d'avance`() {
        fun cle(redaction: Redaction) = (redaction as Redaction.Refusee).cle
        val vide = RedactionDInvitation.VIDE
        assertEquals("auth.error.invalidEmail", cle(RedactionDInvitation.rediger(vide)))
        val adresse = vide.avec(ChampsDInvitation.ADRESSE, " a@exemple.test ")
        assertEquals("common.required", cle(RedactionDInvitation.rediger(adresse)))
        val prete = RedactionDInvitation.rediger(adresse.avec(ChampsDInvitation.ROLE, "editor"))
        assertEquals(
            """{"email":"a@exemple.test","role":"editor"}""",
            (prete as Redaction.Prete).valeurs.toString(),
        )
        assertEquals(4, RedactionDInvitation.ROLES.size)
    }

    @Test
    fun `l'avertissement du dernier administrateur`() {
        val un = MembreDEquipe("1", "a@exemple.test", "admin")
        assertTrue(RedactionDInvitation.dernierAdministrateur(listOf(un, un.copy(id = "2", role = "editor"))))
        assertFalse(RedactionDInvitation.dernierAdministrateur(listOf(un, un.copy(id = "2"))))
        assertEquals("1", un.copy(adresse = null).nom)
    }

    // ------------------------------------------------------------- simulation

    @Test
    fun `les domaines de test s'ecrivent en phrase`() {
        val etat = json.decodeFromString<EtatDeSimulation>(
            """{"enabled":true,"email_domains":"a.test, b.test,,c.test"}""",
        )
        assertEquals("a.test, b.test ou c.test", Lists.choix(etat.domaines, OverlearnLocale.FR))
        assertEquals("a.test, b.test, or c.test", Lists.choix(etat.domaines, OverlearnLocale.EN))
        assertEquals("a.test or b.test", Lists.choix(etat.domaines.take(2), OverlearnLocale.EN))
        assertEquals("", Lists.choix(emptyList(), OverlearnLocale.FR))
    }

    @Test
    fun `des jours aux secondes, et retour`() {
        assertEquals(604_800, DecalageDeTest.enSecondes("7"))
        assertEquals(43_200, DecalageDeTest.enSecondes("0,5"))
        assertEquals(-86_400, DecalageDeTest.enSecondes(" -1 "))
        for (refuse in listOf("", " ", "sept", "1,2,3", "99999999", "1e999999999")) {
            assertNull(DecalageDeTest.enSecondes(refuse), refuse)
        }
        assertEquals("7", DecalageDeTest.enJours(604_800))
        assertEquals("0.5", DecalageDeTest.enJours(43_200))
        assertEquals("0", DecalageDeTest.enJours(0))
        assertEquals("10", DecalageDeTest.enJours(864_000))
        assertEquals(0.33, DecalageDeTest.arrondi(28_800))
        for (secondes in listOf(1, 28_800, 100_000, -5_000)) {
            assertEquals(secondes, DecalageDeTest.enSecondes(DecalageDeTest.enJours(secondes.toLong())))
        }
    }

    @Test
    fun `autant de lignes d'enfant que l'offre en permet, trois au plus`() {
        assertEquals(2, RedactionDeFamilleDeTest.lignes(null))
        assertEquals(1, RedactionDeFamilleDeTest.lignes(0))
        assertEquals(3, RedactionDeFamilleDeTest.lignes(8))
    }

    @Test
    fun `le formulaire de famille ne porte ni mot de passe ni code`() {
        val champs = RedactionDeFamilleDeTest.formulaire(3).valeurs.keys
        assertFalse(ChampsDeFamilleDeTest.MOT_DE_PASSE in champs)
        assertFalse(ChampsDeFamilleDeTest.CODE_PARENTAL in champs)
    }

    @Test
    fun `une famille de test, et chacun de ses refus`() {
        val secret = "x".repeat(10)
        val code = "0".repeat(4)
        val rempli = RedactionDeFamilleDeTest.formulaire(2)
            .avec(ChampsDeFamilleDeTest.NOM, "Famille")
            .avec(ChampsDeFamilleDeTest.ADRESSE, "a@exemple.test")
            .avec(ChampsDeFamilleDeTest.prenom(2), "Enfant")
            .avec(ChampsDeFamilleDeTest.niveau(2), "cm1")
        fun cle(
            champ: String? = null,
            valeur: String = "",
            motDePasse: String = secret,
            pin: String = code,
        ) = (
            RedactionDeFamilleDeTest.rediger(
                if (champ == null) rempli else rempli.avec(champ, valeur), 2, motDePasse, pin,
            ) as? Redaction.Refusee
        )?.cle

        assertNull(cle())
        assertEquals("common.required", cle(ChampsDeFamilleDeTest.NOM))
        assertEquals("auth.error.invalidEmail", cle(ChampsDeFamilleDeTest.ADRESSE, "a"))
        assertEquals("auth.error.weakPassword", cle(motDePasse = "court"))
        assertEquals("error.generic", cle(motDePasse = "é".repeat(40)))
        assertEquals("admin.simulation.create.pin.hint", cle(pin = "12a4"))
        assertEquals("admin.simulation.noChild", cle(ChampsDeFamilleDeTest.prenom(2)))
        assertEquals("common.required", cle(ChampsDeFamilleDeTest.niveau(2)))

        val corps = (RedactionDeFamilleDeTest.rediger(rempli, 2, secret, code) as Redaction.Prete).valeurs
        assertEquals("""[{"first_name":"Enfant","level_code":"cm1"}]""", corps["children"].toString())
        // Le code garde ses zéros : il part en texte.
        assertEquals("\"$code\"", corps["pin"].toString())
    }
}
