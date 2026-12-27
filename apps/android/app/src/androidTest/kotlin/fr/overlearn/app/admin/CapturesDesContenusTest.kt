package fr.overlearn.app.admin

import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import org.junit.Assert.assertFalse
import org.junit.Test

/** L'entrée dans l'administration, son menu, et les contenus. Jumeau : `AdminUITests`. */
internal class CapturesDesContenusTest : ParcoursDAdministration() {

    private fun ouvrirLaListe(entree: EntreeDAdministration) {
        ouvrirLAdministration()
        entrer(entree, EtiquettesAdmin.CONTENUS)
    }

    // --------------------------------------------------------------- la porte

    @Test
    fun un_code_faux_n_ouvre_pas_l_administration() {
        lancer()
        capturer("admin-porte")
        presenterLaCle(FausseEquipe.MAUVAIS_CODE)
        voir(EtiquettesAdmin.ERREUR)
        capturer("admin-code-refuse")
        assertFalse(existe(EtiquettesAdmin.TABLEAU))
        presenterLaCle()
        attendre(EtiquettesAdmin.tuile("publie"))
        voir(EtiquettesAdmin.SUCCES)
        capturerTout("admin-tableau-1")
    }

    @Test
    fun une_premiere_cle_s_inscrit() {
        lancer(equipe = FausseEquipe(cles = 0))
        attendre(EtiquettesAdmin.INSCRIRE)
        capturer("admin-sans-cle")
        toucher(EtiquettesAdmin.INSCRIRE)
        attendre(EtiquettesAdmin.SECRET)
        capturerProtege("admin-inscription")
        remplir(EtiquettesAdmin.CODE, FausseEquipe.BON_CODE)
        toucher(EtiquettesAdmin.CONFIRMER)
        attendre(EtiquettesAdmin.TABLEAU)
    }

    // ---------------------------------------------------------------- le menu

    @Test
    fun le_menu_montre_toutes_ses_entrees() {
        ouvrirLAdministration()
        toucher(EtiquettesAdmin.OUVRIR_LE_MENU)
        attendre(EtiquettesAdmin.MENU)
        capturerTout("admin-menu-haut", bas = "admin-menu-bas")
        EntreeDAdministration.entries.forEach { amener(EtiquettesAdmin.entree(it)) }
    }

    @Test
    fun l_assistance_ne_voit_que_ses_entrees() {
        ouvrirLAdministration(RoleDEquipe.ASSISTANCE)
        attendre(EtiquettesAdmin.FAMILLES)
        toucher(EtiquettesAdmin.OUVRIR_LE_MENU)
        attendre(EtiquettesAdmin.MENU)
        assertFalse(existe(EtiquettesAdmin.entree(EntreeDAdministration.ACCUEIL)))
        assertFalse(existe(EtiquettesAdmin.entree(EntreeDAdministration.EQUIPE)))
        capturer("admin-menu-assistance")
        toucher(EtiquettesAdmin.entree(EntreeDAdministration.SECURITE))
        attendre(EtiquettesAdmin.INSCRIRE)
        capturer("admin-securite")
        toucher(EtiquettesAdmin.retirer(1))
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-securite-a-retirer")
        toucher(EtiquettesAdmin.CONFIRMATION)
        // Plus de clé : la porte se referme.
        attendreLaFin(EtiquettesAdmin.OUVRIR_LE_MENU)
        attendre(EtiquettesAdmin.INSCRIRE)
    }

    // ----------------------------------------------------------- les contenus

    @Test
    fun un_exercice_se_modifie() {
        ouvrirLaListe(EntreeDAdministration.EXERCICES)
        attendreLaLigne(EtiquettesAdmin.ligne("ex-1"))
        capturerTout("admin-exercices-haut", bas = "admin-exercices-bas")
        toucher(EtiquettesAdmin.modifier("ex-1"))
        attendre(EtiquettesAdmin.PUBLIABLE)
        capturerTout("admin-exercice-1")
        remplirLeChamp(ChampsDeContenu.choix(3), "Il fait très froid.")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-exercice-enregistre")
    }

    @Test
    fun un_nombre_ouvre_la_liste_filtree() {
        ouvrirLAdministration()
        toucher(EtiquettesAdmin.compte(EntiteDeContenu.EXERCICE, StatutDeContenu.PUBLIE))
        amener(EtiquettesAdmin.ligne("ex-2"))
        assertFalse(existe(EtiquettesAdmin.ligne("ex-1")))
        capturer("admin-exercices-publies")
    }

