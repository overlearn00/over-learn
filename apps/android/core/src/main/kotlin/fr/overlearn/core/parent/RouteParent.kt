package fr.overlearn.core.parent

/**
 * L'AIGUILLAGE, ÉCRIT UNE SEULE FOIS.
 *
 * Sur le web, `/apres-connexion` n'est pas un écran : c'est une machine
 * d'aiguillage qui lit `account_state()` et redirige. L'ordre de ses
 * redirections est un contrat — un compte sans consentement ne doit pas pouvoir
 * atteindre la création d'un profil, et un compte sans code parental ne doit
 * pas pouvoir atteindre l'espace parent.
 *
 * Ici, le même ordre, dans une fonction pure, testée. Le reproduire dans chaque
 * écran serait le reproduire faux une fois.
 *
 * LE PREMIER CAS N'A PAS DE DESTINATION ANDROID. Un membre d'équipe connecté
 * sans second facteur est renvoyé par le web vers `/admin/securite` ;
 * l'administration reste web (ADR 0054), donc l'application n'a rien à lui
 * ouvrir. Elle le DIT et s'arrête là, au lieu de boucler sur un écran qui
 * redemanderait un facteur qu'elle ne sait pas inscrire.
 */
public enum class RouteParent {
    CHARGEMENT,
    EQUIPE_SANS_SECOND_FACTEUR,
    CONSENTEMENT,
    CHOISIR_LE_CODE,
    PREMIER_ENFANT,
    QUI_JOUE,
    ;

    public companion object {
        public fun depuis(etat: EtatDuCompte): RouteParent = when {
            etat.equipeSansSecondFacteur -> EQUIPE_SANS_SECOND_FACTEUR
            etat.consentementRequis -> CONSENTEMENT
            etat.codeParentalRequis -> CHOISIR_LE_CODE
            etat.nombreDEnfants == 0 -> PREMIER_ENFANT
            else -> QUI_JOUE
        }
    }
}

/**
 * LE FORMAT DU CODE PARENTAL, VÉRIFIÉ AVANT L'APPEL — et ce n'est pas une règle.
 *
 * La règle est en base : `set_parent_pin` refuse ce qui n'est pas quatre à six
 * chiffres. Ce contrôle-ci sert à autre chose, et le web l'explique : un champ
 * vide ou à trois chiffres ne peut pas être le bon code, et l'envoyer ferait
 * compter un essai pour rien. Cinq hésitations verrouilleraient le compte un
 * quart d'heure.
 *
 * C'est donc de la SAISIE, pas du métier, et c'est pourquoi elle peut vivre
 * ici.
 */
public object CodeParental {
    public fun bienForme(code: String): Boolean =
        code.length in 4..6 && code.all { it in '0'..'9' }

    public fun cleDeFormat(code: String): String? =
        if (bienForme(code)) null else "onboarding.pin.format"

    public fun cleDeDesaccord(code: String, confirmation: String): String? =
        if (code == confirmation) null else "onboarding.pin.mismatch"
}

/**
 * LES GARDES DE LA SUPPRESSION DE COMPTE, AVANT D'OUVRIR LA BOÎTE.
 *
 * Leçon payée par la recette iOS du 2026-12-09 (défaut D2) : l'écran ouvrait
 * la boîte de confirmation sans rien vérifier. Le parent lisait « c'est
 * définitif », se décidait, touchait le bouton rouge — et la base refusait pour
 * un mot mal recopié. Faire confirmer une action déjà condamnée apprend au
 * parent que la confirmation ne veut rien dire.
 *
 * Les gardes de la base ne bougent pas d'un pouce : `delete_account` vérifie
 * dans l'ordre la fraîcheur de connexion (OL004), l'existence du parent, le mot
 * de confirmation (OL068) puis le code parental. Celles d'ici n'évitent qu'une
 * boîte inutile, et elles rendent une CLÉ, jamais une décision.
 *
 * Le mot attendu vient de `ui_strings` (`settings.delete.keyword`) et il est
 * SENSIBLE À LA CASSE en base : la comparaison ci-dessous l'est donc aussi.
 * Seuls les espaces autour sont retirés — un mot recopié depuis l'écran traîne
 * souvent une espace, et refuser pour cela n'apprend rien à personne.
 */
public object SuppressionDuCompte {
    public fun refusLocal(
        comprisQueCestDefinitif: Boolean,
        motSaisi: String,
        motAttendu: String,
        code: String,
    ): String? {
        if (!comprisQueCestDefinitif) return "settings.delete.step1"
        if (motSaisi.trim() != motAttendu.trim()) return "settings.delete.keywordMismatch"
        return CodeParental.cleDeFormat(code)
    }
}
