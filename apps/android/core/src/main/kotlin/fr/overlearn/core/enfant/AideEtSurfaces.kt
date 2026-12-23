package fr.overlearn.core.enfant

/**
 * LES NUMÉROS D'AIDE, ET LEUR ORDRE EST UNE DÉCISION.
 *
 * L'enfance en danger d'abord, la prévention du suicide ensuite, les urgences
 * médicales en dernier. Ils sont écrits l'un après l'autre plutôt que produits
 * par une boucle, pour que cet ordre se lise dans le code et qu'aucune clé ne
 * soit fabriquée à l'exécution.
 *
 * AUCUNE PORTE PARENTALE DEVANT CES NUMÉROS, et c'est le web qui l'a tranché
 * (`apps/web/app/enfant/aide/page.tsx`) : demander un code à un enfant qui veut
 * appeler le 119, ce serait lui opposer l'adulte dont il cherche peut-être à
 * parler. Rien n'est journalisé, aucune tentative n'est stockée, personne n'est
 * prévenu. L'application ne détecte pas la détresse d'un enfant, parce que
 * détecter sans personne pour lire serait une promesse qu'on ne tient pas.
 *
 * Le numéro et sa description sont DEUX CLÉS distinctes : `tel:` ne supporte ni
 * espace ni tiret, et le libellé doit rester lisible et traduisible. Une seule
 * chaîne découpée par un `split` ferait dépendre un numéro d'urgence de la
 * ponctuation d'une traduction.
 */
public data class LigneDAide(
    val cleDuNumero: String,
    val cleDeLIntitule: String,
    val etiquetteDeTest: String,
)

public val LIGNES_DAIDE: List<LigneDAide> = listOf(
    LigneDAide("help.line.119.number", "help.line.119.what", "aide.numero.119"),
    LigneDAide("help.line.3114.number", "help.line.3114.what", "aide.numero.3114"),
    LigneDAide("help.line.15.number", "help.line.15.what", "aide.numero.15"),
)

/**
 * UN NUMÉRO COMPOSABLE, OU RIEN.
 *
 * Un numéro d'urgence ne contient que des chiffres. Si une traduction y met
 * autre chose, on ne compose pas un numéro approximatif : la carte garde son
 * texte, qui reste lisible et recopiable. C'est la règle d'iOS, mot pour mot.
 */
public fun numeroComposable(texte: String): String? =
    texte.takeIf { it.isNotEmpty() && it.all { c -> c in '0'..'9' } }

/**
 * LES SURFACES DU MODE ENFANT, ET CELLE QUI PASSE DEVANT.
 *
 * L'aide d'abord, le choix d'une matière ensuite, l'accueil sinon. L'ordre
 * n'est pas cosmétique : si un enfant demande l'aide pendant qu'un autre écran
 * est ouvert, l'autre écran attend.
 *
 * L'AIDE EST UN ÉTAT DE VUE, PAS UN ÉTAT DE MODÈLE, et c'est le seul du mode
 * enfant. Elle ne lit rien : elle doit s'ouvrir même quand le modèle est en
 * erreur ou l'appareil hors ligne. Un enfant qui cherche un numéro ne doit pas
 * dépendre d'un appel réseau qui vient d'échouer.
 */
public enum class SurfaceEnfant {
    ACCUEIL,
    CHOIX_DE_MATIERE,
    SERIE,

    /** La bibliothèque de l'onglet « Cours » : textes et leçons. */
    COURS,

    /** Une ressource ouverte, page après page. */
    LECTURE,

    /**
     * LE TEXTE D'UNE QUESTION, RELU PENDANT LA SÉRIE.
     *
     * C'est le même lecteur paginé que `LECTURE`, mais ce n'est pas la même
     * surface, et la différence est le retour : d'ici, on revient AUX
     * QUESTIONS, pas à la bibliothèque — il n'y en a pas d'ouverte. La série
     * attend DERRIÈRE, exactement comme la bibliothèque attend derrière une
     * ressource ouverte.
     */
    RELECTURE,

