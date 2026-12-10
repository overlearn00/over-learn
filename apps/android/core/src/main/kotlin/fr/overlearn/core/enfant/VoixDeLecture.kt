package fr.overlearn.core.enfant

/**
 * LA VOIX DE LA LECTURE — CE QUI RAISONNE, SÉPARÉ DE CE QUI PARLE.
 *
 * Ce fichier ne prononce rien : il n'importe pas une ligne d'Android. Ce qui
 * parle est `VoixDuTelephone` dans `:app`, qui tient un `TextToSpeech` et lui
 * retransmet les quatre décisions prises ici — la vitesse à demander, le mot à
 * surligner, ce que le bouton doit annoncer, et quoi faire quand aucun moteur
 * n'est installé.
 *
 * POURQUOI CETTE COUPURE, et elle n'est pas de la symétrie. Ce lot est écrit
 * sans appareil : l'émulateur de la machine appartient à un autre projet (voir
 * `docs/brief-a8-android.md`). Tout ce qui vit ici se prouve en quelques
 * secondes en JVM (`VoixTest`) ; ce qui reste dans `:app` est du câblage, et
 * c'est lui seul qui demande une oreille.
 *
 * CE QUE CE FICHIER N'EST PAS : une règle métier. Les bornes du RÉGLAGE de
 * vitesse sont dans `set_reading_preferences` (ADR 0059), pour les trois
 * clients à la fois, et `LectureModels.kt` le répète en toutes lettres : « LES
 * BORNES NE SONT PAS ICI. » Les bornes ci-dessous disent autre chose — ce que
 * le MOTEUR du téléphone sait faire. Les confondre reviendrait à écrire la même
 * règle une quatrième fois.
 *
 * LA VOIX NE SORT PAS DE L'APPAREIL, et c'est la décision du web
 * (`components/reading-screen.tsx`) et d'iOS (`SpeechReader.swift`) reprise
 * telle quelle. `TextToSpeech` parle avec un moteur installé sur le téléphone :
 * aucun fichier audio n'est produit, et la phrase qu'un enfant écoute ne part
 * chez personne. Il n'y a donc rien à déclarer, rien à faire consentir, rien à
 * supprimer plus tard. Une synthèse qui enverrait le texte à un service distant
 * serait un traceur, dans un produit pour mineurs.
 */

// ---------------------------------------------------------------------------
// LA VITESSE : UN FACTEUR DE LA BASE, DANS L'ÉCHELLE DU MOTEUR
// ---------------------------------------------------------------------------

/**
 * LA VITESSE NORMALE D'ANDROID. `TextToSpeech.setSpeechRate(1.0f)` est la
 * vitesse propre du moteur installé ; c'est l'équivalent exact de
 * `AVSpeechUtteranceDefaultSpeechRate` sur iOS, à ceci près qu'Apple l'exprime
 * par une constante et Google par le nombre 1.
 */
public const val VITESSE_MOTEUR_NORMALE: Float = 1.0f

/**
 * CE QUE LE MOTEUR SAIT FAIRE, et pas ce que le réglage autorise.
 *
 * La documentation d'Android dit des valeurs hors de [0,5 ; 2,0] qu'elles
 * « peuvent ne pas être prises en charge » : le moteur les accepte sans
 * broncher et rend une voix inécoutable, ou pas de voix du tout. Ce sont donc
 * des bornes d'APPAREIL, posées là où iOS pose
 * `AVSpeechUtteranceMinimumSpeechRate` et `...Maximum`.
 *
 * `set_reading_preferences` borne la PRÉFÉRENCE, elle, entre 0,5 et 1,4 — donc
 * entièrement à l'intérieur de celles-ci, et `VoixTest` le vérifie. Un réglage
 * ordinaire n'est jamais écrêté ici. Ce qui l'est : une valeur écrite en base
 * avant un changement de bornes, ou un défaut lu d'une version précédente.
 */
public const val VITESSE_MOTEUR_MINIMALE: Float = 0.5f
public const val VITESSE_MOTEUR_MAXIMALE: Float = 2.0f

/**
 * LE RÉGLAGE ENREGISTRÉ, TRADUIT POUR `setSpeechRate`.
 *
 * Le réglage est un FACTEUR autour de 1 — le web écrit directement
 * `utterance.rate = preferences.rate`, et c'est cette valeur-là que la base
 * garde. Chaque plateforme la ramène ensuite dans sa propre échelle : iOS
 * multiplie sa vitesse par défaut, Android multiplie la sienne, qui vaut 1.
 * La multiplication est donc l'identité sur Android — elle est écrite quand
 * même, parce que c'est ELLE qui est la règle, et non le nombre qu'elle rend
 * aujourd'hui.
 *
 * `NaN` EST TRAITÉ À PART, et ce n'est pas du zèle : `coerceIn` ne le rattrape
 * pas (toute comparaison avec `NaN` est fausse, donc il traverse les deux
 * bornes intact), et `setSpeechRate(NaN)` rend une voix muette sans lever ni
 * journaliser quoi que ce soit. Un enfant verrait un bouton qui s'allume et
 * n'entendrait rien.
 */
public fun vitesseDuMoteur(facteur: Double): Float {
    if (!facteur.isFinite()) return VITESSE_MOTEUR_NORMALE
    val voulue = VITESSE_MOTEUR_NORMALE * facteur.toFloat()
    return voulue.coerceIn(VITESSE_MOTEUR_MINIMALE, VITESSE_MOTEUR_MAXIMALE)
}

// ---------------------------------------------------------------------------
// LE MOT SURLIGNÉ
// ---------------------------------------------------------------------------

