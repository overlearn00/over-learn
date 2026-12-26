package fr.overlearn.core

import fr.overlearn.core.admin.Cellule
import fr.overlearn.core.admin.Classeur
import fr.overlearn.core.admin.DemandeDImport
import fr.overlearn.core.admin.EtatDImport
import fr.overlearn.core.admin.Export
import fr.overlearn.core.admin.FichierCsv
import fr.overlearn.core.admin.FormatDExport
import fr.overlearn.core.admin.GenreDeFichier
import fr.overlearn.core.admin.LigneAExporter
import fr.overlearn.core.admin.ModeleDImport
import fr.overlearn.core.admin.RapportDImport
import fr.overlearn.core.admin.ResultatDImport
import fr.overlearn.core.admin.toutesLesLignes
import java.io.ByteArrayInputStream
import java.util.zip.ZipInputStream
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertArrayEquals
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** LIRE, VÉRIFIER, IMPORTER, EXPORTER (lot A4) : tout ce qui se décide sans appareil. */
class ImportEtExportTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun lignes(vararg json: String): List<LigneAExporter> =
        json.map { this.json.decodeFromString<LigneAExporter>(it) }

    private fun valeurs(ligne: List<Cellule>): List<String> = ligne.map {
        when (it) {
            is Cellule.Texte -> it.valeur
            is Cellule.Nombre -> it.valeur.toString()
        }
    }

    // ------------------------------------------------------------ lire un CSV

    @Test
    fun `le separateur est celui qui domine la premiere ligne`() {
        val attendu = listOf(listOf("a", "b", "c"), listOf("1", "2", "3"))
        assertEquals(attendu, FichierCsv.lire("a;b;c\n1;2;3"))
        assertEquals(attendu, FichierCsv.lire("a,b,c\n1,2,3"))
        assertEquals(attendu, FichierCsv.lire("a\tb\tc\n1\t2\t3"))
        // À égalité, le point-virgule des tableurs français.
        assertEquals(listOf(listOf("a,b", "c")), FichierCsv.lire("a,b;c"))
    }

    @Test
    fun `la marque et les retours de Windows ne font pas partie du contenu`() {
        assertEquals(
            listOf(listOf("slug", "titre"), listOf("un", "deux")),
            FichierCsv.lire("\uFEFFslug;titre\r\nun;deux\r\n"),
        )
    }

    @Test
    fun `une cellule entre guillemets garde separateurs, retours et guillemets`() {
        assertEquals(
            listOf(listOf("corps", "fin"), listOf("un ; deux\r\n\"trois\"", "x")),
            FichierCsv.lire("corps;fin\n\"un ; deux\r\n\"\"trois\"\"\";x"),
        )
    }

    @Test
    fun `les lignes vides disparaissent, les cellules vides restent`() {
        assertEquals(
            listOf(listOf("a", "b"), listOf("", "2")),
            FichierCsv.lire("a;b\n\n;2\n ; \n"),
        )
        assertEquals(emptyList<List<String>>(), FichierCsv.lire(" \r\n\uFEFF "))
    }

    @Test
    fun `l'apostrophe d'une formule part, celle d'un mot reste`() {
        assertEquals(
            listOf(listOf("=1+1", "'hier", "-3", "'")),
            FichierCsv.lire("'=1+1;'hier;'-3;'"),
        )
    }

    @Test
    fun `les en-tetes deviennent des cles, une cellule absente est vide`() {
        assertEquals(
            listOf(mapOf("subject_code" to "maths", "level_code" to "ce2", "slug" to "")),
            FichierCsv.enObjets(
                listOf(
                    listOf(" Subject  Code ", "level-code", "", "SLUG"),
                    listOf("maths", "ce2", "sans nom"),
                ),
            ),
        )
        assertEquals(emptyList<Map<String, String>>(), FichierCsv.enObjets(emptyList()))
    }

    @Test
    fun `un fichier qui n'est pas en UTF-8 est refuse, jamais devine`() {
        assertEquals("élève", FichierCsv.decoder("\uFEFFélève".toByteArray()))
        assertNull(FichierCsv.decoder("élève".toByteArray(Charsets.ISO_8859_1)))
    }

    // ------------------------------------------------------------ écrire un CSV

    @Test
    fun `un CSV ecrit se relit a l'identique, formules comprises`() {
        val lignes = listOf(
            listOf("slug", "titre"),
            listOf("un", "=HYPERLINK(\"http://x.test\";\"Cliquez\")"),
            listOf("deux", "ligne 1\nligne 2 ; suite"),
            listOf("+33", "@nom"),
        )
        val ecrit = FichierCsv.ecrire(lignes)
        assertTrue(ecrit.startsWith("\uFEFFslug;titre\r\n"))
        assertTrue(ecrit.endsWith("\r\n"))
        assertTrue("\"'=HYPERLINK(\"\"http" in ecrit)
        assertEquals(lignes, FichierCsv.lire(ecrit))
    }

    // --------------------------------------------------------------- modèles

    private val colonnes = mapOf(
        GenreDeFichier.TEXTE to listOf(
            "slug", "subject_code", "level_code", "theme_slug", "title_fr", "body_fr",
        ),
        GenreDeFichier.EXERCICE to listOf(
            "code", "type", "subject_code", "level_code", "text_slug", "prompt_fr",
            "choice_1", "choice_2", "choice_3", "choice_4", "correct", "explanation_fr",
        ),
        GenreDeFichier.LECON to listOf(
            "slug", "subject_code", "level_code", "title_fr", "summary_fr",
            "section_heading_fr", "section_body_fr", "section_kind",
        ),
    )

    @Test
    fun `chaque modele a ses colonnes, et un exemple qui les remplit`() {
        for ((genre, attendues) in colonnes) {
            val lues = FichierCsv.lire(ModeleDImport.ecrire(genre, attendues))
            assertEquals(attendues, lues.first(), genre.code)
            assertTrue(lues.drop(1).all { it.size == attendues.size }, genre.code)
        }
        fun exemples(genre: GenreDeFichier) =
            FichierCsv.enObjets(FichierCsv.lire(ModeleDImport.ecrire(genre, colonnes.getValue(genre))))
        val exercice = exemples(GenreDeFichier.EXERCICE).single()
        assertEquals("", exercice["code"])
        assertEquals("1", exercice["correct"])
        // Une ligne par section, et la même leçon.
        val lecon = exemples(GenreDeFichier.LECON)
        assertEquals(listOf("notion", "exemple"), lecon.map { it["section_kind"] })
        assertEquals(1, lecon.map { it["slug"] }.toSet().size)
    }

    // --------------------------------------------------------------- classeur

    /** Rouvre l'archive avec le lecteur du JDK, qui vérifie les sommes de contrôle. */
    private fun ouvrir(classeur: ByteArray): Map<String, String> = buildMap {
        ZipInputStream(ByteArrayInputStream(classeur)).use { zip ->
            generateSequence { zip.nextEntry }.forEach { put(it.name, String(zip.readBytes())) }
        }
    }

    private val feuille = "xl/worksheets/sheet1.xml"
    private val chaines = "xl/sharedStrings.xml"

    /** Le contenu d'une cellule, par sa référence : le texte passe par sa table. */
    private fun cellule(parties: Map<String, String>, reference: String): String {
        val (attributs, valeur) = Regex("<c r=\"$reference\"([^>]*)><v>([^<]*)</v></c>")
            .find(parties.getValue(feuille))!!.destructured
        if ("t=\"s\"" !in attributs) return valeur
        return Regex("<si><t xml:space=\"preserve\">([^<]*)</t></si>")
            .findAll(parties.getValue(chaines)).elementAt(valeur.toInt()).groupValues[1]
    }

    @Test
    fun `un classeur porte ses sept parties et ses cellules`() {
        val parties = ouvrir(
            Classeur.ecrire(
                "Textes",
                listOf(
                    listOf(Cellule.Texte("Identifiant"), Cellule.Texte("Bonne réponse")),
                    listOf(Cellule.Texte("été & <hiver>"), Cellule.Nombre(3)),
                    listOf(Cellule.Texte("=1+1"), Cellule.Texte("a\u0007b")),
                ),
            ),
        )
        assertEquals(
            listOf(
                "[Content_Types].xml", "_rels/.rels", "xl/workbook.xml",
                "xl/_rels/workbook.xml.rels", "xl/styles.xml", chaines, feuille,
            ),
            parties.keys.toList(),
        )
        assertEquals("Identifiant", cellule(parties, "A1"))
        assertEquals("été &amp; &lt;hiver&gt;", cellule(parties, "A2"))
        assertEquals("3", cellule(parties, "B2"))
        // Un nombre est un nombre, une formule reste un texte.
        assertTrue("<c r=\"B2\"><v>3</v></c>" in parties.getValue(feuille))
        assertEquals("=1+1", cellule(parties, "A3"))
        assertFalse("<f>" in parties.getValue(feuille))
        // XML interdit le caractère de contrôle : Excel refuserait le fichier.
        assertEquals("ab", cellule(parties, "B3"))
        assertTrue("<autoFilter ref=\"A1:B3\"/>" in parties.getValue(feuille))
    }

    @Test
    fun `une chaine repetee ne s'ecrit qu'une fois, et deux exports sont identiques`() {
        val lignes = List(3) { listOf(Cellule.Texte("maths")) }
        val classeur = Classeur.ecrire("Leçons", lignes)
        assertTrue("count=\"3\" uniqueCount=\"1\"" in ouvrir(classeur).getValue(chaines))
        assertArrayEquals(classeur, Classeur.ecrire("Leçons", lignes))
    }

    @Test
    fun `les colonnes et l'onglet se nomment comme le tableur l'attend`() {
        assertEquals(
            listOf("A", "Z", "AA", "AZ", "BA"),
            listOf(0, 25, 26, 51, 52).map(Classeur::nomDeColonne),
        )
        assertEquals("Textes Leçons", Classeur.nomDOnglet("Textes/Leçons"))
        assertEquals(31, Classeur.nomDOnglet("a".repeat(80)).length)
        assertEquals("Export", Classeur.nomDOnglet(" [] "))
    }

    // ----------------------------------------------------------------- export

    private fun exercice(id: String, propositions: Int): String {
        val choix = List(propositions) { """{"id":"${'a' + it}","label":"choix $it"}""" }
        return """{"id":"$id","code":"ex-$id","type":"comprehension","subject_code":"maths",
            "level_code":"ce2","texts":{"slug":"un-texte"},"content":{"fr":{"prompt":"Consigne",
            "explanation":"Parce que","choices":$choix}}}"""
    }

    @Test
    fun `un exercice sort avec le rang de sa bonne reponse`() {
        val export = Export.lignes(
            GenreDeFichier.EXERCICE,
            lignes(exercice("1", 3), exercice("2", 4)),
            mapOf("1" to 2),
        )
        assertEquals(0, export.laisses)
        assertEquals(
            listOf(
                "ex-1", "comprehension", "maths", "ce2", "un-texte", "Consigne",
                "choix 0", "choix 1", "choix 2", "", "2", "Parce que",
            ),
            valeurs(export.lignes[0]),
        )
        assertEquals(Cellule.Nombre(2), export.lignes[0][10])
        // Une réponse inconnue reste vide : ce n'est pas un zéro.
        assertEquals(Cellule.Texte(""), export.lignes[1][10])
    }

    @Test
    fun `au-dela de quatre propositions, l'exercice est compte et jamais coupe`() {
        val export = Export.lignes(
            GenreDeFichier.EXERCICE,
            lignes(exercice("1", 4), exercice("2", 5), exercice("3", 6)),
            mapOf("1" to 1, "2" to 5, "3" to 1),
        )
        assertEquals(2, export.laisses)
        assertEquals(listOf("ex-1"), export.lignes.map { valeurs(it).first() })
    }

    @Test
    fun `une lecon donne une ligne par section, et une ligne si elle n'en a pas`() {
        val export = Export.lignes(
            GenreDeFichier.LECON,
            lignes(
                """{"slug":"l","subject_code":"maths","level_code":"ce2","title":{"fr":"T"},
                "content":{"fr":{"summary":"R","sections":[
                {"heading":"H1","body":"C1","kind":"notion"},{"heading":"H2","body":"C2"}]}}}""",
                """{"slug":"vide","subject_code":"maths","level_code":"ce2","title":{"en":"T"},
                "content":{}}""",
            ),
        )
        assertEquals(
            listOf(
                listOf("l", "maths", "ce2", "T", "R", "H1", "C1", "notion"),
                listOf("l", "maths", "ce2", "T", "R", "H2", "C2", ""),
                listOf("vide", "maths", "ce2", "", "", "", "", ""),
            ),
            export.lignes.map(::valeurs),
        )
    }

    @Test
    fun `le CSV garde les noms techniques, le classeur porte ceux de l'ecran`() {
        val colonnes = listOf("slug", "choice_3", "correct")
        val lignes = listOf(listOf(Cellule.Texte("=x"), Cellule.Texte("c"), Cellule.Nombre(1)))
        assertEquals(
            "\uFEFFslug;choice_3;correct\r\n'=x;c;1\r\n",
            Export.csv(colonnes, lignes),
        )
        val parties = ouvrir(
            Export.classeur(GenreDeFichier.EXERCICE, colonnes, lignes) { cle, variables ->
                when (cle) {
                    "admin.export.column.slug" -> "Identifiant"
                    "admin.export.column.choice" -> "Proposition ${variables["n"]}"
                    "admin.exercises.title" -> "Exercices"
                    // Un libellé absent : le nom de la colonne, jamais la clé.
                    else -> ""
                }
            },
        )
        assertEquals(
            listOf("Identifiant", "Proposition 3", "correct"),
            listOf("A1", "B1", "C1").map { cellule(parties, it) },
        )
        assertTrue("name=\"Exercices\"" in parties.getValue("xl/workbook.xml"))
    }

    @Test
    fun `une table se lit jusqu'a une page vide, dans un ordre qui departage`() {
        for (genre in GenreDeFichier.entries) {
            val departs = mutableListOf<Int>()
            val lues = toutesLesLignes(genre.lecture) { requete ->
                departs += requete.depart
                // Le serveur coupe à 300 sans le dire : une page courte ne finit rien.
                List((1200 - requete.depart).coerceIn(0, 300)) { requete.depart + it }
            }
            assertEquals(List(1200) { it }, lues)
            assertEquals(listOf(0, 300, 600, 900, 1200), departs)
            assertTrue(genre.lecture.croissant)
        }
        assertEquals("id", GenreDeFichier.EXERCICE.lecture.puis)
    }

    @Test
    fun `une page en erreur fait echouer l'export entier`() {
        val erreur = runCatching {
            toutesLesLignes(GenreDeFichier.TEXTE.lecture) { requete ->
                check(requete.depart == 0) { "deuxième page refusée" }
                listOf(1)
            }
        }.exceptionOrNull()
        assertEquals("deuxième page refusée", erreur?.message)
    }

    @Test
    fun `les fichiers portent les memes noms que ceux du site`() {
        assertEquals(
            "overlearn-export-lesson.xlsx",
            FormatDExport.CLASSEUR.nom(GenreDeFichier.LECON),
        )
        assertEquals("overlearn-export-text.csv", FormatDExport.CSV.nom(GenreDeFichier.TEXTE))
        assertEquals("overlearn-modele-exercise.csv", GenreDeFichier.EXERCICE.nomDuModele)
    }

    // ------------------------------------------------------- l'état d'un import

    private val fichier = "slug;title_fr\nun;Titre\ndeux;Autre".toByteArray()
    private val rapport = RapportDImport(total = 2, valid = 1, rejected = 1)

    /** Un fichier choisi, lu, vérifié. */
    private fun verifie(depart: EtatDImport = EtatDImport(GenreDeFichier.TEXTE)): EtatDImport {
        val lu = depart.choisir().lire(fichier)
        return lu.verifier(lu.aVerifier!!, rapport)
    }

    @Test
    fun `mettre a jour est decoche, et les deux appels emportent la meme demande`() {
        val lu = EtatDImport(GenreDeFichier.TEXTE).choisir().lire(fichier)
        val verification = lu.aVerifier!!
        assertFalse(verification.mettreAJour)
        assertEquals(listOf("un", "deux"), verification.lignes.map { it["slug"] })

        val (_, import) = lu.verifier(verification, rapport).confirmer()!!
        assertEquals(verification, import)
        assertEquals(
            """{"p_kind":"text","p_rows":[{"slug":"un"}],"p_update_existing":true}""",
            DemandeDImport(GenreDeFichier.TEXTE, listOf(mapOf("slug" to "un")), true)
                .parametres.toString(),
        )
    }

    @Test
    fun `changer la case jette le rapport et reverifie le fichier garde`() {
        val change = verifie().changerLOption(true)
        assertNull(change.rapport)
        assertFalse(change.peutConfirmer)
        assertNull(change.confirmer())
        val nouvelle = change.aVerifier!!
        assertTrue(nouvelle.mettreAJour)
        assertEquals(2, nouvelle.lignes.size)
        // Sans fichier, il n'y a rien à vérifier.
        val seule = EtatDImport(GenreDeFichier.TEXTE).changerLOption(true)
        assertNull(seule.aVerifier)
        assertFalse(seule.enCours)
    }

    @Test
    fun `la case ne bouge pas pendant un appel`() {
        val (enCours, _) = verifie().confirmer()!!
        assertEquals(enCours, enCours.changerLOption(true))
    }

    @Test
    fun `un double appui n'importe qu'une fois`() {
        val (enCours, _) = verifie().confirmer()!!
        assertNull(enCours.confirmer())
        val fini = enCours.reussir(ResultatDImport(imported = 1, created = 1))
        assertNull(fini.confirmer())
        assertNull(fini.rapport)
        assertNull(fini.aVerifier)
    }

    @Test
    fun `aucune ligne prete, aucun bouton`() {
        val lu = EtatDImport(GenreDeFichier.TEXTE).choisir().lire(fichier)
        val refuse = lu.verifier(lu.aVerifier!!, RapportDImport(total = 2, valid = 0, rejected = 2))
        assertFalse(refuse.peutConfirmer)
        assertNull(refuse.confirmer())
    }

    @Test
    fun `un refus reste affiche et le rapport avec lui`() {
        val (enCours, _) = verifie().confirmer()!!
        val refuse = enCours.echouer("error.OL033")
        assertEquals("error.OL033", refuse.cleDErreur)
        assertEquals(rapport, refuse.rapport)
        assertTrue(refuse.peutConfirmer)
    }

    @Test
    fun `un fichier illisible ou sans donnees n'appelle pas la base`() {
        val depart = EtatDImport(GenreDeFichier.TEXTE).choisir()
        val ancien = depart.lire("slug;titre\nun;Été".toByteArray(Charsets.ISO_8859_1))
        assertEquals("admin.import.badEncoding", ancien.cleDErreur)
        assertNull(ancien.aVerifier)
        val sansDonnees = depart.lire("slug;titre\n".toByteArray())
        assertEquals("admin.import.empty", sansDonnees.cleDErreur)
        assertNull(sansDonnees.aVerifier)
    }

    @Test
    fun `une lecon refusee pour une ligne l'est tout entiere`() {
        val lu = json.decodeFromString<RapportDImport>(
            """{"total":3,"valid":0,"rejected":3,"published_updates":0,"rows":[
            {"line":2,"ok":false,"errors":["Le titre de la section manque."]},
            {"line":3,"ok":false,"errors":["Une autre ligne de cette leçon est refusée."]},
            {"line":4,"ok":false,"errors":["Une autre ligne de cette leçon est refusée."]}]}""",
        )
        assertEquals(listOf(2, 3, 4), lu.refusees.map { it.line })
        val resultat = json.decodeFromString<ResultatDImport>(
            """{"rows":3,"created":0,"updated":0,"imported":0,"rejected":[
            {"line":2,"errors":["a"]},{"line":3,"errors":["b"]},{"line":4,"errors":["b"]}]}""",
        )
        assertEquals(0, resultat.imported)
        assertEquals(3, resultat.rejected.size)
    }
}
