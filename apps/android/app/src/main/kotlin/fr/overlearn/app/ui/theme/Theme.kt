package fr.overlearn.app.ui.theme

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowInsetsControllerCompat
import androidx.compose.foundation.shape.RoundedCornerShape
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnTheme
import fr.overlearn.designtokens.OverLearnTypography

/**
 * LE THÈME — la palette de Material 3 est REMPLACÉE, pas étendue (CLAUDE.md).
 *
 * Material arrive avec ses propres couleurs. Si on se contente d'en changer
 * deux ou trois, le premier composant qu'on n'a pas habillé dessine du violet
 * Material au milieu de la charte d'Aïda. Les trente-cinq fentes sont donc
 * TOUTES remplies depuis `tokens.json`, par `Tokens.kt` (lu par lien
 * symbolique : une seule source, aucune dérive).
 *
 * `dynamicColor` EST REFUSÉ. Material You repeindrait l'application avec les
 * couleurs du fond d'écran du téléphone. Sur une application de marque, dont
 * les contrastes sont vérifiés en AA par la CI, cela veut dire : charte perdue
 * et contrastes non vérifiés, sur un appareil que nous ne voyons jamais.
 *
 * UN SEUL ACCENT PAR ÉCRAN : le corail (`brandAccent`) habille le bouton qui
 * fait avancer, et lui seul. Il est donc en `primary` de Material — la fente du
 * bouton rempli — et l'indigo de marque tient `secondary` et les surfaces.
 */
private fun interligne(taille: TextUnit, facteur: Float): TextUnit =
    (taille.value * facteur).sp

private fun typographieOverLearn(): Typography {
    val corps = familleDe(OverLearnTypography.fontBody)

    // `titres` n'est PAS une valeur unique : Fraunces porte un axe optique, et
    // son dessin doit suivre la taille affichée (voir `Polices.kt`). Chaque
    // style de titre reçoit donc la famille accordée à SA taille.
    fun titres(taille: TextUnit) = familleFraunces(taille)

    fun style(
        taille: TextUnit,
        facteur: Float,
        graisse: androidx.compose.ui.text.font.FontWeight,
        famille: androidx.compose.ui.text.font.FontFamily = corps,
    ) = TextStyle(
        fontFamily = famille,
        fontSize = taille,
        lineHeight = interligne(taille, facteur),
        fontWeight = graisse,
    )

    fun titre(taille: TextUnit) = style(
        taille, OverLearnTypography.leadingTitle, OverLearnTypography.weightHeading, titres(taille),
    )

    // Fraunces pour les titres et les moments clés UNIQUEMENT (CLAUDE.md) :
    // `display*` et `headline*`. Lexend partout ailleurs.
    return Typography(
        displayLarge = style(
            OverLearnTypography.textHero.sp,
            OverLearnTypography.leadingTitle,
            OverLearnTypography.weightBold,
            titres(OverLearnTypography.textHero.sp),
        ),
        displayMedium = style(
            OverLearnTypography.textDisplay.sp,
            OverLearnTypography.leadingTitle,
            OverLearnTypography.weightHeading,
            titres(OverLearnTypography.textDisplay.sp),
        ),
        headlineMedium = style(
            OverLearnTypography.textTitle.sp,
            OverLearnTypography.leadingTitle,
            OverLearnTypography.weightHeading,
            titres(OverLearnTypography.textTitle.sp),
        ),
        // Les titres que Material pose de lui-même : boîtes de dialogue, calendrier,
        // horloge. Sans eux, ils sortent dans la police du téléphone.
        displaySmall = titre(OverLearnTypography.textDisplay.sp),
        headlineLarge = titre(OverLearnTypography.textDisplay.sp),
        headlineSmall = titre(OverLearnTypography.textTitle.sp),
        titleLarge = titre(OverLearnTypography.textTitle.sp),
        titleSmall = style(
            OverLearnTypography.textLabel.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightMedium,
        ),
        titleMedium = style(
            OverLearnTypography.textCardTitle.sp,
            OverLearnTypography.leadingTitle,
            OverLearnTypography.weightHeading,
        ),
        // Texte courant : 16 sp au minimum et interligne 1,6 — règles dys de la
        // charte, tenues par des tokens et vérifiées par la CI.
        bodyLarge = style(
            OverLearnTypography.textBody.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightRegular,
        ),
        bodyMedium = style(
            OverLearnTypography.textBody.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightRegular,
        ),
        bodySmall = style(
            OverLearnTypography.textBodySmall.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightRegular,
        ),
        labelLarge = style(
            OverLearnTypography.textLabel.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightMedium,
        ),
        labelMedium = style(
            OverLearnTypography.textMeta.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightMedium,
        ),
        labelSmall = style(
            OverLearnTypography.textCaption.sp,
            OverLearnTypography.leadingBody,
            OverLearnTypography.weightMedium,
        ),
    )
}

