package fr.overlearn.app.ui.composants

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/**
 * UN VIDE QUI SE NOMME — et qui ne ressemble PAS à une panne.
 *
 * C'est tout le lot A11 en un composant. Rien n'a échoué : il n'y a simplement
 * rien encore, et la phrase le dit. Trois choix, et chacun répare quelque chose :
 *
 * **CE N'EST PAS UN `Encart`.** L'encart de retour porte `feedbackErrorFg`, la
 * couleur de l'échec. Un vide habillé en erreur transforme une attente en
 * panne : un enfant qui ouvre « Cours » avant la première publication d'Aïda
 * lirait un message rouge et conclurait qu'il a cassé l'application. Le vide
 * emploie donc `textSecondary` — le texte secondaire des tokens, celui du web
 * et d'iOS au même endroit —, jamais un gris choisi à la main, jamais une
 * couleur de retour. La barrière `scripts/check-android-vides.mjs` refuse qu'un
 * vide reparte par `Encart`.
 *
 * **LE TITRE EST ANNONCÉ COMME UN TITRE.** Quand le vide occupe l'écran entier,
 * `heading()` le dit à TalkBack : un parent qui balaie l'écran au doigt doit
 * tomber sur « Aucun profil enfant pour l'instant » comme sur un titre, pas
 * comme sur une phrase perdue. C'est la règle que `PanneauDeConfort` a posée au
 * lot A10.
 *
 * **AUCUN ACCENT.** Le vide ne porte pas de corail, même quand il propose une
 * sortie : s'il y a un geste qui fait avancer, il est AILLEURS sur l'écran et
 * c'est lui qui le porte — « Ajouter un profil enfant » dans l'espace parent,
 * « S'entraîner » sur la progression. Un vide qui s'habille en accent met la
 * sortie au même rang que le travail.
 *
 * NI ITALIQUE, NI CAPITALES, NI TEXTE JUSTIFIÉ — la tentation est réelle sur un
 * texte de vide, et la barrière `lisibilite-dys` la refuse.
 */
@Composable
public fun EtatVide(
    vide: VideNomme,
    etiquetteDeTest: String,
    modifier: Modifier = Modifier,
) {
    val palette = LocalPalette.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .testTag(etiquetteDeTest),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
    ) {
        vide.cleDuTitre?.let { cle ->
            Text(
                text = texte(cle),
                style = MaterialTheme.typography.titleMedium,
                color = palette.textPrimary,
                modifier = Modifier.semantics { heading() },
            )
        }
        Text(
            text = texte(vide.cleDuTexte),
            style = MaterialTheme.typography.bodyLarge,
            color = palette.textSecondary,
        )
    }
}
