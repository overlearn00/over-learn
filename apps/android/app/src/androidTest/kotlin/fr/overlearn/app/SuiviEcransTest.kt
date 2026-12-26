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
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.admin.EtatDesFamilles
import fr.overlearn.app.ui.admin.EtatDesFormules
import fr.overlearn.app.ui.admin.EtatDesMembres
import fr.overlearn.app.ui.admin.EtatDesReglages
import fr.overlearn.app.ui.admin.EtatDesSimulations
import fr.overlearn.app.ui.admin.EtatDesTextesLegaux
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.FamillesEcran
import fr.overlearn.app.ui.admin.FormulesEcran
import fr.overlearn.app.ui.admin.GestesDeSimulation
import fr.overlearn.app.ui.admin.GestesDesFamilles
import fr.overlearn.app.ui.admin.GestesDesFormules
import fr.overlearn.app.ui.admin.GestesDesMembres
import fr.overlearn.app.ui.admin.GestesDesReglages
import fr.overlearn.app.ui.admin.GestesDesTextesLegaux
import fr.overlearn.app.ui.admin.MembresEcran
import fr.overlearn.app.ui.admin.ReglagesDuProduitEcran
import fr.overlearn.app.ui.admin.SimulationEcran
import fr.overlearn.app.ui.admin.SuiviDEcran
import fr.overlearn.app.ui.admin.TextesLegauxEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.admin.ChampsDeFamilleDeTest
import fr.overlearn.core.admin.ChampsDeTexteLegal
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatDeSimulation
import fr.overlearn.core.admin.EtatsDesFormules
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.RedactionDeFamilleDeTest
import fr.overlearn.core.admin.RedactionDeTexteLegal
import fr.overlearn.core.admin.ReglageDuProduit
import fr.overlearn.core.admin.VersionLegale
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LE SUIVI ET LE SYSTÈME, SUR UN VRAI APPAREIL (lot A5).
 *
 * Aucun serveur : un état fabriqué, et le nom de chaque geste noté. Publier un texte
 * légal, inviter ou supprimer s'arrêtent donc à la note : rien n'atteint un projet réel.
 */
class SuiviEcransTest {

