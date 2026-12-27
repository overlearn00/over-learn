package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.app.ui.theme.familleDe
import fr.overlearn.core.enfant.CLE_VOIX_LIRE_UN_MOT
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.MotDeLecture
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.metriquesDeLecture
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnFontFamily
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize

/**
 * LE STYLE DU TEXTE LU — UN SEUL, POUR LES DEUX ENDROITS QUI LE RENDENT.
 *
 * POURQUOI CE FICHIER EXISTE (lot A10). Le confort de lecture s'applique
 * maintenant à DEUX textes : la page qu'un enfant lit (`PageDeTexte`, dans le
 * lecteur) et la PHRASE D'EXEMPLE de son écran de réglages. Cette phrase est
 * tout l'intérêt de l'écran : « interligne » ne dit rien à un enfant de CM1,
 * une phrase qui s'écarte sous ses yeux, si.
 *
 * Or un aperçu qui ne suit pas EXACTEMENT le texte réel est pire qu'une absence
 * d'aperçu : l'enfant règle sur ce qu'il voit, et retrouve autre chose dans son
 * texte. Deux styles écrits séparément auraient divergé au premier changement —
 * une police ajoutée ici, un interligne arrondi là. Il n'y en a donc qu'un, et
 * `scripts/check-android-apercu.mjs` refuse qu'un écran s'en fabrique un autre.
 *
 * LE CALCUL, LUI, EST DANS `:core` (`metriquesDeLecture`) : il s'y prouve en
 * JVM, sans appareil. Ce fichier-ci ne fait que poser les unités d'Android.
 */

/**
 * LA TAILLE DE BASE VIENT DU THÈME, donc d'un token (`typography.text.body`,
 * 16 sp — le minimum de la charte dys). Le confort est un FACTEUR par-dessus :
 * aucune taille n'est écrite ici, et changer le token change les deux textes.
 */
@Composable
internal fun styleDeLecture(confort: ConfortDeLecture): TextStyle {
    val base = MaterialTheme.typography.bodyLarge
    val metriques = metriquesDeLecture(base.fontSize.value.toDouble(), confort)
    return base.copy(
        fontSize = metriques.taille.toFloat().sp,
        lineHeight = metriques.interligne.toFloat().sp,
        // Chaque mot est un texte d'UNE ligne, et Compose rogne par défaut
        // l'interligne de la première et de la dernière : sans `Trim.None`, le
        // réglage de l'enfant n'aurait aucun effet.
        lineHeightStyle = LineHeightStyle(
            alignment = LineHeightStyle.Alignment.Center,
            trim = LineHeightStyle.Trim.None,
        ),
        letterSpacing = metriques.lettres.toFloat().em,
        fontFamily = familleDeLecture(confort.police),
        // La charte dys interdit le texte justifié : le drapeau à gauche garde
        // des espaces réguliers, et une rivière blanche en moins. `Start` est
        // LOGIQUE : il suivra la droite le jour où l'arabe arrivera.
        textAlign = TextAlign.Start,
    )
}

/**
 * La famille Compose d'une police de lecture. Les trois sont EMBARQUÉES
 * (`res/font`), jamais appelées sur un réseau : c'est l'adresse d'un enfant qui
 * partirait sinon.
 */
@Composable
internal fun familleDeLecture(police: PoliceDeLecture): FontFamily = familleDe(
    when (police) {
        PoliceDeLecture.LEXEND -> OverLearnFontFamily.LEXEND
        PoliceDeLecture.ATKINSON -> OverLearnFontFamily.ATKINSON
        PoliceDeLecture.OPENDYSLEXIC -> OverLearnFontFamily.OPENDYSLEXIC
    },
)

