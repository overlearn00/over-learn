package fr.overlearn.core

import fr.overlearn.core.admin.ApercuDeContenu
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.ContenuDExercice
import fr.overlearn.core.admin.ContenuDeLecon
import fr.overlearn.core.admin.DateDeMiseEnLigne
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeContenu
import fr.overlearn.core.admin.ReferenceDeContenu
import fr.overlearn.core.admin.ReferencesDeContenu
import fr.overlearn.core.admin.RequetesDeContenu
import fr.overlearn.core.admin.RevisionDeContenu
import fr.overlearn.core.admin.SectionDeLecon
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.enfant.ChoixDeReponse
import fr.overlearn.core.enfant.ConfortDeLecture
import java.util.TimeZone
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
 * EXERCICES, TEXTES ET LEÇONS (lot A2) : ce qui part à la base, et ce qui est
 * refusé avant de partir.
 */
class ContenuDEquipeTest {

    private val json = Json { ignoreUnknownKeys = true }
    private val fr = LangueDEdition.FRANCAIS
    private val en = LangueDEdition.ANGLAIS
    private val paris = "Europe/Paris"

    private fun objet(texte: String) = json.decodeFromString<JsonObject>(texte)
    private fun fiche(texte: String) = json.decodeFromString<FicheDeContenu>(texte)

    private fun FormulaireDEquipe.remplir(vararg champs: Pair<String, String>) =
        champs.fold(this) { formulaire, (champ, valeur) -> formulaire.avec(champ, valeur) }

    private fun Redaction.valeurs(): JsonObject {
        assertTrue(this is Redaction.Prete, "refusé : $this")
        return (this as Redaction.Prete).valeurs
    }

    private fun Redaction.reproche(): String? = (this as? Redaction.Refusee)?.cle

    // ------------------------------------------------------------- exercices

    private val exercice = fiche(
        """
        {"id":"e1","type":"reformulation","subject_code":"francais","level_code":"cm1",
         "text_id":null,"status":"draft","schema_version":1,
         "updated_at":"2026-12-01T08:00:00+00:00","publish_at":"2026-12-01T07:00:00+00:00",
         "content":{
           "fr":{"prompt":"Consigne","explanation":"Parce que",
                 "choices":[{"id":"a","label":"Un"},{"id":"b","label":"Deux"},
                            {"id":"c","label":"Trois"}]},
           "en":{"prompt":"Prompt","explanation":"Because",
                 "choices":[{"id":"a","label":"One"},{"id":"b","label":"Two"},
                            {"id":"c","label":"Three"}]}}}
        """,
    )

    private fun formulaireDExercice(
        langue: LangueDEdition = fr,
        typeModifiable: Boolean = false,
        bonneReponse: String? = "c",
    ) = RedactionDeContenu.modifier(
        EntiteDeContenu.EXERCICE, exercice, langue, typeModifiable, bonneReponse, paris,
    )

    private fun rediger(
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition = fr,
        actuel: FicheDeContenu? = exercice,
    ) = RedactionDeContenu.rediger(EntiteDeContenu.EXERCICE, formulaire, langue, actuel, paris)

    @Test
    fun `un trou au milieu se tasse, et la bonne reponse suit sa position`() {
        val libelles = listOf("Un", "", "Trois", "")
        assertEquals("b", ContenuDExercice.bonneReponse(libelles, 2))
        assertEquals("a", ContenuDExercice.bonneReponse(libelles, 0))

        val valeurs = rediger(formulaireDExercice().avec(ChampsDeContenu.choix(1), " ")).valeurs()
        assertEquals(JsonPrimitive("b"), valeurs["correct_choice_id"])
        assertEquals(
            listOf("a" to "Un", "b" to "Trois"),
            ContenuDExercice.lire(valeurs["content"] as JsonObject, fr)?.choix
                ?.map { it.id to it.libelle },
        )
    }

