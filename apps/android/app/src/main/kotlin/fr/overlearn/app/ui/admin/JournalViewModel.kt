package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.equipe
import fr.overlearn.app.donnees.journal
import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.RequeteDeListe
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope

public data class EtatDuJournal(
    override val entree: EntreeDAdministration? = null,
    /** `null` : pas encore lu, ce qui n'est pas un journal vide. */
    val actions: List<ActionDuJournal>? = null,
    val membres: List<MembreDEquipe> = emptyList(),
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDuJournal> {
    override val ouvert: String? get() = null
    override fun avecSuivi(suivi: SuiviDEcran): EtatDuJournal = copy(suivi = suivi)

    /** `null` : une action du système. Un membre parti garde son identifiant. */
    fun auteur(action: ActionDuJournal): String? =
        action.auteur?.let { id -> membres.firstOrNull { it.id == id }?.nom ?: id }
}

/** Le journal des actions : les cent dernières lignes, en lecture seule (lot A5). */
public class JournalViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDuJournal>(EtatDuJournal()) {

    public fun arriver() {
        aller(EtatDuJournal(entree = EntreeDAdministration.JOURNAL))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            coroutineScope {
                val membres = async { passerelle.equipe() }
                val actions = passerelle.journal(RequeteDeListe.PLAFOND_JOURNAL)
                val equipe = membres.await()
                changer { it.copy(actions = actions, membres = equipe) }
            }
        }
    }
}
