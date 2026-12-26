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
 * L'ÉQUIPE PASSE AVANT LA FAMILLE (ADR 0092), comme sur le site : un membre
 * d'équipe sans second facteur va à sa porte, et avec, à l'administration. Deux
 * choses l'en écartent : il a demandé son espace parent, ou un enfant a la main.
 * La seconde ne se décide pas ici mais dans [SurfaceDeFamille], AVANT tout
 * aiguillage.
 */
public enum class RouteParent {
    CHARGEMENT,
    EQUIPE_SANS_SECOND_FACTEUR,
    ADMINISTRATION,
    CONSENTEMENT,
    CHOISIR_LE_CODE,
    PREMIER_ENFANT,
    QUI_JOUE,
    ;

    public companion object {
        public fun depuis(
            etat: EtatDuCompte,
            prefereLaFamille: Boolean = false,
        ): RouteParent = when {
            !prefereLaFamille && etat.equipeSansSecondFacteur -> EQUIPE_SANS_SECOND_FACTEUR
            !prefereLaFamille && etat.role != null -> ADMINISTRATION
            etat.consentementRequis -> CONSENTEMENT
            etat.codeParentalRequis -> CHOISIR_LE_CODE
            etat.nombreDEnfants == 0 -> PREMIER_ENFANT
            else -> QUI_JOUE
        }
    }
}

/**
 * QUI TIENT L'APPAREIL — et donc quelle moitié de l'application existe.
 *
 * Tant qu'un enfant a la main, il n'y a ni espace parent ni administration, même
 * pour un membre d'équipe vérifié : c'est `requireAdultAtScreen` du site. Le
 * verrou est l'identifiant gardé sur l'appareil, donc une relance le retrouve.
 */
public enum class SurfaceDeFamille {
    ADULTE,
    ENFANT,

    /** Un enfant avait la main avant une mort du processus : son profil est à relire. */
    REPRISE,
    ;

    public companion object {
        public fun depuis(idEnfantQuiJoue: String?, idDuProfilConnu: String?): SurfaceDeFamille =
            when (idEnfantQuiJoue) {
                null -> ADULTE
                idDuProfilConnu -> ENFANT
                else -> REPRISE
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
