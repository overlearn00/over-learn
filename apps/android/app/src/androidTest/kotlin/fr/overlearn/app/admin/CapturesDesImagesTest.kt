package fr.overlearn.app.admin

import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.RoleDEquipe
import org.junit.Assert.assertFalse
import org.junit.Test

/** Les images, l'import et l'export. Jumeau : `AdminMediaImportUITests`. */
internal class CapturesDesImagesTest : ParcoursDAdministration() {

    private fun ouvrirLesImages(role: RoleDEquipe = RoleDEquipe.ADMIN) {
        ouvrirLAdministration(role)
        entrer(EntreeDAdministration.MEDIAS, EtiquettesAdmin.IMAGES)
    }

    // ------------------------------------------------------------- les images

    @Test
    fun une_image_s_envoie() {
        ouvrirLesImages()
        // Son fichier n'est plus au stockage : une phrase, pas un cadre vide.
        attendreLaLigne(EtiquettesAdmin.IMAGE_ILLISIBLE)
        capturerTout("admin-images-1")
        // Sans fichier : rien ne part, et l'écran dit quoi.
        toucher(EtiquettesAdmin.ENVOYER)
        voir(EtiquettesAdmin.ERREUR)
        capturer("admin-image-sans-fichier")
        toucher(EtiquettesAdmin.PHOTOTHEQUE)
        amener(EtiquettesAdmin.IMAGE_CHOISIE)
        assertFalse(existe(EtiquettesAdmin.ERREUR))
        remplirLeChamp(ALT, "Un cercle clair")
        amener(EtiquettesAdmin.IMAGE_CHOISIE)
        capturer("admin-image-prete")
        toucher(EtiquettesAdmin.ENVOYER)
        voir(EtiquettesAdmin.SUCCES)
        amener(EtiquettesAdmin.ligne("neuf-media"))
        assertFalse(existe(EtiquettesAdmin.IMAGE_CHOISIE))
    }

    @Test
    fun une_image_se_corrige_puis_se_supprime() {
        ouvrirLesImages()
        toucher(EtiquettesAdmin.modifier("img-1"))
        attendre(EtiquettesAdmin.PUBLIABLE)
        capturerTout("admin-image")
        remplirLeChamp(ALT, "Au marché : un étal de fruits")
        toucher(EtiquettesAdmin.ENREGISTRER)
        voir(EtiquettesAdmin.SUCCES)
        // Enregistrer ramène à la liste, comme sur le site.
        toucher(EtiquettesAdmin.modifier("img-1"))
        toucher(EtiquettesAdmin.SUPPRIMER)
        attendre(EtiquettesAdmin.CONFIRMATION)
        capturer("admin-image-a-supprimer")
        toucher(EtiquettesAdmin.CONFIRMATION)
        attendre(EtiquettesAdmin.IMAGES)
        voir(EtiquettesAdmin.SUCCES)
        amener(EtiquettesAdmin.ligne("img-2"))
        assertFalse(existe(EtiquettesAdmin.ligne("img-1")))
    }

    /** Comme sur le site : un éditeur n'a pas de bouton qui refuserait. */
    @Test
    fun un_editeur_ne_supprime_pas_d_image() {
        ouvrirLesImages(RoleDEquipe.EDITEUR)
        toucher(EtiquettesAdmin.modifier("img-1"))
        attendre(EtiquettesAdmin.PUBLIABLE)
        assertFalse(existe(EtiquettesAdmin.SUPPRIMER))
    }

    @Test
    fun l_image_d_un_texte_se_choisit_en_la_voyant() {
        ouvrirLAdministration()
        entrer(EntreeDAdministration.TEXTES, EtiquettesAdmin.CONTENUS)
        toucher(EtiquettesAdmin.modifier("txt-1"))
        toucher(EtiquettesAdmin.champ(ChampsDeContenu.IMAGE))
        attendre(EtiquettesAdmin.option("img-1"))
        capturer("admin-choix-image")
        toucher(EtiquettesAdmin.option("img-1"))
        attendreLaFin(EtiquettesAdmin.option("img-1"))
        amener(EtiquettesAdmin.champ(ChampsDeContenu.IMAGE))
        capturer("admin-image-choisie")
    }

    // ----------------------------------------------------- l'import et l'export

    @Test
    fun un_fichier_s_importe_apres_son_rapport() {
        ouvrirLAdministration()
        entrer(EntreeDAdministration.IMPORT, EtiquettesAdmin.IMPORT)
        capturerTout("admin-import-1")
        toucher(EtiquettesAdmin.fichier(TEXTE))
        amener(EtiquettesAdmin.rapport(TEXTE))
        assertFalse(existe(EtiquettesAdmin.enLigne(TEXTE)))
        amener(EtiquettesAdmin.ligneRefusee(TEXTE, 0))
        // Ce qui serait modifié en ligne se lit avant le bouton.
        toucher(EtiquettesAdmin.mettreAJour(TEXTE))
        amener(EtiquettesAdmin.enLigne(TEXTE))
        amener(EtiquettesAdmin.importer(TEXTE))
        capturer("admin-import-rapport")
        toucher(EtiquettesAdmin.importer(TEXTE))
        amener(EtiquettesAdmin.resultat(TEXTE))
        assertFalse(existe(EtiquettesAdmin.importer(TEXTE)))
        capturer("admin-import-resultat")
    }

    @Test
    fun l_export_dit_ce_qui_n_entre_pas_dans_le_fichier() {
        ouvrirLAdministration()
        entrer(EntreeDAdministration.IMPORT, EtiquettesAdmin.IMPORT)
        toucher(EtiquettesAdmin.modele("lesson"))
        voir(EtiquettesAdmin.SUCCES)
        toucher(EtiquettesAdmin.exporter("exercise", "csv"))
        amener(EtiquettesAdmin.EXPORT_LAISSES)
        assertFalse(existe(EtiquettesAdmin.SUCCES))
        capturer("admin-export-laisses")
        toucher(EtiquettesAdmin.EXPORTER_SANS_EUX)
        voir(EtiquettesAdmin.SUCCES)
        amener(EtiquettesAdmin.exporter("lesson", "csv"))
        capturer("admin-export")
    }

    private companion object {
        const val ALT = "alt"
        const val TEXTE = "text"
    }
}
