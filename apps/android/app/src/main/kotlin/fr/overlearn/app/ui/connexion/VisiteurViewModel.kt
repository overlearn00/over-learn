package fr.overlearn.app.ui.connexion

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.Authentification
import fr.overlearn.app.donnees.PasserelleVisiteur
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.visiteur.MotDePasse
import fr.overlearn.core.visiteur.ReglagesDuSite
import fr.overlearn.core.visiteur.RetourVersLeSite
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * CE QUE VOIT QUELQU'UN QUI N'EST PAS CONNECTÉ, en dehors du formulaire de
 * connexion. Aucun mot de passe n'est gardé ici : il traverse, il ne reste pas.
 */
public data class EtatDuVisiteur(
    /** `null` tant que rien n'a répondu : aucun lien ne se devine. */
    val reglages: ReglagesDuSite? = null,
    val matieres: List<Matiere> = emptyList(),
    val enCours: Boolean = false,
    val cleDErreur: String? = null,
    val cleDeSucces: String? = null,
    /** L'adresse à qui GoTrue vient d'écrire, pour « Vérifiez votre boîte ». */
    val adresseInscrite: String? = null,
)

public class VisiteurViewModel(
    private val authentification: Authentification?,
    private val passerelle: PasserelleVisiteur?,
    private val urlDuSite: String,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDuVisiteur())
    public val etat: StateFlow<EtatDuVisiteur> = _etat.asStateFlow()

    init {
        relireLesReglages()
    }

    public fun relireLesReglages() {
        val source = passerelle ?: return
        viewModelScope.launch {
            // Réglages illisibles : les replis du site — inscription fermée,
            // démonstration ouverte.
            val lus = ouRien { source.reglages() } ?: ReglagesDuSite()
            _etat.update { it.copy(reglages = lus) }
        }
    }

    public fun chargerLaDemo() {
        val source = passerelle ?: return
        if (_etat.value.matieres.isNotEmpty()) return
        viewModelScope.launch {
            val lues = ouRien { source.matieres() }.orEmpty()
            _etat.update { it.copy(matieres = lues) }
        }
    }

    public fun effacerLesMessages() {
        _etat.update { it.copy(cleDErreur = null, cleDeSucces = null, adresseInscrite = null) }
    }

    public fun demanderUnNouveauMotDePasse(adresse: String) {
        val service = authentification ?: return
        envoyer(adresse) {
            val cle = service.demanderUnNouveauMotDePasse(
                adresse,
                RetourVersLeSite.nouveauMotDePasse(urlDuSite),
            )
            if (cle == null) {
                _etat.update { it.copy(cleDeSucces = "auth.reset.request.sent") }
            }
            cle
        }
    }

    public fun inscrire(adresse: String, motDePasse: String) {
        val service = authentification ?: return
        envoyer(adresse) {
            MotDePasse.cleDeRefus(motDePasse)?.let { return@envoyer it }
            val cle = service.inscrire(
                adresse,
                motDePasse,
                RetourVersLeSite.inscription(urlDuSite),
            )
            when (cle) {
                null -> _etat.update { it.copy(adresseInscrite = adresse.trim()) }
                // Le serveur a fermé entre-temps : l'écran le dit et propose la
                // démonstration, au lieu de garder un formulaire sans issue.
                CLE_INSCRIPTION_FERMEE -> _etat.update {
                    it.copy(
                        reglages = (it.reglages ?: ReglagesDuSite())
                            .copy(inscriptionOuverte = false),
                    )
                }
            }
            cle
        }
    }

    private fun envoyer(adresse: String, action: suspend () -> String?) {
        if (_etat.value.enCours) return
        if (adresse.isBlank()) {
            _etat.update { it.copy(cleDErreur = "auth.error.invalidEmail", cleDeSucces = null) }
            return
        }
        viewModelScope.launch {
            _etat.update { it.copy(enCours = true, cleDErreur = null, cleDeSucces = null) }
            val cle = action()
            _etat.update { it.copy(enCours = false, cleDErreur = cle) }
        }
    }

    private suspend fun <T> ouRien(lecture: suspend () -> T): T? = try {
        lecture()
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (_: RefusDuServeur) {
        null
    }

    public companion object {
        public const val CLE_INSCRIPTION_FERMEE: String = "auth.error.signUpClosed"

        public fun fabrique(
            authentification: Authentification?,
            passerelle: PasserelleVisiteur?,
            urlDuSite: String,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                VisiteurViewModel(authentification, passerelle, urlDuSite) as T
        }
    }
}
