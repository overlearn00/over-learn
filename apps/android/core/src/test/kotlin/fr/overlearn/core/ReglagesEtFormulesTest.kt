package fr.overlearn.core

import fr.overlearn.core.admin.AdresseDuSite
import fr.overlearn.core.admin.ChampsDeFormule
import fr.overlearn.core.admin.ChampsDeTexteLegal
import fr.overlearn.core.admin.EtatStripe
import fr.overlearn.core.admin.EtatsDesFormules
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.admin.GenreDeReglage
import fr.overlearn.core.admin.Montant
import fr.overlearn.core.admin.MontantLu
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeFormule
import fr.overlearn.core.admin.RedactionDeTexteLegal
import fr.overlearn.core.admin.ReglageDuProduit
import fr.overlearn.core.admin.ReponseDuSite
import fr.overlearn.core.admin.VersionLegale
import fr.overlearn.core.i18n.Numbers
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** Réglages, textes légaux, formules, et ce que le site répond (lot A5). */
class ReglagesEtFormulesTest {
    private val json = Json { ignoreUnknownKeys = true }

    private fun reglage(editor: String, value: String = "null"): ReglageDuProduit =
        json.decodeFromString("""{"key":"k","value":$value,"description":null,"editor":$editor}""")

    private fun valeurs(redaction: Redaction): JsonObject = (redaction as Redaction.Prete).valeurs

    // --------------------------------------------------------------- réglages

    @Test
    fun `un reglage inconnu, en lecture seule ou une image ne se modifie pas`() {
        assertTrue(reglage("""{"kind":"int"}""").seModifie)
        assertFalse(reglage("""{"kind":"int","readonly":true}""").seModifie)
        assertFalse(reglage("""{"kind":"media"}""").seModifie)
        val inconnu = reglage("""{"kind":"couleur","min":"bas"}""", "\"rouge\"")
        assertNull(inconnu.genre)
        assertFalse(inconnu.seModifie)
        assertEquals("rouge", inconnu.texte)
        assertNull(inconnu.minimum)
        assertFalse(reglage("null").estDecrit)
        assertEquals("contenu", reglage("""{"kind":"int"}""").groupe)
    }

    @Test
    fun `les bornes viennent de la base`() {
        val borne = reglage("""{"kind":"int","min":1,"max":10}""", "5")
        assertEquals(GenreDeReglage.ENTIER, borne.genre)
        assertEquals(1L, borne.minimum)
        assertEquals(10L, borne.maximum)
        // Hors borne, la saisie part quand même : c'est la base qui refuse.
        assertEquals("99", borne.lire(" 99 ").toString())
        assertNull(borne.lire(""))
        assertNull(borne.lire("dix"))
    }

    @Test
    fun `une adresse vide est une valeur, un texte vide n'en est pas une`() {
        assertEquals("\"\"", reglage("""{"kind":"email"}""").lire("  ").toString())
        assertNull(reglage("""{"kind":"text"}""").lire("  "))
        assertNull(reglage("""{"kind":"enum","options":["a"]}""").lire(""))
        assertEquals("true", reglage("""{"kind":"bool"}""").lire("on").toString())
        assertEquals("false", reglage("""{"kind":"bool"}""").lire("").toString())
    }

    @Test
    fun `l'administrateur reste toujours dans les roles`() {
        val roles = reglage(
            """{"kind":"roles","options":["admin","editor","support"]}""",
            """["admin","editor"]""",
        )
        assertEquals("editor", roles.saisie)
        assertEquals(listOf("editor", "support"), roles.rolesProposes)
        assertEquals("""["admin"]""", roles.lire("").toString())
        val deux = ReglageDuProduit.avecRole(roles.saisie, "support", true)
        assertEquals("""["admin","editor","support"]""", roles.lire(deux).toString())
        assertEquals(roles.saisie, ReglageDuProduit.avecRole(deux, "support", false))
        // Un rôle que la base ne propose pas ne part pas.
        assertEquals("""["admin"]""", roles.lire("tutor").toString())
    }

    @Test
    fun `enregistrer un reglage ne perd pas les autres`() {
        val saisi = FormulaireDEquipe(mapOf("a" to "1", "b" to "2"))
            .avec("a", "10").avec("b", "20")
            .accepter("a")
        assertFalse(saisi.estModifie("a"))
        assertTrue(saisi.estModifie("b"))
        val relu = FormulaireDEquipe(mapOf("a" to "10", "b" to "2")).reprendre(saisi)
        assertEquals("10", relu["a"])
        assertEquals("20", relu["b"])
        assertTrue(relu.estModifie("b"))
    }

    // ----------------------------------------------------------- textes légaux

    private val brouillon = VersionLegale(
        id = "1", type = "terms", version = "cgu-2",
        title = mapOf("fr" to "Titre", "en" to "Title"),
        body = mapOf("fr" to "Corps", "en" to "Body"),
    )

