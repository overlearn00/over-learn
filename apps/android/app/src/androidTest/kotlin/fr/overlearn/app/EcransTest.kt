package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.parent.EtatDuFormulaire
import fr.overlearn.app.ui.parent.EtiquettesParent
import fr.overlearn.app.ui.parent.ReglagesEcran
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.app.ui.connexion.ConnexionEcran
import fr.overlearn.app.ui.connexion.EtatConnexion
import fr.overlearn.app.ui.connexion.EtiquettesConnexion
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LES ÉCRANS DE CONNEXION ET DE RÉGLAGES, SUR UN VRAI APPAREIL.
 *
 * JUnit 4 et non 5, et ce n'est pas une incohérence avec `:core` : le lanceur
 * d'AndroidX est un lanceur JUnit 4 (ADR 0073). Deux modules, deux outils.
 *
 * CE QUE CES TESTS VÉRIFIENT, ET QUI EST LE CŒUR DU LOT : que les écrans
 * lisent bien leurs textes dans le TRADUCTEUR, et non dans le code. Le corpus
 * fourni ici est volontairement reconnaissable (« [[clé]] ») : si un écran
 * écrivait sa phrase en dur, le test afficherait la phrase et non le gabarit,
 * et il échouerait.
 *
 * La recherche se fait par ÉTIQUETTE et non par texte : un test qui cherche
 * « Se connecter » casse le jour où Aïda change la phrase en base, ce qu'elle a
 * le droit de faire sans prévenir personne.
 */
class EcransTest {

    @get:Rule
    val regle = createComposeRule()

    private val cles = listOf(
        "auth.signIn.title",
        "auth.signIn.submit",
        "common.email",
        "common.password",
        "common.loading",
        "common.signOut",
        "auth.error.invalidCredentials",
        "nav.parentArea",
        "theme.title",
        "theme.auto",
        "theme.light",
        "theme.dark",
        "theme.hint",
        "settings.title",
        "settings.profile.title",
        "settings.language.title",
        "settings.section.security",
        "settings.section.danger",
        "settings.delete.title",
        // A4 a ajouté l'entrée des licences dans les réglages : sans ses clés
        // ici, le traducteur de ce test rend une chaîne VIDE, et le lien
        // devient un bouton muet. Le défaut était dans la liste, pas dans
        // l'écran — relevé le 2026-12-09, quand la suite a pu de nouveau
        // tourner.
        "licences.menu",
        "licences.title",
        "pin.change.title",
        "pin.gate.forgot",
        "settings.password.submit",
        "common.displayName",
        "common.save",
    )

    private fun traducteur() = Translator(
        strings = cles.associateWith { "[[$it]]" },
        locale = OverlearnLocale.DEFAULT,
    )

