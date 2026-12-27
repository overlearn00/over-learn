package fr.overlearn.app.ui.composants

import androidx.compose.material3.CheckboxColors
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.TextFieldColors
import androidx.compose.runtime.Composable
import fr.overlearn.app.ui.theme.LocalPalette

/*
 * CE QUI EST COCHÉ OU EN COURS DE SAISIE N'EST PAS AU CORAIL. Material peint les ronds,
 * les cases et le champ actif avec la couleur primaire, donc l'accent, qui appartient au
 * bouton qui fait avancer, et à lui seul. Vu sur les captures de l'émulateur (ADR 0094).
 */

/** Le rond d'un choix unique. C'est la LIGNE qui porte le geste et le rôle. */
@Composable
internal fun RondDeChoix(choisi: Boolean) {
    RadioButton(
        selected = choisi,
        onClick = null,
        colors = RadioButtonDefaults.colors(selectedColor = MaterialTheme.colorScheme.secondary),
    )
}

@Composable
internal fun couleursDeCase(): CheckboxColors = CheckboxDefaults.colors(
    checkedColor = MaterialTheme.colorScheme.secondary,
    checkmarkColor = MaterialTheme.colorScheme.onSecondary,
)

/**
 * Le champ actif prend le token du focus. Son libellé, un petit texte, était en corail
 * sur papier : un contraste sous AA.
 */
@Composable
internal fun couleursDeChamp(): TextFieldColors {
    val focus = LocalPalette.current.focusRing
    return OutlinedTextFieldDefaults.colors(
        focusedBorderColor = focus,
        focusedLabelColor = MaterialTheme.colorScheme.onSurface,
        cursorColor = focus,
    )
}
