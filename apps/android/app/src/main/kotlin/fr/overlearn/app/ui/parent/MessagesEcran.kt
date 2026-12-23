package fr.overlearn.app.ui.parent

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.CaseACocher
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.MessageAuParent
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES MESSAGES AU PARENT — le pendant de `/espace-parent/messages`.
 *
 * La base décide de ce qui part, et quand (heures calmes, plafond par semaine).
 * Cet écran lit la boîte, marque tout comme lu, et règle l'unique préférence.
 */
@Composable
public fun MessagesEcran(
    etat: EtatDesMessages,
    enfants: List<ProfilEnfant>,
    langue: String,
    fuseau: String?,
    onToutLire: () -> Unit,
    onEnregistrer: (Boolean) -> Unit,
) {
    // La case suit la base tant que le parent n'y a pas touché.
    var recevoir by remember(etat.recevoir) { mutableStateOf(etat.recevoir ?: true) }

    CadreDEcran(
        titre = texte("notifications.title"),
        etiquette = EtiquettesParent.MESSAGES,
        action = {
            if (etat.recevoir != null) {
                BoutonPrincipal(
                    libelle = texte("common.save"),
                    onClick = { onEnregistrer(recevoir) },
                    actif = !etat.enCours,
                    etiquetteDeTest = EtiquettesParent.MESSAGES_ENREGISTRER,
                )
            }
            etat.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
            }
            etat.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
            }
        },
    ) {
        when {
            !etat.lus -> if (etat.cleDErreur == null) {
                CircularProgressIndicator(
                    modifier = Modifier.testTag(EtiquettesParent.CHARGEMENT),
                )
            }

            etat.messages.isEmpty() -> EtatVide(
                vide = VideNomme.MESSAGES_DU_PARENT,
                etiquetteDeTest = EtiquettesParent.MESSAGES_VIDE,
            )

            else -> {
                etat.messages.forEach { message ->
                    CarteDeMessage(message, enfants, langue, fuseau)
                }
                LienSecondaire(
                    libelle = texte("notifications.mark.read"),
                    onClick = onToutLire,
                    etiquetteDeTest = EtiquettesParent.MESSAGES_TOUT_LU,
                    actif = !etat.enCours,
                )
            }
        }

        if (etat.recevoir != null) {
            CaseACocher(
                cochee = recevoir,
                onChange = { recevoir = it },
                libelle = texte("notifications.prefs"),
                etiquette = EtiquettesParent.MESSAGES_RECEVOIR,
            )
        }
        if (etat.lus) {
            Text(
                text = texte(
                    "notifications.quiet",
                    mapOf(
                        "start" to etat.regles.debutDuCalme,
                        "end" to etat.regles.finDuCalme,
                        "max" to etat.regles.maximumParSemaine,
                    ),
                ),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

@Composable
private fun CarteDeMessage(
    message: MessageAuParent,
    enfants: List<ProfilEnfant>,
    langue: String,
    fuseau: String?,
) {
    val prenom = enfants.firstOrNull { it.id == message.idDeLEnfant }?.prenom.orEmpty()
    val phrase = texte(message.cleDuTexte, mapOf("child" to prenom))
    // La base connaît des genres de messages qui n'ont pas encore de phrase :
    // une carte qui ne porterait qu'une date ne dirait rien à personne.
    if (phrase.isEmpty()) return
    val palette = LocalPalette.current
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .testTag(EtiquettesParent.message(message.id)),
    ) {
        Column(
            modifier = Modifier.padding(OverLearnSpace.stackSm),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(
                text = phrase,
                // Un message lu s'efface un peu ; le non lu garde l'encre pleine.
                color = if (message.nonLu) palette.textPrimary else palette.textSecondary,
                style = MaterialTheme.typography.bodyLarge,
            )
            Text(
                text = Dates.jourEtHeure(message.creeLe, OverlearnLocale.resolve(langue), fuseau),
                color = palette.textSecondary,
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}
