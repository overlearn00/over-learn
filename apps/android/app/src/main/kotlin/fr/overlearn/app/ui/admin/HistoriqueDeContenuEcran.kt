package fr.overlearn.app.ui.admin

import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.RevisionDeContenu
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

/**
 * LES VERSIONS D'UN CONTENU, ET LE RETOUR À L'UNE D'ELLES — port des pages
 * `historique`.
 *
 * Pas de confirmation, comme sur le site : restaurer garde l'état actuel, et se
 * défait donc de la même façon.
 */
@Composable
internal fun HistoriqueDeContenuEcran(
    etat: EtatDesContenus,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
) {
    val revisions = etat.revisions
    CadreDeListe(
        titre = texte("admin.history.title"),
        etiquette = EtiquettesAdmin.VERSIONS,
        messages = { MessagesDeContenu(etat.cleDeSucces, etat.cleDErreur) },
    ) {
        item(key = "retour") {
            LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        }
        item(key = "note") { TexteDAppoint(texte("admin.history.note")) }
        when {
            revisions == null -> item(key = "attente") {
                if (etat.enLecture) TexteDAppoint(texte("common.loading"))
            }

            revisions.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_HISTORIQUE, EtiquettesAdmin.AUCUNE_VERSION)
            }

            else -> items(revisions, key = { it.id }) { revision ->
                CarteDeVersion(revision, etat, langue, fuseau, gestes)
            }
        }
        item(key = "pied") { Actualiser(etat.enCours, gestes.actualiser) }
    }
}

@Composable
private fun CarteDeVersion(
    revision: RevisionDeContenu,
    etat: EtatDesContenus,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
) {
    val titre = texte("admin.history.revision", mapOf("n" to revision.numero))
    val quand = Dates.jourEtHeure(revision.quand, OverlearnLocale.resolve(langue), fuseau)
    val auteur = revision.auteur?.let { etat.auteurs[it] ?: it } ?: texte("admin.journal.system")
    CarteDAdministration {
        Text(
            text = titre,
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.semantics { heading() },
        )
        if (quand.isNotEmpty()) TexteDAppoint(texte("admin.updatedAt", mapOf("date" to quand)))
        TexteDAppoint(texte("admin.history.author", mapOf("who" to auteur)))
        revision.apercu(langue).takeIf { it.isNotEmpty() }?.let {
            Text(text = it, style = MaterialTheme.typography.bodyLarge)
        }
        LienNomme(
            geste = texte("admin.history.restore"),
            sujet = titre,
            onClick = { gestes.restaurer(revision.numero) },
            etiquetteDeTest = EtiquettesAdmin.restaurer(revision.numero),
            actif = !etat.enCours,
        )
    }
}
