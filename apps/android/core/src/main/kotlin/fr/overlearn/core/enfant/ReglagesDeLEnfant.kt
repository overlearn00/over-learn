package fr.overlearn.core.enfant

import kotlin.math.abs

/**
 * L'ÉCRAN DE RÉGLAGES DE L'ENFANT, DÉCRIT ICI ET DESSINÉ AILLEURS (lot A10).
 *
 * POURQUOI CE FICHIER EXISTE. Le confort de lecture se règle maintenant à DEUX
 * endroits sur Android : dans le lecteur (`ReglagesDeLectureEcran`, lot A4) et
 * sur l'écran que l'enfant ouvre depuis son accueil, avant d'ouvrir un texte
 * (lot A10). Deux écrans qui proposent « taille, interligne, espacement,
 * vitesse » chacun avec sa propre liste écrite à la main, c'est deux listes qui
 * finiront par ne plus dire la même chose — et c'est l'enfant qui découvrira
 * l'écart, en ne retrouvant pas sur un écran ce qu'il avait réglé sur l'autre.
 *
 * Ce que ce fichier NE FAIT PAS, et la liste compte autant que l'autre :
 *
 *   - il ne borne RIEN. `set_reading_preferences` ramène toute valeur hors
 *     bornes, pour les trois clients à la fois (ADR 0059). Les crans ci-dessous
 *     disent QUELS réglages sont offerts, jamais jusqu'où ;
 *   - il n'écrit aucun texte. Chaque cran porte la CLÉ `ui_strings` de son
 *     titre, et `ReglagesDeLEnfantTest` vérifie que ces clés existent
 *     réellement dans le repli français du dépôt ;
 *   - il ne connaît ni Compose, ni `sp`, ni `dp` : `MetriquesDeLecture` rend des
 *     nombres, et c'est l'écran qui les pose en unités d'Android.
 */

// ---------------------------------------------------------------------------
// LES CRANS DU CONFORT
// ---------------------------------------------------------------------------

/**
 * UN CRAN RÉGLABLE DU CONFORT : son nom affiché, et son ordre.
 *
 * L'ORDRE EST CELUI D'iOS (`ComfortPanel.swift`, panneau non replié) et du web
 * (`reading-settings.tsx`) : taille, interligne, espacement des lettres,
 * vitesse de la voix. Un enfant qui passe du téléphone au site doit retrouver
 * ses réglages dans le même ordre — un ordre différent se lit comme un écran
 * différent, même quand ce sont les mêmes réglages.
 *
 * `code` sert aux étiquettes de recette (`lecture.confort.<code>.moins`), pas à
 * la base : ce que la base attend, ce sont les champs de `ConfortDeLecture`.
 */
public enum class CranDeConfort(
    public val code: String,
    public val cleDuTitre: String,
) {
    TAILLE("taille", "reading.text.size"),
    INTERLIGNE("interligne", "reading.line.height"),
    LETTRES("lettres", "reading.letter.spacing"),

    /**
     * LA VITESSE DE LA VOIX — et elle n'est plus un réglage sans objet.
     *
     * Elle était masquée sur Android tant qu'aucun moteur ne parlait : régler
     * la vitesse d'une voix muette fait croire à une application cassée. Le lot
     * A8 a posé la voix du téléphone, A9 l'a étendue à la relecture, et ce cran
     * revient donc — mais `offerts` garde la condition, parce que le cas qui
     * l'avait fait masquer existe toujours, appareil par appareil : un
     * téléphone sans moteur dans la langue d'affichage n'a pas de vitesse à
     * régler.
     */
    VITESSE("vitesse", "speech.rate"),
    ;

    public companion object {
        /** Le libellé des deux gestes, et ce que TalkBack doit en annoncer. */
        public const val CLE_MOINS: String = "reading.size.smaller"
        public const val CLE_PLUS: String = "reading.size.bigger"

        /**
         * CE QUE TALKBACK ANNONCE, et pourquoi ce n'est pas « A− ».
         *
         * « A− » est un libellé qui se VOIT : deux caractères à côté d'un titre
         * de section. Lu seul par un lecteur d'écran, il ne dit ni ce qu'il
         * réduit, ni qu'il est un bouton. Ces deux clés existent en base pour
         * cela, et iOS les pose déjà sur SES quatre crans
         * (`ComfortPanel.stepper`, `accessibilityLabel`) — y compris sur
         * l'interligne et la vitesse, où « Réduire le texte » est une
         * approximation. L'approximation est reprise TELLE QUELLE plutôt que
         * corrigée ici : un troisième texte sur Android ferait trois clients à
         * aligner le jour où Aïda tranchera, au lieu de deux.
         */
        public const val CLE_MOINS_ANNONCE: String = "reading.size.smaller.label"
        public const val CLE_PLUS_ANNONCE: String = "reading.size.bigger.label"

        /**
         * LES CRANS À MONTRER. Sans voix sur l'appareil, pas de vitesse : c'est
         * la seule condition, et elle ne dépend pas de l'écran.
         */
        public fun offerts(voixDisponible: Boolean): List<CranDeConfort> =
            entries.filter { it != VITESSE || voixDisponible }
    }
}

