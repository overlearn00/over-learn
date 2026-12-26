package fr.overlearn.app.ui.admin

import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.StatutDeContenu

/** Les noms par lesquels les tests trouvent les éléments (voir `EtiquettesParent`). */
public object EtiquettesAdmin {
    public const val SECOND_FACTEUR: String = "admin.secondFacteur"
    public const val CODE: String = "admin.secondFacteur.code"
    public const val VERIFIER: String = "admin.secondFacteur.verifier"
    public const val INSCRIRE: String = "admin.secondFacteur.inscrire"
    public const val SECRET: String = "admin.secondFacteur.secret"
    public const val COPIER: String = "admin.secondFacteur.copier"
    public const val COPIE: String = "admin.secondFacteur.copie"
    public const val CONFIRMER: String = "admin.secondFacteur.confirmer"
    public const val ANNULER: String = "admin.secondFacteur.annuler"
    public fun cle(numero: Int): String = "admin.secondFacteur.cle.$numero"
    public fun retirer(numero: Int): String = "admin.secondFacteur.retirer.$numero"

    public const val MENU: String = "admin.menu"
    public const val OUVRIR_LE_MENU: String = "admin.menu.ouvrir"
    public const val ROLE: String = "admin.role"
    public const val FACTEUR_ACTIF: String = "admin.facteurActif"
    public const val ESPACE_PARENT: String = "admin.espaceParent"
    public const val DECONNEXION: String = "admin.deconnexion"
    public fun entree(entree: EntreeDAdministration): String = "admin.menu.${entree.name}"

    public const val TABLEAU: String = "admin.tableau"
    public const val JOURNAL_VIDE: String = "admin.tableau.journalVide"
    public const val ACTUALISER: String = "admin.tableau.actualiser"
    public fun tuile(nom: String): String = "admin.tuile.$nom"
    public fun compte(entite: EntiteDeContenu, statut: StatutDeContenu): String =
        "admin.compte.${entite.code}.${statut.code}"
    public fun raccourci(entree: EntreeDAdministration): String = "admin.raccourci.${entree.name}"
    public fun lien(entree: EntreeDAdministration): String = "admin.lien.${entree.name}"
    public fun action(id: String): String = "admin.action.$id"

    public const val ERREUR: String = "admin.erreur"
    public const val SUCCES: String = "admin.succes"
    public const val CONFIRMATION: String = "admin.confirmation"
    public const val MOTIF: String = "admin.motif"
    public fun vers(statut: StatutDeContenu): String = "admin.vers.${statut.code}"
    public fun reproche(champ: String): String = "admin.reproche.$champ"
    public fun champ(champ: String): String = "admin.champ.$champ"
    public const val PIED_DE_LISTE: String = "admin.liste.pied"
}
