package fr.overlearn.app.ui.admin

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.couverture
import fr.overlearn.app.donnees.equipe
import fr.overlearn.app.donnees.journal
import fr.overlearn.core.admin.ComptesParStatut
import fr.overlearn.core.admin.EcranDuSecondFacteur
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EtatDuSecondFacteur
import fr.overlearn.core.admin.ParcoursDuSecondFacteur
import fr.overlearn.core.admin.PorteDuSecondFacteur
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.admin.TableauDeBord
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

public data class EtatEquipe(
    val secondFacteur: EtatDuSecondFacteur = EtatDuSecondFacteur(),
    val tableau: TableauDeBord = TableauDeBord(),
    val tableauLu: Boolean = false,
    val tableauEnCours: Boolean = false,
    /**
     * Le succès qui accompagne l'arrivée sur un écran (« second facteur
     * vérifié »). Il part au premier changement d'écran.
     */
    val cleDeSucces: String? = null,
)

/**
 * L'ADMINISTRATION D'UN COMPTE D'ÉQUIPE.
 *
 * Il sert la porte du second facteur ET l'administration : « second facteur
 * retiré » doit se lire sur l'écran qui suit le retrait. Le secret d'une
 * inscription y vit en mémoire, le temps de l'écran ; aucun `SavedStateHandle`,
 * que le système écrirait sur le disque en clair (ADR 0070).
 */
public class EquipeViewModel(
    private val passerelle: PasserelleEquipe,
    porte: PorteDuSecondFacteur,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatEquipe())
    public val etat: StateFlow<EtatEquipe> = _etat.asStateFlow()

    private val parcours = ParcoursDuSecondFacteur(porte) { secondFacteur ->
        _etat.update { it.copy(secondFacteur = secondFacteur) }
    }

    public fun annoncer(cle: String?) {
        _etat.update { it.copy(cleDeSucces = cle) }
    }

    // -------------------------------------------------------- second facteur

    /**
     * Relire les clés. PAS PENDANT UNE INSCRIPTION : une rotation recrée l'écran,
     * et relire effacerait un secret qui ne se montre qu'une fois.
     */
    public fun chargerLeSecondFacteur() {
        if (parcours.etat.ecran is EcranDuSecondFacteur.Inscrire) return
        viewModelScope.launch { parcours.charger() }
    }

    public fun presenterUneCle(id: String, code: String, apres: () -> Unit) {
        viewModelScope.launch {
            if (parcours.presenter(id, code)) {
                annoncer("admin.mfa.verified")
                apres()
            }
        }
    }

    public fun commencerUneInscription() {
        viewModelScope.launch { parcours.commencerUneInscription() }
    }

    public fun confirmerLInscription(code: String, apres: () -> Unit) {
        viewModelScope.launch {
            if (parcours.confirmerLInscription(code)) {
                apres()
                annoncer("admin.mfa.verified")
            }
        }
    }

    public fun retirerUneCle(id: String, apres: () -> Unit) {
        viewModelScope.launch {
            if (parcours.retirer(id)) {
                annoncer("admin.mfa.removed")
                apres()
            }
        }
    }

    public fun oublierLeSecret() {
        parcours.oublierLeSecret()
    }

    // ------------------------------------------------------- tableau de bord

    /**
     * LES MÊMES LECTURES QUE LE SITE, ENSEMBLE.
     *
     * Douze comptes, la couverture et, pour un administrateur seulement, le
     * journal et les noms. Chacune échoue seule : une panne du journal ne doit
     * pas vider les tuiles. Le rôle évite deux appels que la base refuserait ; il
     * ne remplace pas ce refus.
     */
    public fun chargerLeTableau(role: RoleDEquipe) {
        if (_etat.value.tableauEnCours) return
        _etat.update { it.copy(tableauEnCours = true) }
        viewModelScope.launch {
            val tableau = coroutineScope {
                val comptes = async { comptes() }
                val couverture = async { ouRien { passerelle.couverture() } }
                val journal = async {
                    if (role != RoleDEquipe.ADMIN) return@async null
                    ouRien { passerelle.journal(TableauDeBord.ACTIONS_RECENTES) }
                }
                val equipe = async {
                    if (role != RoleDEquipe.ADMIN) return@async null
                    ouRien { passerelle.equipe() }
                }
                TableauDeBord(
                    comptes = comptes.await(),
                    couverture = couverture.await(),
                    journal = journal.await(),
                    equipe = equipe.await().orEmpty()
                        .mapNotNull { membre -> membre.adresse?.let { membre.id to it } }
                        .toMap(),
                )
            }
            _etat.update {
                it.copy(tableau = tableau, tableauLu = true, tableauEnCours = false)
            }
        }
    }

    private suspend fun comptes(): Map<EntiteDeContenu, ComptesParStatut> = coroutineScope {
        EntiteDeContenu.COMPTEES.associateWith { entite ->
            StatutDeContenu.entries.map { statut ->
                async { statut to ouRien { passerelle.compter(entite, statut) } }
            }
        }.mapValues { (_, appels) ->
            ComptesParStatut(
                buildMap {
                    appels.awaitAll().forEach { (statut, nombre) ->
                        if (nombre != null) put(statut, nombre)
                    }
                },
            )
        }
    }

    /** Un refus devient « n'a pas été répondu », jamais une valeur inventée. */
    private suspend fun <T> ouRien(lecture: suspend () -> T): T? = try {
        lecture()
    } catch (_: RefusDuServeur) {
        null
    }

    public companion object {
        public fun fabrique(
            passerelle: PasserelleEquipe?,
            porte: PorteDuSecondFacteur?,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            override fun <T : ViewModel> create(modelClass: Class<T>, extras: CreationExtras): T {
                requireNotNull(passerelle) { "L'administration demande sa passerelle." }
                requireNotNull(porte) { "L'administration demande un client configuré." }
                @Suppress("UNCHECKED_CAST")
                return EquipeViewModel(passerelle, porte) as T
            }
        }
    }
}
