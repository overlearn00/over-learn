package fr.overlearn.core

import fr.overlearn.core.admin.BandeauDuSite
import fr.overlearn.core.admin.ChampsDeReferentiel
import fr.overlearn.core.admin.ComptesDesNiveaux
import fr.overlearn.core.admin.ContenuDuNiveau
import fr.overlearn.core.admin.EnfantsDuNiveau
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GenreDeRegle
import fr.overlearn.core.admin.GroupeDuSite
import fr.overlearn.core.admin.ImageDuSite
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LibelleDInterface
import fr.overlearn.core.admin.LigneDeCouverture
import fr.overlearn.core.admin.PhraseDeRegle
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeReferentiel
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.RegleDeBadge
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.RequetesDeLibelles
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.toutesLesLignes
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * MATIÈRES, NIVEAUX, THÈMES, BADGES, AVATAR, TEXTES D'INTERFACE, QUESTIONS ET SITE
 * (lot A3) : ce qui part à la base, et ce qui est refusé avant de partir.
 */
class ReferentielsTest {

    private val json = Json { ignoreUnknownKeys = true }
    private val fr = LangueDEdition.FRANCAIS
    private val en = LangueDEdition.ANGLAIS

    private fun objet(texte: String) = json.decodeFromString<JsonObject>(texte)
    private fun fiche(texte: String) = json.decodeFromString<FicheDeReferentiel>(texte)

    private fun FormulaireDEquipe.remplir(vararg champs: Pair<String, String>) =
        champs.fold(this) { formulaire, (champ, valeur) -> formulaire.avec(champ, valeur) }

    private fun Redaction.valeurs(): JsonObject {
        assertTrue(this is Redaction.Prete, "refusé : $this")
        return (this as Redaction.Prete).valeurs
    }

    /** Ce qui part quand on ouvre [ligne], qu'on tape [champs] et qu'on enregistre. */
    private fun modifier(
        referentiel: Referentiel,
        ligne: FicheDeReferentiel,
        vararg champs: Pair<String, String>,
    ): Redaction = RedactionDeReferentiel.rediger(
        referentiel,
        RedactionDeReferentiel.formulaire(referentiel, ligne).remplir(*champs),
        ligne,
    )

    private fun creer(
        referentiel: Referentiel,
        vararg champs: Pair<String, String>,
        rang: Int = 0,
    ): Redaction = RedactionDeReferentiel.rediger(
        referentiel,
        RedactionDeReferentiel.formulaire(referentiel, null).remplir(*champs),
        actuel = null,
        rang = rang,
    )

    // -------------------------------------------------- matières et niveaux

    private val maths = fiche(
        """{"code":"maths","label":{"fr":"Mathématiques","en":"Maths","ar":"رياضيات"},
            "short_label":{"fr":"Maths","en":"Maths"},"sort_order":3,"is_active":true}""",
    )

    @Test
    fun `une matiere garde ses autres langues`() {
        assertEquals(
            objet(
                """{"label":{"fr":"Les maths","en":"Maths","ar":"رياضيات"},
                    "short_label":{"fr":"Maths","en":"Maths"},
                    "sort_order":3,"is_active":true}""",
            ),
            modifier(
                Referentiel.MATIERE, maths, ChampsDeReferentiel.LIBELLE to " Les maths ",
            ).valeurs(),
        )
    }

    /** `{"en":"Maths"}` seul serait refusé par la base, comme une chaîne vide. */
    @Test
    fun `un libelle court vide est retire en entier`() {
        val valeurs = modifier(
            Referentiel.MATIERE, maths, ChampsDeReferentiel.LIBELLE_COURT to "  ",
        ).valeurs()
        assertEquals(JsonNull, valeurs["short_label"])
    }

    @Test
    fun `un rang se tronque, et n'est jamais une erreur`() {
        mapOf("7" to 7, " 2.9 " to 2, "" to 0, "abc" to 0).forEach { (saisie, attendu) ->
            val valeurs =
                modifier(Referentiel.MATIERE, maths, ChampsDeReferentiel.RANG to saisie).valeurs()
            assertEquals(JsonPrimitive(attendu), valeurs["sort_order"], saisie)
        }
    }

    @Test
    fun `un niveau ne fait que s'ouvrir et se fermer`() {
        val cp = fiche(
            """{"code":"cp","label":{"fr":"CP"},"cycle":"primaire","sort_order":1,
                "is_active":true}""",
        )
        assertEquals(
            objet("""{"is_active":false}"""),
            modifier(
                Referentiel.NIVEAU,
                cp,
                ChampsDeReferentiel.PROPOSE to ChampsDeReferentiel.coche(false),
            ).valeurs(),
        )
    }