    @Test
    fun `les traductions suivent le tassement du francais`() {
        val valeurs = rediger(formulaireDExercice().avec(ChampsDeContenu.choix(1), "")).valeurs()
        val anglais = ContenuDExercice.lire(valeurs["content"] as JsonObject, en)
        assertEquals(listOf("a" to "One", "b" to "Three"), anglais?.choix?.map { it.id to it.libelle })
        assertEquals("Prompt", anglais?.consigne)
    }

    @Test
    fun `sans tassement, l'autre langue ne bouge pas d'une virgule`() {
        val valeurs = rediger(formulaireDExercice().avec(ChampsDeContenu.CONSIGNE, "Autre")).valeurs()
        assertEquals(exercice.content?.get("en"), (valeurs["content"] as JsonObject)["en"])
    }

    @Test
    fun `une bonne reponse sur une proposition vide est refusee`() {
        assertNull(ContenuDExercice.bonneReponse(listOf("Un", "Deux", "", ""), 2))
        assertNull(ContenuDExercice.bonneReponse(listOf("Un", "Deux"), -1))
        val refus = rediger(formulaireDExercice().avec(ChampsDeContenu.choix(2), ""))
        assertEquals("admin.error.correct", refus.reproche())
        // La base n'a pas rendu la réponse : rien n'est présélectionné.
        val inconnue = formulaireDExercice(bonneReponse = null)
        assertEquals("", inconnue[ChampsDeContenu.BONNE_REPONSE])
        assertEquals("admin.error.correct", rediger(inconnue).reproche())
    }

    @Test
    fun `les autres refus de saisie d'un exercice`() {
        val formulaire = formulaireDExercice(typeModifiable = true)
        assertEquals(
            Redaction.Refusee("admin.error.frRequired", listOf(ChampsDeContenu.EXPLICATION)),
            rediger(formulaire.avec(ChampsDeContenu.EXPLICATION, "  ")),
        )
        assertEquals(
            Redaction.Refusee("admin.error.choices", listOf(ChampsDeContenu.choix(1))),
            rediger(
                formulaire.remplir(ChampsDeContenu.choix(1) to "", ChampsDeContenu.choix(2) to ""),
            ),
        )
        val comprehension = formulaire.avec(ChampsDeContenu.TYPE, "comprehension")
        assertEquals("admin.error.comprehensionNeedsText", rediger(comprehension).reproche())
        val valeurs = rediger(comprehension.avec(ChampsDeContenu.TEXTE_LIE, "t1")).valeurs()
        assertEquals(JsonPrimitive("comprehension"), valeurs["type"])
        assertEquals(JsonPrimitive("t1"), valeurs["text_id"])
    }

    @Test
    fun `le type ne part que s'il se modifie et s'il change`() {
        assertFalse(ChampsDeContenu.TYPE in formulaireDExercice().valeurs)
        assertFalse("type" in rediger(formulaireDExercice(typeModifiable = true)).valeurs())
        assertEquals(JsonNull, rediger(formulaireDExercice()).valeurs()["text_id"])
    }

    @Test
    fun `traduire ne touche ni au rangement, ni a la reponse, ni a la date`() {
        val formulaire = formulaireDExercice(langue = en)
        val valeurs = rediger(formulaire.avec(ChampsDeContenu.choix(0), "Uno"), en).valeurs()
        assertEquals(setOf("content"), valeurs.keys)
        val contenu = valeurs["content"] as JsonObject
        assertEquals(exercice.content?.get("fr"), contenu["fr"])
        assertEquals("Uno", ContenuDExercice.lire(contenu, en)?.choix?.first()?.libelle)
        // Trois propositions en français : la quatrième ne s'offre pas.
        assertFalse(ChampsDeContenu.choix(3) in formulaire.valeurs)
    }

    @Test
    fun `une traduction videe disparait du contenu`() {
        val vide = formulaireDExercice(langue = en).let { formulaire ->
            formulaire.valeurs.keys.fold(formulaire) { suite, champ -> suite.avec(champ, "") }
        }
        assertEquals(setOf("fr"), (rediger(vide, en).valeurs()["content"] as JsonObject).keys)
    }