    /** « Mes progrès » : les chiffres, la série, les badges, « à revoir ». */
    PROGRES,

    /** La galerie des badges, gagnés et à gagner. */
    BADGES,

    /** L'éditeur d'avatar. */
    AVATAR,

    /**
     * « MON CONFORT DE LECTURE » — le thème et le confort, réglés par l'enfant
     * AVANT d'ouvrir un texte (lot A10).
     *
     * C'est une surface à part et non un panneau du lecteur : le panneau du
     * lecteur vit DERRIÈRE une ressource ouverte, donc il n'existe pas tant
     * que l'enfant n'a rien ouvert — et c'est justement l'ordre inverse de
     * celui qu'un enfant dys a besoin de suivre.
     */
    CONFORT,
    AIDE,
    ;

    public companion object {
        /**
         * L'AIDE PASSE DEVANT TOUT, y compris devant une série en cours : un
         * enfant qui a besoin du 119 ne doit pas avoir à finir sa question.
         *
         * La série passe devant le choix de matière, parce qu'elle en vient.
         */
        public fun depuis(
            aideOuverte: Boolean,
            choixOuvert: Boolean,
            serieOuverte: Boolean = false,
            coursOuverts: Boolean = false,
            lectureOuverte: Boolean = false,
            progresOuverts: Boolean = false,
            badgesOuverts: Boolean = false,
            avatarOuvert: Boolean = false,
            confortOuvert: Boolean = false,
            /**
             * UNE RELECTURE N'EXISTE PAS SANS SÉRIE, et c'est vérifié ici
             * plutôt que promis ailleurs : sans série derrière, « revenir aux
             * questions » ne mènerait à aucune question. Un état resté à vrai
             * après la fin d'une série ne peut donc pas ouvrir un lecteur
             * orphelin.
             */
            relectureOuverte: Boolean = false,
        ): SurfaceEnfant = when {
            aideOuverte -> AIDE
            // LES BADGES PASSENT DEVANT LA PROGRESSION, parce qu'on y va
            // depuis elle : « Voir tous les badges » ouvre la galerie, et le
            // retour ramène aux progrès, pas à l'accueil.
            badgesOuverts -> BADGES
            avatarOuvert -> AVATAR
            confortOuvert -> CONFORT
            progresOuverts -> PROGRES
            // LA LECTURE PASSE DEVANT LA BIBLIOTHÈQUE, parce qu'elle en vient :
            // la liste reste ouverte DERRIÈRE la ressource, et le retour y
            // ramène sans la relire.
            lectureOuverte -> LECTURE
            coursOuverts -> COURS
            // LA RELECTURE PASSE DEVANT LA SÉRIE, parce qu'elle en vient : la
            // série reste ouverte DERRIÈRE le texte, et le retour y ramène à la
            // même question, sans la relancer.
            serieOuverte && relectureOuverte -> RELECTURE
            serieOuverte -> SERIE
            choixOuvert -> CHOIX_DE_MATIERE
            else -> ACCUEIL
        }
    }
}

/**
 * CE QUE LE RETOUR ARRIÈRE SYSTÈME FAIT, SURFACE PAR SURFACE (ADR 0072).
 *
 * La règle qui compte : **le retour ne fait jamais sortir du mode enfant**. À
 * la racine du mode enfant il met l'application en arrière-plan, comme le
 * bouton d'accueil — pas `finish()`, parce qu'un enfant qui appuie par réflexe
 * pendant une lecture perdrait sa page, et parce qu'au relancement la machine
 * d'aiguillage le ramènera de toute façon en mode enfant.
 *
 * Et depuis la porte du code (la sortie), le retour ramène EN MODE ENFANT,
 * jamais au-delà : la porte est une destination, pas un passage.
 */
public enum class EffetDuRetour {
    /** Revenir à l'accueil de l'élève. */
    REVENIR_A_L_ACCUEIL,

