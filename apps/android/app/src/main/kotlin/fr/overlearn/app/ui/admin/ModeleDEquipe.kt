package fr.overlearn.app.ui.admin

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.Redaction
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Où en est un écran, et le résultat de son dernier geste. */
public data class SuiviDEcran(
    val enLecture: Boolean = false,
    val enEcriture: Boolean = false,
    val cleDeSucces: String? = null,
    val cleDErreur: String? = null,
) {
    val enCours: Boolean get() = enLecture || enEcriture
}

/** Un état d'écran dont [ModeleDEquipe] sait tenir le suivi. */
public interface EtatSuivi<E> {
    public val entree: EntreeDAdministration?

    /** L'élément ouvert, ou `null` devant la liste. */
    public val ouvert: String?
    public val suivi: SuiviDEcran
    public fun avecSuivi(suivi: SuiviDEcran): E
}

/** « Élément ou version introuvable. » */
internal const val INTROUVABLE: String = "error.OL034"

/** Un champ mal rempli, trouvé avant d'écrire. */
internal class SaisieRefusee(val refus: Redaction.Refusee) : Exception(refus.cle)

/**
 * UNE LECTURE À LA FOIS, UNE ÉCRITURE À LA FOIS (lot A3) — la mécanique de
 * [ContenuViewModel], partagée par les listes de référence, les textes et le site.
 */
public abstract class ModeleDEquipe<E : EtatSuivi<E>>(depart: E) : ViewModel() {

    private val _etat = MutableStateFlow(depart)
    public val etat: StateFlow<E> = _etat.asStateFlow()

    private var lecture: Job? = null

    /** Change à chaque écran : une écriture qui finit tard ne ramène personne. */
    private var visite = 0

    /** Relit l'écran ouvert, sans effacer ce qu'il montre. */
    protected abstract fun charger(cleDeSucces: String? = null)

    public fun actualiser() {
        charger()
    }

    protected fun changer(geste: (E) -> E) {
        _etat.update(geste)
    }

    private fun suivre(geste: (SuiviDEcran) -> SuiviDEcran) {
        _etat.update { it.avecSuivi(geste(it.suivi)) }
    }

    /** Un autre écran : la lecture en cours et le dernier message le quittent. */
    protected fun aller(suivant: E) {
        visite++
        lecture?.cancel()
        _etat.update { suivant.avecSuivi(SuiviDEcran(enEcriture = it.suivi.enEcriture)) }
    }

    /** La dernière lecture demandée l'emporte, et annule l'autre. */
    protected fun lire(cleDeSucces: String?, geste: suspend () -> Unit) {
        lecture?.cancel()
        suivre { it.copy(enLecture = true, cleDeSucces = cleDeSucces, cleDErreur = null) }
        lecture = viewModelScope.launch {
            try {
                geste()
                suivre { it.copy(enLecture = false) }
            } catch (refus: RefusDuServeur) {
                suivre { it.copy(enLecture = false, cleDErreur = refus.cle) }
            }
        }
    }

    /**
     * [suite] n'a lieu que si la personne est encore là. Partie entre-temps, elle
     * n'est pas ramenée : la liste, ou le même élément rouvert, se relit et
     * l'annonce.
     */
    protected fun ecrire(
        /** `null` : un geste dont le résultat se voit, et qui n'annonce rien. */
        cleDeSucces: String?,
        suite: () -> Unit = { charger(cleDeSucces) },
        refuser: (E, Redaction.Refusee) -> E = { etat, refus ->
            etat.avecSuivi(etat.suivi.copy(cleDErreur = refus.cle))
        },
        geste: suspend () -> Unit,
    ) {
        if (_etat.value.suivi.enEcriture) return
        lecture?.cancel()
        val ici = visite
        val avant = _etat.value
        suivre { SuiviDEcran(enEcriture = true) }

        fun echouer(refus: Redaction.Refusee) = _etat.update {
            val libre = it.avecSuivi(it.suivi.copy(enEcriture = false))
            when {
                ici == visite -> refuser(libre, refus)
                libre.entree == avant.entree ->
                    libre.avecSuivi(libre.suivi.copy(cleDErreur = refus.cle))
                else -> libre
            }
        }

        viewModelScope.launch {
            try {
                geste()
                suivre { it.copy(enEcriture = false) }
                val apres = _etat.value
                when {
                    ici == visite -> suite()
                    apres.entree == avant.entree &&
                        (apres.ouvert == null || apres.ouvert == avant.ouvert) ->
                        charger(cleDeSucces)
                }
            } catch (refus: RefusDuServeur) {
                echouer(Redaction.Refusee(refus.cle, emptyList()))
            } catch (saisie: SaisieRefusee) {
                echouer(saisie.refus)
            }
        }
    }
}

/** La fabrique d'un modèle qui n'attend que ses dépendances. */
internal fun <M : ViewModel> fabriqueDeModele(creer: () -> M): ViewModelProvider.Factory =
    object : ViewModelProvider.Factory {
        override fun <T : ViewModel> create(modelClass: Class<T>, extras: CreationExtras): T {
            @Suppress("UNCHECKED_CAST")
            return creer() as T
        }
    }