    @Test
    fun `un exercice a six propositions les montre et les garde toutes`() {
        val choix = ContenuDExercice.IDENTIFIANTS.joinToString(",") {
            """{"id":"$it","label":"Choix $it"}"""
        }
        val six = exercice.copy(
            content = objet(
                """{"fr":{"prompt":"Consigne","explanation":"Parce que","choices":[$choix]}}""",
            ),
        )
        fun formulaire(langue: LangueDEdition) = RedactionDeContenu.modifier(
            EntiteDeContenu.EXERCICE, six, langue, false, "f", paris,
        )
        assertEquals("Choix f", formulaire(fr)[ChampsDeContenu.choix(5)])
        assertTrue(ChampsDeContenu.choix(5) in formulaire(en).valeurs)

        val valeurs = rediger(formulaire(fr), actuel = six).valeurs()
        assertEquals(six.content, valeurs["content"])
        assertEquals(JsonPrimitive("f"), valeurs["correct_choice_id"])

        // Quatre au moins, six au plus.
        assertEquals(
            listOf(4, 4, 5, 6, 6),
            listOf(0, 3, 5, 6, 9).map { ContenuDExercice.emplacements(it) },
        )
    }

    @Test
    fun `un exercice neuf nait complet, rattache et sans date`() {
        val references = ReferencesDeContenu(
            matieres = listOf(ReferenceDeContenu(code = "francais")),
            niveaux = listOf(
                ReferenceDeContenu(code = "cp", estOuvert = false),
                ReferenceDeContenu(code = "ce1"),
            ),
        )
        val formulaire = RedactionDeContenu.nouveau(EntiteDeContenu.EXERCICE, references).remplir(
            ChampsDeContenu.CONSIGNE to " Consigne ",
            ChampsDeContenu.EXPLICATION to "Parce que",
            ChampsDeContenu.choix(0) to "Un",
            ChampsDeContenu.choix(3) to "Quatre",
        )
        val valeurs = rediger(formulaire, actuel = null).valeurs()
        assertEquals(
            setOf(
                "subject_code", "level_code", "type", "text_id", "content", "correct_choice_id",
            ),
            valeurs.keys,
        )
        assertEquals(JsonPrimitive("ce1"), valeurs["level_code"])
        assertEquals(JsonPrimitive("a"), valeurs["correct_choice_id"])
        assertEquals("Consigne", ContenuDExercice.lire(valeurs["content"] as JsonObject, fr)?.consigne)
        assertTrue(ChampsDeContenu.choix(3) in formulaire.valeurs)
        assertFalse(ChampsDeContenu.choix(4) in formulaire.valeurs)
    }

    // --------------------------------------------------------------- leçons

    private val complete = SectionDeLecon("Titre", "Corps", "notion")

    @Test
    fun `l'ecriture ne garde que des sections completes`() {
        val contenu = ContenuDeLecon.ecrire(
            objet("""{"en":{"summary":"S","sections":[{"heading":"H","body":"B"}]}}"""),
            fr,
            " Résumé ",
            listOf(complete, SectionDeLecon(), SectionDeLecon("Seul", " "), complete.copy(genre = null)),
        )
        val lue = ContenuDeLecon.lire(contenu, fr)
        assertEquals("Résumé", lue?.resume)
        assertEquals(listOf(complete, complete.copy(genre = null)), lue?.sections)
        assertEquals("S", ContenuDeLecon.lire(contenu, en)?.resume)
    }

    @Test
    fun `vingt sections au plus, et deux emplacements d'avance`() {
        val contenu = ContenuDeLecon.ecrire(null, fr, "R", List(25) { complete })
        assertEquals(20, ContenuDeLecon.lire(contenu, fr)?.sections?.size)
        assertEquals(6, ContenuDeLecon.emplacements(emptyList()))
        assertEquals(6, ContenuDeLecon.emplacements(List(4) { complete }))
        assertEquals(7, ContenuDeLecon.emplacements(List(5) { complete }))
        assertEquals(20, ContenuDeLecon.emplacements(List(20) { complete }))
        // Un trou ne cache pas la section d'après.
        assertEquals(
            9,
            ContenuDeLecon.emplacements(List(6) { SectionDeLecon() } + SectionDeLecon("Entamée")),
        )
    }

