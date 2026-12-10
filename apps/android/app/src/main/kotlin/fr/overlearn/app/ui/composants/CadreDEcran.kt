@file:OptIn(androidx.compose.ui.ExperimentalComposeUiApi::class)

package fr.overlearn.app.ui.composants

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import fr.overlearn.app.BuildConfig
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * UN ÉCRAN DE FORMULAIRE : contenu qui défile, ACTION QUI NE DÉFILE PAS.
 *
 * Ce cadre existe à cause d'un défaut vu sur l'appareil, pas d'une préférence :
 * l'écran « Ajouter un premier enfant » liste les niveaux scolaires, de CP à
 * Terminale. Sur un Pixel 7, clavier ouvert, le bouton « Enregistrer » se
 * retrouvait SOUS le bas de l'écran. Rien ne plantait, rien n'était grisé — le
 * parent voyait simplement un formulaire sans bouton, et le script de recette
 * a mis dix secondes à ne pas le trouver.
 *
 * La liste des niveaux vient de la base : elle grandira le jour où un niveau
 * sera ajouté, et un écran dont l'action dépend de la longueur d'une table est
 * un écran qui se cassera tout seul. D'où la séparation : ce qui se lit défile,
 * ce qui agit reste.
 *
 * Les messages (refus, succès) sont posés AVEC l'action, en bas : c'est là que
 * le regard est au moment du geste — c'est la leçon D5 d'iOS, appliquée à la
 * mise en page.
 */
@Composable
public fun CadreDEcran(
    titre: String,
    etiquette: String,
    modifier: Modifier = Modifier,
    intro: String? = null,
    action: @Composable (ColumnScope.() -> Unit)? = null,
    contenu: @Composable ColumnScope.() -> Unit,
) {
    Column(modifier = modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .weight(1f, fill = true)
                .verticalScroll(rememberScrollState())
                .padding(OverLearnSpace.panelPadding)
                .testTag(etiquette),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
        ) {
            Text(text = titre, style = MaterialTheme.typography.displayMedium)
            if (!intro.isNullOrEmpty()) {
                Text(text = intro, style = MaterialTheme.typography.bodyLarge)
            }
            contenu()
        }
        if (action != null) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(
                        horizontal = OverLearnSpace.panelPadding,
                        vertical = OverLearnSpace.stackSm,
                    ),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                action()
            }
        }
    }
}

/**
 * UNE ACTION SECONDAIRE, ET ELLE N'A PAS LE DROIT AU CORAIL.
 *
 * La charte ne tolère **qu'un seul accent par écran** : le corail habille le
 * bouton qui fait avancer, et lui seul. Or un `TextButton` de Material prend la
 * couleur primaire par défaut — si bien que « Se déconnecter », « Changer le
 * code parental » et « Supprimer mon compte » se mettaient à crier aussi fort
 * que « Enregistrer ». Vu sur la capture des réglages, le 2026-12-09.
 *
 * Ces actions restent lisibles et gardent leur cible de 44 px ; elles cessent
 * seulement de se présenter comme le geste principal.
 */
@Composable
public fun LienSecondaire(
    libelle: String,
    onClick: () -> Unit,
    etiquetteDeTest: String,
    modifier: Modifier = Modifier,
    /**
     * ACTIF, comme `BoutonPrincipal` — et pour la même raison.
     *
     * Une action secondaire posée sur un écran qui attend le serveur doit
     * attendre avec lui : « Relire le texte » pendant l'envoi d'une réponse
     * ouvrirait un texte au moment où la question change sous les doigts de
     * l'enfant. Par défaut actif, pour que les appels existants ne changent pas
     * de comportement.
     */
    actif: Boolean = true,
) {
    TextButton(
        onClick = onClick,
        enabled = actif,
        modifier = modifier
            .heightIn(min = OverLearnSize.touchTarget)
            .testTag(etiquetteDeTest),
        colors = ButtonDefaults.textButtonColors(
            contentColor = MaterialTheme.colorScheme.onSurface,
        ),
    ) { Text(text = libelle, style = MaterialTheme.typography.bodyLarge) }
}

/**
 * LE CONTENU D'UNE BOÎTE DE DIALOGUE, AVEC SES ÉTIQUETTES VISIBLES EN DEBUG.
 *
 * `testTagsAsResourceId` est posé une seule fois, sur la racine de l'activité
 * (`MainActivity`), et seulement en `debug`. Or une boîte de dialogue vit dans
 * une FENÊTRE À PART : son contenu ne descend pas de cette racine, et ses
 * étiquettes n'arrivaient donc pas dans le vidage d'UiAutomator. Le script de
 * recette voyait la boîte à l'écran et jurait qu'elle n'existait pas — six
 * essais de dix secondes, le 2026-12-09.
 *
 * Comme à la racine, rien n'est exposé en `release`.
 */
@Composable
public fun ContenuDeBoite(contenu: @Composable () -> Unit) {
    if (BuildConfig.DEBUG) {
        Box(Modifier.semantics { testTagsAsResourceId = true }) { contenu() }
    } else {
        contenu()
    }
}
