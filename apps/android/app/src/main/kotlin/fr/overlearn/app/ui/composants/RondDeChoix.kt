package fr.overlearn.app.ui.composants

import androidx.compose.material3.CheckboxColors
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.runtime.Composable

/*
 * CE QUI EST COCHÉ EST À L'INDIGO DE MARQUE, PAS AU CORAIL. Material peint les ronds et
 * les cases avec la couleur primaire, donc l'accent, qui appartient au bouton qui fait
 * avancer, et à lui seul. Vu sur les captures de l'émulateur (ADR 0094).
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