// ---------------------------------------------------------------------------
// CE QUE LE CONFORT FAIT AU TEXTE
// ---------------------------------------------------------------------------

/**
 * LES MÉTRIQUES D'UN TEXTE RENDU AVEC LE CONFORT EN COURS.
 *
 * `taille` et `interligne` sont dans l'unité de la taille de base reçue (des
 * `sp` quand l'appelant est Compose) ; `lettres` est un facteur de cadratin
 * (`em`), comme l'attendent `letterSpacing` côté Compose, `tracking` côté
 * SwiftUI et `letter-spacing` côté web.
 *
 * POURQUOI CE CALCUL EST ICI ET NON DANS L'ÉCRAN. Il est fait à DEUX endroits :
 * sur le texte réel et sur la phrase d'exemple de l'écran de réglages. Si les
 * deux le refaisaient chacun de son côté, l'exemple pourrait cesser de suivre
 * le texte sans que rien ne le dise — et un aperçu qui ne suit pas est pire
 * qu'une absence d'aperçu : l'enfant croit avoir réglé quelque chose. Posé ici,
 * le calcul se prouve en JVM, sans appareil (`ReglagesDeLEnfantTest`), et
 * `scripts/check-android-apercu.mjs` refuse qu'un écran en refasse un autre.
 */
public data class MetriquesDeLecture(
    val taille: Double,
    val interligne: Double,
    val lettres: Double,
)

/**
 * LES MÉTRIQUES D'UNE TAILLE DE BASE, HABILLÉE DU CONFORT.
 *
 * `tailleDeBase` est la taille du texte courant du thème — un token
 * (`typography.text.body`), jamais un nombre tapé dans un écran.
 *
 * L'INTERLIGNE EST UN MULTIPLE DE LA TAILLE AFFICHÉE, pas de la taille de base :
 * c'est ce que veut dire « interligne 1,8 », et c'est ce que font le web
 * (`line-height` sans unité) et iOS (`overlearnLeading`). Multiplier la taille
 * de base aurait resserré les lignes à mesure que l'enfant grossit le texte —
 * l'inverse exact de ce qu'il demande.
 *
 * AUCUNE BORNE ICI : une valeur hors bornes donne une métrique hors bornes, et
 * c'est voulu. L'écran affiche ce que la BASE a retenu (ADR 0059) ; borner ici
 * ferait croire à un réglage qui n'a pas été enregistré.
 */
public fun metriquesDeLecture(
    tailleDeBase: Double,
    confort: ConfortDeLecture,
): MetriquesDeLecture {
    val taille = tailleDeBase * confort.taille
    return MetriquesDeLecture(
        taille = taille,
        interligne = taille * confort.interligne,
        lettres = confort.lettres,
    )
}

/**
 * LES QUATRE TAILLES, PAR LEUR NOM. « A+ » dit comment changer ; le nom dit où
 * l'on en est. Les valeurs sont celles de [ConfortDeLecture.TAILLES], dans le
 * même ordre : aucune n'est réécrite ici.
 */
public enum class TailleNommee(public val code: String, public val cle: String) {
    PETITE("small", "reading.size.small"),
    MOYENNE("medium", "reading.size.medium"),
    GRANDE("large", "reading.size.large"),
    TRES_GRANDE("xlarge", "reading.size.xlarge"),
    ;

    public val valeur: Double get() = ConfortDeLecture.TAILLES[ordinal]

    public companion object {
        /** La plus proche : une valeur intermédiaire venue de la base a un nom aussi. */
        public fun depuis(taille: Double): TailleNommee =
            entries.minBy { abs(it.valeur - taille) }
    }
}
