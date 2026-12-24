package fr.overlearn.app.ui.enfant

import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.OngletEnfant
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.TailleNommee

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

    /** L'écran qui attend un nouvel essai, quand le profil n'a pas pu être relu. */
    public const val REPRISE: String = "enfant.reprise"
    public const val REPRISE_REESSAYER: String = "enfant.reprise.reessayer"

    public const val CHOIX: String = "enfant.choix"
    public const val CHOIX_FERMER: String = "enfant.choix.fermer"
    public const val POSITIONNEMENT: String = "enfant.positionnement"
    public const val MUR_D_ACCES: String = "enfant.mur"
    public fun matiere(code: String): String = "enfant.matiere.$code"
    public fun offre(code: String): String = "enfant.offre.$code"

    /**
     * UNE MATIÈRE SANS EXERCICE MONTRABLE, par son code. La carte existe —
     * cacher l'anglais ferait croire que l'anglais n'est pas dans le produit —
     * et c'est sa PHRASE qui dit le vide.
     */
    public fun offreVide(code: String): String = "enfant.offre.$code.vide"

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
     * L'ILLUSTRATION, ET SON ATTENTE, PORTENT CHACUNE UNE ÉTIQUETTE (L).
     *
     * Deux étiquettes et non une, parce que la recette doit pouvoir distinguer
     * « l'image est là » de « l'image arrive » SANS lire une capture : c'est
     * précisément la confusion qui a laissé passer une roue de chargement pour
     * une preuve, le 2026-12-09.
     *
     * L'ABSENCE N'A PAS D'ÉTIQUETTE, et c'est voulu : pas d'illustration et
     * échec de chargement se rendent de la même façon — rien. Une étiquette
     * posée sur le vide serait un cadre invisible, donc une place réservée.
     */
    public const val LECTURE_ILLUSTRATION: String = "lecture.illustration"
    public const val LECTURE_ILLUSTRATION_ATTENTE: String = "lecture.illustration.attente"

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

    /**
     * LES DEUX GESTES D'UN CRAN, NOMMÉS PAR LE CRAN LUI-MÊME (lot A10).
     *
     * Les noms sont EXACTEMENT ceux que la recette cherche déjà
     * (`lecture.confort.taille.plus`, …) : `scripts/recette-android.sh` les
     * écrit en clair, et les renommer aurait cassé une recette sans qu'un
     * compilateur le dise. Ce qui change est qu'ils sont désormais FABRIQUÉS à
     * partir de `CranDeConfort`, donc un cran ajouté dans `:core` apporte ses
     * étiquettes, et un cran retiré emporte les siennes.
     *
     * LE MÊME NOM SUR LES DEUX ÉCRANS DE CONFORT, et c'est voulu : c'est le
     * même contrôle, et les deux écrans ne sont jamais à l'écran ensemble. Le
     * rendu du texte fait déjà ainsi (`mot(rang)`).
     */
    public fun cranMoins(cran: CranDeConfort): String = "lecture.confort.${cran.code}.moins"

    public fun cranPlus(cran: CranDeConfort): String = "lecture.confort.${cran.code}.plus"

    public val REGLAGE_TAILLE_MOINS: String = cranMoins(CranDeConfort.TAILLE)
    public val REGLAGE_TAILLE_PLUS: String = cranPlus(CranDeConfort.TAILLE)
    public val REGLAGE_INTERLIGNE_MOINS: String = cranMoins(CranDeConfort.INTERLIGNE)
    public val REGLAGE_INTERLIGNE_PLUS: String = cranPlus(CranDeConfort.INTERLIGNE)
    public val REGLAGE_LETTRES_MOINS: String = cranMoins(CranDeConfort.LETTRES)
    public val REGLAGE_LETTRES_PLUS: String = cranPlus(CranDeConfort.LETTRES)
    public val REGLAGE_VITESSE_MOINS: String = cranMoins(CranDeConfort.VITESSE)
    public val REGLAGE_VITESSE_PLUS: String = cranPlus(CranDeConfort.VITESSE)
    public const val REGLAGE_POLICE: String = "lecture.confort.police"
    public const val REGLAGE_POLICE_DYS: String = "lecture.confort.police.dys"

    // ------------------------- l'écran de réglages de l'enfant (A10)

    /**
     * L'ÉCRAN QUE L'ENFANT OUVRE DEPUIS SON ACCUEIL, avant d'ouvrir un texte.
     *
     * Préfixe `enfant.confort` et non `lecture.confort` : ce n'est pas le
     * panneau du lecteur, il ne vit pas derrière une ressource ouverte, et une
     * recette doit pouvoir dire DUQUEL des deux elle parle. Les étiquettes des
     * crans, elles, sont communes aux deux — c'est le même contrôle.
     */
    public const val CONFORT: String = "enfant.confort"
    public const val CONFORT_OUVRIR: String = "enfant.confort.ouvrir"
    public const val CONFORT_FERMER: String = "enfant.confort.fermer"
    public const val CONFORT_THEME: String = "enfant.confort.theme"
    public const val CONFORT_POLICES: String = "enfant.confort.polices"

    /**
     * LA PHRASE D'EXEMPLE — l'étiquette la plus utile de cet écran.
     *
     * C'est par elle qu'une épreuve MESURE que l'aperçu suit le réglage : la
     * hauteur du nœud grandit quand l'interligne grandit. Sans étiquette, cela
     * ne se vérifierait qu'à l'œil, sur deux captures.
     */
    public fun confortTaille(taille: TailleNommee): String =
        "enfant.confort.taille.${taille.code}"
    public const val CHANGER_D_ENFANT: String = "enfant.changer"
    public const val ONGLETS: String = "enfant.onglets"
    public fun onglet(onglet: OngletEnfant): String = "enfant.onglet.${onglet.code}"
    public const val CONFORT_APERCU: String = "enfant.confort.apercu"

    public const val CONFORT_VOIX: String = "enfant.confort.voix"
    public const val CONFORT_VOIX_ABSENTE: String = "enfant.confort.voix.absente"

    /** Un thème proposé, par sa clé de stockage (`auto` / `light` / `dark`). */
    public fun confortTheme(mode: ModeDeTheme): String = "enfant.confort.theme.${mode.cle}"

    /** Une police proposée, par son code (`lexend` / `atkinson` / `opendyslexic`). */
    public fun confortPolice(police: PoliceDeLecture): String =
        "enfant.confort.police.${police.code}"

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

    /**
     * LES VIDES QUI SE NOMMENT ONT CHACUN LEUR ÉTIQUETTE (lot A11).
     *
     * Deux captures de vides différents se ressemblent beaucoup — un rail sans
     * badge et une galerie sans badge sont deux phrases grises sur un fond
     * chaud. La recette doit pouvoir les distinguer par le CONTENU de l'arbre
     * et non par le poids d'une image, et c'est ce que ces étiquettes donnent.
     */
    public const val BADGES_RAIL_VIDE: String = "badges.rail.vide"
    public const val CARTE_DU_JOUR_VIDE: String = "enfant.duJour.vide"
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
