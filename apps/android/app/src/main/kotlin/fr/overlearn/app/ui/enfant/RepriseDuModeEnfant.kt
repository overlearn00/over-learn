package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.SuiteDeLaReprise
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.designtokens.OverLearnSpace

/**
 * REPRENDRE LE MODE ENFANT APRÈS UNE MORT DU PROCESSUS.
 *
 * On redemande au serveur QUI est cet enfant : son prénom et son niveau ne sont
 * pas enregistrés sur l'appareil, et un profil supprimé depuis un autre
 * téléphone ne doit pas rouvrir un accueil à son nom.
 *
 * AUCUNE des fins n'ouvre « Qui joue ? » sans le code (ADR 0076, ADR 0083) :
 * une panne garde l'enfant ici, avec un nouvel essai ; un profil vraiment
 * disparu passe par la porte. La décision est dans [SuiteDeLaReprise].
 *
 * L'écran d'attente ne montre ni prénom ni niveau : c'est justement le profil
 * qui n'a pas pu être relu. Et l'essai est un GESTE, pas une boucle — un écran
 * qui se relance seul devant un réseau coupé vide la batterie.
 */
@Composable
internal fun RepriseDuModeEnfant(
    passerelle: PasserelleParent?,
    idDeLEnfant: String,
    onRetrouve: (ProfilEnfant) -> Unit,
    onSortie: () -> Unit,
    onSeDeconnecter: () -> Unit,
) {
    var essai by remember { mutableIntStateOf(0) }
    var suite by remember { mutableStateOf<SuiteDeLaReprise?>(null) }
    var porteDuCode by rememberSaveable { mutableStateOf(false) }

    LaunchedEffect(idDeLEnfant, passerelle, essai) {
        suite = null
        val profils = try {
            passerelle?.enfants()
        } catch (refus: RefusDuServeur) {
            null
        }
        suite = SuiteDeLaReprise.depuis(profils?.map { it.id }, idDeLEnfant)
        profils?.firstOrNull { it.id == idDeLEnfant }?.let(onRetrouve)
    }

    when {
        porteDuCode -> PorteDuCode(
            passerelle = passerelle,
            onOuverte = onSortie,
            onAnnuler = { porteDuCode = false },
        )

        // Il n'y a plus d'enfant chez qui revenir : pas de lien de retour, et
        // un code oublié se règle par la connexion, qui demande le mot de passe.
        suite == SuiteDeLaReprise.PORTE_DU_CODE -> PorteDuCode(
            passerelle = passerelle,
            onOuverte = onSortie,
            onAnnuler = null,
            onSeReconnecter = onSeDeconnecter,
        )

        suite == SuiteDeLaReprise.NOUVEL_ESSAI -> RepriseImpossible(
            onReessayer = { essai += 1 },
            onSortir = { porteDuCode = true },
        )

        else -> Box(
            modifier = Modifier.fillMaxSize().testTag(EtiquettesEnfant.CHARGEMENT),
            contentAlignment = Alignment.Center,
        ) {
            CircularProgressIndicator()
        }
    }
}

@Composable
private fun RepriseImpossible(onReessayer: () -> Unit, onSortir: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesEnfant.REPRISE),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Encart(texte("error.offline"), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        BoutonPrincipal(
            // Le seul texte du corpus qui dise ce que ce bouton FAIT ; iOS
            // emploie le même, pour la même raison (ErrorKeys.swift).
            libelle = texte("site.sample.again"),
            onClick = onReessayer,
            etiquetteDeTest = EtiquettesEnfant.REPRISE_REESSAYER,
        )
        LienSecondaire(
            libelle = texte("child.home.exit"),
            onClick = onSortir,
            etiquetteDeTest = EtiquettesEnfant.SORTIR,
        )
    }
}
