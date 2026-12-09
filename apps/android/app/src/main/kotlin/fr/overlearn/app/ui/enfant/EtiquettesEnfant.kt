package fr.overlearn.app.ui.enfant

/**
 * LES NOMS QUE LA RECETTE CHERCHE À L'ÉCRAN.
 *
 * Mêmes raisons qu'`EtiquettesParent` : en `debug`, ces étiquettes deviennent
 * des `resource-id` qu'UiAutomator retrouve, et le script de recette ne
 * mentionne aucune coordonnée.
 */
public object EtiquettesEnfant {
    public const val ACCUEIL: String = "enfant.accueil"
    public const val SALUTATION: String = "enfant.salutation"
    public const val CARTE_DU_JOUR: String = "enfant.duJour"
    public const val FAIT_AUJOURD_HUI: String = "enfant.duJour.fait"
    public const val COMMENCER: String = "enfant.commencer"
    public const val MATIERES: String = "enfant.matieres"
    public const val AIDE_OUVRIR: String = "enfant.aide.ouvrir"
    public const val SORTIR: String = "enfant.sortir"
    public const val ERREUR: String = "enfant.erreur"
    public const val CHARGEMENT: String = "enfant.chargement"

    public const val CHOIX: String = "enfant.choix"
    public const val CHOIX_FERMER: String = "enfant.choix.fermer"
    public const val POSITIONNEMENT: String = "enfant.positionnement"
    public const val MUR_D_ACCES: String = "enfant.mur"
    public fun matiere(code: String): String = "enfant.matiere.$code"
    public fun offre(code: String): String = "enfant.offre.$code"

    public const val AIDE: String = "enfant.aide"
    public const val AIDE_FERMER: String = "enfant.aide.fermer"

    public const val SORTIE_VERROU: String = "enfant.sortie.verrou"

    // ------------------------------------------------------ le lecteur (A3b)

    public const val SERIE: String = "serie"
    public const val SERIE_COMPTEUR: String = "serie.compteur"
    public const val SERIE_CONSIGNE: String = "serie.consigne"
    public const val SERIE_ESSAIS_RESTANTS: String = "serie.essaisRestants"
    public const val SERIE_VALIDER: String = "serie.valider"
    public const val SERIE_TERMINER: String = "serie.terminer"
    public const val SERIE_INFO: String = "serie.info"
    public const val SERIE_VERDICT: String = "serie.verdict"
    public const val SERIE_BONNE_REPONSE: String = "serie.bonneReponse"
    public const val SERIE_EXPLICATION: String = "serie.explication"
    public const val SERIE_SUIVANT: String = "serie.suivant"
    public const val SERIE_FIN: String = "serie.fin"
    public const val SERIE_SCORE: String = "serie.score"
    public const val SERIE_FELICITATIONS: String = "serie.felicitations"
    public const val SERIE_POSITIONNEMENT_SANS_EFFET: String = "serie.positionnementSansEffet"
    public const val SERIE_RETOUR_ACCUEIL: String = "serie.retourAccueil"
    public fun choix(id: String): String = "serie.choix.$id"
}
