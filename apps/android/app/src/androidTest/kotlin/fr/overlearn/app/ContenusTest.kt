package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.admin.ContenusEcran
import fr.overlearn.app.ui.admin.EcranDeContenu
import fr.overlearn.app.ui.admin.EtatDesContenus
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.GestesDeContenu
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.RedactionDeContenu
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LES EXERCICES, TEXTES ET LEÇONS DE L'ÉQUIPE, SUR UN VRAI APPAREIL (lot A2).
 *
 * Aucun serveur : un état fabriqué, et le nom de chaque geste noté.
 */
class ContenusTest {

    @get:Rule
    val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[$key]]"
        override fun containsKey(key: String): Boolean = true
    }

    private val appels = mutableListOf<String>()
    private var filtres: FiltresDeContenu? = null
    private var etat by mutableStateOf(EtatDesContenus())

    private val gestes = GestesDeContenu(
        assurer = {},
        filtrer = { filtres = it },
        actualiser = { appels += "actualiser" },
        nouveau = { appels += "nouveau" },
        ouvrir = { appels += "ouvrir $it" },
        ouvrirLHistorique = { appels += "historique $it" },
        retour = { appels += "retour" },
        saisir = { etat = etat.copy(formulaire = it) },
        annulerLaSaisie = { etat = etat.copy(formulaire = etat.formulaire?.annuler()) },
        changerDeLangue = { appels += "langue ${it.code}" },
        enregistrer = { appels += "enregistrer" },
        changerLeStatut = { id, vers -> appels += "$id vers ${vers.code}" },
        supprimer = { appels += "supprimer" },
        restaurer = { appels += "restaurer $it" },
        ouvrirLApercu = { appels += "apercu" },
    )

    private fun poser(depart: EtatDesContenus) {
        etat = depart
        val textes = Translator(
            strings = CorpusQuiRepondATout(),
            locale = OverlearnLocale.DEFAULT,
        )
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides textes) {
                    ContenusEcran(
                        entite = depart.entite!!,
                        etat = etat,
                        role = RoleDEquipe.ADMIN,
                        langue = "fr",
                        fuseau = "Europe/Paris",
                        gestes = gestes,
                        onEntree = {},
                    )
                }
            }
        }
    }

    private val texte = FicheDeContenu(
        id = "t1",
        slug = "le-marche",
        matiere = "francais",
        niveau = "cm1",
        theme = "ville",
        status = "draft",
        title = mapOf("fr" to "Le marché"),
        body = mapOf("fr" to "Corps"),
        modifieLe = "2026-12-01T08:00:00+00:00",
    )

    private val exercice = FicheDeContenu(
        id = "e1",
        type = "reformulation",
        status = "published",
        content = Json.decodeFromString<JsonObject>(
            """{"fr":{"prompt":"Consigne","explanation":"Parce que",
               "choices":[{"id":"a","label":"Un"},{"id":"b","label":"Deux"}]}}""",
        ),
    )

    private fun ficheOuverte(
        entite: EntiteDeContenu,
        fiche: FicheDeContenu,
        langue: LangueDEdition = LangueDEdition.FRANCAIS,
    ) = EtatDesContenus(
        entite = entite,
        ecran = EcranDeContenu.FICHE,
        id = fiche.id,
        fiche = fiche,
        langue = langue,
        bonneReponse = "b",
        formulaire = RedactionDeContenu.modifier(
            entite, fiche, langue, typeModifiable = false, bonneReponse = "b", fuseau = null,
        ),
    )

    // ----------------------------------------------------------------- liste

    @Test
    fun une_liste_montre_ses_lignes_et_leurs_gestes() {
        poser(EtatDesContenus(entite = EntiteDeContenu.TEXTE, lignes = listOf(texte)))

        regle.onNodeWithTag(EtiquettesAdmin.NOUVEAU).performClick()
        val liste = regle.onNodeWithTag(EtiquettesAdmin.CONTENUS)
        liste.performScrollToNode(hasTestTag(EtiquettesAdmin.modifier("t1")))
        regle.onNodeWithTag(EtiquettesAdmin.modifier("t1")).performClick()
        liste.performScrollToNode(hasTestTag(EtiquettesAdmin.vers(StatutDeContenu.PUBLIE)))
        regle.onNodeWithTag(EtiquettesAdmin.vers(StatutDeContenu.PUBLIE)).performClick()

        assertEquals(listOf("nouveau", "ouvrir t1", "t1 vers published"), appels)
    }

    @Test
    fun un_vide_ne_s_annonce_pas_avant_la_reponse() {
        poser(EtatDesContenus(entite = EntiteDeContenu.LECON, enLecture = true))
        regle.onNodeWithTag(EtiquettesAdmin.VIDE).assertDoesNotExist()

        etat = etat.copy(lignes = emptyList(), enLecture = false)
        regle.onNodeWithTag(EtiquettesAdmin.CONTENUS)
            .performScrollToNode(hasTestTag(EtiquettesAdmin.VIDE))
        regle.onNodeWithTag(EtiquettesAdmin.VIDE).assertExists()
    }

    @Test
    fun un_filtre_s_applique_au_choix() {
        poser(EtatDesContenus(entite = EntiteDeContenu.TEXTE, lignes = emptyList()))

        regle.onNodeWithTag(EtiquettesAdmin.FILTRE_STATUT).performClick()
        regle.onNodeWithTag(EtiquettesAdmin.option("review")).performClick()
        assertEquals(FiltresDeContenu(statut = StatutDeContenu.RELECTURE), filtres)
    }

    // ----------------------------------------------------------------- fiche

    @Test
    fun un_refus_garde_la_saisie_et_designe_le_champ() {
        poser(ficheOuverte(EntiteDeContenu.TEXTE, texte))
        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeContenu.CORPS))
            .performScrollTo().performTextInput("Suite. ")

        val refus = "admin.error.slug"
        etat = etat.copy(
            formulaire = etat.formulaire?.refuser(refus, mapOf(ChampsDeContenu.SLUG to refus)),
        )
        regle.onNodeWithTag(EtiquettesAdmin.ERREUR).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.reproche(ChampsDeContenu.SLUG)).assertExists()
        assertTrue("Suite. " in etat.formulaire!![ChampsDeContenu.CORPS])

        regle.onNodeWithTag(EtiquettesAdmin.ANNULER_LA_SAISIE).performClick()
        assertEquals("Corps", etat.formulaire!![ChampsDeContenu.CORPS])
    }

    @Test
    fun une_traduction_n_a_ni_rangement_ni_image_ni_date() {
        poser(ficheOuverte(EntiteDeContenu.TEXTE, texte, LangueDEdition.ANGLAIS))

        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeContenu.CORPS)).assertExists()
        listOf(
            EtiquettesAdmin.champ(ChampsDeContenu.SLUG),
            EtiquettesAdmin.champ(ChampsDeContenu.THEME),
            EtiquettesAdmin.champ(ChampsDeContenu.IMAGE),
            EtiquettesAdmin.DATE,
        ).forEach { regle.onNodeWithTag(it).assertDoesNotExist() }
    }

    @Test
    fun une_suppression_refusee_dit_pourquoi_une_permise_se_confirme() {
        val ouverte = ficheOuverte(EntiteDeContenu.TEXTE, texte)
        poser(ouverte.copy(motifNonSupprimable = "motif"))
        regle.onNodeWithTag(EtiquettesAdmin.SUPPRIMER).performScrollTo().assertIsNotEnabled()
        regle.onNodeWithTag(EtiquettesAdmin.MOTIF_DE_SUPPRESSION).assertExists()

        etat = ouverte
        regle.onNodeWithTag(EtiquettesAdmin.SUPPRIMER).performScrollTo().performClick()
        assertTrue(appels.isEmpty())
        regle.onNodeWithTag(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals(listOf("supprimer"), appels)
    }

    @Test
    fun envoyer_une_image_n_est_pas_encore_la() {
        poser(ficheOuverte(EntiteDeContenu.TEXTE, texte))

        regle.onNodeWithTag(EtiquettesAdmin.ENVOYER_UNE_IMAGE)
            .performScrollTo()
            .assertHasNoClickAction()
            .assertTextContains("[[admin.nav.notYet]]")
    }

    // ---------------------------------------------------------------- aperçu

    @Test
    fun l_apercu_d_un_exercice_corrige_sans_rien_envoyer() {
        poser(
            ficheOuverte(EntiteDeContenu.EXERCICE, exercice)
                .copy(ecran = EcranDeContenu.APERCU),
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_CONSIGNE).assertExists()
        regle.onNodeWithTag(EtiquettesEnfant.choix("a")).performScrollTo().performClick()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VALIDER).performClick()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_BONNE_REPONSE).assertExists()
        assertTrue(appels.isEmpty())
    }
}
