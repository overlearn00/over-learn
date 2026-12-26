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
    public val feedbackWarningFg: Color,
    public val feedbackWarningBg: Color,
    public val feedbackInfoFg: Color,
    public val feedbackInfoBg: Color,
    public val textMuted: Color,
    // LA FÊTE ET L'AVATAR (A5). L'or est réservé à la réussite : un badge
    // gagné, et rien d'autre. Les palettes d'avatar sont les mêmes huit teints,
    // quatre nuances de cheveux et cinq tenues que le web et iOS — et elles
    // viennent du même `tokens.json`, donc du même contrôle de contraste.
    public val surfaceCelebrate: Color,
    /**
     * LA BARRE D'AVANCEMENT N'EST PAS L'ACCENT DE L'ÉCRAN.
     *
     * Le corail habille le bouton qui fait avancer, et lui seul (CLAUDE.md).
     * Une barre d'avancement corail mettait deux aplats d'accent sur le même
     * écran — relevé à l'audit d'A5 sur l'écran de progression. Le web et iOS
     * emploient déjà `track.bg` / `track.fill` : ce ne sont pas des couleurs
     * nouvelles, ce sont les tokens qu'Android n'avait pas branchés.
     */
    public val pisteFond: Color,
    public val pisteRemplissage: Color,
    /** La seconde paire de la charte : la matière de rang 2 (`subject.b`). */
    public val pisteFondAutre: Color,
    public val pisteRemplissageAutre: Color,
    /** La barre d'onglets du mode enfant (`nav.*`). */
    public val navFond: Color,
    public val navTexte: Color,
    public val navTexteActif: Color,
    /** La pastille choisie : l'aplat discret de la marque, jamais le corail. */
    public val chipBg: Color,
    public val chipFg: Color,
    public val textOnCelebrate: Color,
    public val avatarBg: Color,
    public val avatarOutline: Color,
    public val teints: List<Color>,
    public val cheveux: List<Color>,
    public val tenues: Map<String, Triple<Color, Color, Color>>,
) {
    /**
     * LA PISTE D'UNE MATIÈRE, PAR SON RANG ET NON PAR SON CODE : les matières
     * sont des données qu'Aïda règle, et la quatrième aura une couleur le jour
     * où elle arrive. Le web (`lib/subject-tone.ts`) et iOS comptent pareil —
     * modulo trois, et les teintes a et c partagent la même piste dans les
     * tokens (`subject.a.track`, `subject.c.track`).
     */
    public fun pisteDeMatiere(rang: Int): Piste =
        if (rang.mod(3) == 1) {
            Piste(pisteFondAutre, pisteRemplissageAutre)
        } else {
            Piste(pisteFond, pisteRemplissage)
        }
}

