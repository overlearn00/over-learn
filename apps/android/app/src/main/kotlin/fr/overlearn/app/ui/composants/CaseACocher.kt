package fr.overlearn.app.ui.composants

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Checkbox
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/** Une case à cocher dont TOUTE la ligne est cliquable (cible tactile de 44 dp). */
@Composable
public fun CaseACocher(
    cochee: Boolean,
    onChange: (Boolean) -> Unit,
    libelle: String,
    etiquette: String,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .toggleable(value = cochee, onValueChange = onChange, role = Role.Checkbox)
            .testTag(etiquette),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        // `null` : c'est la LIGNE qui porte le geste et le rôle. Laisser la
        // case le porter aussi en ferait deux éléments pour un lecteur d'écran,
        // qui annoncerait la même chose deux fois.
        Checkbox(checked = cochee, onCheckedChange = null, colors = couleursDeCase())
        Text(text = libelle, style = MaterialTheme.typography.bodyLarge)
    }
}
