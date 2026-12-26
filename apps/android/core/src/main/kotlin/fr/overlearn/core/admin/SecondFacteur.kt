package fr.overlearn.core.admin

import fr.overlearn.core.api.ErrorKeys

/**
 * Une clé du compte. Ni son nom ni sa date ne sortent d'ici : l'écran dit
 * « Clé 1 », « Clé 2 », comme le site.
 */
public data class CleDeSecurite(val id: String, val confirmee: Boolean)

/**
 * UNE INSCRIPTION EN COURS, ET SON SECRET.
 *
 * Le secret est montré UNE FOIS et n'est gardé nulle part. Ce type l'aide à ne
 * pas s'échapper : il n'est ni une `data class`, dont le `toString` l'écrirait
 * dans un journal, ni sérialisable, donc ni un `Bundle` ni un fichier ne peuvent
 * l'accueillir par mégarde.
 */
public class InscriptionEnCours(public val id: String, public val secret: String) {
    override fun toString(): String = "InscriptionEnCours(secret masqué)"
}

/** Un refus du service d'authentification, ou une panne avant lui. */
public class RefusDuSecondFacteur(
    public val code: String? = null,
    public val horsLigne: Boolean = false,
) : Exception(code)

/** Les cinq gestes de GoTrue dont l'écran a besoin. Chacun lève en cas de refus. */
public interface PorteDuSecondFacteur {
    /** TOUTES les clés, inscriptions abandonnées comprises. */
    public suspend fun cles(): List<CleDeSecurite>

    /** La session en cours a-t-elle présenté une clé (`aal2`) ? */
    public suspend fun sessionVerifiee(): Boolean
    public suspend fun inscrire(nom: String): InscriptionEnCours

    /**
     * Confirmer une inscription, ou présenter une clé : c'est le même appel. La
     * session `aal2` remplace la précédente dans le coffre.
     */
    public suspend fun verifier(id: String, code: String)

    /**
     * Retirer une clé, puis rafraîchir la session : si c'est elle qui avait
     * ouvert l'administration, l'accès tombe tout de suite.
     */
    public suspend fun retirer(id: String)
}

/**
 * La forme du code, vérifiée avant l'appel. C'est de la saisie, pas une règle :
 * GoTrue juge le code, et un code à cinq chiffres ne peut pas être le bon.
 */
public object CodeDeSecondFacteur {
    /**
     * Les six chiffres, espaces retirés, ou `null`. Les applications
     * d'authentification affichent souvent « 123 456 ».
     */
    public fun normaliser(saisie: String): String? = saisie
        .filterNot { it.isWhitespace() || it == '\u00A0' || it == '\u202F' }
        .takeIf { code -> code.length == 6 && code.all { it in '0'..'9' } }
}

/** Ce que l'écran du second facteur doit montrer. */
public sealed interface EcranDuSecondFacteur {
    public data object Chargement : EcranDuSecondFacteur

    /**
     * La liste n'a pas pu être lue. On ne propose alors PAS d'inscrire une clé :
     * le compte en a peut-être une.
     */
    public data object Illisible : EcranDuSecondFacteur
    public data object AucuneCle : EcranDuSecondFacteur

    /** Des clés inscrites, mais la session ne les a pas présentées. */
    public data class Presenter(val cles: List<CleDeSecurite>) : EcranDuSecondFacteur
    public data class Actif(val cles: List<CleDeSecurite>) : EcranDuSecondFacteur
    public class Inscrire(public val inscription: InscriptionEnCours) : EcranDuSecondFacteur
}

public data class EtatDuSecondFacteur(
    val ecran: EcranDuSecondFacteur = EcranDuSecondFacteur.Chargement,
    val cleDErreur: String? = null,
    val enCours: Boolean = false,
)

/**
 * LE SECOND FACTEUR — port de `app/admin/securite/page.tsx` et `actions.ts`
 * (ADR 0029, ADR 0035, ADR 0092). Le jumeau iOS est `SecondFactorStore`.
 *
 * Trois gestes : présenter une clé, en inscrire une, en retirer une. GoTrue
 * décide de chacun ; ce parcours choisit l'écran et traduit les refus.
 *
 * Il vit dans `:core`, sans Android ni bibliothèque de coroutines, parce que la
 * CI n'exécute que les tests de ce module : c'est ici qu'une erreur coûte cher.
 */
