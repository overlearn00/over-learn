package fr.overlearn.app.ui.accueil

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * L'ÉCRAN D'UN PARENT CONNECTÉ — en A1, le strict nécessaire pour PROUVER que
 * les fondations tiennent : qui est connecté, le réglage de thème, la sortie.
 *
 * L'espace parent réel (enfants, abonnement, réglages complets) est le lot A2.
 * Mettre ici un brouillon de cet écran obligerait à le jeter.
 *
 * Le choix de thème est un vrai groupe de boutons radio, avec les rôles
 * d'accessibilité : TalkBack annonce « Clair, bouton radio, 2 sur 3 ». Trois
 * `Text` cliquables ne diraient rien de tel.
 */
public object EtiquettesAccueil {
    public const val ADRESSE: String = "accueil.adresse"
    public const val DECONNEXION: String = "accueil.deconnexion"
    public const val TITRE_THEME: String = "accueil.theme.titre"
    public fun theme(mode: ModeDeTheme): String = "accueil.theme.${mode.cle}"
}

@Composable
public fun AccueilEcran(
    adresse: String,
    theme: ModeDeTheme,
    onTheme: (ModeDeTheme) -> Unit,
    onDeconnexion: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val palette = LocalPalette.current
    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(
                horizontal = OverLearnSpace.pageGutter,
                vertical = OverLearnSpace.pageTop,
            ),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(
            text = texte("nav.parentArea"),
            style = MaterialTheme.typography.displayMedium,
        )
        Text(
            text = adresse,
            style = MaterialTheme.typography.bodyMedium,
            color = palette.textSecondary,
            modifier = Modifier.testTag(EtiquettesAccueil.ADRESSE),
        )

        Text(
            text = texte("theme.title"),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier
                .padding(top = OverLearnSpace.stackSm)
                .testTag(EtiquettesAccueil.TITRE_THEME),
        )

        ModeDeTheme.entries.forEach { mode ->
            val libelle = when (mode) {
                ModeDeTheme.AUTOMATIQUE -> texte("theme.auto")
                ModeDeTheme.CLAIR -> texte("theme.light")
                ModeDeTheme.SOMBRE -> texte("theme.dark")
            }
            Row(
                libelle = libelle,
                choisi = mode == theme,
                onChoix = { onTheme(mode) },
                etiquette = EtiquettesAccueil.theme(mode),
            )
        }

        Text(
            text = texte("theme.hint"),
            style = MaterialTheme.typography.bodySmall,
            color = palette.textSecondary,
        )

        OutlinedButton(
            onClick = onDeconnexion,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.control)
                .padding(top = OverLearnSpace.stackSm)
                .testTag(EtiquettesAccueil.DECONNEXION),
        ) {
            Text(texte("common.signOut"), style = MaterialTheme.typography.labelLarge)
        }
    }
}

@Composable
private fun Row(
    libelle: String,
    choisi: Boolean,
    onChoix: () -> Unit,
    etiquette: String,
) {
    androidx.compose.foundation.layout.Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .selectable(selected = choisi, role = Role.RadioButton, onClick = onChoix)
            .testTag(etiquette),
    ) {
        RadioButton(selected = choisi, onClick = null)
        Text(
            text = libelle,
            style = MaterialTheme.typography.bodyLarge,
            modifier = Modifier.padding(start = OverLearnSpace.inlineSm),
        )
    }
}
