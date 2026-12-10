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

    /**
     * « RELIRE LE TEXTE » (A9) — et son ABSENCE est ce qui se vérifie le plus.
     *
     * Une question sans texte ne porte pas ce lien : c'est le cas que la
     * recette doit pouvoir constater sans lire une capture, parce qu'un lien
     * mort ne se distingue pas d'un lien vivant sur une image.
     */
    public const val SERIE_RELIRE: String = "serie.relire"

    // ----------------------------------------- l'onglet « Cours » (A4)

    public const val COURS: String = "cours"
    public const val COURS_FERMER: String = "cours.fermer"
    public const val COURS_VIDE: String = "cours.vide"
    /**
     * LA BANDE « REPRENDRE » EST SUR L'ACCUEIL, comme sur le web et sur iOS.
     * Elle vivait dans l'onglet « Cours », juste au-dessus de la bibliothèque
     * qui contient déjà les mêmes ressources : l'enfant voyait deux fois la
     * même carte (relevé en recette A5).
     */
    public const val ACCUEIL_REPRENDRE: String = "enfant.reprendre"
    public const val ACCUEIL_REPRENDRE_VIDE: String = "enfant.reprendre.vide"
    public const val COURS_AVANCEMENT: String = "cours.avancement"
    public const val COURS_FILTRE_TOUT: String = "cours.filtre.tout"
    public const val COURS_FILTRE_TEXTES: String = "cours.filtre.textes"
    public const val COURS_FILTRE_LECONS: String = "cours.filtre.lecons"
    public const val COURS_MATIERE_TOUT: String = "cours.matiere.tout"
    public fun coursMatiere(code: String): String = "cours.matiere.$code"

    /**
     * UNE RESSOURCE PAR SON IDENTIFIANT COMPOSÉ (`text:<uuid>`), parce qu'un
     * texte et une leçon peuvent porter le même UUID : ce sont deux tables.
     */
    public fun ressource(id: String): String = "cours.ressource.$id"

    // ---------------------------------------------------- le lecteur (A4)

    public const val LECTURE: String = "lecture"
    public const val LECTURE_FERMER: String = "lecture.fermer"
    public const val LECTURE_COMPTEUR: String = "lecture.compteur"
    public const val LECTURE_SECTION: String = "lecture.section"
    public const val LECTURE_TEXTE: String = "lecture.texte"
    public const val LECTURE_SUIVANTE: String = "lecture.suivante"
    public const val LECTURE_PRECEDENTE: String = "lecture.precedente"
    public const val LECTURE_REGLAGES: String = "lecture.reglages"
    public const val LECTURE_FIN: String = "lecture.fin"

    /**
     * LA COMMANDE DE VOIX, ET SON ABSENCE (A8).
     *
     * Deux étiquettes et non une : « le bouton Écouter est absent » et « la
     * phrase qui explique pourquoi » sont deux constats différents, et c'est
     * justement le chemin sans moteur vocal qu'une recette oublie de regarder.
     * Un seul nom ne permettrait pas de distinguer un écran qui a perdu son
     * bouton d'un écran qui dit franchement qu'il n'a pas de voix.
     */
    public const val LECTURE_VOIX: String = "lecture.voix"
    public const val LECTURE_VOIX_ABSENTE: String = "lecture.voix.absente"

    /**
     * « REVENIR AUX QUESTIONS » (A9) : le lecteur ouvert DEPUIS une série.
     *
     * Étiquette distincte de `LECTURE_FERMER`, parce que les deux sorties ne
     * mènent pas au même endroit — la bibliothèque d'un côté, la question en
     * cours de l'autre. Une seule étiquette pour les deux aurait laissé la
     * recette croire qu'elle vérifiait un retour alors qu'elle vérifiait
     * l'autre.
     */
    public const val LECTURE_RETOUR_AUX_QUESTIONS: String = "lecture.retourAuxQuestions"

    /**
     * LA COUPURE DE PARAGRAPHE PORTE UNE ÉTIQUETTE, et c'est volontaire : le
     * défaut relevé en recette iOS (« longtemps.Au rayon ») ne se voit pas dans
     * un test qui ne lit que du texte. Un test instrumenté compte ces
     * séparateurs, donc une régression se voit sans relire une capture.
     */
    public const val LECTURE_COUPURE: String = "lecture.coupure"

    /** Un mot touchable, par son RANG parmi les mots (les blancs n'en ont pas). */
    public fun mot(rang: Int): String = "lecture.mot.$rang"

    public const val REGLAGES: String = "lecture.confort"
    public const val REGLAGES_FERMER: String = "lecture.confort.fermer"
    public const val REGLAGE_TAILLE_MOINS: String = "lecture.confort.taille.moins"
    public const val REGLAGE_TAILLE_PLUS: String = "lecture.confort.taille.plus"
    public const val REGLAGE_INTERLIGNE_MOINS: String = "lecture.confort.interligne.moins"
    public const val REGLAGE_INTERLIGNE_PLUS: String = "lecture.confort.interligne.plus"
    public const val REGLAGE_LETTRES_MOINS: String = "lecture.confort.lettres.moins"
    public const val REGLAGE_LETTRES_PLUS: String = "lecture.confort.lettres.plus"
    public const val REGLAGE_VITESSE_MOINS: String = "lecture.confort.vitesse.moins"
    public const val REGLAGE_VITESSE_PLUS: String = "lecture.confort.vitesse.plus"
    public const val REGLAGE_POLICE: String = "lecture.confort.police"
    public const val REGLAGE_POLICE_DYS: String = "lecture.confort.police.dys"

    public const val COURS_OUVRIR: String = "enfant.cours.ouvrir"

    // ------------------- la progression, les badges et l'avatar (A5)

    public const val PROGRES: String = "progres"
    public const val PROGRES_FERMER: String = "progres.fermer"
    public const val PROGRES_VIDE: String = "progres.vide"
    public const val PROGRES_REPONDUES: String = "progres.repondues"
    public const val PROGRES_BONNES: String = "progres.bonnes"
    public const val PROGRES_SANS_AIDE: String = "progres.sansAide"
    public const val PROGRES_SERIE: String = "progres.serie"
    public const val PROGRES_ENTRAINEMENT: String = "progres.entrainement"
    public fun progresMatiere(code: String): String = "progres.matiere.$code"
    public fun aRevoir(idDeLExercice: String): String = "progres.aRevoir.$idDeLExercice"

    public const val BADGES: String = "badges"
    public const val BADGES_FERMER: String = "badges.fermer"
    public const val BADGES_VIDE: String = "badges.vide"
    public const val BADGES_COMPTE: String = "badges.compte"
    public fun badge(code: String): String = "badges.badge.$code"

    /**
     * L'ÉTAT EST DANS L'ÉTIQUETTE, pour les pastilles de l'accueil et de la
     * progression : la recette doit pouvoir distinguer « gagné » de
     * « à gagner » sans lire une couleur sur une capture.
     */
    public fun badgeGagne(code: String): String = "badges.gagne.$code"
    public fun badgeAGagner(code: String): String = "badges.aGagner.$code"

    public const val AVATAR: String = "avatar"
    public const val AVATAR_FERMER: String = "avatar.fermer"
    public const val AVATAR_APERCU: String = "avatar.apercu"
    public const val AVATAR_ENREGISTRER: String = "avatar.enregistrer"
    public const val AVATAR_BULLE: String = "avatar.bulle"
    public const val AVATAR_OUVRIR: String = "enfant.avatar.ouvrir"
    public const val BADGES_OUVRIR: String = "enfant.badges.ouvrir"
    public const val PROGRES_OUVRIR: String = "enfant.progres.ouvrir"
    public fun piece(cle: String): String = "avatar.piece.$cle"
    public fun pieceAucune(categorie: String): String = "avatar.piece.$categorie.aucune"

    public const val SUCCES: String = "enfant.succes"
}
