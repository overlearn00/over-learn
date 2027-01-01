package fr.overlearn.app.ui.parent

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.ApercuDEnfant
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.MessageAuParent
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.ReglesDesMessages
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** La progression d'UN enfant, vue par le parent. `chiffres` nul = pas encore lu. */
public data class ProgresDUnEnfant(
    val idDeLEnfant: String = "",
    val chiffres: ChiffresDeLEnfant? = null,
    val aRevoir: List<QuestionARevoir> = emptyList(),
    /** La lecture du positionnement a répondu : sans elle, « aucun test » mentirait. */
    val positionnementLu: Boolean = false,
    val positionnement: LigneDePositionnement? = null,
    val cleDErreur: String? = null,
)

/** La boîte de messages du parent et son unique préférence. */
public data class EtatDesMessages(
    val lus: Boolean = false,
    val messages: List<MessageAuParent> = emptyList(),
    /** `null` tant que la préférence n'est pas lue : la case ne s'invente pas. */
    val recevoir: Boolean? = null,
    val regles: ReglesDesMessages = ReglesDesMessages(),
    val enCours: Boolean = false,
    val cleDErreur: String? = null,
    val cleDeSucces: String? = null,
)

public data class EtatDuSuivi(
    val matieres: List<Matiere> = emptyList(),
    val apercus: Map<String, ApercuDEnfant> = emptyMap(),
    val progres: ProgresDUnEnfant = ProgresDUnEnfant(),
    val messages: EtatDesMessages = EtatDesMessages(),
)

/**
 * LE SUIVI : ce que le parent regarde, séparé de ce qu'il règle.
 *
 * `ParentViewModel` porte l'aiguillage du compte et ses écritures ; ces
 * lectures-ci sont décoratives pour lui, et un chiffre qui n'arrive pas ne doit
 * ni bloquer ni effacer l'espace parent. LES CHIFFRES VIENNENT DE LA PASSERELLE
 * DE L'ENFANT, exprès : même appel, donc le parent et l'enfant lisent le même
 * nombre.
 */
public class SuiviViewModel(
    private val parent: PasserelleParent,
    private val enfant: PasserelleEnfant,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDuSuivi())
    public val etat: StateFlow<EtatDuSuivi> = _etat.asStateFlow()

    /**
     * LES CARTES PARAISSENT AVANT LEURS CHIFFRES, et chaque carte se remplit
     * quand ses quatre lectures sont revenues. Une lecture refusée laisse sa
     * ligne absente ; elle n'écrit pas un zéro.
     */
    public fun chargerLesApercus(enfants: List<ProfilEnfant>, locale: OverlearnLocale) {
        chargerLesMatieres()
        enfants.forEach { profil ->
            viewModelScope.launch {
                val chiffres = async { ouRien { enfant.chiffres(profil.id, null) } }
                val serie = async { ouRien { enfant.joursDeSerie(profil.id) } }
                val badges = async { ouRien { enfant.badges(profil.id, locale) } }
                val activite = async {
                    ouRien { DebutDeSerie(parent.derniereActivite(profil.id)) }
                }
                val apercu = ApercuDEnfant(
                    chiffres = chiffres.await(),
                    serie = serie.await(),
                    activiteLue = activite.await() != null,
                    derniereActivite = activite.await()?.date,
                    badges = badges.await().orEmpty(),
                )
                _etat.update { it.copy(apercus = it.apercus + (profil.id to apercu)) }
            }
        }
    }

    /** Distingue « aucune série » (date nulle) de « lecture refusée » (`null`). */
    private class DebutDeSerie(val date: String?)

    private fun chargerLesMatieres() {
        if (_etat.value.matieres.isNotEmpty()) return
        viewModelScope.launch {
            val lues = ouRien { enfant.matieres() } ?: return@launch
            _etat.update { it.copy(matieres = lues) }
        }
    }

    public fun chargerLesProgres(idDeLEnfant: String) {
        chargerLesMatieres()
        _etat.update { it.copy(progres = ProgresDUnEnfant(idDeLEnfant = idDeLEnfant)) }
        viewModelScope.launch {
            val aRevoir = async { ouRien { enfant.aRevoir(idDeLEnfant, A_REVOIR_AU_PLUS) } }
            val positionnement = async {
                ouRien { PositionnementLu(parent.dernierPositionnement(idDeLEnfant)) }
            }
            // Les chiffres sont le SUJET de l'écran : leur refus se dit.
            var refus: String? = null
            val chiffres = try {
                enfant.chiffres(idDeLEnfant, null)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (echec: RefusDuServeur) {
                refus = echec.cle
                null
            }
            val lu = ProgresDUnEnfant(
                idDeLEnfant = idDeLEnfant,
                chiffres = chiffres,
                aRevoir = aRevoir.await().orEmpty(),
                positionnementLu = positionnement.await() != null,
                positionnement = positionnement.await()?.ligne,
                cleDErreur = refus,
            )
            // Le parent a pu ouvrir la fiche d'un autre enfant entre-temps.
            _etat.update {
                if (it.progres.idDeLEnfant == idDeLEnfant) it.copy(progres = lu) else it
            }
        }
    }

    /** Distingue « aucun test » (ligne nulle) de « lecture refusée » (`null`). */
    private class PositionnementLu(val ligne: LigneDePositionnement?)

    // ----------------------------------------------------------------- messages

    public fun chargerLesMessages() {
        viewModelScope.launch { relireLesMessages(cleDeSucces = null) }
    }

    private suspend fun relireLesMessages(cleDeSucces: String?) {
        try {
            val messages = parent.messages()
            val recevoir = ouRien { parent.recoitLesMessages() }
            val regles = ouRien { parent.reglesDesMessages() } ?: ReglesDesMessages()
            _etat.update {
                it.copy(
                    messages = EtatDesMessages(
                        lus = true,
                        messages = messages,
                        recevoir = recevoir ?: it.messages.recevoir,
                        regles = regles,
                        cleDeSucces = cleDeSucces,
                    ),
                )
            }
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (refus: RefusDuServeur) {
            _etat.update {
                it.copy(messages = it.messages.copy(enCours = false, cleDErreur = refus.cle))
            }
        }
    }

    public fun toutMarquerCommeLu(): Unit = ecrire(cleDeSucces = null) {
        parent.marquerLesMessagesLus()
    }

    public fun choisirLesMessages(recevoir: Boolean): Unit =
        ecrire(cleDeSucces = "settings.saved") { parent.choisirLesMessages(recevoir) }

    private fun ecrire(cleDeSucces: String?, action: suspend () -> Unit) {
        viewModelScope.launch {
            _etat.update {
                it.copy(
                    messages = it.messages.copy(
                        enCours = true,
                        cleDErreur = null,
                        cleDeSucces = null,
                    ),
                )
            }
            try {
                action()
                relireLesMessages(cleDeSucces)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update {
                    it.copy(messages = it.messages.copy(enCours = false, cleDErreur = refus.cle))
                }
            }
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
        /** La limite que le web passe à `child_to_review`. */
        public const val A_REVOIR_AU_PLUS: Int = 10

        public fun fabrique(
            parent: PasserelleParent?,
            enfant: PasserelleEnfant?,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            override fun <T : ViewModel> create(modelClass: Class<T>, extras: CreationExtras): T {
                requireNotNull(parent) { "Le suivi demande la passerelle du parent." }
                requireNotNull(enfant) { "Le suivi demande la passerelle de l'enfant." }
                @Suppress("UNCHECKED_CAST")
                return SuiviViewModel(parent, enfant) as T
            }
        }
    }
}
