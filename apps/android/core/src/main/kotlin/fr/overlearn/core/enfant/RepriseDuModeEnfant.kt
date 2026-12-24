package fr.overlearn.core.enfant

/**
 * OÙ VA UNE REPRISE DU MODE ENFANT, APRÈS LA MORT DU PROCESSUS (ADR 0083).
 *
 * L'appareil a retenu QUI jouait ; le profil, lui, est relu auprès de la base.
 * Trois fins sont possibles, et une seule rend l'écran de l'enfant tout de
 * suite.
 *
 * La décision est ici et non dans l'écran, pour la raison que dit l'ADR 0083 :
 * une décision qui protège une porte doit pouvoir s'éprouver sans appareil. La
 * première version du portage Android retombait sur « Qui joue ? » dès que la
 * lecture échouait — un tunnel suffisait à montrer la fratrie sans code.
 */
public enum class SuiteDeLaReprise {
    /** Le profil est relu : l'enfant retrouve son accueil. */
    MODE_ENFANT,

    /**
     * La base a répondu, et ce profil n'existe plus : il n'y a rien à
     * reprendre. On sort du mode enfant, donc PAR LE CODE — comme toujours.
     */
    PORTE_DU_CODE,

    /**
     * La lecture n'a pas abouti. On ne sait rien, donc on n'ouvre rien : le
     * mode enfant reste engagé, et l'écran propose de réessayer.
     */
    NOUVEL_ESSAI,
    ;

    public companion object {
        /**
         * @param identifiantsLus les profils que la base vient de rendre, ou
         * `null` quand la lecture a échoué. Une liste VIDE est une réponse :
         * la famille n'a plus d'enfant. Confondre les deux rouvrirait la fuite.
         */
        public fun depuis(
            identifiantsLus: List<String>?,
            idDeLEnfant: String,
        ): SuiteDeLaReprise = when {
            identifiantsLus == null -> NOUVEL_ESSAI
            idDeLEnfant in identifiantsLus -> MODE_ENFANT
            else -> PORTE_DU_CODE
        }
    }
}