    /**
     * Revenir à la bibliothèque.
     *
     * Depuis une ressource ouverte, le retour ramène à la LISTE et non à
     * l'accueil : un enfant qui ferme un texte veut presque toujours en ouvrir
     * un autre, et le renvoyer à l'accueil lui ferait refaire deux gestes.
     */
    REVENIR_AUX_COURS,

    /**
     * Revenir à la progression.
     *
     * La galerie des badges s'ouvre depuis « Mes progrès » : le retour y
     * ramène, pour la même raison que la lecture ramène à la bibliothèque.
     */
    REVENIR_AUX_PROGRES,

    /**
     * Revenir à la question qu'on était en train de lire.
     *
     * Depuis un texte relu PENDANT une série, le retour système fait exactement
     * ce que fait le bouton « Revenir aux questions » : il referme le texte et
     * rien d'autre. La série n'est ni close ni relancée, la question est la
     * même, et la réponse cochée est toujours cochée. Un geste de retour qui
     * aurait refermé la série aurait fait perdre à l'enfant son travail pour
     * avoir voulu relire — et c'est un défaut que seule une vraie main trouve.
     */
    REVENIR_AUX_QUESTIONS,

    /** Mettre la tâche en arrière-plan : il n'y a rien derrière l'accueil. */
    METTRE_EN_ARRIERE_PLAN,
    ;

    public companion object {
        public fun depuis(surface: SurfaceEnfant): EffetDuRetour = when (surface) {
            SurfaceEnfant.ACCUEIL -> METTRE_EN_ARRIERE_PLAN
            SurfaceEnfant.LECTURE -> REVENIR_AUX_COURS
            SurfaceEnfant.RELECTURE -> REVENIR_AUX_QUESTIONS
            SurfaceEnfant.BADGES -> REVENIR_AUX_PROGRES
            SurfaceEnfant.CHOIX_DE_MATIERE,
            SurfaceEnfant.SERIE,
            SurfaceEnfant.COURS,
            SurfaceEnfant.PROGRES,
            SurfaceEnfant.AVATAR,
            // Le confort s'ouvre DEPUIS l'accueil, et le retour y ramène : il
            // n'y a rien derrière lui, contrairement au panneau du lecteur,
            // qui ramène au texte qu'on lisait.
            SurfaceEnfant.CONFORT,
            SurfaceEnfant.AIDE,
            -> REVENIR_A_L_ACCUEIL
        }
    }
}

/**
 * LES QUATRE ONGLETS DU MODE ENFANT, ceux du web (`ChildShell`).
 *
 * L'onglet se DÉDUIT de la surface, il ne se retient pas à côté : deux états
 * finiraient par ne plus dire la même chose, et la barre mentirait.
 */
public enum class OngletEnfant(public val code: String, public val cle: String) {
    ACCUEIL("accueil", "nav.tab.home"),
    EXERCICES("exercices", "nav.tab.exercises"),
    COURS("cours", "nav.tab.courses"),
    PROGRES("progres", "nav.tab.progress"),
    ;

    public companion object {
        /**
         * L'onglet actif, ou `null` quand l'écran n'a PAS de barre : on lit
         * sans quatre façons de sortir sous le texte.
         */
        public fun depuis(surface: SurfaceEnfant): OngletEnfant? = when (surface) {
            SurfaceEnfant.LECTURE,
            SurfaceEnfant.RELECTURE,
            -> null

            SurfaceEnfant.CHOIX_DE_MATIERE,
            SurfaceEnfant.SERIE,
            -> EXERCICES

            SurfaceEnfant.COURS -> COURS
            SurfaceEnfant.PROGRES -> PROGRES

            SurfaceEnfant.ACCUEIL,
            SurfaceEnfant.AIDE,
            SurfaceEnfant.BADGES,
            SurfaceEnfant.AVATAR,
            SurfaceEnfant.CONFORT,
            -> ACCUEIL
        }
    }
}
