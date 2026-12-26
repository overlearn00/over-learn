package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextContains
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
import fr.overlearn.app.ui.admin.EtatDesReferentiels
import fr.overlearn.app.ui.admin.EtatDuSite
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.GestesDeReferentiel
import fr.overlearn.app.ui.admin.GestesDuSite
import fr.overlearn.app.ui.admin.LibellesEcran
import fr.overlearn.app.ui.admin.ReferentielsEcran
import fr.overlearn.app.ui.admin.SiteEcran
import fr.overlearn.app.ui.admin.SiteViewModel
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.admin.ChampsDeReferentiel
import fr.overlearn.core.admin.ComptesDesNiveaux
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GroupeDuSite
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LibelleDInterface
import fr.overlearn.core.admin.LibelleManquant
import fr.overlearn.core.admin.LigneDeCouverture
import fr.overlearn.core.admin.RedactionDeReferentiel
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LES LISTES DE RÉFÉRENCE, LES TEXTES D'INTERFACE ET LE SITE, SUR UN VRAI APPAREIL
 * (lot A3). Aucun serveur : un état fabriqué, et le nom de chaque geste noté.
 */
class ReferentielsEcransTest {

    @get:Rule
    val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[$key]]"
        override fun containsKey(key: String): Boolean = true
    }

    private val appels = mutableListOf<String>()
    private var etat by mutableStateOf(EtatDesReferentiels())
    private var site by mutableStateOf(EtatDuSite())

    private val gestes = GestesDeReferentiel(
        assurer = {},
        actualiser = { appels += "actualiser" },
        nouveau = { appels += "nouveau" },
        ouvrir = { appels += "ouvrir $it" },
        retour = { appels += "retour" },
        saisir = { etat = etat.copy(formulaire = it) },
        annulerLaSaisie = { etat = etat.copy(formulaire = etat.formulaire?.annuler()) },
        enregistrer = { appels += "enregistrer" },
        changerLeStatut = { cle, vers -> appels += "$cle vers ${vers.code}" },
        deplacer = { cle, versLeHaut -> appels += "$cle ${if (versLeHaut) "monte" else "descend"}" },
        supprimer = { appels += "supprimer $it" },
    )

    private val gestesDuSite = GestesDuSite(
        assurer = {},
        actualiser = { appels += "actualiser" },
        chercher = { appels += "chercher $it" },
        changerDeLangue = { appels += "langue ${it.code}" },
        ouvrir = { cle, depuisLeSite -> appels += "ouvrir $cle $depuisLeSite" },
        retour = { appels += "retour" },
        saisir = { site = site.copy(formulaire = it) },
        annulerLaSaisie = {},
        enregistrer = { appels += "enregistrer" },
        deplier = { site = site.copy(groupe = it) },
        choisirLeBandeau = { appels += "bandeau $it" },
        enregistrerLeBandeau = { appels += "enregistrer le bandeau" },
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

    private fun poserLaReference(depart: EtatDesReferentiels) {
        etat = depart
        poser { ReferentielsEcran(depart.referentiel!!, etat, RoleDEquipe.ADMIN, "fr", gestes) }
    }

    private fun poserLeSite(depart: EtatDuSite, role: RoleDEquipe = RoleDEquipe.ADMIN) {
        site = depart
        poser {
            SiteEcran(site, role, "fr", "https://site.example.test", gestesDuSite) {
                appels += "entree ${it.name}"
            }
        }
    }

    private fun poserLesLibelles(depart: EtatDuSite) {
        site = depart
        poser {
            LibellesEcran(site, "fr", null, gestesDuSite) { appels += "entree ${it.name}" }
        }
    }

    private fun amener(liste: String, etiquette: String) =
        regle.onNodeWithTag(liste).performScrollToNode(hasTestTag(etiquette))

    private fun ouvrirUneFiche(
        referentiel: Referentiel,
        fiche: FicheDeReferentiel,
        comptes: ComptesDesNiveaux = ComptesDesNiveaux(),
    ) = EtatDesReferentiels(
        referentiel = referentiel,
        fiches = listOf(fiche),
        comptes = comptes,
        ouvert = fiche.cle,
        formulaire = RedactionDeReferentiel.formulaire(referentiel, fiche),
    )

    private val question = FicheDeReferentiel(
        id = "q1",
        question = mapOf("fr" to "Combien ?"),
        answer = mapOf("fr" to "Rien."),
        status = "draft",
    )

    // --------------------------------------------------- listes de référence

    @Test
    fun une_question_se_deplace_et_se_supprime_apres_confirmation() {
        poserLaReference(
            EtatDesReferentiels(referentiel = Referentiel.QUESTION, fiches = listOf(question)),
        )
        val liste = EtiquettesAdmin.REFERENTIEL
        listOf(EtiquettesAdmin.monter("q1"), EtiquettesAdmin.descendre("q1")).forEach {
            amener(liste, it)
            regle.onNodeWithTag(it).performClick()
        }
        amener(liste, EtiquettesAdmin.supprimer("q1"))
        regle.onNodeWithTag(EtiquettesAdmin.supprimer("q1")).performClick()
        assertEquals(listOf("q1 monte", "q1 descend"), appels)
        regle.onNodeWithTag(EtiquettesAdmin.CONFIRMATION).performClick()
        assertEquals("supprimer q1", appels.last())
    }

    @Test
    fun une_question_que_la_base_garde_dit_pourquoi() {
        poserLaReference(
            EtatDesReferentiels(
                referentiel = Referentiel.QUESTION,
                fiches = listOf(question),
                motifs = mapOf("q1" to "motif"),
            ),
        )
        amener(EtiquettesAdmin.REFERENTIEL, EtiquettesAdmin.MOTIF_DE_SUPPRESSION)
        regle.onNodeWithTag(EtiquettesAdmin.supprimer("q1")).assertIsNotEnabled()
    }

    @Test
    fun une_matiere_ou_une_piece_d_avatar_ne_se_cree_pas() {
        poserLaReference(
            EtatDesReferentiels(
                referentiel = Referentiel.AVATAR,
                fiches = listOf(
                    FicheDeReferentiel(key = "rond", category = "skin", status = "draft"),
                ),
            ),
        )
        regle.onNodeWithTag(EtiquettesAdmin.NOUVEAU).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesAdmin.modifier("rond")).assertDoesNotExist()

        etat = EtatDesReferentiels(referentiel = Referentiel.AVATAR, fiches = emptyList())
        amener(EtiquettesAdmin.REFERENTIEL, EtiquettesAdmin.VIDE)
    }

    @Test
    fun fermer_un_niveau_rappelle_les_enfants_ou_dit_qu_on_ne_sait_pas() {
        val cp = FicheDeReferentiel(code = "cp", label = mapOf("fr" to "CP"), cycle = "primaire")
        poserLaReference(ouvrirUneFiche(Referentiel.NIVEAU, cp))
        regle.onNodeWithTag(EtiquettesAdmin.ENFANTS)
            .assertTextEquals("[[admin.home.kpi.unavailable]]")

        etat = etat.copy(comptes = ComptesDesNiveaux.depuis(null, emptyList()))
        regle.onNodeWithTag(EtiquettesAdmin.ENFANTS)
            .assertTextEquals("[[admin.level.children.count]]")
    }

    @Test
    fun un_niveau_ferme_avec_du_contenu_le_dit() {
        val ferme = FicheDeReferentiel(code = "cp", cycle = "primaire", estPropose = false)
        poserLaReference(
            EtatDesReferentiels(
                referentiel = Referentiel.NIVEAU,
                fiches = listOf(ferme),
                comptes = ComptesDesNiveaux.depuis(
                    listOf(
                        LigneDeCouverture(
                            matiere = "maths",
                            niveau = "cp",
                            exercicesPublies = 1,
                            ressourcesPubliees = 0,
                            exercicesEnAttente = 0,
                            ressourcesEnAttente = 0,
                        ),
                    ),
                    null,
                ),
            ),
        )
        amener(EtiquettesAdmin.REFERENTIEL, EtiquettesAdmin.publiePourPersonne("cp"))
    }

    @Test
    fun la_condition_d_un_badge_ne_montre_que_les_champs_de_son_genre() {
        poserLaReference(
            EtatDesReferentiels(
                referentiel = Referentiel.BADGE,
                fiches = emptyList(),
                estUneCreation = true,
                formulaire = RedactionDeReferentiel.formulaire(Referentiel.BADGE, null),
            ),
        )
        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeReferentiel.COMBIEN)).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeReferentiel.TAUX)).assertDoesNotExist()

        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeReferentiel.GENRE))
            .performScrollTo().performClick()
        regle.onNodeWithTag(EtiquettesAdmin.option("subject_mastery")).performClick()
        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeReferentiel.TAUX)).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.champ(ChampsDeReferentiel.COMBIEN))
            .assertDoesNotExist()
    }

    @Test
    fun un_refus_garde_ce_qui_est_tape() {
        poserLaReference(ouvrirUneFiche(Referentiel.QUESTION, question))
        val champ = ChampsDeReferentiel.reponse(LangueDEdition.ANGLAIS)
        regle.onNodeWithTag(EtiquettesAdmin.champ(champ)).performScrollTo()
            .performTextInput("Nothing.")

        etat = etat.copy(formulaire = etat.formulaire?.refuser("error.generic"))
        regle.onNodeWithTag(EtiquettesAdmin.ERREUR).assertExists()
        assertEquals("Nothing.", etat.formulaire!![champ])
    }

    // ----------------------------------------------------- textes d'interface

    @Test
    fun une_recherche_part_au_bouton_et_un_texte_manquant_s_ouvre() {
        poserLesLibelles(
            EtatDuSite(
                entree = EntreeDAdministration.LIBELLES,
                langue = LangueDEdition.ANGLAIS,
                libelles = emptyList(),
                manquants = listOf(LibelleManquant("a.b")),
            ),
        )
        val liste = EtiquettesAdmin.LIBELLES
        amener(liste, EtiquettesAdmin.RECHERCHE)
        regle.onNodeWithTag(EtiquettesAdmin.RECHERCHE).performTextInput("oui, (non)")
        assertTrue(appels.isEmpty())
        amener(liste, EtiquettesAdmin.CHERCHER)
        regle.onNodeWithTag(EtiquettesAdmin.CHERCHER).performClick()
        amener(liste, EtiquettesAdmin.manquant("a.b"))
        regle.onNodeWithTag(EtiquettesAdmin.manquant("a.b")).performClick()
        assertEquals(listOf("chercher oui, (non)", "ouvrir a.b false"), appels)
    }

    @Test
    fun un_texte_montre_le_francais_et_ramene_au_site() {
        poserLesLibelles(
            EtatDuSite(
                entree = EntreeDAdministration.LIBELLES,
                langue = LangueDEdition.ANGLAIS,
                ouvert = "site.hero.title",
                depuisLeSite = true,
                francais = LibelleDInterface("site.hero.title", "Bonjour"),
                formulaire = FormulaireDEquipe(mapOf(SiteViewModel.CHAMP to "")),
            ),
        )
        regle.onNodeWithTag(EtiquettesAdmin.REFERENCE_FRANCAISE).assertExists()
        regle.onNodeWithTag(EtiquettesAdmin.RETOUR).performScrollTo().performClick()
        assertEquals(listOf("entree SITE"), appels)
    }

    // ------------------------------------------------------------ site public

    private val siteLu = EtatDuSite(
        entree = EntreeDAdministration.SITE,
        textes = listOf(LibelleDInterface("site.hero.title", "Bonjour")),
    )

    @Test
    fun une_page_se_deplie_et_mene_au_texte() {
        poserLeSite(siteLu)
        val liste = EtiquettesAdmin.SITE
        val groupe = EtiquettesAdmin.groupe(GroupeDuSite.BANDEAU.code)
        val texte = EtiquettesAdmin.modifier("site.hero.title")
        regle.onNodeWithTag(texte).assertDoesNotExist()

        amener(liste, groupe)
        regle.onNodeWithTag(groupe).performClick()
        amener(liste, texte)
        regle.onNodeWithTag(texte).performClick()
        // Dans cet ordre : l'entrée remet son écran à zéro, puis le texte s'ouvre.
        assertEquals(listOf("entree LIBELLES", "ouvrir site.hero.title true"), appels)
    }

    @Test
    fun un_editeur_voit_le_bandeau_sans_pouvoir_le_changer() {
        poserLeSite(siteLu, RoleDEquipe.EDITEUR)
        amener(EtiquettesAdmin.SITE, EtiquettesAdmin.lien(EntreeDAdministration.QUESTIONS))
        regle.onNodeWithTag(EtiquettesAdmin.BANDEAU).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesAdmin.ENREGISTRER_LE_BANDEAU).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesAdmin.lien(EntreeDAdministration.FORMULES))
            .assertDoesNotExist()
    }

    @Test
    fun les_formules_ne_sont_pas_encore_la() {
        poserLeSite(siteLu)
        val lien = EtiquettesAdmin.lien(EntreeDAdministration.FORMULES)
        amener(EtiquettesAdmin.SITE, lien)
        regle.onNodeWithTag(lien)
            .assertHasNoClickAction()
            .assertTextContains("[[admin.nav.notYet]]")
    }
}
