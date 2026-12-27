package fr.overlearn.app.ui.composants

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.foundation.text.KeyboardOptions
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES DEUX COMPOSANTS D'A1 — et leurs contraintes viennent de tokens.
 *
 * `heightIn(min = OverLearnSize.touchTarget)` : 44 dp, la cible tactile de la
 * charte. Ce n'est pas une préférence esthétique, c'est une règle
 * d'accessibilité que la CI vérifie ; un bouton de 32 dp se rate, et un enfant
 * le rate plus souvent qu'un adulte.
 *
 * Aucun `px`, aucun `#rrggbb` : tout vient de `Tokens.kt`.
 */
@Composable
public fun BoutonPrincipal(
    libelle: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    actif: Boolean = true,
    etiquetteDeTest: String? = null,
) {
    Button(
        onClick = onClick,
        enabled = actif,
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.control)
            .then(if (etiquetteDeTest != null) Modifier.testTag(etiquetteDeTest) else Modifier),
    ) {
        Text(text = libelle, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
public fun ChampDeTexte(
    valeur: String,
    onValeurChangee: (String) -> Unit,
    libelle: String,
    modifier: Modifier = Modifier,
    motDePasse: Boolean = false,
    derniereAction: Boolean = false,
    etiquetteDeTest: String? = null,
    clavier: KeyboardType = if (motDePasse) KeyboardType.Password else KeyboardType.Email,
) {
    OutlinedTextField(
        value = valeur,
        onValueChange = onValeurChangee,
        label = { Text(libelle) },
        singleLine = true,
        colors = couleursDeChamp(),
        visualTransformation =
            if (motDePasse) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            keyboardType = clavier,
            imeAction = if (derniereAction) ImeAction.Done else ImeAction.Next,
        ),
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.control)
            .then(if (etiquetteDeTest != null) Modifier.testTag(etiquetteDeTest) else Modifier),
    )
}

/** Un encart d'erreur : la couleur vient du token de retour, pas d'un rouge choisi. */
@Composable
public fun Encart(
    texte: String,
    modifier: Modifier = Modifier,
    erreur: Boolean = true,
    etiquetteDeTest: String? = null,
) {
    val palette = LocalPalette.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(vertical = OverLearnSpace.stackXs)
            .then(if (etiquetteDeTest != null) Modifier.testTag(etiquetteDeTest) else Modifier)
            .semantics { },
    ) {
        Text(
            text = texte,
            style = MaterialTheme.typography.bodyMedium,
            color = if (erreur) palette.feedbackErrorFg else palette.feedbackSuccessFg,
        )
    }
}