    private fun poser(contenu: @androidx.compose.runtime.Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides traducteur()) { contenu() }
            }
        }
    }

    @Test
    fun le_titre_et_les_libelles_viennent_de_ui_strings() {
        poser { ConnexionEcran(EtatConnexion(), {}, {}, {}) }

        regle.onNodeWithTag(EtiquettesConnexion.TITRE)
            .assertTextEquals("[[auth.signIn.title]]")
        regle.onNodeWithTag(EtiquettesConnexion.ENVOYER).assertIsDisplayed()
    }

    @Test
    fun le_bouton_reste_inactif_tant_que_les_deux_champs_ne_sont_pas_remplis() {
        poser { ConnexionEcran(EtatConnexion(adresse = "a@b.fr"), {}, {}, {}) }

        regle.onNodeWithTag(EtiquettesConnexion.ENVOYER).assertIsNotEnabled()
    }

    @Test
    fun la_saisie_remonte_a_l_appelant() {
        var adresse = ""
        poser {
            ConnexionEcran(
                etat = EtatConnexion(),
                onAdresse = { adresse = it },
                onMotDePasse = {},
                onEnvoyer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesConnexion.ADRESSE).performTextInput("parent@exemple.fr")

        assertEquals("parent@exemple.fr", adresse)
    }

    @Test
    fun une_erreur_s_affiche_par_sa_cle_jamais_par_un_message_du_serveur() {
        poser {
            ConnexionEcran(
                etat = EtatConnexion(
                    adresse = "a@b.fr",
                    motDePasse = "x",
                    cleDErreur = "auth.error.invalidCredentials",
                ),
                onAdresse = {},
                onMotDePasse = {},
                onEnvoyer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesConnexion.ERREUR).assertIsDisplayed()
    }

    @Test
    fun le_choix_de_theme_est_un_groupe_de_boutons_radio_et_il_remonte() {
        var choisi: ModeDeTheme? = null
        poser {
            ReglagesEcran(
                compte = EtatDuCompte(nomAffiche = "Famille Diallo"),
                adresse = "parent@exemple.fr",
                langues = emptyList(),
                theme = ModeDeTheme.AUTOMATIQUE,
                formulaire = EtatDuFormulaire(),
                onEnregistrer = { _, _ -> },
                onTheme = { choisi = it },
                onChangerLeCode = {},
                onSupprimerLeCompte = {},
                onLicences = {},
                onDeconnexion = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.theme(ModeDeTheme.SOMBRE)).performClick()

        assertEquals(ModeDeTheme.SOMBRE, choisi)
    }

    @Test
    fun la_deconnexion_est_offerte_et_cliquable() {
        var demandee = false
        poser {
            ReglagesEcran(
                compte = EtatDuCompte(nomAffiche = "Famille Diallo"),
                adresse = "parent@exemple.fr",
                langues = emptyList(),
                theme = ModeDeTheme.CLAIR,
                formulaire = EtatDuFormulaire(),
                onEnregistrer = { _, _ -> },
                onTheme = {},
                onChangerLeCode = {},
                onSupprimerLeCompte = {},
                onLicences = {},
                onDeconnexion = { demandee = true },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.DECONNEXION).performScrollTo()
            .assertHasClickAction().performClick()

        assertTrue(demandee)
    }

    /**
     * AUCUN NŒUD CLIQUABLE SANS ÉTIQUETTE LISIBLE (ADR 0073).
     *
     * C'est le test que réclamait l'ADR : un bouton sans texte ni description
     * est muet pour TalkBack, et personne ne le voit en relisant une capture.
     * Il remplace, et c'est assumé, la passe de captures d'XCUITest : une
     * capture prouve l'allure, elle ne prouve pas qu'un lecteur d'écran a de
     * quoi parler.
     */
    @Test
    fun aucun_element_interactif_n_est_muet() {
        poser {
            ReglagesEcran(
                compte = EtatDuCompte(nomAffiche = "Famille Diallo"),
                adresse = "parent@exemple.fr",
                langues = emptyList(),
                theme = ModeDeTheme.CLAIR,
                formulaire = EtatDuFormulaire(),
                onEnregistrer = { _, _ -> },
                onTheme = {},
                onChangerLeCode = {},
                onSupprimerLeCompte = {},
                onLicences = {},
                onDeconnexion = {},
            )
        }

        val muets = regle.onAllNodes(
            androidx.compose.ui.test.hasClickAction(),
            useUnmergedTree = false,
        ).fetchSemanticsNodes().filter { noeud ->
            val textes = noeud.config.getOrNull(
                SemanticsProperties.Text,
            )?.joinToString("").orEmpty()
            val description = noeud.config.getOrNull(
                SemanticsProperties.ContentDescription,
            )?.joinToString("").orEmpty()
            textes.isBlank() && description.isBlank()
        }

        // L'ÉCHEC DOIT NOMMER LE COUPABLE. « SemanticsNode@1fcfc34 » n'aide
        // personne : on imprime ce que le nœud porte vraiment, de quoi le
        // reconnaître dans l'écran sans le chercher à la main.
        val details = muets.joinToString("\n") { noeud ->
            "  - " + noeud.config.joinToString(", ") { (cle, valeur) ->
                cle.name + "=" + valeur.toString().take(60)
            }
        }
        assertEquals("Des éléments cliquables sont sans libellé :\n$details", 0, muets.size)
    }

    @Test
    fun le_theme_sombre_dessine_aussi_l_ecran() {
        var mode by mutableStateOf(ModeDeTheme.CLAIR)
        regle.setContent {
            ThemeOverLearn(mode = mode) {
                CompositionLocalProvider(LocalTextes provides traducteur()) {
                    ReglagesEcran(
                        compte = EtatDuCompte(nomAffiche = "Famille Diallo"),
                        adresse = "parent@exemple.fr",
                        langues = emptyList(),
                        theme = mode,
                        formulaire = EtatDuFormulaire(),
                        onEnregistrer = { _, _ -> },
                        onTheme = { mode = it },
                        onChangerLeCode = {},
                        onSupprimerLeCompte = {},
                        onLicences = {},
                onDeconnexion = {},
                    )
                }
            }
        }

        regle.onNodeWithTag(EtiquettesParent.theme(ModeDeTheme.SOMBRE)).performClick()
        regle.waitForIdle()

        regle.onNodeWithTag(EtiquettesParent.REGLAGES_ADRESSE).assertIsDisplayed()
    }
}