    @get:Rule
    val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[$key]]"
        override fun containsKey(key: String): Boolean = true
    }

    private val appels = mutableListOf<String>()
    private val json = Json { ignoreUnknownKeys = true }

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

    private fun amener(liste: String, etiquette: String) =
        regle.onNodeWithTag(liste).performScrollToNode(hasTestTag(etiquette))

    private fun noeud(etiquette: String) = regle.onNodeWithTag(etiquette)

    // -------------------------------------------------------------- familles

    private var familles by mutableStateOf(EtatDesFamilles())

    private fun poserLesFamilles(depart: EtatDesFamilles) {
        familles = depart
        val gestes = GestesDesFamilles(
            assurer = {},
            saisir = { familles = familles.copy(adresse = it) },
            chercher = { appels += "chercher ${familles.adresse}" },
        )
        poser { FamillesEcran(familles, "fr", null, gestes) }
    }

    @Test
    fun une_recherche_de_famille_ne_part_qu_au_bouton() {
        poserLesFamilles(EtatDesFamilles())
        noeud(EtiquettesAdmin.CHERCHER).assertIsNotEnabled()
        noeud(EtiquettesAdmin.RECHERCHE).performTextInput("parent@example.test")
        assertTrue(appels.isEmpty())
        noeud(EtiquettesAdmin.CHERCHER).performClick()
        assertEquals(listOf("chercher parent@example.test"), appels)
    }

    @Test
    fun absente_et_illisible_sont_deux_messages() {
        poserLesFamilles(EtatDesFamilles(adresse = "a@b.test", cherchee = "a@b.test"))
        noeud(EtiquettesAdmin.INTROUVABLE).assertExists()

        familles = EtatDesFamilles(
            adresse = "a@b.test", suivi = SuiviDEcran(cleDErreur = "error.generic"),
        )
        noeud(EtiquettesAdmin.INTROUVABLE).assertDoesNotExist()
        noeud(EtiquettesAdmin.ERREUR).assertExists()
    }

    // -------------------------------------------------------------- réglages

    private val reglages = json.decodeFromString<List<ReglageDuProduit>>(
        """[
          {"key":"essai","value":7,"description":"Jours",
           "editor":{"kind":"int","min":0,"max":30,"group":"billing"}},
          {"key":"limite","value":3,"description":"Enfants",
           "editor":{"kind":"int","min":1,"max":9,"group":"billing"}},
          {"key":"nouveau","value":"x","description":null,
           "editor":{"kind":"inconnu","group":"billing"}}
        ]""",
    )

    @Test
    fun un_reglage_s_enregistre_seul_et_un_genre_inconnu_n_a_pas_de_champ() {
        var etat by mutableStateOf(
            EtatDesReglages(
                entree = EntreeDAdministration.REGLAGES,
                reglages = reglages,
                formulaire = ReglageDuProduit.formulaire(reglages),
            ),
        )
        val gestes = GestesDesReglages(
            assurer = {},
            actualiser = {},
            saisir = { etat = etat.copy(formulaire = it) },
            enregistrer = { appels += "enregistrer $it" },
        )
        poser { ReglagesDuProduitEcran(etat, gestes) { appels += "entree ${it.name}" } }

        val liste = EtiquettesAdmin.REGLAGES
        amener(liste, EtiquettesAdmin.enregistrer("essai"))
        noeud(EtiquettesAdmin.enregistrer("essai")).assertIsNotEnabled()
        noeud(EtiquettesAdmin.champ("essai")).performTextInput("1")
        noeud(EtiquettesAdmin.enregistrer("essai")).assertIsEnabled().performClick()
        amener(liste, EtiquettesAdmin.enregistrer("limite"))
        noeud(EtiquettesAdmin.enregistrer("limite")).assertIsNotEnabled()
        assertEquals(listOf("enregistrer essai"), appels)

        amener(liste, EtiquettesAdmin.ligne("nouveau"))
        noeud(EtiquettesAdmin.champ("nouveau")).assertDoesNotExist()
        noeud(EtiquettesAdmin.enregistrer("nouveau")).assertDoesNotExist()
    }

    // --------------------------------------------------------- textes légaux

    private val versions = json.decodeFromString<List<VersionLegale>>(
        """[
          {"id":"brouillon","doc_type":"terms","version":"2","title":{"fr":"Titre"},
           "body":{"fr":"Corps"},"published_at":null},
          {"id":"enligne","doc_type":"terms","version":"1","title":{"fr":"Titre"},
           "body":{"fr":"Corps"},"published_at":"2026-12-01T10:00:00Z"}
        ]""",
    )
    private var legal by mutableStateOf(EtatDesTextesLegaux())

    private fun poserLesTextesLegaux(depart: EtatDesTextesLegaux) {
        legal = depart
        val gestes = GestesDesTextesLegaux(
            assurer = {},
            actualiser = {},
            nouvelle = { appels += "nouvelle" },
            ouvrir = { appels += "ouvrir $it" },
            retour = { appels += "retour" },
            saisir = { legal = legal.copy(formulaire = it) },
            annulerLaSaisie = { legal = legal.copy(formulaire = legal.formulaire?.annuler()) },
            enregistrer = { appels += "enregistrer" },
            publier = { appels += "publier" },
        )
        poser { TextesLegauxEcran(legal, "fr", null, gestes) }
    }

    @Test
    fun une_version_publiee_ne_s_ouvre_pas() {
        poserLesTextesLegaux(EtatDesTextesLegaux(versions = versions))
        amener(EtiquettesAdmin.TEXTES_LEGAUX, EtiquettesAdmin.ligne("enligne"))
        noeud(EtiquettesAdmin.modifier("enligne")).assertDoesNotExist()
        amener(EtiquettesAdmin.TEXTES_LEGAUX, EtiquettesAdmin.modifier("brouillon"))
        noeud(EtiquettesAdmin.modifier("brouillon")).performClick()
        assertEquals(listOf("ouvrir brouillon"), appels)
    }

    @Test
    fun publier_attend_l_enregistrement_puis_se_confirme() {
        poserLesTextesLegaux(
            EtatDesTextesLegaux(
                versions = versions,
                ouvert = "brouillon",
                formulaire = RedactionDeTexteLegal.formulaire(versions.first()),
            ),
        )
        noeud(EtiquettesAdmin.champ(ChampsDeTexteLegal.TITRE)).performScrollTo()
            .performTextInput("Autre ")
        noeud(EtiquettesAdmin.PUBLIER).performScrollTo().assertIsNotEnabled()
        noeud(EtiquettesAdmin.MOTIF).assertExists()

        regle.runOnIdle { legal = legal.copy(formulaire = legal.formulaire?.annuler()) }
        noeud(EtiquettesAdmin.PUBLIER).performScrollTo().assertIsEnabled().performClick()
        assertTrue(appels.isEmpty())
        noeud(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals(listOf("publier"), appels)
    }

    // -------------------------------------------------------------- formules

    private val formule = json.decodeFromString<FormuleDAbonnement>(
        """{"id":"f1","code":"mensuel","name":{"fr":"Mensuel"},"features":{"fr":[]},
            "amount_cents":999,"currency":"eur","billing_interval":"month","trial_days":7,
            "is_active":true,"is_demo":false,"sort_order":1,
            "stripe_lookup_key":"mensuel","stripe_price_id":null}""",
    )

    private fun poserLesFormules(etat: EtatDesFormules, avecSite: Boolean = true) {
        val gestes = GestesDesFormules(
            assurer = {},
            actualiser = {},
            nouvelle = { appels += "nouvelle" },
            ouvrir = { appels += "ouvrir $it" },
            retour = {},
            saisir = {},
            annulerLaSaisie = {},
            enregistrer = {},
            resynchroniser = { appels += "aligner $it" },
            mettreEnVente = { id, oui -> appels += "vente $id $oui" },
            deplacer = { id, haut -> appels += "deplacer $id $haut" },
            supprimer = { appels += "supprimer $it" },
        )
        poser { FormulesEcran(etat, "fr", avecSite, gestes) }
    }

    @Test
    fun un_etat_stripe_illisible_se_dit_et_ne_propose_pas_l_alignement() {
        poserLesFormules(EtatDesFormules(formules = listOf(formule), etats = EtatsDesFormules()))
        amener(EtiquettesAdmin.FORMULES, EtiquettesAdmin.ligne("f1"))
        noeud(EtiquettesAdmin.etatStripe("f1"))
            .assertTextEquals("[[admin.plans.state.unknown]]")
        noeud(EtiquettesAdmin.resynchroniser("f1")).assertDoesNotExist()
    }

    @Test
    fun une_formule_retenue_par_la_base_ne_se_supprime_pas() {
        poserLesFormules(
            EtatDesFormules(
                formules = listOf(formule),
                motifs = mapOf("f1" to "motif"),
                etats = EtatsDesFormules(),
            ),
        )
        amener(EtiquettesAdmin.FORMULES, EtiquettesAdmin.ligne("f1"))
        noeud(EtiquettesAdmin.supprimer("f1")).assertIsNotEnabled()
        noeud(EtiquettesAdmin.MOTIF_DE_SUPPRESSION).assertExists()
        // Seule de sa liste : ni plus haut, ni plus bas.
        noeud(EtiquettesAdmin.monter("f1")).assertDoesNotExist()
        noeud(EtiquettesAdmin.descendre("f1")).assertDoesNotExist()
    }

    // ---------------------------------------------------------------- équipe

    private val membres = json.decodeFromString<List<MembreDEquipe>>(
        """[{"user_id":"m1","email":"admin@example.test","role":"admin",
             "since":"2026-12-01T10:00:00Z"}]""",
    )

    private fun poserLEquipe(etat: EtatDesMembres, avecSite: Boolean = true) {
        val gestes = GestesDesMembres(
            assurer = {},
            actualiser = {},
            saisir = {},
            inviter = { appels += "inviter" },
            retirer = { appels += "retirer ${it.id}" },
        )
        poser { MembresEcran(etat, "fr", null, avecSite, gestes) }
    }

    @Test
    fun retirer_un_role_se_confirme() {
        poserLEquipe(EtatDesMembres(membres = membres))
        noeud(EtiquettesAdmin.DERNIER_ADMIN).assertExists()
        noeud(EtiquettesAdmin.supprimer("m1")).performScrollTo().performClick()
        assertTrue(appels.isEmpty())
        noeud(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals(listOf("retirer m1"), appels)
    }

    @Test
    fun l_invitation_attend_une_liste_lue() {
        poserLEquipe(EtatDesMembres(membres = null))
        noeud(EtiquettesAdmin.INVITER).performScrollTo().assertIsNotEnabled()
    }

    @Test
    fun sans_adresse_de_site_l_invitation_disparait_et_l_ecran_dit_pourquoi() {
        poserLEquipe(EtatDesMembres(membres = membres), avecSite = false)
        noeud(EtiquettesAdmin.SANS_SITE).assertExists()
        noeud(EtiquettesAdmin.INVITER).assertDoesNotExist()
    }

    // ------------------------------------------------------------ simulation

    private fun poserLaSimulation(depart: EtatDesSimulations, partie: Boolean = true) {
        var etat by mutableStateOf(depart)
        val gestes = GestesDeSimulation(
            assurer = {},
            actualiser = {},
            retour = {},
            nouvelleFamille = { appels += "nouvelle" },
            saisirLaFamille = { etat = etat.copy(creation = it) },
            // Les longueurs, jamais les valeurs : un secret ne va pas dans un compte rendu.
            creer = { motDePasse, code ->
                appels += "creer ${motDePasse.length} ${code.length}"
                partie
            },
            saisirUnDecalage = {},
            deplacerLHeure = {},
            revenirALHeureReelle = {},
            remettreAZero = {},
            supprimerLaDemonstration = { appels += "supprimer la démonstration" },
            voirLEnfant = {},
        )
        poser { SimulationEcran(etat, "fr", null, true, gestes) }
    }

    private val ouverte = EtatDeSimulation(ouverte = true)

    @Test
    fun outils_fermes_l_ecran_ne_montre_que_sa_phrase() {
        poserLaSimulation(EtatDesSimulations(outils = EtatDeSimulation(ouverte = false)))
        noeud(EtiquettesAdmin.SIMULATION_FERMEE).assertExists()
        noeud(EtiquettesAdmin.NOUVEAU).assertDoesNotExist()
        noeud(EtiquettesAdmin.RETIRER_LA_DEMO).assertDoesNotExist()
        noeud(EtiquettesAdmin.ACTUALISER).assertDoesNotExist()
    }

    @Test
    fun retirer_la_demonstration_se_confirme() {
        poserLaSimulation(EtatDesSimulations(outils = ouverte, familles = emptyList()))
        amener(EtiquettesAdmin.SIMULATION, EtiquettesAdmin.RETIRER_LA_DEMO)
        noeud(EtiquettesAdmin.RETIRER_LA_DEMO).performClick()
        assertTrue(appels.isEmpty())
        noeud(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals(listOf("supprimer la démonstration"), appels)
    }

    private val creation = EtatDesSimulations(
        outils = ouverte,
        familles = emptyList(),
        creation = RedactionDeFamilleDeTest.formulaire(1),
    )

    private fun taperLesSecrets() {
        noeud(EtiquettesAdmin.champ(ChampsDeFamilleDeTest.MOT_DE_PASSE)).performScrollTo()
            .performTextInput("a".repeat(LONGUEUR_DU_MOT_DE_PASSE))
        noeud(EtiquettesAdmin.champ(ChampsDeFamilleDeTest.CODE_PARENTAL)).performScrollTo()
            .performTextInput("0".repeat(LONGUEUR_DU_CODE))
        noeud(EtiquettesAdmin.ENREGISTRER).performClick()
    }

    @Test
    fun les_deux_secrets_s_effacent_des_que_la_demande_part() {
        poserLaSimulation(creation)
        taperLesSecrets()
        noeud(EtiquettesAdmin.ENREGISTRER).performClick()
        assertEquals(listOf("creer 12 4", "creer 0 0"), appels)
    }

    @Test
    fun une_demande_mal_remplie_ne_part_pas_et_garde_la_saisie() {
        poserLaSimulation(creation, partie = false)
        taperLesSecrets()
        noeud(EtiquettesAdmin.ENREGISTRER).performClick()
        assertEquals(listOf("creer 12 4", "creer 12 4"), appels)
    }

    private companion object {
        const val LONGUEUR_DU_MOT_DE_PASSE = 12
        const val LONGUEUR_DU_CODE = 4
    }
}
