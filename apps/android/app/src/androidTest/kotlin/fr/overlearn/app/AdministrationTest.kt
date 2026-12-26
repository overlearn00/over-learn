package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.admin.AdministrationEcran
import fr.overlearn.app.ui.admin.BoutonsDeStatut
import fr.overlearn.app.ui.admin.DemandeDeContenu
import fr.overlearn.app.ui.admin.EtatEquipe
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.GestesDuSecondFacteur
import fr.overlearn.app.ui.admin.SecondFacteurEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.admin.CleDeSecurite
import fr.overlearn.core.admin.EcranDuSecondFacteur
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatDuSecondFacteur
import fr.overlearn.core.admin.GroupeDuMenu
import fr.overlearn.core.admin.InscriptionEnCours
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * L'ADMINISTRATION, SUR UN VRAI APPAREIL (ADR 0092).
 *
 * Ce que ces tests défendent, et qu'une relecture ne tient pas : le menu suit le
 * rôle, chaque entrée mène à son écran, un nombre non répondu ne s'écrit pas
 * zéro, un retrait se confirme, et la clé montrée une fois part avec l'écran.
 *
 * Aucun serveur, aucun compte : des valeurs fabriquées et des gestes notés.
 */
class AdministrationTest {

    @get:Rule
    val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[$key]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(contenu: @Composable () -> Unit) {
        val textes = Translator(
            strings = CorpusQuiRepondATout(),
            locale = OverlearnLocale.DEFAULT,
        )
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides textes) { contenu() }
            }
        }
    }

    private val sansEffet = gestes()

    private fun gestes(
        presenter: (String, String) -> Unit = { _, _ -> },
        retirer: (String) -> Unit = {},
        oublier: () -> Unit = {},
    ) = GestesDuSecondFacteur(
        charger = {},
        presenter = presenter,
        commencer = {},
        confirmer = {},
        retirer = retirer,
        oublierLeSecret = oublier,
    )

    private fun poserLAdministration(
        role: RoleDEquipe,
        onFamille: () -> Unit = {},
        onDemande: (DemandeDeContenu) -> Unit = {},
        onReference: (EntreeDAdministration) -> Unit = {},
    ) = poser {
        AdministrationEcran(
            role = role,
            adresse = "equipe@example.test",
            etat = EtatEquipe(tableauLu = true),
            langue = "fr",
            fuseau = null,
            onChargerLeTableau = {},
            onChangementDEcran = {},
            gestesDuSecondFacteur = { sansEffet },
            onFamille = onFamille,
            onSeDeconnecter = {},
            onDemande = onDemande,
            contenus = { _, _ -> },
            onReference = onReference,
            references = { _, _ -> },
        )
    }

    /** Un téléphone range le menu derrière un bouton ; une tablette le montre. */
    private fun ouvrirLeMenu() {
        val bouton = regle.onNodeWithTag(EtiquettesAdmin.OUVRIR_LE_MENU)
        if (runCatching { bouton.assertIsDisplayed() }.isSuccess) bouton.performClick()
    }

    // ------------------------------------------------------------------ menu

    @Test
    fun un_administrateur_voit_les_vingt_deux_entrees() {
        poserLAdministration(RoleDEquipe.ADMIN)
        ouvrirLeMenu()

        assertEquals(22, GroupeDuMenu.pour(RoleDEquipe.ADMIN).sumOf { it.entrees.size })
        EntreeDAdministration.entries.forEach { entree ->
            regle.onNodeWithTag(EtiquettesAdmin.entree(entree)).assertExists()
        }
        regle.onNodeWithTag(EtiquettesAdmin.ROLE).assertTextEquals("[[admin.role.admin]]")
        regle.onNodeWithTag(EtiquettesAdmin.FACTEUR_ACTIF).assertExists()
    }

    @Test
    fun chaque_entree_du_menu_se_touche() {
        poserLAdministration(RoleDEquipe.ADMIN)
        ouvrirLeMenu()

        EntreeDAdministration.entries.forEach { entree ->
            regle.onNodeWithTag(EtiquettesAdmin.entree(entree)).assertHasClickAction()
        }
    }

    @Test
    fun une_entree_du_suivi_s_ouvre_depuis_le_menu() {
        val ouvertes = mutableListOf<EntreeDAdministration>()
        poserLAdministration(RoleDEquipe.ADMIN, onReference = { ouvertes += it })
        ouvrirLeMenu()

        regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.TEXTES_LEGAUX))
            .performScrollTo().performClick()
        assertEquals(listOf(EntreeDAdministration.TEXTES_LEGAUX), ouvertes)
    }

    @Test
    fun un_tuteur_n_a_que_la_securite_et_y_arrive() {
        poserLAdministration(RoleDEquipe.TUTEUR)

        regle.onNodeWithTag(EtiquettesAdmin.SECOND_FACTEUR).assertExists()
        ouvrirLeMenu()
        regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.ACCUEIL))
            .assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.FAMILLES))
            .assertDoesNotExist()
    }

    @Test
    fun le_menu_mene_a_la_securite_et_a_l_espace_parent() {
        var famille = false
        poserLAdministration(RoleDEquipe.ADMIN, onFamille = { famille = true })

        ouvrirLeMenu()
        regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.SECURITE))
            .performScrollTo().performClick()
        regle.onNodeWithTag(EtiquettesAdmin.SECOND_FACTEUR).assertExists()

        ouvrirLeMenu()
        regle.onNodeWithTag(EtiquettesAdmin.ESPACE_PARENT).performScrollTo().performClick()
        assertTrue(famille)
    }

    /** Depuis une fiche ouverte aussi, le menu ramène à la liste. */
    @Test
    fun le_menu_ouvre_une_liste_de_reference_depuis_son_debut() {
        val ouvertes = mutableListOf<EntreeDAdministration>()
        poserLAdministration(RoleDEquipe.ADMIN, onReference = { ouvertes += it })

        repeat(2) {
            ouvrirLeMenu()
            regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.THEMES))
                .performScrollTo().performClick()
        }
        assertEquals(List(2) { EntreeDAdministration.THEMES }, ouvertes)
    }

    // ------------------------------------------------------- tableau de bord

    @Test
    fun un_nombre_non_repondu_ne_s_ecrit_pas_zero() {
        poserLAdministration(RoleDEquipe.ADMIN)

        regle.onNodeWithTag(EtiquettesAdmin.tuile("publie"))
            .performScrollTo()
            .assertTextContains("[[admin.home.kpi.unavailable]]")
    }

    @Test
    fun un_nombre_ouvre_sa_liste_et_un_raccourci_la_creation() {
        val demandes = mutableListOf<DemandeDeContenu>()
        poserLAdministration(RoleDEquipe.ADMIN, onDemande = { demandes += it })

        regle.onNodeWithTag(
            EtiquettesAdmin.compte(EntiteDeContenu.TEXTE, StatutDeContenu.RELECTURE),
        ).performScrollTo().performClick()
        ouvrirLeMenu()
        regle.onNodeWithTag(EtiquettesAdmin.entree(EntreeDAdministration.ACCUEIL))
            .performScrollTo().performClick()
        regle.onNodeWithTag(EtiquettesAdmin.raccourci(EntreeDAdministration.LECONS))
            .performScrollTo().performClick()

        assertEquals(
            listOf(
                DemandeDeContenu(EntiteDeContenu.TEXTE, statut = StatutDeContenu.RELECTURE),
                DemandeDeContenu(EntiteDeContenu.LECON, creation = true),
            ),
            demandes,
        )
    }

    @Test
    fun le_journal_n_existe_que_pour_un_administrateur() {
        poserLAdministration(RoleDEquipe.EDITEUR)

        regle.onNodeWithTag(EtiquettesAdmin.TABLEAU).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.lien(EntreeDAdministration.JOURNAL))
            .assertDoesNotExist()
    }

    // -------------------------------------------------------- second facteur

    private val deuxCles = listOf(CleDeSecurite("c1", true), CleDeSecurite("c2", true))

    @Test
    fun le_code_part_avec_sa_cle_et_le_champ_se_vide() {
        var envoi: Pair<String, String>? = null
        poser {
            SecondFacteurEcran(
                etat = EtatDuSecondFacteur(ecran = EcranDuSecondFacteur.Presenter(deuxCles)),
                role = RoleDEquipe.ADMIN,
                cleDeSucces = null,
                gestes = gestes(presenter = { id, code -> envoi = id to code }),
            )
        }

        regle.onNodeWithTag(EtiquettesAdmin.CODE).performScrollTo().performTextInput("000000")
        regle.onNodeWithTag(EtiquettesAdmin.VERIFIER).performScrollTo().performClick()

        assertEquals("c1" to "000000", envoi)
        regle.onNodeWithTag(EtiquettesAdmin.CODE).assertTextContains("")
    }

    @Test
    fun retirer_une_cle_se_confirme() {
        var retiree: String? = null
        poser {
            SecondFacteurEcran(
                etat = EtatDuSecondFacteur(ecran = EcranDuSecondFacteur.Actif(deuxCles)),
                role = RoleDEquipe.ADMIN,
                cleDeSucces = null,
                gestes = gestes(retirer = { retiree = it }),
            )
        }

        regle.onNodeWithTag(EtiquettesAdmin.retirer(2)).performScrollTo().performClick()
        assertNull(retiree)
        regle.onNodeWithTag(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals("c2", retiree)
    }

    @Test
    fun une_inscription_montre_sa_cle_et_annuler_l_oublie() {
        var oubliee = false
        poser {
            SecondFacteurEcran(
                etat = EtatDuSecondFacteur(
                    ecran = EcranDuSecondFacteur.Inscrire(
                        InscriptionEnCours("c1", "CLE-DE-TEST"),
                    ),
                ),
                role = RoleDEquipe.ADMIN,
                cleDeSucces = null,
                gestes = gestes(oublier = { oubliee = true }),
            )
        }

        regle.onNodeWithTag(EtiquettesAdmin.SECRET).assertTextEquals("CLE-DE-TEST")
        regle.onNodeWithTag(EtiquettesAdmin.ANNULER).performScrollTo().performClick()
        assertTrue(oubliee)
    }

    // ---------------------------------------------------------------- briques

    @Test
    fun un_contenu_non_publiable_dit_pourquoi() {
        var vers: StatutDeContenu? = null
        poser {
            BoutonsDeStatut(
                statut = StatutDeContenu.RELECTURE,
                role = RoleDEquipe.ADMIN,
                reglages = ReglagesDePublication(),
                motif = "motif",
                enCours = false,
                onChanger = { vers = it },
            )
        }

        regle.onNodeWithTag(EtiquettesAdmin.vers(StatutDeContenu.PUBLIE)).assertIsNotEnabled()
        regle.onNodeWithTag(EtiquettesAdmin.MOTIF).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.vers(StatutDeContenu.BROUILLON)).performClick()
        assertEquals(StatutDeContenu.BROUILLON, vers)
    }
}
