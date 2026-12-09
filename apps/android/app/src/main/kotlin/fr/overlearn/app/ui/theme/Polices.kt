// LE SEUL CONSENTEMENT À UNE API EXPÉRIMENTALE DE TOUT LE CLIENT, ET IL EST ICI.
//
// `Font(resId, weight, style, variationSettings)` — la surcharge qui accepte les
// axes d'une police variable — est marquée `@ExperimentalTextApi`. Sans elle,
// Android charge Fraunces à SES défauts, c'est-à-dire `wght = 900` et
// `opsz = 9` : du très gras dessiné pour du 9 points, en guise de titre. Le
// choix est donc entre une API que Google peut renommer et une charte fausse à
// l'écran ; le renommage se répare en une ligne, dans ce fichier.
//
// Ce que cela coûte : une montée de Compose peut casser la compilation de ces
// deux fonctions. Rien d'autre du client n'en dépend.
@file:OptIn(androidx.compose.ui.text.ExperimentalTextApi::class)

package fr.overlearn.app.ui.theme

import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import fr.overlearn.app.R
import fr.overlearn.designtokens.OverLearnFontFamily
import fr.overlearn.designtokens.OverLearnTypography

/**
 * LES POLICES DE LA CHARTE, EMBARQUÉES, JAMAIS APPELÉES SUR UN RÉSEAU.
 *
 * Fraunces pour les titres et les moments clés uniquement, Lexend pour tout le
 * reste (CLAUDE.md). Les deux fichiers de `res/font/` sont rendus par
 * `scripts/polices-android.py` à partir des WOFF2 que le web utilise déjà :
 * même fonte, même version, même licence. Aucun appel à `fonts.gstatic.com`,
 * jamais — c'est l'adresse IP d'un enfant qui serait partie sinon.
 *
 * CE SONT DES POLICES VARIABLES, ET C'EST UN PIÈGE SI ON L'IGNORE.
 *
 * Fraunces a deux axes, et ses valeurs par DÉFAUT sont `wght = 900` et
 * `opsz = 9`. Autrement dit : qui se contente de `Font(R.font.overlearn_fraunces)`
 * obtient du noir très gras dessiné pour du corps de 9 points, en guise de
 * titre. Les deux axes sont donc écrits ici, explicitement, à chaque fois.
 *
 * `opsz` suit la TAILLE du style qui demande la police, comme le fait le
 * navigateur avec `font-optical-sizing: auto` (le web est notre référence
 * visuelle). D'où une famille par taille de titre, construite à la demande :
 * c'est ce que `Theme.kt` appelle. Sans cela, un titre de 32 sp et un titre de
 * carte de 20 sp partageraient le même dessin, et l'un des deux serait faux.
 *
 * Ce que le sous-ensemble embarqué ne couvre pas : les latines étendues
 * (ş, ł, ă…). Elles sortent du jeu `latin`, dont `scripts/polices-android.py`
 * vérifie qu'il couvre les 1116 textes de `ui_strings`. Un prénom d'enfant qui
 * en porte une est rendu par Android avec le glyphe de la police système, pour
 * ce caractère-là : lisible, d'un dessin un peu différent, jamais un carré
 * vide. Les fichiers `-latin-ext` du dépôt ne contiennent que les caractères
 * étendus, sans l'ASCII, et deux polices VARIABLES ne se fusionnent pas.
 */
private fun fraunces(graisse: FontWeight, tailleOptique: TextUnit): Font = Font(
    R.font.overlearn_fraunces,
    weight = graisse,
    variationSettings = FontVariation.Settings(
        FontVariation.weight(graisse.weight),
        FontVariation.opticalSizing(tailleOptique),
    ),
)

private fun lexend(graisse: FontWeight): Font = Font(
    R.font.overlearn_lexend,
    weight = graisse,
    variationSettings = FontVariation.Settings(FontVariation.weight(graisse.weight)),
)

/**
 * LES DEUX POLICES DE CONFORT DE LECTURE (ADR 0034), ET ELLES NE SONT PAS
 * VARIABLES.
 *
 * Atkinson Hyperlegible et OpenDyslexic arrivent en deux fichiers — régulier et
 * gras —, donc pas d'axe à régler : c'est la graisse du fichier qui compte, et
 * Compose choisit le bon. Aucune des deux n'est présentée comme un remède :
 * il n'existe pas de police qui soigne la dyslexie, et ce qui aide, c'est de
 * pouvoir essayer.
 *
 * Elles n'écrivent QUE le corps d'un texte de lecture, jamais l'interface. Les
 * signes qui leur manquent (Ÿ et l'espace fine insécable pour Atkinson,
 * l'insécable ordinaire pour OpenDyslexic) sont rendus par Android avec le
 * glyphe de la police système, caractère par caractère :
 * `scripts/polices-android.py` les ÉCRIT à la conversion plutôt que de les
 * laisser découvrir à l'écran.
 */
private val FamilleAtkinson: FontFamily = FontFamily(
    Font(R.font.overlearn_atkinson, weight = FontWeight.Normal),
    Font(R.font.overlearn_atkinson_bold, weight = FontWeight.Bold),
)

private val FamilleOpenDyslexic: FontFamily = FontFamily(
    Font(R.font.overlearn_opendyslexic, weight = FontWeight.Normal),
    Font(R.font.overlearn_opendyslexic_bold, weight = FontWeight.Bold),
)

/**
 * Lexend : une seule famille pour toute l'interface, avec les trois graisses de
 * la charte. Lexend n'a pas d'axe optique — rien à faire suivre.
 */
public val FamilleLexend: FontFamily = FontFamily(
    lexend(OverLearnTypography.weightRegular),
    lexend(OverLearnTypography.weightHeading),
    lexend(OverLearnTypography.weightBold),
)

/**
 * Fraunces à une taille donnée. Appelée par `Theme.kt` pour chaque style de
 * titre, afin que l'axe optique corresponde à ce qui est réellement affiché.
 */
public fun familleFraunces(taille: TextUnit): FontFamily = FontFamily(
    fraunces(OverLearnTypography.weightRegular, taille),
    fraunces(OverLearnTypography.weightHeading, taille),
    fraunces(OverLearnTypography.weightBold, taille),
)

/**
 * La famille par défaut d'un token, quand la taille n'entre pas en jeu.
 *
 * Fraunces y prend la taille de son usage le plus courant, le titre d'écran :
 * un appel qui connaît sa taille passe plutôt par `familleFraunces`.
 */
public fun familleDe(token: OverLearnFontFamily): FontFamily = when (token) {
    OverLearnFontFamily.LEXEND -> FamilleLexend
    OverLearnFontFamily.FRAUNCES -> familleFraunces(OverLearnTypography.textTitle.sp)
    // Celle-ci est bien la bonne : le token DIT « monospace du système ».
    OverLearnFontFamily.SYSTEMMONOSPACED -> FontFamily.Monospace
    // La dette écrite en A1 est payée avec l'écran qui l'emploie (lot A4) :
    // les deux polices de confort sont embarquées.
    OverLearnFontFamily.ATKINSON -> FamilleAtkinson
    OverLearnFontFamily.OPENDYSLEXIC -> FamilleOpenDyslexic
}
