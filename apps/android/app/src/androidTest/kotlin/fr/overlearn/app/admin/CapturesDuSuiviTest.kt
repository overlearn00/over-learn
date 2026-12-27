package fr.overlearn.app.admin

import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.core.admin.ChampsDeFormule
import fr.overlearn.core.admin.ChampsDeTexteLegal
import fr.overlearn.core.admin.ChampsDInvitation
import fr.overlearn.core.admin.ChampsDeFamilleDeTest
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.RoleDEquipe
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

/**
 * Familles, journal, réglages, textes légaux, formules, équipe et simulation. Jumeau :
 * `AdminOfficeUITests`. Aucune capture ne montre un mot de passe ou un code parental
 * rempli, même fictif, et aucun parcours ne publie de texte légal.
 */
internal class CapturesDuSuiviTest : ParcoursDAdministration() {

    private fun ouvrir(
        entree: EntreeDAdministration,
        ecran: String,
        equipe: FausseEquipe = FausseEquipe(),
    ) {
        ouvrirLAdministration(equipe = equipe)
        entrer(entree, ecran)
    }

    @Test
    fun une_famille_se_cherche_par_son_adresse() {
        ouvrirLAdministration(RoleDEquipe.ASSISTANCE)
        attendre(EtiquettesAdmin.FAMILLES)
        capturer("admin-familles")
        remplir(EtiquettesAdmin.RECHERCHE, "personne@exemple.test")
        // Rien ne part pendant la frappe.
        assertFalse(existe(EtiquettesAdmin.INTROUVABLE))
        toucher(EtiquettesAdmin.CHERCHER)
        amener(EtiquettesAdmin.INTROUVABLE)
        capturer("admin-famille-introuvable")
        remplir(EtiquettesAdmin.RECHERCHE, "parent@exemple.test")
        assertFalse(existe(EtiquettesAdmin.INTROUVABLE))
        toucher(EtiquettesAdmin.CHERCHER)
        amener(EtiquettesAdmin.DOSSIER)
        capturerTout("admin-famille")
    }

    @Test
    fun le_journal_ne_montre_jamais_une_cle() {
        ouvrir(EntreeDAdministration.JOURNAL, EtiquettesAdmin.JOURNAL)
        attendreLaLigne(EtiquettesAdmin.action("journal-1"))
        capturerTout("admin-journal")
        amener(EtiquettesAdmin.action("journal-3"))
        capturer("admin-journal-action-inconnue")
    }

    @Test
    fun chaque_reglage_s_enregistre_seul() {
        ouvrir(EntreeDAdministration.REGLAGES, EtiquettesAdmin.REGLAGES)
        attendreLaLigne(EtiquettesAdmin.champ(QUESTIONS_PAR_JOUR))
        capturerTout("admin-reglages", bas = "admin-reglages-bas")
        remplirLeChamp(QUESTIONS_PAR_JOUR, "12")
        toucher(EtiquettesAdmin.enregistrer(QUESTIONS_PAR_JOUR))
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-reglage-enregistre")
        // Une nature inconnue se lit, et ne s'enregistre pas.
        amener(EtiquettesAdmin.ligne("feature_x"))
        assertFalse(existe(EtiquettesAdmin.enregistrer("feature_x")))
    }

    @Test
    fun une_saisie_empeche_de_publier_un_texte_legal() {
        ouvrir(EntreeDAdministration.TEXTES_LEGAUX, EtiquettesAdmin.TEXTES_LEGAUX)
        amener(EtiquettesAdmin.ligne("cgu-1"))
        // Publiée, une version n'a plus de bouton.
        assertFalse(existe(EtiquettesAdmin.modifier("cgu-1")))
        attendreLaLigne(EtiquettesAdmin.ligne("cgu-2"))
        capturerTout("admin-textes-legaux")
        toucher(EtiquettesAdmin.modifier("cgu-2"))
        attendre(EtiquettesAdmin.PUBLIER)
        capturerTout("admin-texte-legal")
        remplirLeChamp(ChampsDeTexteLegal.TITRE, "Nouvelles conditions générales")
        amener(EtiquettesAdmin.MOTIF)
        capturer("admin-texte-legal-non-enregistre")
        toucher(EtiquettesAdmin.ANNULER_LA_SAISIE)
        toucher(EtiquettesAdmin.PUBLIER)
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-texte-legal-a-publier")
        toucher(EtiquettesAdmin.ANNULER)
        attendreLaFin(EtiquettesAdmin.CONFIRMATION)
    }

