package fr.overlearn.app.ui.connexion

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.Authentification
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * L'ÉTAT DU FORMULAIRE DE CONNEXION.
 *
 * `cleDErreur` et non un message : l'écran affiche une clé de `ui_strings`,
 * pour qu'Aïda puisse corriger la phrase sans déploiement.
 *
 * Le mot de passe est dans cet état le temps de la saisie, et PAS AILLEURS :
 * il n'est ni retenu, ni écrit, ni mis dans un `SavedStateHandle` — ce dernier
 * est sauvegardé sur le disque par le système, en clair (ADR 0070).
 */
public data class EtatConnexion(
    val adresse: String = "",
    val motDePasse: String = "",
    val enCours: Boolean = false,
    val cleDErreur: String? = null,
) {
    public val peutEnvoyer: Boolean
        get() = !enCours && adresse.isNotBlank() && motDePasse.isNotBlank()
}

public class ConnexionViewModel(
    private val authentification: Authentification?,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatConnexion())
    public val etat: StateFlow<EtatConnexion> = _etat.asStateFlow()

    public fun saisirLAdresse(valeur: String) {
        _etat.update { it.copy(adresse = valeur, cleDErreur = null) }
    }

    public fun saisirLeMotDePasse(valeur: String) {
        _etat.update { it.copy(motDePasse = valeur, cleDErreur = null) }
    }

    public fun envoyer() {
        val courant = _etat.value
        if (!courant.peutEnvoyer) return
        val service = authentification ?: return
        _etat.update { it.copy(enCours = true, cleDErreur = null) }
        viewModelScope.launch {
            val cle = service.connecter(courant.adresse, courant.motDePasse)
            // En cas de succès, le mot de passe quitte la mémoire tout de
            // suite : l'écran va disparaître, mais l'état survivrait un instant.
            _etat.update {
                if (cle == null) {
                    EtatConnexion(adresse = it.adresse)
                } else {
                    it.copy(enCours = false, cleDErreur = cle, motDePasse = "")
                }
            }
        }
    }

    public companion object {
        public fun fabrique(authentification: Authentification?): ViewModelProvider.Factory =
            object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T =
                    ConnexionViewModel(authentification) as T
            }
    }
}