    @Test
    fun `une langue sans resume ou sans section est retiree`() {
        val deux = ContenuDeLecon.ecrire(
            ContenuDeLecon.ecrire(null, fr, "R", listOf(complete)), en, "S", listOf(complete),
        )
        assertEquals(setOf("fr", "en"), deux.keys)
        assertEquals(setOf("fr"), ContenuDeLecon.ecrire(deux, en, "", listOf(complete)).keys)
        assertEquals(setOf("fr"), ContenuDeLecon.ecrire(deux, en, "S", emptyList()).keys)
    }

    @Test
    fun `le francais d'une lecon est exige, titre, resume et une section`() {
        val neuve = RedactionDeContenu.nouveau(EntiteDeContenu.LECON, ReferencesDeContenu())
            .avec(ChampsDeContenu.SLUG, "ma-lecon")
        fun rediger(formulaire: FormulaireDEquipe) =
            RedactionDeContenu.rediger(EntiteDeContenu.LECON, formulaire, fr, null, paris)

        assertEquals(
            Redaction.Refusee(
                "admin.error.frRequired",
                listOf(
                    ChampsDeContenu.TITRE,
                    ChampsDeContenu.RESUME,
                    ChampsDeContenu.titreDeSection(1),
                    ChampsDeContenu.corpsDeSection(1),
                ),
            ),
            rediger(neuve),
        )
        val valeurs = rediger(
            neuve.remplir(
                ChampsDeContenu.TITRE to "Titre",
                ChampsDeContenu.RESUME to "Résumé",
                ChampsDeContenu.titreDeSection(3) to "Section",
                ChampsDeContenu.corpsDeSection(3) to "Corps",
                ChampsDeContenu.genreDeSection(3) to "astuce",
            ),
        ).valeurs()
        assertEquals(setOf("slug", "title", "content"), valeurs.keys)
        assertEquals(
            listOf(SectionDeLecon("Section", "Corps", "astuce")),
            ContenuDeLecon.lire(valeurs["content"] as JsonObject, fr)?.sections,
        )
    }

    @Test
    fun `une section a moitie remplie est refusee dans toutes les langues`() {
        val lecon = fiche(
            """
            {"id":"l1","slug":"une-lecon","subject_code":"francais","level_code":"cm1",
             "status":"draft","title":{"fr":"Titre"},
             "content":{"fr":{"summary":"R","sections":[{"heading":"H","body":"B"}]}}}
            """,
        )
        for (langue in listOf(fr, en)) {
            val formulaire = RedactionDeContenu
                .modifier(EntiteDeContenu.LECON, lecon, langue, false, null, paris)
                .remplir(
                    ChampsDeContenu.titreDeSection(2) to "Un titre seul",
                    ChampsDeContenu.corpsDeSection(4) to "Un contenu seul",
                    // Une nature sans rien d'écrit n'est pas une section.
                    ChampsDeContenu.genreDeSection(5) to "astuce",
                )
            assertEquals(
                Redaction.Refusee(
                    "common.required",
                    listOf(ChampsDeContenu.corpsDeSection(2), ChampsDeContenu.titreDeSection(4)),
                ),
                RedactionDeContenu.rediger(EntiteDeContenu.LECON, formulaire, langue, lecon, paris),
            )
        }
    }

    // --------------------------------------------------------------- textes

    private val texte = fiche(
        """
        {"id":"t1","slug":"le-marche","subject_code":"francais","level_code":"cm1",
         "theme_slug":"ville","status":"published","media_id":"m1",
         "title":{"fr":"Le marché","en":"The market"},"body":{"fr":"Corps","en":"Body"},
         "updated_at":"2026-12-01T08:00:00+00:00","publish_at":null}
        """,
    )