    @Test
    fun `un compte sans reponse n'est pas zero`() {
        val couverture = json.decodeFromString<List<LigneDeCouverture>>(
            """[{"subject_code":"francais","level_code":"cp","published_exercises":2,
                 "published_resources":1,"draft_exercises":1,"draft_resources":0},
                {"subject_code":"maths","level_code":"cp","published_exercises":3,
                 "published_resources":0,"draft_exercises":0,"draft_resources":4}]""",
        )
        val lus = ComptesDesNiveaux.depuis(couverture, listOf(EnfantsDuNiveau("cp", 4)))
        assertEquals(
            ContenuDuNiveau(exercices = 5, ressources = 1, enAttente = 5), lus.contenu("cp"),
        )
        assertEquals(4, lus.enfants("cp"))
        // La base a répondu, et n'a personne à ce niveau.
        assertEquals(0, lus.enfants("ce1"))

        val muets = ComptesDesNiveaux.depuis(null, null)
        assertNull(muets.contenu("cp"))
        assertNull(muets.enfants("cp"))

        val ferme = FicheDeReferentiel(code = "cp", estPropose = false)
        assertTrue(lus.publiePourPersonne(ferme))
        assertFalse(lus.publiePourPersonne(ferme.copy(estPropose = true)))
        assertFalse(lus.publiePourPersonne(ferme.copy(code = "ce1")))
        assertFalse(muets.publiePourPersonne(ferme))
    }

    // ---------------------------------------------------------------- thèmes

    @Test
    fun `un theme se cree avec son identifiant`() {
        val champs = arrayOf(
            ChampsDeReferentiel.IDENTIFIANT to "la-mer",
            ChampsDeReferentiel.LIBELLE to "La mer",
            ChampsDeReferentiel.RANG to "4",
        )
        assertEquals(
            objet(
                """{"slug":"la-mer","label":{"fr":"La mer"},"sort_order":4,"description":null}""",
            ),
            creer(Referentiel.THEME, *champs).valeurs(),
        )
        assertEquals(
            Redaction.Refusee("admin.error.slug", listOf(ChampsDeReferentiel.IDENTIFIANT)),
            creer(Referentiel.THEME, *champs, ChampsDeReferentiel.IDENTIFIANT to "La mer"),
        )
        assertEquals(
            Redaction.Refusee("admin.error.frRequired", listOf(ChampsDeReferentiel.LIBELLE)),
            creer(Referentiel.THEME, *champs, ChampsDeReferentiel.LIBELLE to " "),
        )
    }

    @Test
    fun `l'identifiant d'un theme ne repart pas, et sa description se retire`() {
        val ville = fiche(
            """{"slug":"ville","label":{"fr":"La ville"},"description":{"fr":"Rues","en":"Streets"},
                "sort_order":1,"is_active":true,"status":"published"}""",
        )
        assertEquals(
            objet(
                """{"label":{"fr":"La ville"},"description":null,"sort_order":1,
                    "is_active":true}""",
            ),
            modifier(Referentiel.THEME, ville, ChampsDeReferentiel.DESCRIPTION to "").valeurs(),
        )
    }

    // ---------------------------------------------------------------- badges

    private val nouveauBadge = arrayOf(
        ChampsDeReferentiel.IDENTIFIANT to "premier-pas",
        ChampsDeReferentiel.LIBELLE to "Premier pas",
        ChampsDeReferentiel.DESCRIPTION to "Réponds juste une fois.",
    )

    private fun regle(vararg champs: Pair<String, String>) =
        creer(Referentiel.BADGE, *nouveauBadge, *champs).valeurs()["rule"]

    @Test
    fun `chaque genre n'envoie que ses champs`() {
        val tout = arrayOf(
            ChampsDeReferentiel.COMBIEN to "7",
            ChampsDeReferentiel.SANS_INDICE to ChampsDeReferentiel.coche(true),
            ChampsDeReferentiel.MATIERE to "maths",
            ChampsDeReferentiel.TAUX to "90",
            ChampsDeReferentiel.MINIMUM to "20",
        )
        assertEquals(
            objet(
                """{"type":"correct_answers","count":7,"without_hints":true,
                    "subject_code":"maths"}""",
            ),
            regle(*tout),
        )
        assertEquals(
            objet("""{"type":"streak_days","count":7}"""),
            regle(*tout, ChampsDeReferentiel.GENRE to "streak_days"),
        )
        assertEquals(
            objet(
                """{"type":"subject_mastery","subject_code":"maths","threshold_pct":90,
                    "min_answers":20}""",
            ),
            regle(*tout, ChampsDeReferentiel.GENRE to "subject_mastery"),
        )
        // Les valeurs proposées : une bonne réponse, avec ou sans indice, partout.
        assertEquals(objet("""{"type":"correct_answers","count":1}"""), regle())
    }

