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

    public const val CONTENUS: String = "admin.contenus"
    public const val NOUVEAU: String = "admin.contenus.nouveau"
    public const val VIDE: String = "admin.contenus.vide"
    public const val EXPORT: String = "admin.contenus.export"
    public const val FILTRE_STATUT: String = "admin.filtre.statut"
    public const val FILTRE_MATIERE: String = "admin.filtre.matiere"
    public const val FILTRE_NIVEAU: String = "admin.filtre.niveau"
    public fun ligne(id: String): String = "admin.contenu.$id"
    public fun modifier(id: String): String = "admin.contenu.$id.modifier"
    public fun historique(id: String): String = "admin.contenu.$id.historique"
    public fun option(valeur: String): String = "admin.option.$valeur"

    public const val FICHE: String = "admin.fiche"
    public const val RETOUR: String = "admin.retour"
    public const val PUBLIABLE: String = "admin.fiche.publiable"
    public const val HISTORIQUE: String = "admin.fiche.historique"
    public const val SUPPRIMER: String = "admin.fiche.supprimer"
    public const val MOTIF_DE_SUPPRESSION: String = "admin.fiche.motifDeSuppression"
    public const val ENREGISTRER: String = "admin.fiche.enregistrer"
    public const val ANNULER_LA_SAISIE: String = "admin.fiche.annuler"
    public const val DATE: String = "admin.date"
    public const val DATE_RETIRER: String = "admin.date.retirer"
    public const val ENVOYER_UNE_IMAGE: String = "admin.fiche.envoyerUneImage"
    public const val OUVRIR_L_APERCU: String = "admin.apercu.ouvrir"
    public const val APERCU: String = "admin.apercu"

    public const val VERSIONS: String = "admin.versions"
    public const val AUCUNE_VERSION: String = "admin.versions.vide"
    public fun restaurer(numero: Int): String = "admin.versions.$numero.restaurer"

    public const val REFERENTIEL: String = "admin.referentiel"
    public const val ENFANTS: String = "admin.referentiel.enfants"
    public fun publiePourPersonne(cle: String): String = "admin.referentiel.$cle.ferme"
    public fun monter(cle: String): String = "admin.referentiel.$cle.monter"
    public fun descendre(cle: String): String = "admin.referentiel.$cle.descendre"
    public fun supprimer(cle: String): String = "admin.referentiel.$cle.supprimer"

    public const val LIBELLES: String = "admin.libelles"
    public const val RECHERCHE: String = "admin.libelles.recherche"
    public const val CHERCHER: String = "admin.libelles.chercher"
    public const val REFERENCE_FRANCAISE: String = "admin.libelles.francais"
    public const val RIEN_NE_MANQUE: String = "admin.libelles.rienNeManque"
    public fun manquant(cle: String): String = "admin.libelles.manquant.$cle"

    public const val SITE: String = "admin.site"
    public const val VOIR_LE_SITE: String = "admin.site.voir"
    public const val BANDEAU: String = "admin.site.bandeau"
    public const val ENREGISTRER_LE_BANDEAU: String = "admin.site.bandeau.enregistrer"
    public fun groupe(code: String): String = "admin.site.groupe.$code"
}
