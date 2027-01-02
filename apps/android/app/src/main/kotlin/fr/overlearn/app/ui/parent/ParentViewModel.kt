package fr.overlearn.app.ui.parent

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.parent.CodeParental
import fr.overlearn.core.parent.DocumentLegal
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.LangueDeLApplication
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.RouteParent
import fr.overlearn.core.parent.SuppressionDuCompte
import fr.overlearn.core.parent.VerdictDuCode
import fr.overlearn.core.visiteur.MotDePasse
import java.util.TimeZone
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * CE QUE L'ESPACE PARENT SAIT, À UN INSTANT.
 *
 * Un seul objet, et non dix flux : un écran qui lit « la liste des enfants » et
 * « le compte » dans deux flux séparés peut les lire à deux instants
 * différents, et afficher trois profils avec un compteur qui en dit deux.
 *
 * `cleDErreurGlobale` est le refus qui touche l'écran entier (un chargement qui
 * échoue). Les refus de FORMULAIRE vivent dans leur propre champ, parce qu'ils
 * s'affichent à côté du champ qui les a causés — c'est la leçon D5 d'iOS : un
 * refus OL004 affiché dans une boîte générique est tombé dans le vide pendant
 * toute une recette.
 */
public data class EtatEspaceParent(
    val chargement: Boolean = true,
    val cleDErreurGlobale: String? = null,
    val compte: EtatDuCompte? = null,
    val route: RouteParent = RouteParent.CHARGEMENT,
    val enfants: List<ProfilEnfant> = emptyList(),
    val niveaux: List<NiveauScolaire> = emptyList(),
    val langues: List<LangueDeLApplication> = emptyList(),
    val documents: List<DocumentLegal> = emptyList(),
    val code: EtatDuCodeParental? = null,
    val acces: EtatDAcces? = null,
    /** Le verrou parental a été passé pour cette session d'écran. */
    val verrouOuvert: Boolean = false,
    val enCours: Boolean = false,
    /** Un membre d'équipe a demandé son espace parent (ADR 0092). */
    val prefereLaFamille: Boolean = false,
    /** Il en vient : le code parental se demande tout de suite. */
    val verrouAttendu: Boolean = false,
) {
    val langue: String get() = compte?.langueDuCompte ?: "fr"
}

/** Le refus propre à un formulaire, et le succès qu'il faut dire. */
public data class EtatDuFormulaire(
    val cleDErreur: String? = null,
    val cleDeSucces: String? = null,
    val enCours: Boolean = false,
)

/**
 * LE MODÈLE DE L'ESPACE PARENT.
 *
 * Il ne décide RIEN de ce que la base décide : ni la limite de profils (un
 * trigger, OL002), ni la validité d'un code (`verify_parent_pin`), ni le droit
 * de supprimer (OL004, OL067, OL068). Il appelle, et il affiche ce qui revient.
 *
 * Ce qu'il décide, en revanche, et qui lui appartient : QUEL écran est ouvert,
 * et OÙ un refus s'affiche.
 */
