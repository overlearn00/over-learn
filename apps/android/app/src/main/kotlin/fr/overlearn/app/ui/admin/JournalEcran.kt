package fr.overlearn.app.ui.admin

import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

internal class GestesDuJournal(val assurer: () -> Unit, val actualiser: () -> Unit) {
    constructor(modele: JournalViewModel) : this(modele::assurer, modele::actualiser)
}

/** LE JOURNAL DES ACTIONS — port de `app/admin/journal/page.tsx`. Une ligne, une carte. */
@Composable
internal fun JournalEcran(
    etat: EtatDuJournal,
    langue: String,
    fuseau: String?,
    gestes: GestesDuJournal,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    val actions = etat.actions
    CadreDeListe(
        titre = texte("admin.journal.title"),
        etiquette = EtiquettesAdmin.JOURNAL,
        messages = { MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur) },
    ) {
        item(key = "intro") { TexteDAppoint(texte("admin.journal.intro")) }
        when {
            actions == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
            actions.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_JOURNAL, EtiquettesAdmin.VIDE)
            }
            else -> items(actions, key = { "ligne-${it.id}" }) { action ->
                LigneDuJournal(action, etat.auteur(action), langue, fuseau)
            }
        }
        item(key = "pied") {
            Lignes {
                if (actions != null) {
                    PiedDeListe(
                        actions.size, ActionDuJournal.liste(RequeteDeListe.PLAFOND_JOURNAL),
                    )
                }
                Actualiser(etat.suivi.enCours, gestes.actualiser)
            }
        }
    }
}

@Composable
private fun LigneDuJournal(
    action: ActionDuJournal,
    auteur: String?,
    langue: String,
    fuseau: String?,
) {
    CarteDAdministration(
        Modifier
            .semantics(mergeDescendants = true) {}
            .testTag(EtiquettesAdmin.action(action.id)),
    ) {
        Text(nomDeLAction(action), style = MaterialTheme.typography.titleMedium)
        action.sujet?.let { TexteDAppoint(it) }
        action.detail?.let { Colonne(texte("admin.table.detail"), detailEnMots(it)) }
        Colonne(texte("admin.table.who"), auteur ?: texte("admin.journal.system"))
        Colonne(
            texte("admin.table.when"),
            Dates.jourEtHeure(action.quand, OverlearnLocale.resolve(langue), fuseau),
        )
    }
}
