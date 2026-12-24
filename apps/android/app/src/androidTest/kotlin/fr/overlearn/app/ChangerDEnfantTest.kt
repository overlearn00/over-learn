package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.enfant.ModeEnfantComplet
import fr.overlearn.app.ui.enfant.RepriseDuModeEnfant
import fr.overlearn.app.ui.parent.EtiquettesParent
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.VerdictDuCode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * TANT QU'UN ENFANT A LA MAIN, « QUI JOUE ? » EST DERRIÈRE LE CODE PARENTAL
 * (décision d'Ibrahima, ADR 0076).
 *
 * `onSortie` est le SEUL chemin vers « Qui joue ? » : ces tests comptent donc
 * ses appels. Un écran qui l'appellerait avant le bon code échoue ici.
 */
class ChangerDEnfantTest {
    @get:Rule val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private val lina = ProfilEnfant(id = "e1", prenom = "Lina", codeDeNiveau = "cm1")
    private val noe = ProfilEnfant(id = "e2", prenom = "Noé", codeDeNiveau = "ce2")

    private var sorties = 0

    /** L'accueil de l'enfant sans réseau : il s'affiche, et le lien y est. */
    private class PasserelleHorsLigne : PasserelleMuette() {
        private fun panne(): Nothing = throw RefusDuServeur("error.generic")

        override suspend fun etatDAcces(): EtatDAcces = panne()
        override suspend fun matieres(): List<Matiere> = panne()
        override suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour = panne()
        override suspend fun reprendreLaLecture(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<EntreeDeBibliotheque> = panne()

        override suspend fun chiffres(
            idDeLEnfant: String,
            idDeLaSerie: String?,
        ): ChiffresDeLEnfant = panne()

        override suspend fun joursDeSerie(idDeLEnfant: String): Int = panne()
        override suspend fun badges(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<BadgeDeLEnfant> = panne()

        override suspend fun aRevoir(idDeLEnfant: String, limite: Int): List<QuestionARevoir> =
            panne()

        override suspend fun formesDAvatar(): Map<String, String> = panne()
        override suspend fun piecesDAvatar(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<PieceDAvatar> = panne()

        override suspend fun choixDAvatar(idDeLEnfant: String): ChoixDAvatar = panne()
        override suspend fun messageDAvatar(idDeLEnfant: String): MessageDAvatar = panne()
    }

    /** « 1234 » ouvre, tout le reste est faux ; `lecture` rend les profils. */
    private class PasserelleDuCode(
        private val lecture: () -> List<ProfilEnfant> = { error("aucune lecture attendue") },
    ) : PasserelleParentMuette() {
        override suspend fun enfants(): List<ProfilEnfant> = lecture()
        override suspend fun verifierLeCode(code: String): VerdictDuCode =
            if (code == "1234") VerdictDuCode.OK else VerdictDuCode.FAUX
    }

    private fun poser(contenu: @Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = CorpusQuiRepondATout(),
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    private fun attendre(etiquette: String) {
        regle.waitUntil(timeoutMillis = 5_000) {
            regle.onAllNodesWithTag(etiquette).fetchSemanticsNodes().isNotEmpty()
        }
    }

    private fun taperLeCode(code: String) {
        regle.onNodeWithTag(EtiquettesParent.VERROU_CHAMP).performTextInput(code)
        regle.onNodeWithTag(EtiquettesParent.VERROU_ENVOYER).performClick()
        regle.waitForIdle()
    }

    private fun poserLAccueil() = poser {
        ModeEnfantComplet(
            passerelle = PasserelleHorsLigne(),
            passerelleParent = PasserelleDuCode(),
            enfant = lina,
            langue = "fr",
            theme = ModeDeTheme.CLAIR,
            onTheme = {},
            onSortie = { sorties += 1 },
        )
    }

    private fun poserLaReprise(lecture: () -> List<ProfilEnfant>, onRetrouve: (ProfilEnfant) -> Unit) =
        poser {
            RepriseDuModeEnfant(
                passerelle = PasserelleDuCode(lecture),
                idDeLEnfant = lina.id,
                onRetrouve = onRetrouve,
                onSortie = { sorties += 1 },
                onSeDeconnecter = {},
            )
        }

    // -------------------------------------------------------- changer d'enfant

    @Test
    fun changer_d_enfant_demande_le_code_et_annuler_ramene_chez_l_enfant() {
        poserLAccueil()

        regle.onNodeWithTag(EtiquettesEnfant.CHANGER_D_ENFANT).performScrollTo().performClick()
        attendre(EtiquettesParent.VERROU)
        assertEquals("« Qui joue ? » s'est ouvert avant le code.", 0, sorties)

        regle.onNodeWithTag(EtiquettesParent.VERROU_RETOUR).performScrollTo().performClick()
        attendre(EtiquettesEnfant.ACCUEIL)
        regle.onNodeWithTag(EtiquettesParent.VERROU).assertDoesNotExist()
        assertEquals("Annuler a ouvert « Qui joue ? ».", 0, sorties)
    }

    @Test
    fun un_code_faux_ne_mene_pas_a_qui_joue() {
        poserLAccueil()

        regle.onNodeWithTag(EtiquettesEnfant.CHANGER_D_ENFANT).performScrollTo().performClick()
        attendre(EtiquettesParent.VERROU)

        taperLeCode("9999")
        attendre(EtiquettesParent.ERREUR)
        assertEquals("Un code faux a ouvert « Qui joue ? ».", 0, sorties)
    }

    @Test
    fun le_bon_code_mene_a_qui_joue() {
        poserLAccueil()

        regle.onNodeWithTag(EtiquettesEnfant.CHANGER_D_ENFANT).performScrollTo().performClick()
        attendre(EtiquettesParent.VERROU)

        taperLeCode("1234")
        regle.waitUntil(timeoutMillis = 5_000) { sorties > 0 }
        assertEquals(1, sorties)
    }

    // ------------------------------------------- reprendre après une panne

    @Test
    fun une_panne_garde_l_enfant_et_le_nouvel_essai_le_retrouve() {
        var enPanne = true
        var retrouve: ProfilEnfant? = null
        poserLaReprise(
            lecture = { if (enPanne) throw RefusDuServeur("error.generic") else listOf(lina, noe) },
            onRetrouve = { retrouve = it },
        )

        attendre(EtiquettesEnfant.REPRISE)
        assertEquals("Une panne a ouvert « Qui joue ? ».", 0, sorties)

        enPanne = false
        regle.onNodeWithTag(EtiquettesEnfant.REPRISE_REESSAYER).performClick()
        regle.waitUntil(timeoutMillis = 5_000) { retrouve != null }
        assertEquals(lina, retrouve)
        assertEquals(0, sorties)
    }

    @Test
    fun sortir_pendant_une_panne_demande_le_code_et_annuler_y_ramene() {
        poserLaReprise(lecture = { throw RefusDuServeur("error.generic") }, onRetrouve = {})

        attendre(EtiquettesEnfant.REPRISE)
        regle.onNodeWithTag(EtiquettesEnfant.SORTIR).performClick()
        attendre(EtiquettesParent.VERROU)
        assertEquals(0, sorties)

        regle.onNodeWithTag(EtiquettesParent.VERROU_RETOUR).performScrollTo().performClick()
        attendre(EtiquettesEnfant.REPRISE)
        assertEquals(0, sorties)
    }

    @Test
    fun un_profil_disparu_sort_par_le_code_et_par_lui_seul() {
        var retrouve = false
        poserLaReprise(lecture = { listOf(noe) }, onRetrouve = { retrouve = true })

        attendre(EtiquettesParent.VERROU)
        regle.onNodeWithTag(EtiquettesParent.VERROU).assertIsDisplayed()
        // Plus d'enfant chez qui revenir : la porte n'offre aucun retour.
        regle.onNodeWithTag(EtiquettesParent.VERROU_RETOUR).assertDoesNotExist()
        assertEquals("Un profil disparu a ouvert « Qui joue ? » sans code.", 0, sorties)

        taperLeCode("1234")
        regle.waitUntil(timeoutMillis = 5_000) { sorties > 0 }
        assertEquals(1, sorties)
        assertTrue("Le profil disparu a été repris.", !retrouve)
    }
}
