package fr.overlearn.core.enfant

/**
 * RELIRE LE TEXTE D'UNE QUESTION, SANS QUITTER LA SÉRIE.
 *
 * Le web pose le lien `practice.reread` partout où une question porte un texte,
 * et iOS fait de même (`PracticeView.rereadButton`). Son commentaire dit le
 * pourquoi mieux qu'une règle : « L'exercice du jour peut poser la question
 * d'un texte que l'enfant n'a pas ouvert, et répondre sans l'avoir lu n'est pas
 * un exercice, c'est une devinette. »
 *
 * CE FICHIER NE DÉCIDE RIEN QUI APPARTIENNE À LA BASE, et la liste est écrite
 * plutôt que sous-entendue :
 *
 *   - il ne décide pas quelle question porte quel texte : `exercises.texts(slug)`
 *     l'a déjà joint, et la jointure ne rend le texte QUE s'il est publié ;
 *   - il ne décide pas si l'enfant a le droit de lire ce texte : `child_library`
 *     compose la liste — niveau, statut publié, fenêtre de publication — et
 *     c'est dans CETTE liste qu'on retrouve le texte, jamais par une lecture
 *     directe par `slug` qui obligerait à réécrire les trois filtres en Kotlin ;
 *   - il ne compte rien, ne règle rien et n'enregistre rien : une relecture
 *     n'est pas une tentative.
 *
 * Ce qu'il fait : lire ce que la base rend, et nommer trois choses que l'écran
 * ne doit pas deviner.
 */

/**
 * LE TEXTE À RELIRE, OU RIEN — et c'est la base qui répond.
 *
 * `slugDuTexte` vient de la jointure `exercises.texts(slug)` : il vaut `null`
 * quand l'exercice ne porte pas de texte (une reformulation n'en a pas) ET
 * quand le texte rattaché n'est pas publié, parce que la jointure ne rend alors
 * rien. Les deux cas se traitent pareil, et c'est voulu : dans les deux, il n'y
 * a rien à ouvrir.
 *
 * Un `slug` vide est traité comme absent, comme sur iOS
 * (`if let slug = exercise.textSlug, !slug.isEmpty`) : une chaîne vide est une
 * adresse qui n'ouvre rien, et un bouton qui n'ouvre rien est pire qu'un bouton
 * absent — l'enfant appuie, rien ne bouge, il croit l'application cassée.
 */
public fun texteARelire(question: QuestionDExercice): String? =
    question.slugDuTexte?.takeIf { it.isNotBlank() }

/**
 * LA CLÉ DITE QUAND LE TEXTE N'EST PLUS LÀ.
 *
 * Aïda peut dépublier un texte pendant qu'un enfant répond. Ce n'est alors pas
 * la question qui disparaît — elle reste posée, la série continue — c'est le
 * texte à relire. L'écran le DIT, avec son chemin de retour, au lieu d'ouvrir un
 * lecteur vide. Même clé qu'iOS (`ReadingStore.openText`), pour que les deux
 * clients disent la même phrase.
 */
public const val CLE_TEXTE_INTROUVABLE: String = "error.notFound"

/**
 * LE TEXTE RETROUVÉ DANS LA BIBLIOTHÈQUE DE L'ENFANT, ou `null`.
 *
 * C'est la seule façon d'ouvrir un texte depuis une série sans réécrire côté
 * client ce que `child_library` fait déjà. `null` est un cas NORMAL : texte
 * dépublié depuis que la question a été posée, ou texte d'un autre niveau.
 *
 * Seuls les textes sont cherchés : une leçon ne porte pas de question
 * rattachée, donc aucune question ne demande d'en relire une.
 */
public fun entreeDuTexte(
    entrees: List<EntreeDeBibliotheque>,
    slug: String,
): EntreeDeBibliotheque? =
    entrees.firstOrNull { it.type == TypeDeRessource.TEXTE && it.slug == slug }

/**
 * LE CHOIX COCHÉ, ET LA QUESTION À LAQUELLE IL APPARTIENT.
 *
 * C'EST LA SEULE CHOSE QUE L'ÉCRAN DE SÉRIE TIENT, et c'est de la saisie : la
 * base ne la connaît pas encore. Elle était un `rememberSaveable` dans l'écran,
 * remis à zéro par une clé de composition. Ça ne suffit plus : le lecteur de
 * relecture se pose DEVANT la série, donc l'écran de série sort de la
 * composition le temps de la lecture — et un `rememberSaveable` qui sort de la
 * composition est un `rememberSaveable` qui meurt. L'enfant serait revenu sur
 * sa question avec sa réponse décochée, c'est-à-dire puni d'avoir relu.
 *
 * Le choix est donc PORTÉ PAR UNE VALEUR, au-dessus de l'écran, et cette valeur
 * dit elle-même à quelle question il appartient. D'où les deux garanties, qui se
 * vérifient sans appareil :
 *
 *   1. changer de question décoche, parce que l'identifiant ne correspond plus —
 *      sans cela, la réponse « b » de la question précédente resterait cochée
 *      sur la suivante et l'enfant validerait sans avoir choisi ;
 *   2. aller relire un texte NE DÉCOCHE PAS, parce que l'identifiant de la
 *      question n'a pas changé.
 *
 * Le COMPTEUR d'essais ne sert pas de repère : il ne bouge pas entre deux essais
 * sur la même question, et c'est justement là qu'il ne faut pas décocher.
 */
public data class SaisieDeSerie(
    val idDeLaQuestion: String = "",
    val idDuChoix: String = "",
) {
    /** Le choix coché POUR CETTE QUESTION, ou rien. */
    public fun choixPour(idDeLaQuestion: String): String =
        if (idDeLaQuestion == this.idDeLaQuestion) idDuChoix else ""

    /** Cocher un choix sur une question. La saisie précédente est remplacée :
     *  une seule réponse se coche à la fois. */
    public fun cocher(idDeLaQuestion: String, idDuChoix: String): SaisieDeSerie =
        SaisieDeSerie(idDeLaQuestion, idDuChoix)

    /**
     * CE QUI EST ENREGISTRÉ, et pourquoi ce n'est pas un détail d'outil.
     *
     * La saisie traverse une recréation d'activité — passage en thème sombre,
     * rotation, retour après que le système a tué l'application — par le
     * `Saver` de Compose, qui ne sait écrire que des types élémentaires. La
     * forme est donc décrite ICI, où elle se vérifie en JVM, plutôt que dans un
     * `listSaver` du côté de l'écran, où l'on découvrirait l'oubli d'un champ
     * sur un téléphone qu'on vient de tourner.
     */
    public fun aEnregistrer(): List<String> = listOf(idDeLaQuestion, idDuChoix)

    public companion object {
        public val VIDE: SaisieDeSerie = SaisieDeSerie()

        /** La saisie relue de ce qui a été enregistré. Une liste mal formée
         *  rend une saisie VIDE : rien de coché vaut mieux qu'un choix prêté à
         *  une autre question. */
        public fun depuisLEnregistrement(valeurs: List<String>): SaisieDeSerie =
            if (valeurs.size == 2) {
                SaisieDeSerie(idDeLaQuestion = valeurs[0], idDuChoix = valeurs[1])
            } else {
                VIDE
            }
    }
}