    @Test
    fun `un taux de reussite demande sa matiere`() {
        assertEquals(
            Redaction.Refusee("common.required", listOf(ChampsDeReferentiel.MATIERE)),
            creer(
                Referentiel.BADGE,
                *nouveauBadge,
                ChampsDeReferentiel.GENRE to "subject_mastery",
            ),
        )
    }

    @Test
    fun `la condition se dit en une phrase`() {
        fun phrase(regle: String?) =
            RegleDeBadge.phrase(regle?.let(::objet)) { if (it == "maths") "Maths" else it }

        assertEquals(
            PhraseDeRegle("badge.rule.streak", mapOf("count" to 3)),
            phrase("""{"type":"streak_days","count":3}"""),
        )
        assertEquals(
            PhraseDeRegle(
                "badge.rule.mastery", mapOf("pct" to 80, "subject" to "Maths", "min" to 10),
            ),
            phrase(
                """{"type":"subject_mastery","subject_code":"maths","threshold_pct":80,
                    "min_answers":10}""",
            ),
        )
        assertEquals(
            PhraseDeRegle("badge.rule.correctNoHints", mapOf("count" to 5)),
            phrase("""{"type":"correct_answers","count":5,"without_hints":true}"""),
        )
        assertEquals(
            PhraseDeRegle("badge.rule.correct", mapOf("count" to 5)),
            phrase("""{"type":"correct_answers","count":5}"""),
        )
        assertNull(phrase(null))
        assertNull(phrase("""{"type":"inconnu","count":5}"""))
        assertEquals(
            "maths",
            RegleDeBadge.matiereNonDite(
                objet("""{"type":"correct_answers","count":5,"subject_code":"maths"}"""),
            ),
        )
        assertEquals(3, GenreDeRegle.entries.size)
    }

    /** Une condition que l'écran ne sait pas dire n'est pas remplacée en silence. */
    @Test
    fun `renommer un badge sans condition ne lui en donne pas`() {
        val decoratif = fiche(
            """{"code":"or","label":{"fr":"Or"},"description":{"fr":"Bravo"},
                "icon_name":"medal","status":"draft","sort_order":1,"rule":null}""",
        )
        val valeurs = modifier(
            Referentiel.BADGE,
            decoratif,
            ChampsDeReferentiel.LIBELLE to "Argent",
            ChampsDeReferentiel.ICONE to "",
        ).valeurs()
        assertFalse("rule" in valeurs)
        // Une icône vidée n'est pas envoyée ; une nouvelle prend l'étoile.
        assertFalse("icon_name" in valeurs)
        assertEquals(
            JsonPrimitive("star"),
            creer(Referentiel.BADGE, *nouveauBadge).valeurs()["icon_name"],
        )
    }

    // ------------------------------------------------- questions fréquentes

    @Test
    fun `une nouvelle question se pose a la fin`() {
        assertEquals(10, RedactionDeReferentiel.rangSuivant(null))
        assertEquals(70, RedactionDeReferentiel.rangSuivant(60))
        assertEquals(
            objet("""{"question":{"fr":"Combien ?"},"answer":{"fr":"Rien."},"sort_order":70}"""),
            creer(
                Referentiel.QUESTION,
                ChampsDeReferentiel.question(fr) to "Combien ?",
                ChampsDeReferentiel.reponse(fr) to "Rien.",
                rang = 70,
            ).valeurs(),
        )
        assertEquals(
            Redaction.Refusee("admin.error.frRequired", listOf(ChampsDeReferentiel.reponse(fr))),
            creer(Referentiel.QUESTION, ChampsDeReferentiel.question(fr) to "Combien ?"),
        )
    }