    private fun redigerLeTexte(
        fiche: FicheDeContenu,
        langue: LangueDEdition,
        vararg champs: Pair<String, String>,
    ) = RedactionDeContenu.rediger(
        EntiteDeContenu.TEXTE,
        RedactionDeContenu.modifier(EntiteDeContenu.TEXTE, fiche, langue, false, null, paris)
            .remplir(*champs),
        langue,
        fiche,
        paris,
    )

    @Test
    fun `la forme du slug`() {
        for (bon in listOf("texte", "le-marche-2", "2-textes")) {
            assertTrue(RedactionDeContenu.slugValide(bon), bon)
        }
        for (mauvais in listOf("", "Le-marche", "marché", "le marche", "-a", "a-", "a--b")) {
            assertFalse(RedactionDeContenu.slugValide(mauvais), mauvais)
        }
    }

    @Test
    fun `le slug ne se corrige qu'en brouillon`() {
        assertFalse("slug" in redigerLeTexte(texte, fr).valeurs())
        val brouillon = texte.copy(status = "draft")
        assertEquals(
            JsonPrimitive("autre"),
            redigerLeTexte(brouillon, fr, ChampsDeContenu.SLUG to " autre ").valeurs()["slug"],
        )
        assertEquals(
            "admin.error.slug",
            redigerLeTexte(brouillon, fr, ChampsDeContenu.SLUG to "Autre !").reproche(),
        )
        // Publié pendant l'édition : la ligne relue l'emporte sur l'écran.
        val ouvertEnBrouillon = RedactionDeContenu
            .modifier(EntiteDeContenu.TEXTE, brouillon, fr, false, null, paris)
            .avec(ChampsDeContenu.SLUG, "autre")
        val ecrit = RedactionDeContenu
            .rediger(EntiteDeContenu.TEXTE, ouvertEnBrouillon, fr, texte, paris).valeurs()
        assertFalse("slug" in ecrit)
    }

    @Test
    fun `vider une traduction la retire, vider le francais est refuse`() {
        val champs = arrayOf(ChampsDeContenu.TITRE to " ", ChampsDeContenu.CORPS to "")
        val valeurs = redigerLeTexte(texte, en, *champs).valeurs()
        assertEquals(objet("""{"fr":"Le marché"}"""), valeurs["title"])
        assertEquals(objet("""{"fr":"Corps"}"""), valeurs["body"])
        // Ni image, ni thème, ni date : ils ne sont pas dans une traduction.
        assertEquals(setOf("title", "body"), valeurs.keys)
        assertEquals("admin.error.frRequired", redigerLeTexte(texte, fr, *champs).reproche())
    }

    @Test
    fun `aucune image s'ecrit null, et l'autre langue reste`() {
        val valeurs = redigerLeTexte(texte, fr, ChampsDeContenu.IMAGE to "").valeurs()
        assertEquals(JsonNull, valeurs["media_id"])
        assertEquals(objet("""{"fr":"Le marché","en":"The market"}"""), valeurs["title"])
    }

    // -------------------------------------------------- date de mise en ligne

    @Test
    fun `la date suit le fuseau du compte, ete comme hiver`() {
        val champ = DateDeMiseEnLigne.Companion::versLeChamp
        assertEquals("2026-12-01T08:00", champ("2026-12-01T07:00:00+00:00", paris))
        assertEquals("2026-07-01T09:00", champ("2026-07-01T07:00:00+00:00", paris))
        assertEquals("2026-12-01T00:00", champ("2026-11-30T23:00:00+00:00", paris))
        assertEquals("2026-12-01T03:00", champ("2026-12-01T07:00:00Z", "America/Martinique"))
        assertEquals("", champ(null, paris))
        assertEquals("", champ("pas une date", paris))
    }