public class ParcoursDuSecondFacteur(
    private val porte: PorteDuSecondFacteur,
    private val horloge: () -> Long = System::currentTimeMillis,
    private val publier: (EtatDuSecondFacteur) -> Unit = {},
) {
    public var etat: EtatDuSecondFacteur = EtatDuSecondFacteur()
        private set(valeur) {
            field = valeur
            publier(valeur)
        }

    public suspend fun charger() {
        tenter { relire() }
    }

    /** Présenter une clé. `true` : l'aiguillage doit être relu. */
    public suspend fun presenter(id: String, saisie: String): Boolean = envoyer(id, saisie)

    /**
     * COMMENCER UNE INSCRIPTION.
     *
     * Les inscriptions abandonnées sont retirées d'abord : GoTrue les compte, et
     * leur secret n'est plus lisible par personne.
     */
    public suspend fun commencerUneInscription() {
        tenter {
            porte.cles().filterNot { it.confirmee }.forEach { porte.retirer(it.id) }
            // Le nom doit être unique par compte. Un horodatage suffit, et ne dit
            // rien de l'appareil ni de la personne.
            val inscription = porte.inscrire("overlearn-${horloge()}")
            etat = etat.copy(ecran = EcranDuSecondFacteur.Inscrire(inscription))
        }
    }

    public suspend fun confirmerLInscription(saisie: String): Boolean {
        val ecran = etat.ecran as? EcranDuSecondFacteur.Inscrire ?: return false
        return envoyer(ecran.inscription.id, saisie)
    }

    /**
     * Quitter l'inscription, ou l'écran. Le secret est oublié : la reprendre en
     * demandera un autre.
     */
    public fun oublierLeSecret() {
        if (etat.ecran is EcranDuSecondFacteur.Inscrire) {
            etat = etat.copy(ecran = EcranDuSecondFacteur.Chargement)
        }
    }

    /**
     * RETIRER UNE CLÉ — seulement après en avoir présenté une.
     *
     * GoTrue l'exige aussi. Le contrôle est ici pour la phrase : « entrez
     * d'abord votre code » dit quoi faire, un refus du serveur non.
     */
    public suspend fun retirer(id: String): Boolean {
        if (!porte.sessionVerifiee()) {
            etat = etat.copy(cleDErreur = VERIFICATION_REQUISE)
            return false
        }
        var retiree = false
        tenter {
            porte.retirer(id)
            retiree = true
            relire()
        }
        return retiree
    }

    // --------------------------------------------------------------- outils

    private suspend fun envoyer(id: String, saisie: String): Boolean {
        val code = CodeDeSecondFacteur.normaliser(saisie)
        if (code == null || id.isEmpty()) {
            etat = etat.copy(cleDErreur = if (code == null) CODE_REFUSE else ErrorKeys.GENERIC)
            return false
        }
        var accepte = false
        // Tout refus devient « code refusé », comme sur le site : un code faux et
        // un défi expiré demandent le même geste. La panne de réseau, elle, garde
        // sa phrase.
        tenter(cleDeRefus = CODE_REFUSE) {
            porte.verifier(id, code)
            accepte = true
            etat = etat.copy(ecran = EcranDuSecondFacteur.Chargement)
        }
        return accepte
    }

    private suspend fun relire() {
        val confirmees = try {
            porte.cles().filter { it.confirmee }
        } catch (refus: RefusDuSecondFacteur) {
            etat = etat.copy(ecran = EcranDuSecondFacteur.Illisible)
            throw refus
        }
        etat = etat.copy(
            ecran = when {
                confirmees.isEmpty() -> EcranDuSecondFacteur.AucuneCle
                porte.sessionVerifiee() -> EcranDuSecondFacteur.Actif(confirmees)
                else -> EcranDuSecondFacteur.Presenter(confirmees)
            },
        )
    }

    /**
     * Seul [RefusDuSecondFacteur] est attrapé : la porte traduit ses pannes, et
     * une annulation de coroutine doit continuer sa route.
     */
    private suspend fun tenter(cleDeRefus: String? = null, travail: suspend () -> Unit) {
        if (etat.enCours) return
        etat = etat.copy(enCours = true, cleDErreur = null)
        try {
            travail()
        } catch (refus: RefusDuSecondFacteur) {
            etat = etat.copy(
                cleDErreur = when {
                    refus.horsLigne -> HORS_LIGNE
                    refus.code == "insufficient_aal" -> VERIFICATION_REQUISE
                    cleDeRefus != null -> cleDeRefus
                    else -> ErrorKeys.authErrorKey(refus.code)
                },
            )
        } finally {
            etat = etat.copy(enCours = false)
        }
    }

    public companion object {
        /**
         * Deux clés : une principale, une de secours (ADR 0035). GoTrue en
         * accepterait dix ; la borne est une décision de produit, que le site
         * n'écrit lui aussi que dans son écran.
         */
        public const val MAXIMUM: Int = 2

        private const val CODE_REFUSE: String = "admin.mfa.badCode"
        private const val VERIFICATION_REQUISE: String = "admin.mfa.needsVerification"
        private const val HORS_LIGNE: String = "error.offline"
    }
}
