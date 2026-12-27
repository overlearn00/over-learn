package fr.overlearn.app.admin

import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.admin.SiteViewModel
import fr.overlearn.core.admin.ChampsDeReferentiel
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.StatutDeContenu
import org.junit.Assert.assertFalse
import org.junit.Test

/** Listes de référence, textes d'interface et site. Jumeau : `AdminReferenceUITests`. */
internal class CapturesDesReferencesTest : ParcoursDAdministration() {

    private fun ouvrir(
        entree: EntreeDAdministration,
        ecran: String = EtiquettesAdmin.REFERENTIEL,
    ) {
        ouvrirLAdministration()
        entrer(entree, ecran)
    }

    @Test
    fun une_matiere_se_renomme_et_les_niveaux_se_lisent() {
        ouvrir(EntreeDAdministration.MATIERES)
        attendreLaLigne(EtiquettesAdmin.ligne("francais"))
        capturerTout("admin-matieres")
        toucher(EtiquettesAdmin.modifier("maths"))
        attendre(EtiquettesAdmin.FICHE)
        remplirLeChamp(ChampsDeReferentiel.LIBELLE, "")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.ERREUR)
        attendre(EtiquettesAdmin.reproche(ChampsDeReferentiel.LIBELLE))
        capturerTout("admin-matiere-refusee")
        remplirLeChamp(ChampsDeReferentiel.LIBELLE, "Les maths")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-matiere-enregistree")

        entrer(EntreeDAdministration.NIVEAUX, EtiquettesAdmin.REFERENTIEL)
        attendreLaLigne(EtiquettesAdmin.ligne("cm1"))
        capturerTout("admin-niveaux")
        toucher(EtiquettesAdmin.modifier("cm1"))
        attendre(EtiquettesAdmin.ENFANTS)
        capturerTout("admin-niveau")
    }

    @Test
    fun un_theme_se_cree() {
        ouvrir(EntreeDAdministration.THEMES)
        attendreLaLigne(EtiquettesAdmin.ligne("vie-quotidienne"))
        capturerTout("admin-themes")
        toucher(EtiquettesAdmin.NOUVEAU)
        remplirLeChamp(ChampsDeReferentiel.IDENTIFIANT, "la-mer")
        remplirLeChamp(ChampsDeReferentiel.LIBELLE, "La mer")
        capturerTout("admin-theme-nouveau")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.SUCCES)
        // Enregistrer ramène à la liste, et l'identifiant ne se change plus.
        toucher(EtiquettesAdmin.modifier("la-mer"))
        attendre(EtiquettesAdmin.champ(ChampsDeReferentiel.LIBELLE))
        assertFalse(existe(EtiquettesAdmin.champ(ChampsDeReferentiel.IDENTIFIANT)))
    }

    @Test
    fun un_badge_sa_condition_et_son_motif() {
        ouvrir(EntreeDAdministration.BADGES)
        attendreLaLigne(EtiquettesAdmin.ligne("trois-jours"))
        capturerTout("admin-badges-1")
        toucher(EtiquettesAdmin.modifier("as-des-maths"))
        attendre(EtiquettesAdmin.champ(ChampsDeReferentiel.TAUX))
        capturerTout("admin-badge-1")
        toucher(EtiquettesAdmin.RETOUR)
        toucher(EtiquettesAdmin.modifier("or"))
        // La base dit pourquoi, et l'écran n'invente pas de condition.
        attendre(EtiquettesAdmin.MOTIF)
        assertFalse(existe(EtiquettesAdmin.champ(ChampsDeReferentiel.COMBIEN)))
    }

    @Test
    fun une_piece_d_avatar_se_publie() {
        ouvrir(EntreeDAdministration.AVATAR)
        attendreLaLigne(EtiquettesAdmin.ligne("lunettes"))
        capturerTout("admin-avatar")
        assertFalse(existe(EtiquettesAdmin.NOUVEAU))
        toucher(
            EtiquettesAdmin.vers(StatutDeContenu.PUBLIE), EtiquettesAdmin.ligne("lunettes"),
        )
        voir(EtiquettesAdmin.SUCCES)
    }

    @Test
    fun une_question_se_deplace_et_se_supprime() {
        ouvrir(EntreeDAdministration.QUESTIONS)
        attendreLaLigne(EtiquettesAdmin.ligne("faq-1"))
        capturerTout("admin-questions")
        toucher(EtiquettesAdmin.descendre("faq-1"))
        voir(EtiquettesAdmin.SUCCES)
        amener(EtiquettesAdmin.ligne("faq-2"))
        capturer("admin-question-descendue")
        toucher(EtiquettesAdmin.supprimer("faq-2"))
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-question-a-supprimer")
        toucher(EtiquettesAdmin.CONFIRMATION)
        attendreLaFin(EtiquettesAdmin.ligne("faq-2"))
        voir(EtiquettesAdmin.SUCCES)
        toucher(EtiquettesAdmin.modifier("faq-1"))
        attendre(EtiquettesAdmin.FICHE)
        capturerTout("admin-question")
    }

    // -------------------------------------- les textes d'interface et le site

    @Test
    fun un_texte_du_site_se_corrige() {
        ouvrir(EntreeDAdministration.SITE, EtiquettesAdmin.SITE)
        attendreLaLigne(EtiquettesAdmin.VOIR_LE_SITE)
        capturerTout("admin-site-1")
        toucher(EtiquettesAdmin.groupe("hero"))
        toucher(EtiquettesAdmin.modifier("welcome.intro"))
        attendre(EtiquettesAdmin.champ(SiteViewModel.CHAMP))
        capturerTout("admin-texte-interface")
        remplirLeChamp(SiteViewModel.CHAMP, "Bonjour, un compte pour le parent.")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.SUCCES)
    }

    @Test
    fun un_texte_se_cherche_et_montre_son_historique() {
        ouvrir(EntreeDAdministration.LIBELLES, EtiquettesAdmin.LIBELLES)
        attendreLaLigne(EtiquettesAdmin.ligne("common.cancel"))
        capturerTout("admin-textes-interface-1")
        remplir(EtiquettesAdmin.RECHERCHE, "save")
        toucher(EtiquettesAdmin.CHERCHER)
        attendreLaFin(EtiquettesAdmin.ligne("common.cancel"))
        amener(EtiquettesAdmin.modifier("common.save"))
        capturer("admin-textes-interface-recherche")
        toucher(EtiquettesAdmin.modifier("common.save"))
        attendre(EtiquettesAdmin.champ(SiteViewModel.CHAMP))
        capturerTout("admin-texte-interface-historique")
    }
}