    @Test
    fun `le fuseau du telephone ne compte pas`() {
        val avant = TimeZone.getDefault()
        try {
            TimeZone.setDefault(TimeZone.getTimeZone("Asia/Tokyo"))
            assertEquals(
                "2026-12-01T08:00",
                DateDeMiseEnLigne.versLeChamp("2026-12-01T07:00:00+00:00", paris),
            )
            assertEquals(
                DateDeMiseEnLigne.Le("2026-12-01 08:00:00 Europe/Paris"),
                DateDeMiseEnLigne.lire("2026-12-01T08:00", paris),
            )
            val minuit = DateDeMiseEnLigne.versLeCalendrier("2026-12-01T00:00")
            assertEquals("2026-12-01T00:00", DateDeMiseEnLigne.depuisLeCalendrier(minuit!!, 0, 0))
        } finally {
            TimeZone.setDefault(avant)
        }
    }

    @Test
    fun `vide, invalide et absente sont trois choses`() {
        assertEquals(DateDeMiseEnLigne.Vide, DateDeMiseEnLigne.lire("  ", paris))
        assertEquals(DateDeMiseEnLigne.Absente, DateDeMiseEnLigne.lire(null, paris))
        for (faux in listOf("demain", "2026-12-01", "2026-13-01T08:00", "2026-12-01T08:00:30")) {
            assertEquals(DateDeMiseEnLigne.Invalide, DateDeMiseEnLigne.lire(faux, paris), faux)
        }

        val formulaire = formulaireDExercice()
        assertEquals("2026-12-01T08:00", formulaire[ChampsDeContenu.PUBLIER_LE])
        assertEquals(
            JsonPrimitive("2026-12-01 08:00:00 Europe/Paris"),
            rediger(formulaire).valeurs()["publish_at"],
        )
        assertEquals(
            JsonNull,
            rediger(formulaire.avec(ChampsDeContenu.PUBLIER_LE, "")).valeurs()["publish_at"],
        )
        val refus = formulaire.avec(ChampsDeContenu.PUBLIER_LE, "demain")
        assertEquals("admin.error.publishAt", rediger(refus).reproche())
    }

    // ------------------------------------------------------ listes, historique

    @Test
    fun `les colonnes sont nommees, et la bonne reponse n'y est jamais`() {
        for (entite in EntiteDeContenu.COMPTEES) {
            val requete = RequetesDeContenu.liste(entite, FiltresDeContenu(StatutDeContenu.PUBLIE))
            assertEquals(200, requete.plafond)
            assertEquals("updated_at", requete.ordre)
            assertEquals(mapOf("status" to "published"), requete.filtres)
            assertFalse(requete.colonnes.any { it == "*" || it == "correct_choice_id" })
            assertEquals(mapOf("id" to "x"), RequetesDeContenu.fiche(entite, "x").filtres)
        }
        val entrees = setOf(
            EntreeDAdministration.EXERCICES,
            EntreeDAdministration.TEXTES,
            EntreeDAdministration.LECONS,
        )
        assertTrue(EntreeDAdministration.DISPONIBLES.containsAll(entrees))
    }

    @Test
    fun `le titre d'une liste, et ses replis`() {
        assertEquals("Consigne", exercice.titre("en"))
        assertEquals("e1", exercice.copy(content = null).titre("fr"))
        assertEquals("The market", texte.titre("en"))
        assertEquals("le-marche", texte.copy(title = null).titre("fr"))
        assertFalse(texte.estVide(en))
        assertTrue(texte.copy(title = mapOf("fr" to "T"), body = mapOf("fr" to "C")).estVide(en))
        assertTrue(exercice.copy(content = objet("""{"fr":{}}""")).estVide(en))
    }

    @Test
    fun `une version se reconnait a son titre et a son debut`() {
        fun apercu(ligne: String) = RevisionDeContenu("r", 3, snapshot = objet(ligne)).apercu("fr")
        assertEquals("Titre — Corps", apercu("""{"title":{"fr":"Titre"},"body":{"fr":"Corps"}}"""))
        assertEquals("Question", apercu("""{"content":{"fr":{"prompt":"Question","choices":[]}}}"""))
        assertEquals(
            "Leçon — Résumé",
            apercu("""{"title":{"fr":"Leçon"},"content":{"fr":{"summary":"Résumé","sections":[]}}}"""),
        )
        val longue = apercu("""{"slug":"s","body":{"fr":"${"x".repeat(300)}"}}""")
        assertEquals(160, longue.length)
        assertTrue(longue.endsWith("…"))
        assertEquals("", RevisionDeContenu("r", 1).apercu("fr"))
    }