public class ParentViewModel(
    private val passerelle: PasserelleParent,
    prefereLaFamille: Boolean = false,
    private val fuseauDeLAppareil: () -> String = { TimeZone.getDefault().id },
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatEspaceParent(prefereLaFamille = prefereLaFamille))
    public val etat: StateFlow<EtatEspaceParent> = _etat.asStateFlow()

    private val _formulaire = MutableStateFlow(EtatDuFormulaire())
    public val formulaire: StateFlow<EtatDuFormulaire> = _formulaire.asStateFlow()

    init {
        recharger()
    }

    /**
     * TOUT RELIRE, DEPUIS LE SERVEUR.
     *
     * Appelé au démarrage et après chaque écriture qui change l'aiguillage :
     * un consentement enregistré, un code choisi, un premier enfant créé. On ne
     * déduit PAS le nouvel état de ce qu'on vient d'envoyer — c'est
     * `account_state()` qui le dit, et lui seul connaît les triggers.
     */
    public fun recharger() {
        viewModelScope.launch {
            _etat.update { it.copy(chargement = true, cleDErreurGlobale = null) }
            try {
                val compte = passerelle.etatDuCompte()
                // Les listes ne sont lues que si l'écran courant peut en avoir
                // besoin : un compte en attente de consentement n'a pas à
                // demander la liste de ses enfants, que la RLS lui rendrait
                // vide de toute façon.
                val enfants = if (compte.nombreDEnfants > 0) passerelle.enfants() else emptyList()
                val niveaux = passerelle.niveaux()
                val documents = documentsSiNecessaire(compte)
                _etat.update {
                    it.copy(
                        chargement = false,
                        compte = compte,
                        route = RouteParent.depuis(compte, it.prefereLaFamille),
                        enfants = enfants,
                        niveaux = niveaux,
                        documents = documents,
                    )
                }
                direLeFuseau(compte)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(chargement = false, cleDErreurGlobale = refus.cle) }
            }
        }
    }

    /**
     * LE FUSEAU DE L'APPAREIL, DIT À LA BASE S'IL DIFFÈRE (ADR 0100).
     *
     * Série, exercice du jour et heures calmes se comptent dans le fuseau de la famille, et
     * seul l'appareil le connaît. L'écran est DÉJÀ ouvert quand l'appel part : un échec se
     * tait, et la prochaine ouverture réessaie. La base peut refuser la valeur : on garde
     * celle qu'elle rend.
     */
    private fun direLeFuseau(compte: EtatDuCompte) {
        val fuseau = fuseauDeLAppareil()
        if (fuseau == compte.timezone) return
        viewModelScope.launch {
            try {
                val garde = passerelle.retenirLeFuseau(fuseau)
                _etat.update { it.copy(compte = it.compte?.copy(timezone = garde)) }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (_: RefusDuServeur) {
                // Rien à dire : voir ci-dessus.
            }
        }
    }

    // --------------------------------------------------- l'équipe et sa famille

    /**
     * ALLER À SON ESPACE PARENT — par la même porte que les autres.
     *
     * Le second facteur ne remplace pas le code parental. Une famille pas encore
     * mise en route passe d'abord par le consentement et le choix du code. Le
     * choix vit en mémoire : à la prochaine ouverture, ce compte retrouve
     * l'administration, comme après une connexion sur le site.
     */
    public fun ouvrirLaFamille() {
        _etat.update {
            val compte = it.compte ?: return@update it
            it.copy(
                prefereLaFamille = true,
                verrouAttendu = true,
                verrouOuvert = false,
                route = RouteParent.depuis(compte, prefereLaFamille = true),
            )
        }
    }

    /**
     * LE MEMBRE A RETIRÉ SON PROPRE RÔLE : l'administration se ferme tout de suite, sans
     * attendre la relecture, qui peut échouer. La base, elle, refuse déjà tout.
     */
    public fun quitterLEquipe() {
        _etat.update { it.copy(compte = it.compte?.copy(roleDEquipe = null)) }
        ouvrirLaFamille()
        recharger()
    }

    public fun verrouPresente() {
        _etat.update { it.copy(verrouAttendu = false) }
    }

    /**
     * REVENIR À L'ADMINISTRATION. Le compte est RELU derrière : un rôle retiré ou
     * une session retombée en `aal1` entre-temps ferment ce qui vient de s'ouvrir.
     * D'ici là l'écran n'a rien à montrer que la base ne lui accorde.
     */
    public fun ouvrirLAdministration() {
        if (_etat.value.compte?.role == null) return
        _etat.update {
            val compte = it.compte ?: return@update it
            it.copy(
                prefereLaFamille = false,
                verrouAttendu = false,
                verrouOuvert = false,
                route = RouteParent.depuis(compte),
            )
        }
        recharger()
    }

    /**
     * RELIRE LES ENFANTS AU RETOUR DU MODE ENFANT.
     *
     * Ce modèle survit au mode enfant : sans relecture, l'avatar qu'un enfant
     * vient de composer n'apparaissait sur sa carte qu'au redémarrage. Un refus
     * laisse la liste déjà affichée, qui reste juste à un avatar près.
     */
    public fun relireLesEnfants() {
        if ((_etat.value.compte?.nombreDEnfants ?: 0) == 0) return
        viewModelScope.launch {
            try {
                val enfants = passerelle.enfants()
                _etat.update { it.copy(enfants = enfants) }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (_: RefusDuServeur) {
                // Rien à dire : la liste précédente reste à l'écran.
            }
        }
    }

    private suspend fun documentsSiNecessaire(compte: EtatDuCompte): List<DocumentLegal> {
        if (!compte.consentementRequis) return emptyList()
        val versions = listOfNotNull(compte.versionDesCgu, compte.versionDeLaConfidentialite)
        return if (versions.isEmpty()) emptyList() else passerelle.documentsLegaux(versions)
    }

    /** Les lectures que seul l'espace parent emploie : code, abonnement, langues. */
    public fun chargerLEspaceParent() {
        viewModelScope.launch {
            try {
                val code = passerelle.etatDuCode()
                val acces = passerelle.etatDAcces()
                val langues = passerelle.langues()
                _etat.update { it.copy(code = code, acces = acces, langues = langues) }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreurGlobale = refus.cle) }
            }
        }
    }

    public fun effacerLeFormulaire() {
        _formulaire.value = EtatDuFormulaire()
    }

    /**
     * Le squelette d'une écriture : un seul endroit qui pose « en cours », qui
     * attrape le refus et qui le range dans le formulaire.
     */
    private fun ecrire(
        succes: String? = null,
        rechargerEnsuite: Boolean = false,
        action: suspend () -> String?,
    ) {
        viewModelScope.launch {
            _formulaire.value = EtatDuFormulaire(enCours = true)
            try {
                val refusMetier = action()
                if (refusMetier != null) {
                    _formulaire.value = EtatDuFormulaire(cleDErreur = refusMetier)
                    return@launch
                }
                _formulaire.value = EtatDuFormulaire(cleDeSucces = succes)
                if (rechargerEnsuite) recharger()
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _formulaire.value = EtatDuFormulaire(cleDErreur = refus.cle)
            }
        }
    }

    // ------------------------------------------------------------ consentement

    public fun accepter(cgu: Boolean, confidentialite: Boolean) {
        val compte = _etat.value.compte ?: return
        ecrire(rechargerEnsuite = true) {
            // Les deux cases sont une règle d'ÉCRAN : la base, elle, refuse une
            // version qui ne serait pas la version publiée (OL005).
            if (!cgu || !confidentialite) return@ecrire "consent.error.notAccepted"
            passerelle.enregistrerLeConsentement(
                versionCgu = compte.versionDesCgu.orEmpty(),
                versionConfidentialite = compte.versionDeLaConfidentialite.orEmpty(),
            )
            null
        }
    }

    // ------------------------------------------------------------ code parental

    public fun choisirLeCode(nouveau: String, confirmation: String, actuel: String? = null) {
        ecrire(succes = "pin.change.done", rechargerEnsuite = true) {
            CodeParental.cleDeFormat(nouveau)?.let { return@ecrire it }
            CodeParental.cleDeDesaccord(nouveau, confirmation)?.let { return@ecrire it }
            // Le verdict n'est PAS une exception : un code actuel faux revient
            // en statut, et l'ignorer ouvrirait l'écran suivant.
            passerelle.choisirLeCode(nouveau, actuel).let { verdict ->
                if (verdict != VerdictDuCode.OK) return@ecrire verdict.cleDErreur
            }
            null
        }
    }

    public fun ouvrirLeVerrou(code: String) {
        ecrire {
            // Format vérifié AVANT l'appel : un code à trois chiffres ne peut
            // pas être le bon, et l'envoyer ferait compter un essai pour rien.
            // Cinq hésitations verrouilleraient le compte un quart d'heure.
            CodeParental.cleDeFormat(code)?.let { return@ecrire it }
            val verdict = passerelle.verifierLeCode(code)
            if (verdict != VerdictDuCode.OK) return@ecrire verdict.cleDErreur
            _etat.update { it.copy(verrouOuvert = true) }
            null
        }
    }

    public fun refermerLeVerrou() {
        _etat.update { it.copy(verrouOuvert = false) }
    }

    public fun reinitialiserLeCode(nouveau: String, confirmation: String) {
        ecrire(succes = "pin.reset.done") {
            CodeParental.cleDeFormat(nouveau)?.let { return@ecrire it }
            CodeParental.cleDeDesaccord(nouveau, confirmation)?.let { return@ecrire it }
            // Celle-ci LÈVE sur une connexion trop vieille (OL004) : aucun
            // compteur ne bouge, donc une exception est le bon outil côté base.
            passerelle.reinitialiserLeCode(nouveau)
            _etat.update { it.copy(verrouOuvert = true) }
            null
        }
    }

    // ------------------------------------------------------------------ enfants

    public fun creerUnEnfant(prenom: String, niveau: String) {
        ecrire(succes = "children.saved", rechargerEnsuite = true) {
            if (prenom.isBlank() || niveau.isBlank()) return@ecrire "common.required"
            passerelle.creerUnEnfant(prenom.trim(), niveau)
            null
        }
    }

    public fun modifierUnEnfant(id: String, prenom: String, niveau: String) {
        ecrire(succes = "children.saved", rechargerEnsuite = true) {
            if (prenom.isBlank() || niveau.isBlank()) return@ecrire "common.required"
            passerelle.modifierUnEnfant(id, prenom.trim(), niveau)
            null
        }
    }

    public fun supprimerUnEnfant(id: String, code: String) {
        ecrire(succes = "children.deleted", rechargerEnsuite = true) {
            CodeParental.cleDeFormat(code)?.let { return@ecrire it }
            val verdict = passerelle.supprimerUnEnfant(id, code)
            if (verdict != VerdictDuCode.OK) return@ecrire verdict.cleDErreur
            null
        }
    }

    // ----------------------------------------------------------------- réglages

    public fun modifierLeProfil(nomAffiche: String, langue: String) {
        ecrire(succes = "settings.saved", rechargerEnsuite = true) {
            passerelle.modifierLeProfil(nomAffiche.trim().takeIf { it.isNotBlank() }, langue)
            null
        }
    }

    /**
     * CHANGER LE MOT DE PASSE. L'appel est PASSÉ, et non détenu : le mot de
     * passe est l'affaire de l'authentification, ce modèle ne fait que ranger
     * la réponse à côté du champ.
     */
    public fun changerLeMotDePasse(
        nouveau: String,
        confirmation: String,
        changer: suspend (String) -> String?,
    ) {
        ecrire(succes = "settings.password.done") {
            MotDePasse.cleDeRefus(nouveau, confirmation)?.let { return@ecrire it }
            changer(nouveau)
        }
    }

    // ------------------------------------------------------ suppression du compte

    /**
     * LES GARDES AVANT LA BOÎTE DE CONFIRMATION (leçon D2 d'iOS).
     *
     * Rend `true` quand c'est déjà refusé — et l'écran n'ouvre alors AUCUNE
     * boîte. Faire confirmer une action déjà condamnée apprend au parent que
     * la confirmation ne veut rien dire.
     */
    public fun refuserAvantDeConfirmer(
        compris: Boolean,
        mot: String,
        motAttendu: String,
        code: String,
    ): Boolean {
        val cle = SuppressionDuCompte.refusLocal(compris, mot, motAttendu, code)
        _formulaire.value = EtatDuFormulaire(cleDErreur = cle)
        return cle != null
    }

    /** Rend `true` quand le compte a réellement été supprimé. */
    public fun supprimerLeCompte(
        compris: Boolean,
        mot: String,
        motAttendu: String,
        code: String,
        apresSuppression: () -> Unit,
    ) {
        ecrire(succes = "settings.delete.done") {
            SuppressionDuCompte.refusLocal(compris, mot, motAttendu, code)
                ?.let { return@ecrire it }
            val verdict = passerelle.supprimerLeCompte(mot.trim(), code)
            if (verdict != VerdictDuCode.OK) return@ecrire verdict.cleDErreur
            // Le compte n'existe plus : la session qui le désigne non plus.
            // La déconnexion passe par l'authentification de l'application, et
            // non par un appel direct — sinon l'état resterait « connecté » sur
            // un compte effacé, ce qui est le pire endroit pour ce défaut.
            apresSuppression()
            null
        }
    }

    public companion object {
        public fun fabrique(
            passerelle: PasserelleParent?,
            prefereLaFamille: Boolean = false,
        ): ViewModelProvider.Factory =
            object : ViewModelProvider.Factory {
                override fun <T : ViewModel> create(
                    modelClass: Class<T>,
                    extras: CreationExtras,
                ): T {
                    requireNotNull(passerelle) {
                        // Ce cas n'arrive pas : l'écran parent n'est atteint
                        // que connecté, donc avec un client. Le dire ici évite
                        // un `!!` muet dix lignes plus loin.
                        "L'espace parent demande une passerelle ; " +
                            "l'application n'est pas configurée."
                    }
                    @Suppress("UNCHECKED_CAST")
                    return ParentViewModel(passerelle, prefereLaFamille) as T
                }
            }

        /** La clé générique, quand un refus n'a rien dit de précis. */
        public const val CLE_GENERIQUE: String = ErrorKeys.GENERIC
    }
}
