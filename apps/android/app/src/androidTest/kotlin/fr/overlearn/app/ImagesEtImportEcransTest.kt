package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.admin.EtatDeRemise
import fr.overlearn.app.ui.admin.EtatDesImports
import fr.overlearn.app.ui.admin.EtatDesMedias
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.GestesDImport
import fr.overlearn.app.ui.admin.GestesDesMedias
import fr.overlearn.app.ui.admin.ImportEcran
import fr.overlearn.app.ui.admin.MediasEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatDImport
import fr.overlearn.core.admin.GenreDeFichier
import fr.overlearn.core.admin.ImageDEquipe
import fr.overlearn.core.admin.LigneDuRapport
import fr.overlearn.core.admin.RapportDImport
import fr.overlearn.core.admin.RedactionDImage
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/** LES IMAGES, L'IMPORT ET L'EXPORT, SUR UN VRAI APPAREIL (lot A4). Aucun serveur. */
class ImagesEtImportEcransTest {

    @get:Rule
    val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[$key]]"
        override fun containsKey(key: String): Boolean = true
    }

    private val appels = mutableListOf<String>()
    private var medias by mutableStateOf(EtatDesMedias())
    private var imports by mutableStateOf(EtatDesImports())

    private val gestesDesMedias = GestesDesMedias(
        assurer = {},
        actualiser = { appels += "actualiser" },
        choisir = { _, phototheque -> appels += "choisir $phototheque" },
        decrire = { medias = medias.copy(envoi = it) },
        envoyer = { appels += "envoyer" },
        ouvrir = { appels += "ouvrir $it" },
        retour = { appels += "retour" },
        saisir = { medias = medias.copy(formulaire = it) },
        annulerLaSaisie = {},
        enregistrer = { appels += "enregistrer" },
        changerLeStatut = { id, vers -> appels += "$id vers ${vers.code}" },
        supprimer = { appels += "supprimer $it" },
    )

    private val gestesDImport = GestesDImport(
        choisir = { genre, _ -> appels += "choisir ${genre.code}" },
        changerLOption = { genre, coche -> appels += "option ${genre.code} $coche" },
        confirmer = { appels += "confirmer ${it.code}" },
        demanderUnModele = { appels += "modele ${it.code}" },
        exporter = { genre, format, _ -> appels += "export ${genre.code} ${format.extension}" },
        exporterSansEux = { appels += "sans eux" },
        abandonner = { appels += "abandonner" },
        placementOuvert = { appels += "placement" },
        placer = { appels += "placer" },
        emplacementImpossible = { appels += "impossible" },
    )

    private fun poser(contenu: @Composable () -> Unit) {
        val textes = Translator(
            strings = CorpusQuiRepondATout(),
            locale = OverlearnLocale.DEFAULT,
        )
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides textes, content = contenu)
            }
        }
    }

    private fun poserLesImages(depart: EtatDesMedias, role: RoleDEquipe) {
        medias = depart
        poser { MediasEcran(medias, role, "fr", gestesDesMedias) }
    }

    private fun poserLImport(depart: EtatDesImports) {
        imports = depart
        poser { ImportEcran(imports, gestesDImport) }
    }

    private fun amener(liste: String, etiquette: String) =
        regle.onNodeWithTag(liste).performScrollToNode(hasTestTag(etiquette))

    private val image = ImageDEquipe(
        id = "i1",
        path = "ruche-abc123.jpg",
        alt = mapOf("fr" to "Une ruche"),
        status = "draft",
    )

    private val liste = EtatDesMedias(
        entree = EntreeDAdministration.MEDIAS,
        images = listOf(image),
        motifs = mapOf("i1" to null),
    )

    private val fiche = liste.copy(
        ouvert = "i1",
        formulaire = RedactionDImage.formulaire(image),
    )

    // ---------------------------------------------------------------- images

    @Test
    fun une_vignette_illisible_le_dit() {
        poserLesImages(liste, RoleDEquipe.EDITEUR)
        amener(EtiquettesAdmin.IMAGES, EtiquettesAdmin.IMAGE_ILLISIBLE)
        regle.onNodeWithTag(EtiquettesAdmin.IMAGE_ILLISIBLE)
            .assertTextEquals("[[admin.media.notReadable]]")
    }

    @Test
    fun un_editeur_corrige_une_description_sans_pouvoir_supprimer() {
        poserLesImages(fiche, RoleDEquipe.EDITEUR)
        regle.onNodeWithTag(EtiquettesAdmin.champ(RedactionDImage.DESCRIPTION)).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.SUPPRIMER).assertDoesNotExist()
    }

    @Test
    fun un_administrateur_supprime_apres_avoir_confirme() {
        poserLesImages(fiche, RoleDEquipe.ADMIN)
        regle.onNodeWithTag(EtiquettesAdmin.SUPPRIMER).performScrollTo().performClick()
        assertTrue(appels.isEmpty())
        regle.onNodeWithTag(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals(listOf("supprimer i1"), appels)
    }

    @Test
    fun un_envoi_refuse_garde_la_description_et_dit_pourquoi() {
        val saisie = RedactionDImage.formulaire(null)
            .avec(RedactionDImage.DESCRIPTION, "Une ruche")
            .refuser("admin.media.uploadFailed")
        poserLesImages(liste.copy(envoi = saisie), RoleDEquipe.EDITEUR)

        regle.onNodeWithTag(EtiquettesAdmin.ERREUR).assertExists()
        amener(EtiquettesAdmin.IMAGES, EtiquettesAdmin.ENVOYER)
        regle.onNodeWithTag(EtiquettesAdmin.ENVOYER).assertIsEnabled()
        assertEquals("Une ruche", medias.envoi[RedactionDImage.DESCRIPTION])
    }

    // --------------------------------------------------------- import, export

    /** Un fichier vérifié par le vrai chemin, comme le modèle d'écran le fait. */
    private fun verifie(rapport: RapportDImport): EtatDImport {
        val lu = EtatDImport(GenreDeFichier.TEXTE).choisir()
            .lire("slug;title_fr\r\na;b\r\nc;d\r\n".toByteArray())
        return lu.verifier(lu.aVerifier!!, rapport)
    }

    private fun avec(import: EtatDImport) =
        EtatDesImports().let { it.copy(imports = it.imports + (import.genre to import)) }

    @Test
    fun le_rapport_dit_les_refus_et_ce_qui_est_en_ligne_avant_le_bouton() {
        val rapport = RapportDImport(
            total = 2,
            valid = 1,
            rejected = 1,
            enLigne = 1,
            rows = listOf(
                LigneDuRapport(line = 2, ok = true),
                LigneDuRapport(line = 3, errors = listOf("Niveau inconnu")),
            ),
        )
        poserLImport(avec(verifie(rapport)))

        amener(EtiquettesAdmin.IMPORT, EtiquettesAdmin.enLigne("text"))
        amener(EtiquettesAdmin.IMPORT, EtiquettesAdmin.ligneRefusee("text", 0))
        amener(EtiquettesAdmin.IMPORT, EtiquettesAdmin.importer("text"))
        regle.onNodeWithTag(EtiquettesAdmin.importer("text")).performClick()
        assertEquals(listOf("confirmer text"), appels)
    }

    @Test
    fun pendant_l_import_le_bouton_attend() {
        val pret = verifie(RapportDImport(total = 2, valid = 2, rejected = 0))
        poserLImport(avec(pret.confirmer()!!.first))

        amener(EtiquettesAdmin.IMPORT, EtiquettesAdmin.importer("text"))
        regle.onNodeWithTag(EtiquettesAdmin.importer("text")).assertIsNotEnabled()
    }

    @Test
    fun les_exercices_absents_du_fichier_sont_annonces_avant() {
        poserLImport(EtatDesImports(remise = EtatDeRemise(laisses = 3)))

        amener(EtiquettesAdmin.IMPORT, EtiquettesAdmin.EXPORT_LAISSES)
        regle.onNodeWithTag(EtiquettesAdmin.EXPORT_LAISSES).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.EXPORTER_SANS_EUX).performScrollTo().performClick()
        assertEquals(listOf("sans eux"), appels)
    }
}