    @Test
    fun `corriger un texte legal garde ses autres langues`() {
        val formulaire = RedactionDeTexteLegal.formulaire(brouillon)
            .avec(ChampsDeTexteLegal.TITRE, "Nouveau")
        val ecrites = valeurs(RedactionDeTexteLegal.rediger(formulaire, brouillon))
        // Comparé en objet : l'ordre des langues ne compte pas en base.
        assertEquals(
            Json.parseToJsonElement("""{"fr":"Nouveau","en":"Title"}"""), ecrites["title"],
        )
        assertEquals(setOf("title", "body"), ecrites.keys)
    }

    @Test
    fun `une version sans identifiant ou sans texte est refusee`() {
        val vide = RedactionDeTexteLegal.formulaire(null)
        assertEquals(
            "admin.error.slug",
            (RedactionDeTexteLegal.rediger(vide, null) as Redaction.Refusee).cle,
        )
        val refus = RedactionDeTexteLegal.rediger(
            vide.avec(ChampsDeTexteLegal.VERSION, "cgu-3"), null,
        ) as Redaction.Refusee
        assertEquals("admin.error.frRequired", refus.cle)
        assertEquals(listOf("title", "body"), refus.champs)
    }

    @Test
    fun `un brouillon change entre-temps n'est plus celui qui a ete montre`() {
        assertTrue(brouillon.estEncore(brouillon.copy()))
        assertFalse(brouillon.estEncore(brouillon.copy(body = mapOf("fr" to "Autre"))))
        assertFalse(brouillon.estEncore(brouillon.copy(publieeLe = "2026-12-26T10:00:00Z")))
        assertEquals(
            listOf("a", "c", "b"),
            VersionLegale.ranger(
                listOf(
                    VersionLegale("b", "privacy", "p-1"),
                    VersionLegale("a", "terms", "t-2"),
                    VersionLegale("c", "terms", "t-1"),
                ),
            ).map { it.id },
        )
    }

    // --------------------------------------------------------------- montants

    @Test
    fun `un montant se lit en centimes, sans flottant`() {
        val attendus = mapOf(
            "9,90" to 990, "9.90" to 990, "9,9" to 990, "12" to 1200, " 0,29 " to 29,
            "1 234,56" to 123_456, "1\u00A0234,56" to 123_456, "1\u202F234,56" to 123_456,
            "\uFEFF9,90" to 990, "19,99" to 1999, "0" to 0,
        )
        for ((saisie, centimes) in attendus) {
            assertEquals(MontantLu.Centimes(centimes), Montant.lire(saisie), saisie)
        }
        assertEquals(MontantLu.ADecider, Montant.lire(" \u00A0 "))
        for (saisie in listOf("9,999", "1,234.56", "-1", "9,", ",5", "9 €", "dix", "99999999999", "١٢")) {
            assertEquals(MontantLu.Illisible, Montant.lire(saisie), saisie)
        }
    }

    @Test
    fun `un prix s'ecrit dans la langue, et se relit`() {
        assertEquals("9,90\u00A0€", Numbers.prix(990, "EUR", OverlearnLocale.FR))
        assertEquals("€1,234.05", Numbers.prix(123_405, "EUR", OverlearnLocale.EN))
        assertEquals("1234,05", Numbers.prixASaisir(123_405, OverlearnLocale.FR))
        for (centimes in listOf(0, 5, 990, 123_405)) {
            for (locale in OverlearnLocale.entries) {
                assertEquals(
                    MontantLu.Centimes(centimes),
                    Montant.lire(Numbers.prixASaisir(centimes, locale)),
                )
            }
        }
    }

    // --------------------------------------------------------------- formules

    private val formule = FormuleDAbonnement(
        id = "1", code = "mensuel",
        name = mapOf("fr" to "Mensuel", "en" to "Monthly", "ar" to "شهري"),
        features = mapOf("fr" to listOf("Un", "Deux"), "ar" to listOf("واحد")),
        centimes = 990, enVente = true, cleStripe = "mensuel_v1",
    )

    @Test
    fun `une formule relue s'ecrit sans perdre une langue que l'ecran ne montre pas`() {
        val formulaire = RedactionDeFormule.formulaire(formule, OverlearnLocale.FR)
        assertEquals("9,90", formulaire[ChampsDeFormule.MONTANT])
        assertEquals("Un\nDeux", formulaire["features_fr"])
        val ecrites = valeurs(
            RedactionDeFormule.rediger(formulaire.avec("features_fr", " Un \n\nTrois"), formule),
        )
        assertEquals("""{"fr":["Un","Trois"],"ar":["واحد"]}""", ecrites["features"].toString())
        assertTrue("ar" in (ecrites["name"] as JsonObject))
        assertEquals("990", ecrites["amount_cents"].toString())
        assertFalse("sort_order" in ecrites)
        val creee = valeurs(RedactionDeFormule.rediger(formulaire, null, rang = 4))
        assertEquals("4", creee["sort_order"].toString())
    }