private val formes = Shapes(
    extraSmall = RoundedCornerShape(OverLearnShape.radiusSmall),
    small = RoundedCornerShape(OverLearnShape.radiusControl),
    medium = RoundedCornerShape(OverLearnShape.radiusCard),
    large = RoundedCornerShape(OverLearnShape.radiusCard),
    extraLarge = RoundedCornerShape(OverLearnShape.radiusCard),
)

private val schemaClair = lightColorScheme(
    primary = OverLearnTheme.Light.brandAccent,
    onPrimary = OverLearnTheme.Light.brandOnAccent,
    primaryContainer = OverLearnTheme.Light.surfaceAccentSubtle,
    onPrimaryContainer = OverLearnTheme.Light.textPrimary,
    inversePrimary = OverLearnTheme.Light.brandAccentHover,
    secondary = OverLearnTheme.Light.brandPrimary,
    onSecondary = OverLearnTheme.Light.brandOnPrimary,
    secondaryContainer = OverLearnTheme.Light.surfaceBrandSubtle,
    onSecondaryContainer = OverLearnTheme.Light.textBrand,
    tertiary = OverLearnTheme.Light.surfaceCelebrate,
    onTertiary = OverLearnTheme.Light.textOnCelebrate,
    tertiaryContainer = OverLearnTheme.Light.surfaceCelebrate,
    onTertiaryContainer = OverLearnTheme.Light.textOnCelebrate,
    background = OverLearnTheme.Light.surfacePage,
    onBackground = OverLearnTheme.Light.textPrimary,
    surface = OverLearnTheme.Light.surfacePage,
    onSurface = OverLearnTheme.Light.textPrimary,
    surfaceVariant = OverLearnTheme.Light.surfaceSunken,
    onSurfaceVariant = OverLearnTheme.Light.textSecondary,
    surfaceTint = OverLearnTheme.Light.brandPrimary,
    inverseSurface = OverLearnTheme.Light.surfaceInverse,
    inverseOnSurface = OverLearnTheme.Light.textOnInverse,
    error = OverLearnTheme.Light.feedbackErrorSolid,
    onError = OverLearnTheme.Light.feedbackErrorOnSolid,
    errorContainer = OverLearnTheme.Light.feedbackErrorBg,
    onErrorContainer = OverLearnTheme.Light.feedbackErrorFg,
    outline = OverLearnTheme.Light.borderDefault,
    outlineVariant = OverLearnTheme.Light.borderSubtle,
    scrim = OverLearnTheme.Light.shadowAmbient,
    surfaceBright = OverLearnTheme.Light.surfaceCard,
    surfaceDim = OverLearnTheme.Light.surfaceSunken,
    surfaceContainer = OverLearnTheme.Light.surfaceCard,
    surfaceContainerHigh = OverLearnTheme.Light.surfaceCard,
    surfaceContainerHighest = OverLearnTheme.Light.surfaceCard,
    surfaceContainerLow = OverLearnTheme.Light.surfacePage,
    surfaceContainerLowest = OverLearnTheme.Light.surfacePage,
)