/** Le fond d'une piste et ce qui la remplit. */
public class Piste(public val fond: Color, public val remplissage: Color)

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
    feedbackWarningFg = OverLearnTheme.Light.feedbackWarningFg,
    feedbackWarningBg = OverLearnTheme.Light.feedbackWarningBg,
    feedbackInfoFg = OverLearnTheme.Light.feedbackInfoFg,
    feedbackInfoBg = OverLearnTheme.Light.feedbackInfoBg,
    textMuted = OverLearnTheme.Light.textMuted,
    surfaceCelebrate = OverLearnTheme.Light.surfaceCelebrate,
    pisteFond = OverLearnTheme.Light.trackBg,
    pisteRemplissage = OverLearnTheme.Light.trackFill,
    pisteFondAutre = OverLearnTheme.Light.trackBgAlt,
    pisteRemplissageAutre = OverLearnTheme.Light.trackFillAlt,
    navFond = OverLearnTheme.Light.navBg,
    navTexte = OverLearnTheme.Light.navFg,
    navTexteActif = OverLearnTheme.Light.navFgActive,
    chipBg = OverLearnTheme.Light.surfaceBrandSubtle,
    chipFg = OverLearnTheme.Light.textBrand,
    textOnCelebrate = OverLearnTheme.Light.textOnCelebrate,
    avatarBg = OverLearnTheme.Light.avatarBg,
    avatarOutline = OverLearnTheme.Light.avatarOutline,
    teints = listOf(
        OverLearnTheme.Light.avatarSkin1,
        OverLearnTheme.Light.avatarSkin2,
        OverLearnTheme.Light.avatarSkin3,
        OverLearnTheme.Light.avatarSkin4,
        OverLearnTheme.Light.avatarSkin5,
        OverLearnTheme.Light.avatarSkin6,
        OverLearnTheme.Light.avatarSkin7,
        OverLearnTheme.Light.avatarSkin8,
    ),
    cheveux = listOf(
        OverLearnTheme.Light.avatarHair1,
        OverLearnTheme.Light.avatarHair2,
        OverLearnTheme.Light.avatarHair3,
        OverLearnTheme.Light.avatarHair4,
    ),
    // L'ordre des trois couleurs compte : la première habille le buste, la
    // deuxième le col, la troisième l'accent du style.
    tenues = mapOf(
        "streetwear" to Triple(
            OverLearnTheme.Light.avatarOutfitStreetwear1,
            OverLearnTheme.Light.avatarOutfitStreetwear2,
            OverLearnTheme.Light.avatarOutfitStreetwear3,
        ),
        "gothique" to Triple(
            OverLearnTheme.Light.avatarOutfitGothique1,
            OverLearnTheme.Light.avatarOutfitGothique2,
            OverLearnTheme.Light.avatarOutfitGothique3,
        ),
        "classique" to Triple(
            OverLearnTheme.Light.avatarOutfitClassique1,
            OverLearnTheme.Light.avatarOutfitClassique2,
            OverLearnTheme.Light.avatarOutfitClassique3,
        ),
        "boheme" to Triple(
            OverLearnTheme.Light.avatarOutfitBoheme1,
            OverLearnTheme.Light.avatarOutfitBoheme2,
            OverLearnTheme.Light.avatarOutfitBoheme3,
        ),
        "sportif" to Triple(
            OverLearnTheme.Light.avatarOutfitSportif1,
            OverLearnTheme.Light.avatarOutfitSportif2,
            OverLearnTheme.Light.avatarOutfitSportif3,
        ),
    ),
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
    feedbackWarningFg = OverLearnTheme.Dark.feedbackWarningFg,
    feedbackWarningBg = OverLearnTheme.Dark.feedbackWarningBg,
    feedbackInfoFg = OverLearnTheme.Dark.feedbackInfoFg,
    feedbackInfoBg = OverLearnTheme.Dark.feedbackInfoBg,
    textMuted = OverLearnTheme.Dark.textMuted,
    surfaceCelebrate = OverLearnTheme.Dark.surfaceCelebrate,
    pisteFond = OverLearnTheme.Dark.trackBg,
    pisteRemplissage = OverLearnTheme.Dark.trackFill,
    pisteFondAutre = OverLearnTheme.Dark.trackBgAlt,
    pisteRemplissageAutre = OverLearnTheme.Dark.trackFillAlt,
    navFond = OverLearnTheme.Dark.navBg,
    navTexte = OverLearnTheme.Dark.navFg,
    navTexteActif = OverLearnTheme.Dark.navFgActive,
    chipBg = OverLearnTheme.Dark.surfaceBrandSubtle,
    chipFg = OverLearnTheme.Dark.textBrand,
    textOnCelebrate = OverLearnTheme.Dark.textOnCelebrate,
    avatarBg = OverLearnTheme.Dark.avatarBg,
    avatarOutline = OverLearnTheme.Dark.avatarOutline,
    teints = listOf(
        OverLearnTheme.Dark.avatarSkin1,
        OverLearnTheme.Dark.avatarSkin2,
        OverLearnTheme.Dark.avatarSkin3,
        OverLearnTheme.Dark.avatarSkin4,
        OverLearnTheme.Dark.avatarSkin5,
        OverLearnTheme.Dark.avatarSkin6,
        OverLearnTheme.Dark.avatarSkin7,
        OverLearnTheme.Dark.avatarSkin8,
    ),
    cheveux = listOf(
        OverLearnTheme.Dark.avatarHair1,
        OverLearnTheme.Dark.avatarHair2,
        OverLearnTheme.Dark.avatarHair3,
        OverLearnTheme.Dark.avatarHair4,
    ),
    // L'ordre des trois couleurs compte : la première habille le buste, la
    // deuxième le col, la troisième l'accent du style.
    tenues = mapOf(
        "streetwear" to Triple(
            OverLearnTheme.Dark.avatarOutfitStreetwear1,
            OverLearnTheme.Dark.avatarOutfitStreetwear2,
            OverLearnTheme.Dark.avatarOutfitStreetwear3,
        ),
        "gothique" to Triple(
            OverLearnTheme.Dark.avatarOutfitGothique1,
            OverLearnTheme.Dark.avatarOutfitGothique2,
            OverLearnTheme.Dark.avatarOutfitGothique3,
        ),
        "classique" to Triple(
            OverLearnTheme.Dark.avatarOutfitClassique1,
            OverLearnTheme.Dark.avatarOutfitClassique2,
            OverLearnTheme.Dark.avatarOutfitClassique3,
        ),
        "boheme" to Triple(
            OverLearnTheme.Dark.avatarOutfitBoheme1,
            OverLearnTheme.Dark.avatarOutfitBoheme2,
            OverLearnTheme.Dark.avatarOutfitBoheme3,
        ),
        "sportif" to Triple(
            OverLearnTheme.Dark.avatarOutfitSportif1,
            OverLearnTheme.Dark.avatarOutfitSportif2,
            OverLearnTheme.Dark.avatarOutfitSportif3,
        ),
    ),
)

/**
 * `staticCompositionLocalOf` et non `compositionLocalOf` : la palette ne change
 * qu'au changement de thème, donc à un moment où tout l'écran se redessine de
 * toute façon. La version statique évite à Compose de suivre chaque lecture.
 */
public val LocalPalette: androidx.compose.runtime.ProvidableCompositionLocal<PaletteOverLearn> =
    staticCompositionLocalOf { paletteClaire }