/**
 * UN TEXTE LU, MOT À MOT — LE SEUL RENDU DE LECTURE DE L'APPLICATION.
 *
 * IL SERT À DEUX ENDROITS, ET C'EST TOUT L'INTÉRÊT (lot A10) : la page qu'un
 * enfant lit, et la PHRASE D'EXEMPLE de son écran de réglages. Ce n'est pas un
 * rendu « qui ressemble » : c'est le MÊME. Même police, même taille, même
 * interligne, même espacement des lettres, même surlignage du mot prononcé,
 * même appui pour écouter un mot. Un aperçu approchant aurait fait régler
 * l'enfant sur une chose et lire une autre.
 *
 * `FlowRow` passe à la ligne toute seule, et c'est exactement pourquoi la
 * coupure de paragraphe doit être un ÉLÉMENT et non un blanc : une rangée qui
 * passe à la ligne ne sait pas lire un `\n`. Un morceau marqué `estUneCoupure`
 * remplit donc la largeur restante, ce qui ferme la ligne et ouvre un
 * paragraphe.
 *
 * LA MESURE EST BORNÉE (`readingMeasure`, un token) : une ligne de texte trop
 * longue se perd à la lecture, et la charte dys le dit avant nous.
 *
 * L'ÉCART ENTRE DEUX LIGNES EST L'INTERLIGNE CHOISI, ET RIEN D'AUTRE. Chaque mot
 * avait une hauteur minimale de 44 dp, plus que l'interligne le plus large à la
 * taille normale (41,6) : le réglage ne changeait donc rien, et l'émulateur l'a
 * montré (ADR 0094). Un mot DANS une phrase est excepté de la cible de 44 (WCAG
 * 2.5.8), et Compose élargit de lui-même la zone d'appui d'un petit élément.
 *
 * LE BLANC EST POSÉ AVEC LE MOT QUI LE PRÉCÈDE. Seul, il passait parfois à la ligne et
 * la suivante commençait en retrait, vu sur l'émulateur lui aussi.
 *
 * LE MOT PRONONCÉ EST SURLIGNÉ (A8), et il vient de la PROGRESSION DU MOTEUR,
 * pas d'une minuterie : suivre une voix à l'oreille seule demande exactement ce
 * qu'un lecteur dys n'a pas. La couleur est `chipBg`, celle qu'iOS emploie au
 * même endroit (`ReadingView.highlight`) — aucune couleur n'est inventée, et
 * hors surlignage rien n'est peint, faute d'un token « transparent ».
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun TexteDeLecture(
    corps: String,
    confort: ConfortDeLecture,
    motPrononce: Int?,
    onMot: (MotDeLecture) -> Unit,
    etiquetteDeTest: String,
) {
    val palette = LocalPalette.current
    // L'étiquette d'accessibilité de l'appui, lue par TalkBack : « Lire à voix
    // haute ». Elle est lue UNE fois, hors de la boucle — un enfant peut avoir
    // deux cents mots sur une page.
    val libelleDeLAppui = texte(CLE_VOIX_LIRE_UN_MOT)
    val style = styleDeLecture(confort)
    val mots = motsDeLecture(corps)

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .widthIn(max = OverLearnSize.readingMeasure)
            .testTag(etiquetteDeTest),
    ) {
        FlowRow(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
        ) {
            mots.forEachIndexed { place, mot ->
                when {
                    mot.estUneCoupure -> Text(
                        text = "",
                        style = style,
                        modifier = Modifier
                            .fillMaxWidth()
                            .testTag(EtiquettesEnfant.LECTURE_COUPURE),
                    )

                    mot.estUnMot -> Row {
                        Text(
                            text = mot.texte,
                            style = style,
                            modifier = Modifier
                                .then(
                                    if (mot.rang == motPrononce) {
                                        Modifier.background(
                                            color = palette.chipBg,
                                            shape = RoundedCornerShape(OverLearnShape.radiusSmall),
                                        )
                                    } else {
                                        Modifier
                                    },
                                )
                                .clickable(onClickLabel = libelleDeLAppui) { onMot(mot) }
                                .testTag(EtiquettesEnfant.mot(mot.rang)),
                        )
                        mots.getOrNull(place + 1)
                            ?.takeIf { !it.estUnMot && !it.estUneCoupure }
                            ?.let { Text(text = it.texte, style = style) }
                    }
                }
            }
        }
    }
}