private val schemaSombre = darkColorScheme(
    primary = OverLearnTheme.Dark.brandAccent,
    onPrimary = OverLearnTheme.Dark.brandOnAccent,
    primaryContainer = OverLearnTheme.Dark.surfaceAccentSubtle,
    onPrimaryContainer = OverLearnTheme.Dark.textPrimary,
    inversePrimary = OverLearnTheme.Dark.brandAccentHover,
    secondary = OverLearnTheme.Dark.brandPrimary,
    onSecondary = OverLearnTheme.Dark.brandOnPrimary,
    secondaryContainer = OverLearnTheme.Dark.surfaceBrandSubtle,
    onSecondaryContainer = OverLearnTheme.Dark.textBrand,
    tertiary = OverLearnTheme.Dark.surfaceCelebrate,
    onTertiary = OverLearnTheme.Dark.textOnCelebrate,
    tertiaryContainer = OverLearnTheme.Dark.surfaceCelebrate,
    onTertiaryContainer = OverLearnTheme.Dark.textOnCelebrate,
    background = OverLearnTheme.Dark.surfacePage,
    onBackground = OverLearnTheme.Dark.textPrimary,
    surface = OverLearnTheme.Dark.surfacePage,
    onSurface = OverLearnTheme.Dark.textPrimary,
    surfaceVariant = OverLearnTheme.Dark.surfaceSunken,
    onSurfaceVariant = OverLearnTheme.Dark.textSecondary,
    surfaceTint = OverLearnTheme.Dark.brandPrimary,
    inverseSurface = OverLearnTheme.Dark.surfaceInverse,
    inverseOnSurface = OverLearnTheme.Dark.textOnInverse,
    error = OverLearnTheme.Dark.feedbackErrorSolid,
    onError = OverLearnTheme.Dark.feedbackErrorOnSolid,
    errorContainer = OverLearnTheme.Dark.feedbackErrorBg,
    onErrorContainer = OverLearnTheme.Dark.feedbackErrorFg,
    outline = OverLearnTheme.Dark.borderDefault,
    outlineVariant = OverLearnTheme.Dark.borderSubtle,
    scrim = OverLearnTheme.Dark.shadowAmbient,
    surfaceBright = OverLearnTheme.Dark.surfaceCard,
    surfaceDim = OverLearnTheme.Dark.surfaceSunken,
    surfaceContainer = OverLearnTheme.Dark.surfaceCard,
    surfaceContainerHigh = OverLearnTheme.Dark.surfaceCard,
    surfaceContainerHighest = OverLearnTheme.Dark.surfaceCard,
    surfaceContainerLow = OverLearnTheme.Dark.surfacePage,
    surfaceContainerLowest = OverLearnTheme.Dark.surfacePage,
)

@Composable
public fun ThemeOverLearn(
    mode: ModeDeTheme,
    content: @Composable () -> Unit,
) {
    val sombre = when (mode) {
        ModeDeTheme.AUTOMATIQUE -> isSystemInDarkTheme()
        ModeDeTheme.CLAIR -> false
        ModeDeTheme.SOMBRE -> true
    }
    /*
      LES ICÔNES DU SYSTÈME SUIVENT LE THÈME DE L'APPLICATION, PAS CELUI DU
      TÉLÉPHONE.

      `enableEdgeToEdge()` choisit la couleur de l'heure et des icônes d'après
      le mode nuit DU SYSTÈME. Or le thème se règle DANS l'application : un
      parent qui met Over'Learn en sombre sur un téléphone clair se retrouvait
      avec des icônes sombres sur notre fond sombre — illisibles. Relevé en
      recette A5 le 2026-12-09, capture `a5-dette-barre-detat-sombre.png`.

      `isAppearanceLightStatusBars` veut dire « barre CLAIRE, donc icônes
      SOMBRES » : c'est l'inverse de `sombre`.

      En `SideEffect` : c'est une écriture dans le système, pas un état de la
      composition, et elle doit repartir à chaque recomposition qui change le
      thème. Rien n'est fait hors d'une activité — les tests de composants et
      les aperçus d'Android Studio n'en ont pas.
    */
    val vue = LocalView.current
    if (!vue.isInEditMode) {
        val fenetre = (vue.context as? Activity)?.window
        if (fenetre != null) {
            SideEffect {
                val controleur = WindowInsetsControllerCompat(fenetre, vue)
                controleur.isAppearanceLightStatusBars = !sombre
                controleur.isAppearanceLightNavigationBars = !sombre
            }
        }
    }

    CompositionLocalProvider(LocalPalette provides if (sombre) paletteSombre else paletteClaire) {
        MaterialTheme(
            colorScheme = if (sombre) schemaSombre else schemaClair,
            typography = typographieOverLearn(),
            shapes = formes,
            content = content,
        )
    }
}
