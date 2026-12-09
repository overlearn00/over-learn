package fr.overlearn.app.ui.theme

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import fr.overlearn.designtokens.OverLearnTheme

/**
 * LES COULEURS SÉMANTIQUES, TELLES QUELLES.
 *
 * Material 3 n'a que trente-cinq fentes de couleur ; la charte en a bien plus
 * (fonds, pistes de progression, retours, palettes d'avatar). Les fentes de
 * Material sont remplies à partir des tokens (voir `Theme.kt`) et CE
 * `CompositionLocal` porte le reste — sous les noms EXACTS de
 * `tokens.json`, pour qu'une couleur se cherche de la même façon dans le code
 * web, Swift et Kotlin.
 *
 * Aucun composant ne lit une primitive : il lit un token sémantique, et un
 * token sémantique est ce que ce fichier expose (CLAUDE.md, couche 2 sur 3).
 */
public class PaletteOverLearn(
    public val surfacePage: Color,
    public val surfaceCard: Color,
    public val surfaceSunken: Color,
    public val surfaceInverse: Color,
    public val textPrimary: Color,
    public val textSecondary: Color,
    public val textOnInverse: Color,
    public val brandPrimary: Color,
    public val brandOnPrimary: Color,
    public val brandAccent: Color,
    public val brandOnAccent: Color,
    public val borderSubtle: Color,
    public val borderDefault: Color,
    public val borderStrong: Color,
    public val focusRing: Color,
    public val feedbackErrorFg: Color,
    public val feedbackErrorBg: Color,
    public val feedbackSuccessFg: Color,
    public val feedbackSuccessBg: Color,
)

internal val paletteClaire = PaletteOverLearn(
    surfacePage = OverLearnTheme.Light.surfacePage,
    surfaceCard = OverLearnTheme.Light.surfaceCard,
    surfaceSunken = OverLearnTheme.Light.surfaceSunken,
    surfaceInverse = OverLearnTheme.Light.surfaceInverse,
    textPrimary = OverLearnTheme.Light.textPrimary,
    textSecondary = OverLearnTheme.Light.textSecondary,
    textOnInverse = OverLearnTheme.Light.textOnInverse,
    brandPrimary = OverLearnTheme.Light.brandPrimary,
    brandOnPrimary = OverLearnTheme.Light.brandOnPrimary,
    brandAccent = OverLearnTheme.Light.brandAccent,
    brandOnAccent = OverLearnTheme.Light.brandOnAccent,
    borderSubtle = OverLearnTheme.Light.borderSubtle,
    borderDefault = OverLearnTheme.Light.borderDefault,
    borderStrong = OverLearnTheme.Light.borderStrong,
    focusRing = OverLearnTheme.Light.focusRing,
    feedbackErrorFg = OverLearnTheme.Light.feedbackErrorFg,
    feedbackErrorBg = OverLearnTheme.Light.feedbackErrorBg,
    feedbackSuccessFg = OverLearnTheme.Light.feedbackSuccessFg,
    feedbackSuccessBg = OverLearnTheme.Light.feedbackSuccessBg,
)

internal val paletteSombre = PaletteOverLearn(
    surfacePage = OverLearnTheme.Dark.surfacePage,
    surfaceCard = OverLearnTheme.Dark.surfaceCard,
    surfaceSunken = OverLearnTheme.Dark.surfaceSunken,
    surfaceInverse = OverLearnTheme.Dark.surfaceInverse,
    textPrimary = OverLearnTheme.Dark.textPrimary,
    textSecondary = OverLearnTheme.Dark.textSecondary,
    textOnInverse = OverLearnTheme.Dark.textOnInverse,
    brandPrimary = OverLearnTheme.Dark.brandPrimary,
    brandOnPrimary = OverLearnTheme.Dark.brandOnPrimary,
    brandAccent = OverLearnTheme.Dark.brandAccent,
    brandOnAccent = OverLearnTheme.Dark.brandOnAccent,
    borderSubtle = OverLearnTheme.Dark.borderSubtle,
    borderDefault = OverLearnTheme.Dark.borderDefault,
    borderStrong = OverLearnTheme.Dark.borderStrong,
    focusRing = OverLearnTheme.Dark.focusRing,
    feedbackErrorFg = OverLearnTheme.Dark.feedbackErrorFg,
    feedbackErrorBg = OverLearnTheme.Dark.feedbackErrorBg,
    feedbackSuccessFg = OverLearnTheme.Dark.feedbackSuccessFg,
    feedbackSuccessBg = OverLearnTheme.Dark.feedbackSuccessBg,
)

/**
 * `staticCompositionLocalOf` et non `compositionLocalOf` : la palette ne change
 * qu'au changement de thème, donc à un moment où tout l'écran se redessine de
 * toute façon. La version statique évite à Compose de suivre chaque lecture.
 */
public val LocalPalette: androidx.compose.runtime.ProvidableCompositionLocal<PaletteOverLearn> =
    staticCompositionLocalOf { paletteClaire }