/**
 * LE MOT QUE LA VOIX PRONONCE, D'APRÈS LE MOTEUR ET NON D'APRÈS UNE MINUTERIE.
 *
 * `UtteranceProgressListener.onRangeStart` annonce la position, en UTF-16, du
 * fragment que le moteur attaque. Le mot allumé est le dernier dont le début ne
 * dépasse pas cette position — la même règle que `willSpeakRangeOfSpeechString`
 * sur iOS et qu'`onboundary` sur le web, pour que le surlignage se comporte
 * pareil sur les trois clients.
 *
 * LES BLANCS SONT ÉCARTÉS. Dans `motsDeLecture`, un blanc est un morceau comme
 * un autre, de rang `-1`. Prendre le dernier morceau sans regarder `estUnMot`
 * ferait clignoter le surlignage à chaque espace : le mot reste donc allumé
 * jusqu'au suivant, ce qu'un enfant qui suit du doigt attend.
 *
 * UNE POSITION NÉGATIVE N'ALLUME RIEN. Certains moteurs en annoncent une avant
 * le premier fragment ; désigner alors le premier mot le ferait s'allumer avant
 * d'être lu.
 */
public fun rangPrononce(mots: List<MotDeLecture>, debutUtf16: Int): Int? {
    if (debutUtf16 < 0) return null
    return mots.lastOrNull { it.estUnMot && it.debut <= debutUtf16 }?.rang
}

// ---------------------------------------------------------------------------
// L'ÉTAT DE LA VOIX
// ---------------------------------------------------------------------------

/** Les clés `ui_strings` de l'écran. Elles existent toutes en base : ce lot
 *  n'en invente aucune — un texte nouveau serait une décision d'Aïda. */
public const val CLE_VOIX_ECOUTER: String = "speech.listen"
public const val CLE_VOIX_ARRETER: String = "speech.stop"
public const val CLE_VOIX_LIRE_UN_MOT: String = "speech.read"
public const val CLE_VOIX_ABSENTE: String = "speech.unavailable"

/** Ce que la voix est en train de lire : la page entière, ou un mot touché. */
public sealed interface CeQueLaVoixLit {
    public data object LaPage : CeQueLaVoixLit
    public data class UnMot(public val rang: Int) : CeQueLaVoixLit
}

/**
 * L'ÉTAT DE LA VOIX — UNE VALEUR, PAS UN OBJET QUI SE SOUVIENT.
 *
 * `enonce` est l'identifiant de l'énoncé confié au moteur. Il est ici parce
 * qu'un moteur de synthèse annonce des fins EN RETARD : coupée par une seconde
 * lecture, la première signale sa fin APRÈS que la seconde a commencé. Un état
 * qui éteindrait tout sur n'importe quelle fin afficherait « Écouter » pendant
 * que la voix parle encore — c'est exactement le défaut D2 relevé à l'audit
 * d'iOS (`docs/ios/audit-i4.md`), et il se reproduit ici à l'identique si l'on
 * n'écrit pas à QUI la fin appartient.
 */
public data class EtatDeLaVoix(
    /** Y a-t-il un moteur installé, dans la langue d'affichage ? */
    public val disponible: Boolean = false,
    public val enonce: String? = null,
    public val lu: CeQueLaVoixLit? = null,
    public val motPrononce: Int? = null,
) {
    /**
     * LA PAGE EST EN COURS DE LECTURE — ce qui n'est PAS la même chose que
     * « la voix parle ». Toucher un mot fait parler la voix sans que la page
     * soit lancée, et le bouton principal ne doit pas changer pour autant.
     */
    public val litLaPage: Boolean get() = lu == CeQueLaVoixLit.LaPage

    /**
     * LA CLÉ DU BOUTON DIT CE QU'IL FERA, pas ce qui se passe.
     *
     * Décision reprise du web (revue de la phase D) : toucher un mot ne change
     * pas « Écouter » en « Arrêter la lecture ». Un bouton qui annonce arrêter
     * ce qu'il n'a pas lancé trompe sur ce qu'il arrêterait.
     */
    public val cleDuBouton: String get() =
        if (litLaPage) CLE_VOIX_ARRETER else CLE_VOIX_ECOUTER
}

/**
 * UN ÉNONCÉ COMMENCE. Sur un appareil sans moteur, rien ne commence — et
 * l'état est remis au repos plutôt que laissé tel quel : un bouton ne doit
 * jamais rester allumé sur une voix qui n'existe pas.
 */
public fun EtatDeLaVoix.demarrage(identifiant: String, quoi: CeQueLaVoixLit): EtatDeLaVoix {
    if (!disponible) return arret()
    return copy(
        enonce = identifiant,
        lu = quoi,
        // Le mot touché s'allume tout de suite : c'est lui qu'on entend, et le
        // moteur n'annoncera pas de progression sur un énoncé d'un seul mot.
        motPrononce = (quoi as? CeQueLaVoixLit.UnMot)?.rang,
    )
}

/** La voix avance dans l'énoncé `identifiant`. Un énoncé périmé est ignoré. */
public fun EtatDeLaVoix.progression(identifiant: String, rang: Int?): EtatDeLaVoix =
    if (identifiant != enonce) this else copy(motPrononce = rang)

/**
 * L'ÉNONCÉ `identifiant` est terminé, annulé, ou en erreur — les trois mènent
 * ici, parce que pour l'écran ils disent la même chose : plus rien ne parle.
 * Un énoncé déjà remplacé n'éteint rien.
 */
public fun EtatDeLaVoix.fin(identifiant: String): EtatDeLaVoix =
    if (identifiant != enonce) this else arret()

/** Tout se tait. La disponibilité du moteur, elle, ne change pas. */
public fun EtatDeLaVoix.arret(): EtatDeLaVoix =
    copy(enonce = null, lu = null, motPrononce = null)