    @Test
    fun `chaque refus d'une formule, dans l'ordre du site`() {
        val juste = RedactionDeFormule.formulaire(formule, OverlearnLocale.FR)
        fun refus(champ: String, valeur: String) =
            (RedactionDeFormule.rediger(juste.avec(champ, valeur), formule) as? Redaction.Refusee)?.cle
        assertEquals("admin.error.slug", refus(ChampsDeFormule.CODE, "Mon Code"))
        assertEquals("admin.error.frRequired", refus("name_fr", " "))
        assertEquals("admin.plans.error.amount", refus(ChampsDeFormule.MONTANT, "9,999"))
        assertEquals("admin.plans.error.trial", refus(ChampsDeFormule.ESSAI, "91"))
        assertEquals("admin.plans.error.trial", refus(ChampsDeFormule.ESSAI, "-1"))
        assertNull(refus(ChampsDeFormule.ESSAI, ""))
        assertEquals("admin.plans.error.lookup", refus(ChampsDeFormule.CLE_STRIPE, "ab"))
        assertNull(refus(ChampsDeFormule.CLE_STRIPE, ""))
        assertEquals("admin.plans.error.activeNeedsAmount", refus(ChampsDeFormule.MONTANT, ""))
        val aDecider = juste.avec(ChampsDeFormule.MONTANT, "").avec(ChampsDeFormule.EN_VENTE, "")
        assertEquals(JsonNull, valeurs(RedactionDeFormule.rediger(aDecider, formule))["amount_cents"])
    }

    @Test
    fun `deplacer echange deux rangs, et departage d'abord les rangs egaux`() {
        fun liste(vararg rangs: Int) = rangs.mapIndexed { place, rang ->
            formule.copy(id = "abcd"[place].toString(), rang = rang)
        }
        assertEquals(
            listOf("b" to 1, "a" to 5),
            FormuleDAbonnement.deplacer(liste(1, 5, 9), "b", versLeHaut = true),
        )
        assertEquals(
            listOf("a" to 1, "c" to 2),
            FormuleDAbonnement.deplacer(liste(0, 0, 0), "a", versLeHaut = false),
        )
        assertTrue(FormuleDAbonnement.deplacer(liste(1, 2), "a", versLeHaut = true).isEmpty())
        assertTrue(FormuleDAbonnement.deplacer(liste(1, 2), "b", versLeHaut = false).isEmpty())
        assertTrue(FormuleDAbonnement.deplacer(liste(1, 2), "z", versLeHaut = true).isEmpty())
    }

    // ---------------------------------------------------------------- le site

    @Test
    fun `l'adresse du site ne sert qu'en https`() {
        assertEquals("https://exemple.test", AdresseDuSite.lire(" https://exemple.test/ "))
        for (refusee in listOf("", "http://exemple.test", "exemple.test", "https://", "https://a@b.test", "https://a b")) {
            assertNull(AdresseDuSite.lire(refusee), refusee)
        }
    }

    @Test
    fun `une reponse illisible est une reponse perdue`() {
        assertEquals(
            ReponseDuSite.Faite("admin.team.invited"),
            ReponseDuSite.lire(200, """{"ok":"admin.team.invited"}"""),
        )
        assertEquals(
            ReponseDuSite.Refusee("error.OL032"),
            ReponseDuSite.lire(403, """{"error":"error.OL032"}"""),
        )
        for ((statut, corps) in listOf(
            200 to "", 200 to "<html>", 200 to "[]", 200 to """{"ok":1}""",
            502 to "<html>", 500 to """{"error":"Internal Server Error"}""",
            302 to """{"ok":"admin.team.invited"}""",
        )) {
            assertEquals(ReponseDuSite.PERDUE, ReponseDuSite.lire(statut, corps), corps)
        }
    }

    @Test
    fun `un etat Stripe non lu n'est jamais dit synchronise`() {
        val lus = EtatsDesFormules.depuis(
            ReponseDuSite.lire(
                200,
                """{"stripe":true,"plans":{"a":"synced","b":"unsynced","c":null,"d":"autre"}}""",
            ),
        )
        assertEquals(true, lus.stripe)
        assertEquals(
            listOf(
                EtatStripe.ALIGNEE, EtatStripe.A_ALIGNER, EtatStripe.SANS_OBJET,
                EtatStripe.INCONNU, EtatStripe.INCONNU,
            ),
            listOf("a", "b", "c", "d", "absente").map { lus.etat(it) },
        )
        for (reponse in listOf(ReponseDuSite.PERDUE, ReponseDuSite.lire(200, """{"plans":{"a":"synced"}}"""))) {
            val muets = EtatsDesFormules.depuis(reponse)
            assertNull(muets.stripe)
            assertEquals(EtatStripe.INCONNU, muets.etat("a"))
        }
    }
}