    @Test
    fun un_exercice_se_cree_depuis_le_tableau_de_bord() {
        ouvrirLAdministration()
        toucher(EtiquettesAdmin.raccourci(EntreeDAdministration.EXERCICES))
        attendre(EtiquettesAdmin.FICHE)
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.ERREUR)
        capturer("admin-exercice-refuse")
        remplirLeChamp(ChampsDeContenu.CONSIGNE, "Que choisir ?")
        // Quitter l'écran ne perd pas ce qui est tapé.
        toucher(EtiquettesAdmin.RETOUR)
        toucher(EtiquettesAdmin.NOUVEAU)
        attendre(EtiquettesAdmin.FICHE)
        amener(EtiquettesAdmin.champ(ChampsDeContenu.CONSIGNE))
        capturer("admin-exercice-repris")
        remplirLeChamp(ChampsDeContenu.choix(0), "Un")
        remplirLeChamp(ChampsDeContenu.choix(1), "Deux")
        remplirLeChamp(ChampsDeContenu.EXPLICATION, "Parce que.")
        toucher(EtiquettesAdmin.ENREGISTRER)
        attendre(EtiquettesAdmin.SUPPRIMER)
        voir(EtiquettesAdmin.SUCCES)
        capturer("admin-exercice-cree")
    }

    @Test
    fun l_apercu_montre_l_ecran_de_l_enfant() {
        ouvrirLaListe(EntreeDAdministration.EXERCICES)
        toucher(EtiquettesAdmin.modifier("ex-1"))
        toucher(EtiquettesAdmin.OUVRIR_L_APERCU)
        attendre(EtiquettesEnfant.SERIE)
        capturer("admin-apercu-exercice")
    }

    @Test
    fun l_historique_se_restaure() {
        ouvrirLaListe(EntreeDAdministration.EXERCICES)
        toucher(EtiquettesAdmin.historique("ex-1"))
        amener(EtiquettesAdmin.restaurer(2))
        capturer("admin-historique")
        toucher(EtiquettesAdmin.restaurer(2))
        voir(EtiquettesAdmin.SUCCES)
    }

    @Test
    fun un_brouillon_se_supprime() {
        ouvrirLaListe(EntreeDAdministration.EXERCICES)
        toucher(EtiquettesAdmin.modifier("ex-1"))
        toucher(EtiquettesAdmin.SUPPRIMER)
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-exercice-a-supprimer")
        toucher(EtiquettesAdmin.CONFIRMATION)
        attendre(EtiquettesAdmin.CONTENUS)
        voir(EtiquettesAdmin.SUCCES)
        amener(EtiquettesAdmin.ligne("ex-3"))
        assertFalse(existe(EtiquettesAdmin.ligne("ex-1")))
    }

    @Test
    fun un_texte_sa_date_et_son_apercu() {
        ouvrirLaListe(EntreeDAdministration.TEXTES)
        attendreLaLigne(EtiquettesAdmin.ligne("txt-1"))
        capturerTout("admin-textes")
        toucher(EtiquettesAdmin.modifier("txt-1"))
        // Le motif vient de la base, et se lit avant de toucher « Publier ».
        attendre(EtiquettesAdmin.MOTIF)
        capturerTout("admin-texte-1")
        toucher(EtiquettesAdmin.DATE)
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-date-jour", boiteDeMaterial = true)
        toucher(EtiquettesAdmin.CONFIRMATION)
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-date-heure")
        toucher(EtiquettesAdmin.ANNULER)
        toucher(EtiquettesAdmin.OUVRIR_L_APERCU)
        attendre(EtiquettesEnfant.LECTURE_TEXTE)
        capturer("admin-apercu-texte")
    }

    @Test
    fun une_lecon_et_son_apercu() {
        ouvrirLaListe(EntreeDAdministration.LECONS)
        attendreLaLigne(EtiquettesAdmin.ligne("lec-1"))
        capturerTout("admin-lecons")
        toucher(EtiquettesAdmin.modifier("lec-1"))
        // Publiée : la base refuserait de la supprimer, et le dit.
        attendre(EtiquettesAdmin.MOTIF_DE_SUPPRESSION)
        capturerTout("admin-lecon-1")
        toucher(EtiquettesAdmin.OUVRIR_L_APERCU)
        attendre(EtiquettesEnfant.LECTURE_TEXTE)
        capturer("admin-apercu-lecon")
    }
}
