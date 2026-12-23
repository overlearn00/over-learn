package fr.overlearn.app.ui.enfant

import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import fr.overlearn.app.R
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.OngletEnfant
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA BARRE D'ONGLETS DU MODE ENFANT — les quatre destinations du site.
 *
 * L'ONGLET ACTIF SE VOIT SANS LA COULEUR : un trait plein au-dessus de l'icône,
 * et l'annonce « sélectionné » pour TalkBack. L'or seul ne dirait rien à un
 * enfant qui ne le distingue pas de l'ivoire.
 */
@Composable
internal fun BarreDOnglets(actif: OngletEnfant, onOnglet: (OngletEnfant) -> Unit) {
    val palette = LocalPalette.current
    val nomDeLaBarre = texte("nav.tabs.label")
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(palette.navFond)
            .heightIn(min = OverLearnSize.navHeight)
            .selectableGroup()
            .semantics { contentDescription = nomDeLaBarre }
            .testTag(EtiquettesEnfant.ONGLETS),
    ) {
        OngletEnfant.entries.forEach { onglet ->
            val choisi = onglet == actif
            val encre = if (choisi) palette.navTexteActif else palette.navTexte
            Column(
                modifier = Modifier
                    .weight(1f)
                    .heightIn(min = OverLearnSize.navHeight)
                    .selectable(
                        selected = choisi,
                        onClick = { onOnglet(onglet) },
                        role = Role.Tab,
                    )
                    .testTag(EtiquettesEnfant.onglet(onglet)),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(
                    OverLearnSpace.inlineXs,
                    Alignment.CenterVertically,
                ),
            ) {
                Box(
                    modifier = Modifier
                        .width(OverLearnSize.icon)
                        .height(OverLearnShape.borderFocus)
                        .background(if (choisi) encre else Color.Transparent),
                )
                Icon(
                    painter = painterResource(dessinDe(onglet)),
                    contentDescription = null,
                    tint = encre,
                    modifier = Modifier.size(OverLearnSize.icon),
                )
                Text(
                    text = texte(onglet.cle),
                    style = MaterialTheme.typography.labelSmall,
                    color = encre,
                    textAlign = TextAlign.Center,
                )
            }
        }
    }
}

@DrawableRes
private fun dessinDe(onglet: OngletEnfant): Int = when (onglet) {
    OngletEnfant.ACCUEIL -> R.drawable.ic_nav_house
    OngletEnfant.EXERCICES -> R.drawable.ic_nav_list_checks
    OngletEnfant.COURS -> R.drawable.ic_nav_book_open
    OngletEnfant.PROGRES -> R.drawable.ic_nav_trending_up
}