    @Test
    fun une_formule_se_deplace_puis_se_modifie() {
        ouvrir(EntreeDAdministration.FORMULES, EtiquettesAdmin.FORMULES)
        attendreLaLigne(EtiquettesAdmin.ligne("formule-1"))
        capturerTout("admin-formules")
        assertFalse(existe(EtiquettesAdmin.resynchroniser("formule-1")))
        toucher(EtiquettesAdmin.monter("formule-2"))
        amener(EtiquettesAdmin.monter("formule-1"))
        assertFalse(existe(EtiquettesAdmin.monter("formule-2")))
        toucher(EtiquettesAdmin.modifier("formule-2"))
        attendre(EtiquettesAdmin.FICHE)
        capturerTout("admin-formule")
        remplirLeChamp(ChampsDeFormule.MONTANT, "neuf euros")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.ERREUR)
        capturer("admin-formule-refusee")
        remplirLeChamp(ChampsDeFormule.MONTANT, "79,90")
        toucher(EtiquettesAdmin.ENREGISTRER)
        attendre(EtiquettesAdmin.FORMULES)
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-formule-enregistree")
    }

    @Test
    fun un_membre_s_invite_puis_se_retire() {
        ouvrir(EntreeDAdministration.EQUIPE, EtiquettesAdmin.EQUIPE)
        attendreLaLigne(EtiquettesAdmin.INVITER)
        capturerTout("admin-equipe")
        remplirLeChamp(ChampsDInvitation.ADRESSE, "nouvelle@exemple.test")
        toucher(EtiquettesAdmin.champ(ChampsDInvitation.ROLE))
        attendre(EtiquettesAdmin.option("editor"))
        capturer("admin-choix-role")
        toucher(EtiquettesAdmin.option("editor"))
        toucher(EtiquettesAdmin.INVITER)
        voir(EtiquettesAdmin.SUCCES)
        toucher(EtiquettesAdmin.supprimer("membre-neuf"))
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-membre-a-retirer")
        toucher(EtiquettesAdmin.CONFIRMATION)
        attendreLaFin(EtiquettesAdmin.ligne("membre-neuf"))
        voir(EtiquettesAdmin.SUCCES)
    }

    @Test
    fun retirer_son_propre_role_quitte_l_administration() {
        ouvrir(EntreeDAdministration.EQUIPE, EtiquettesAdmin.EQUIPE)
        toucher(EtiquettesAdmin.supprimer(FausseEquipe.MOI))
        toucher(EtiquettesAdmin.CONFIRMATION)
        regle.waitUntil(timeoutMillis = 15_000) { sortie != null }
        assertEquals("role", sortie)
    }

    @Test
    fun fermee_la_simulation_ne_montre_que_sa_phrase() {
        ouvrir(
            EntreeDAdministration.SIMULATION, EtiquettesAdmin.SIMULATION,
            FausseEquipe(simulationOuverte = false),
        )
        attendre(EtiquettesAdmin.SIMULATION_FERMEE)
        assertFalse(existe(EtiquettesAdmin.NOUVEAU))
        assertFalse(existe(EtiquettesAdmin.RETIRER_LA_DEMO))
        capturer("admin-simulation-fermee")
    }

    @Test
    fun l_heure_se_deplace_et_la_vue_de_l_enfant_s_ouvre() {
        ouvrir(EntreeDAdministration.SIMULATION, EtiquettesAdmin.SIMULATION)
        attendreLaLigne(EtiquettesAdmin.ligne("famille-1"))
        capturerTout("admin-simulation")
        remplirLeChamp("famille-1", "3")
        toucher(EtiquettesAdmin.deplacerLHeure("famille-1"))
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-simulation-heure")
        toucher(EtiquettesAdmin.supprimer("famille-1"))
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-simulation-remise-a-zero")
        toucher(EtiquettesAdmin.CONFIRMATION)
        voir(EtiquettesAdmin.SUCCES)
        toucher(EtiquettesAdmin.voir("enfant-1"))
        attendre(EtiquettesAdmin.AVATAR)
        capturerTout("admin-vue-enfant")
    }

    @Test
    fun une_famille_de_test_mal_remplie_ne_part_pas() {
        ouvrir(EntreeDAdministration.SIMULATION, EtiquettesAdmin.SIMULATION)
        toucher(EtiquettesAdmin.NOUVEAU)
        attendre(EtiquettesAdmin.champ(ChampsDeFamilleDeTest.NOM))
        capturerProtege("admin-famille-de-test", toutLEcran = true)
        remplirLeChamp(ChampsDeFamilleDeTest.NOM, "Famille neuve")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.ERREUR)
        capturerProtege("admin-famille-de-test-refusee")
    }

    private companion object {
        const val QUESTIONS_PAR_JOUR = "daily_question_count"
    }
}