    // --------------------------------------------------------------- aperçu

    @Test
    fun `l'apercu montre ce qui est tape, sans les trous`() {
        val formulaire = formulaireDExercice().avec(ChampsDeContenu.choix(1), "")
        val question = ApercuDeContenu.question(formulaire, fr, "reformulation")
        assertEquals(
            listOf(ChoixDeReponse("a", "Un"), ChoixDeReponse("c", "Trois")),
            question.choix,
        )
        assertTrue(ApercuDeContenu.estPossible(EntiteDeContenu.EXERCICE, formulaire))

        val lecon = RedactionDeContenu.nouveau(EntiteDeContenu.LECON, ReferencesDeContenu())
        assertFalse(ApercuDeContenu.estPossible(EntiteDeContenu.LECON, lecon))
        val pages = ApercuDeContenu.pagesDeLaLecon(
            lecon.remplir(
                ChampsDeContenu.titreDeSection(2) to "Titre",
                ChampsDeContenu.corpsDeSection(2) to "Corps",
                ChampsDeContenu.genreDeSection(2) to "exemple",
            ),
            fr,
        )
        assertEquals(listOf("lesson.kind.exemple"), pages.map { it.cleDuGenre })
    }

    @Test
    fun `l'apercu d'une traduction connait la bonne reponse, sans champ pour la changer`() {
        val francais = formulaireDExercice()
        assertEquals("c", ApercuDeContenu.bonneReponse(francais, exercice, "a"))
        assertEquals("a", ApercuDeContenu.bonneReponse(formulaireDExercice(en), exercice, "a"))
        assertNull(ApercuDeContenu.bonneReponse(formulaireDExercice(en), exercice, null))
    }

    @Test
    fun `le confort de l'apercu reste dans les bornes de la base`() {
        val serre = (1..20).fold(ConfortDeLecture.DEFAUT) { confort, _ ->
            ApercuDeContenu.borner(confort.avecInterligne(-1.0).avecLettres(1.0).avecVitesse(1.0))
        }
        assertEquals(ConfortDeLecture(interligne = 1.4, lettres = 0.12, vitesse = 1.4), serre)
    }

    // ----------------------------------------------------------- brouillons

    @Test
    fun `reprendre une saisie ne remet que les champs changes`() {
        val saisie = FormulaireDEquipe(mapOf("heading" to "Ancien", "body" to "Ancien"))
            .avec("heading", "Le mien").avec("slug", "parti")
        val relu = FormulaireDEquipe(mapOf("heading" to "Ancien", "body" to "Du collègue"))
        val repris = relu.reprendre(saisie)
        assertEquals(mapOf("heading" to "Le mien", "body" to "Du collègue"), repris.valeurs)
        assertTrue(repris.estModifie)
        assertFalse(relu.reprendre(FormulaireDEquipe(relu.valeurs)).estModifie)
        assertEquals(relu.valeurs, repris.annuler().valeurs)
        assertFalse(repris.annuler().estModifie)
    }

    @Test
    fun `une traduction en cours suit le tassement du francais`() {
        val francais = formulaireDExercice().avec(ChampsDeContenu.choix(1), "")
        val saisie = formulaireDExercice(en).avec(ChampsDeContenu.choix(2), "Third")
            .deplacer(RedactionDeContenu.tassement(francais))
        assertEquals("One", saisie[ChampsDeContenu.choix(0)])
        assertEquals("Third", saisie[ChampsDeContenu.choix(1)])
        assertFalse(ChampsDeContenu.choix(2) in saisie.valeurs)
        assertTrue(saisie.estModifie)
        assertEquals("Prompt", saisie[ChampsDeContenu.CONSIGNE])
    }
}