    @Test
    fun `une question garde la langue que l'ecran ne montre pas`() {
        val question = fiche(
            """{"id":"q1","question":{"fr":"Qui ?","en":"Who?","ar":"من؟"},
                "answer":{"fr":"Nous.","en":"Us."},"sort_order":10,"status":"published"}""",
        )
        assertEquals(
            objet(
                """{"question":{"fr":"Qui êtes-vous ?","ar":"من؟"},
                    "answer":{"fr":"Nous.","en":"Us."}}""",
            ),
            modifier(
                Referentiel.QUESTION,
                question,
                ChampsDeReferentiel.question(fr) to "Qui êtes-vous ?",
                ChampsDeReferentiel.question(en) to "",
            ).valeurs(),
        )
    }

    // ---------------------------------------------------- textes d'interface

    @Test
    fun `une recherche garde sa ponctuation entiere`() {
        fun condition(texte: String) =
            RequetesDeLibelles.recherche(fr, texte).recherche?.condition

        assertEquals(
            """(key.ilike."%Bonjour, (toi)%",value.ilike."%Bonjour, (toi)%")""",
            condition(" Bonjour, (toi) "),
        )
        assertEquals(
            """(key.ilike."%dit \"oui\"%",value.ilike."%dit \"oui\"%")""",
            condition("""dit "oui""""),
        )
        assertEquals("""(key.ilike."%a\\b%",value.ilike."%a\\b%")""", condition("""a\b"""))
        assertNull(condition("  "))
        assertTrue(RequetesDeLibelles.recherche(fr, "").estTronquee(60))
    }

    @Test
    fun `plus de mille textes se lisent tous`() {
        val base = List(1187) { "cle.$it" }
        val departs = mutableListOf<Int>()
        // Un serveur qui coupe à deux cents, plus tôt que ce qu'on demande.
        val lus = toutesLesLignes(RequetesDeLibelles.tous(fr)) { requete: RequeteDeListe ->
            departs += requete.depart
            base.drop(requete.depart).take(minOf(requete.plafond, 200))
        }
        assertEquals(base, lus)
        assertEquals(listOf(0, 200, 400, 600, 800, 1000, 1187), departs)
    }

    @Test
    fun `chaque texte du site va dans sa page`() {
        val tous = listOf(
            "auth.signInTitle", "demo.start", "legal.terms", "parent.home", "site.cta.title",
            "site.faqTitle", "site.pricing.year", "welcome.intro", "welcome.promise.1",
        ).map { LibelleDInterface(key = it, value = it) }
        assertEquals(
            mapOf(
                "hero" to listOf("site.cta.title", "welcome.intro"),
                "landing" to listOf("welcome.promise.1"),
                "schools" to emptyList(),
                "pricing" to listOf("site.pricing.year"),
                "nav" to listOf("legal.terms"),
                "demo" to listOf("demo.start"),
                "auth" to listOf("auth.signInTitle"),
            ),
            GroupeDuSite.entries.associate { groupe ->
                groupe.code to groupe.textes(tous).map { it.key }
            },
        )
    }

    // -------------------------------------------------------- site public

    @Test
    fun `le bandeau se choisit par un administrateur, parmi les images publiees`() {
        assertEquals(
            listOf(RoleDEquipe.ADMIN),
            RoleDEquipe.entries.filter { BandeauDuSite.peutChoisir(it) },
        )
        val images = listOf(
            ImageDuSite("1", "a.png", mapOf("fr" to "Une classe"), "published"),
            ImageDuSite("2", "b.png", null, "draft"),
        )
        assertNull(BandeauDuSite.reproche("", images))
        assertNull(BandeauDuSite.reproche("1", images))
        assertEquals("admin.site.error.heroDraft", BandeauDuSite.reproche("2", images))
        assertEquals("error.OL034", BandeauDuSite.reproche("3", images))
        assertEquals("b.png", images[1].nom("fr"))
    }

    // ------------------------------------------------------------------ menu

    @Test
    fun `chaque liste de reference a son entree, et l'avatar se range par categorie`() {
        assertTrue(Referentiel.entries.all { it.entree.estDisponible })
        assertTrue(EntreeDAdministration.SITE.estDisponible)
        assertTrue(EntreeDAdministration.LIBELLES.estDisponible)
        assertFalse(EntreeDAdministration.FORMULES.estDisponible)
        assertEquals(Referentiel.BADGE, EntreeDAdministration.BADGES.referentiel)
        assertEquals("category", Referentiel.AVATAR.liste.ordre)
        assertEquals("sort_order", Referentiel.AVATAR.liste.puis)
        assertEquals(mapOf("slug" to "ville"), Referentiel.THEME.une("ville").filtres)
    }
}
