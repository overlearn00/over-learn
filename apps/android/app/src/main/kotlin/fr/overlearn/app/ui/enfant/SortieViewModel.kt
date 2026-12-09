package fr.overlearn.app.ui.enfant

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.parent.VerdictDuCode
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

/**
 * LA SORTIE DU MODE ENFANT, et elle ne juge rien.
 *
 * Un modèle à lui seul, minuscule, et c'est voulu : il ne partage pas l'état de
 * l'espace parent. Le modèle parent lit l'abonnement, les enfants, les
 * réglages — autant de lectures qui n'ont rien à faire pendant qu'un enfant
 * tient le téléphone.
 *
 * Le verdict remonte TEL QUEL à l'appelant. Un code faux rend `FAUX` sans
 * exception, parce que la base doit pouvoir COMPTER l'essai ; un refus réseau
 * rend `FAUX` lui aussi, avec sa clé — et surtout, il n'ouvre pas la porte.
 */
public class SortieViewModel(
    private val passerelle: PasserelleParent?,
) : ViewModel() {

    private val _enCours = MutableStateFlow(false)
    public val enCours: StateFlow<Boolean> = _enCours.asStateFlow()

    public fun verifier(code: String, onVerdict: (VerdictDuCode) -> Unit) {
        val passerelle = passerelle ?: return
        viewModelScope.launch {
            _enCours.value = true
            val verdict = try {
                passerelle.verifierLeCode(code)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                // UN REFUS N'EST PAS UNE AUTORISATION. Le réseau qui tombe
                // pendant la saisie doit laisser la porte fermée.
                VerdictDuCode.FAUX
            } finally {
                _enCours.value = false
            }
            onVerdict(verdict)
        }
    }

    public companion object {
        public fun fabrique(passerelle: PasserelleParent?): ViewModelProvider.Factory =
            object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T =
                    SortieViewModel(passerelle) as T
            }
    }
}
