// GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
// Régénérer : pnpm tokens:build.
//
// Android vient APRÈS iOS (plan `docs/plan-ios.md`, section ANDROID). Ce fichier
// est tenu à jour dès maintenant pour qu'une divergence casse ici, à la
// génération, et non six mois plus tard au premier écran Compose.

package fr.overlearn.designtokens

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object OverLearnTheme {
    object Light {
        val surfacePage = Color(0xFFFAF7F2)
        val surfaceCard = Color(0xFFFFFFFF)
        val surfaceSunken = Color(0xFFF1EBE1)
        val surfaceInverse = Color(0xFF2E3457)
        val surfaceBrandSubtle = Color(0xFFE6DDEC)
        val surfaceAccentSubtle = Color(0xFFF5A38F)
        val surfaceCelebrate = Color(0xFFF4C95D)
        val textPrimary = Color(0xFF232049)
        val textSecondary = Color(0xFF5A5678)
        val textMuted = Color(0xFF5A5678)
        val textOnInverse = Color(0xFFFAF7F2)
        val textOnCelebrate = Color(0xFF1D2140)
        val textLink = Color(0xFF2E3457)
        val textBrand = Color(0xFF2E3457)
        val textAccent = Color(0xFFB8442B)
        val brandPrimary = Color(0xFF2E3457)
        val brandPrimaryHover = Color(0xFF1D2140)
        val brandOnPrimary = Color(0xFFFAF7F2)
        val brandAccent = Color(0xFFE8735A)
        val brandAccentHover = Color(0xFFE26A50)
        val brandOnAccent = Color(0xFF1D2140)
        val borderSubtle = Color(0x1F232049)
        val borderDefault = Color(0x47232049)
        val borderStrong = Color(0xFF2E3457)
        val borderAccent = Color(0xFF8B6F9E)
        val navBg = Color(0xFF2E3457)
        val navFg = Color(0xFFFAF7F2)
        val navFgActive = Color(0xFFF4C95D)
        val trackBg = Color(0xFFD9D2C4)
        val trackFill = Color(0xFF2E3457)
        val trackBgAlt = Color(0xFFE6DDEC)
        val trackFillAlt = Color(0xFF8B6F9E)
        val feedbackSuccessFg = Color(0xFF2F7D6B)
        val feedbackSuccessBg = Color(0xFFF0F7F4)
        val feedbackSuccessSolid = Color(0xFF2F7D6B)
        val feedbackSuccessOnSolid = Color(0xFFFFFFFF)
        val feedbackErrorFg = Color(0xFFB3402F)
        val feedbackErrorBg = Color(0xFFFCEDEA)
        val feedbackErrorSolid = Color(0xFFB3402F)
        val feedbackErrorOnSolid = Color(0xFFFFFFFF)
        val feedbackWarningFg = Color(0xFF1D2140)
        val feedbackWarningBg = Color(0xFFF4C95D)
        val feedbackWarningSolid = Color(0xFFF4C95D)
        val feedbackWarningOnSolid = Color(0xFF1D2140)
        val feedbackInfoFg = Color(0xFF2E3457)
        val feedbackInfoBg = Color(0xFFE6DDEC)
        val feedbackInfoSolid = Color(0xFFE6DDEC)
        val feedbackInfoOnSolid = Color(0xFF2E3457)
        val focusRing = Color(0xFF2E3457)
        val shadowSoft = Color(0x12232049)
        val shadowAmbient = Color(0x1F232049)
        val avatarBg = Color(0xFFE6DDEC)
        val avatarOutline = Color(0x4D232049)
        val avatarSkin1 = Color(0xFFF6DFCB)
        val avatarSkin2 = Color(0xFFEBC7A3)
        val avatarSkin3 = Color(0xFFD9A97C)
        val avatarSkin4 = Color(0xFFC08A5D)
        val avatarSkin5 = Color(0xFFA06A44)
        val avatarSkin6 = Color(0xFF7F4E31)
        val avatarSkin7 = Color(0xFF5E3722)
        val avatarSkin8 = Color(0xFF3E2518)
        val avatarHair1 = Color(0xFF1C1A17)
        val avatarHair2 = Color(0xFF3E2518)
        val avatarHair3 = Color(0xFF7F4E31)
        val avatarHair4 = Color(0xFFC9A47A)
        val avatarOutfitStreetwear1 = Color(0xFF1C1C22)
        val avatarOutfitStreetwear2 = Color(0xFF3A3A44)
        val avatarOutfitStreetwear3 = Color(0xFFE8735A)
        val avatarOutfitGothique1 = Color(0xFF14101F)
        val avatarOutfitGothique2 = Color(0xFF3D1F3F)
        val avatarOutfitGothique3 = Color(0xFF8B6F9E)
        val avatarOutfitClassique1 = Color(0xFF2E3457)
        val avatarOutfitClassique2 = Color(0xFFFAF7F2)
        val avatarOutfitClassique3 = Color(0xFFC9A47A)
        val avatarOutfitBoheme1 = Color(0xFFC97B5A)
        val avatarOutfitBoheme2 = Color(0xFF9DAE8F)
        val avatarOutfitBoheme3 = Color(0xFFF4C95D)
        val avatarOutfitSportif1 = Color(0xFF3B4CCA)
        val avatarOutfitSportif2 = Color(0xFFFAF7F2)
        val avatarOutfitSportif3 = Color(0xFFE8735A)
    }
    object Dark {
        val surfacePage = Color(0xFF1A1830)
        val surfaceCard = Color(0xFF232049)
        val surfaceSunken = Color(0xFF2A2750)
        val surfaceInverse = Color(0xFF1D2140)
        val surfaceBrandSubtle = Color(0xFF322C4D)
        val surfaceAccentSubtle = Color(0xFF3C2733)
        val surfaceCelebrate = Color(0xFFF4C95D)
        val textPrimary = Color(0xFFF2EFE9)
        val textSecondary = Color(0xFFC9C5DE)
        val textMuted = Color(0xFFC9C5DE)
        val textOnInverse = Color(0xFFFAF7F2)
        val textOnCelebrate = Color(0xFF1D2140)
        val textLink = Color(0xFFB9C0E0)
        val textBrand = Color(0xFFB9C0E0)
        val textAccent = Color(0xFFF5A38F)
        val brandPrimary = Color(0xFFB9C0E0)
        val brandPrimaryHover = Color(0xFFD5DAEE)
        val brandOnPrimary = Color(0xFF1D2140)
        val brandAccent = Color(0xFFF5A38F)
        val brandAccentHover = Color(0xFFE8735A)
        val brandOnAccent = Color(0xFF1D2140)
        val borderSubtle = Color(0x24F2EFE9)
        val borderDefault = Color(0x52F2EFE9)
        val borderStrong = Color(0xFFB9C0E0)
        val borderAccent = Color(0xFFD6C9E2)
        val navBg = Color(0xFF1D2140)
        val navFg = Color(0xFFFAF7F2)
        val navFgActive = Color(0xFFF4C95D)
        val trackBg = Color(0xFF3A3660)
        val trackFill = Color(0xFFB9C0E0)
        val trackBgAlt = Color(0xFF322C4D)
        val trackFillAlt = Color(0xFFD6C9E2)
        val feedbackSuccessFg = Color(0xFF9FD8C7)
        val feedbackSuccessBg = Color(0xFF1E3B35)
        val feedbackSuccessSolid = Color(0xFF9FD8C7)
        val feedbackSuccessOnSolid = Color(0xFF1E3B35)
        val feedbackErrorFg = Color(0xFFF2B5AA)
        val feedbackErrorBg = Color(0xFF3D201A)
        val feedbackErrorSolid = Color(0xFFF2B5AA)
        val feedbackErrorOnSolid = Color(0xFF3D201A)
        val feedbackWarningFg = Color(0xFFF4C95D)
        val feedbackWarningBg = Color(0xFF2A2750)
        val feedbackWarningSolid = Color(0xFFF4C95D)
        val feedbackWarningOnSolid = Color(0xFF1D2140)
        val feedbackInfoFg = Color(0xFFD6C9E2)
        val feedbackInfoBg = Color(0xFF322C4D)
        val feedbackInfoSolid = Color(0xFFD6C9E2)
        val feedbackInfoOnSolid = Color(0xFF322C4D)
        val focusRing = Color(0xFFF4C95D)
        val shadowSoft = Color(0x730A0818)
        val shadowAmbient = Color(0xA60A0818)
        val avatarBg = Color(0xFF322C4D)
        val avatarOutline = Color(0x52F2EFE9)
        val avatarSkin1 = Color(0xFFF6DFCB)
        val avatarSkin2 = Color(0xFFEBC7A3)
        val avatarSkin3 = Color(0xFFD9A97C)
        val avatarSkin4 = Color(0xFFC08A5D)
        val avatarSkin5 = Color(0xFFA06A44)
        val avatarSkin6 = Color(0xFF7F4E31)
        val avatarSkin7 = Color(0xFF5E3722)
        val avatarSkin8 = Color(0xFF3E2518)
        val avatarHair1 = Color(0xFF1C1A17)
        val avatarHair2 = Color(0xFF3E2518)
        val avatarHair3 = Color(0xFF7F4E31)
        val avatarHair4 = Color(0xFFC9A47A)
        val avatarOutfitStreetwear1 = Color(0xFF1C1C22)
        val avatarOutfitStreetwear2 = Color(0xFF3A3A44)
        val avatarOutfitStreetwear3 = Color(0xFFE8735A)
        val avatarOutfitGothique1 = Color(0xFF14101F)
        val avatarOutfitGothique2 = Color(0xFF3D1F3F)
        val avatarOutfitGothique3 = Color(0xFF8B6F9E)
        val avatarOutfitClassique1 = Color(0xFF2E3457)
        val avatarOutfitClassique2 = Color(0xFFFAF7F2)
        val avatarOutfitClassique3 = Color(0xFFC9A47A)
        val avatarOutfitBoheme1 = Color(0xFFC97B5A)
        val avatarOutfitBoheme2 = Color(0xFF9DAE8F)
        val avatarOutfitBoheme3 = Color(0xFFF4C95D)
        val avatarOutfitSportif1 = Color(0xFF3B4CCA)
        val avatarOutfitSportif2 = Color(0xFFFAF7F2)
        val avatarOutfitSportif3 = Color(0xFFE8735A)
    }

    enum class ColorToken(val key: String) {
        SURFACEPAGE("surface.page"),
        SURFACECARD("surface.card"),
        SURFACESUNKEN("surface.sunken"),
        SURFACEINVERSE("surface.inverse"),
        SURFACEBRANDSUBTLE("surface.brand-subtle"),
        SURFACEACCENTSUBTLE("surface.accent-subtle"),
        SURFACECELEBRATE("surface.celebrate"),
        TEXTPRIMARY("text.primary"),
        TEXTSECONDARY("text.secondary"),
        TEXTMUTED("text.muted"),
        TEXTONINVERSE("text.on-inverse"),
        TEXTONCELEBRATE("text.on-celebrate"),
        TEXTLINK("text.link"),
        TEXTBRAND("text.brand"),
        TEXTACCENT("text.accent"),
        BRANDPRIMARY("brand.primary"),
        BRANDPRIMARYHOVER("brand.primary-hover"),
        BRANDONPRIMARY("brand.on-primary"),
        BRANDACCENT("brand.accent"),
        BRANDACCENTHOVER("brand.accent-hover"),
        BRANDONACCENT("brand.on-accent"),
        BORDERSUBTLE("border.subtle"),
        BORDERDEFAULT("border.default"),
        BORDERSTRONG("border.strong"),
        BORDERACCENT("border.accent"),
        NAVBG("nav.bg"),
        NAVFG("nav.fg"),
        NAVFGACTIVE("nav.fg-active"),
        TRACKBG("track.bg"),
        TRACKFILL("track.fill"),
        TRACKBGALT("track.bg-alt"),
        TRACKFILLALT("track.fill-alt"),
        FEEDBACKSUCCESSFG("feedback.success.fg"),
        FEEDBACKSUCCESSBG("feedback.success.bg"),
        FEEDBACKSUCCESSSOLID("feedback.success.solid"),
        FEEDBACKSUCCESSONSOLID("feedback.success.on-solid"),
        FEEDBACKERRORFG("feedback.error.fg"),
        FEEDBACKERRORBG("feedback.error.bg"),
        FEEDBACKERRORSOLID("feedback.error.solid"),
        FEEDBACKERRORONSOLID("feedback.error.on-solid"),
        FEEDBACKWARNINGFG("feedback.warning.fg"),
        FEEDBACKWARNINGBG("feedback.warning.bg"),
        FEEDBACKWARNINGSOLID("feedback.warning.solid"),
        FEEDBACKWARNINGONSOLID("feedback.warning.on-solid"),
        FEEDBACKINFOFG("feedback.info.fg"),
        FEEDBACKINFOBG("feedback.info.bg"),
        FEEDBACKINFOSOLID("feedback.info.solid"),
        FEEDBACKINFOONSOLID("feedback.info.on-solid"),
        FOCUSRING("focus.ring"),
        SHADOWSOFT("shadow.soft"),
        SHADOWAMBIENT("shadow.ambient"),
        AVATARBG("avatar.bg"),
        AVATAROUTLINE("avatar.outline"),
        AVATARSKIN1("avatar.skin.1"),
        AVATARSKIN2("avatar.skin.2"),
        AVATARSKIN3("avatar.skin.3"),
        AVATARSKIN4("avatar.skin.4"),
        AVATARSKIN5("avatar.skin.5"),
        AVATARSKIN6("avatar.skin.6"),
        AVATARSKIN7("avatar.skin.7"),
        AVATARSKIN8("avatar.skin.8"),
        AVATARHAIR1("avatar.hair.1"),
        AVATARHAIR2("avatar.hair.2"),
        AVATARHAIR3("avatar.hair.3"),
        AVATARHAIR4("avatar.hair.4"),
        AVATAROUTFITSTREETWEAR1("avatar.outfit.streetwear.1"),
        AVATAROUTFITSTREETWEAR2("avatar.outfit.streetwear.2"),
        AVATAROUTFITSTREETWEAR3("avatar.outfit.streetwear.3"),
        AVATAROUTFITGOTHIQUE1("avatar.outfit.gothique.1"),
        AVATAROUTFITGOTHIQUE2("avatar.outfit.gothique.2"),
        AVATAROUTFITGOTHIQUE3("avatar.outfit.gothique.3"),
        AVATAROUTFITCLASSIQUE1("avatar.outfit.classique.1"),
        AVATAROUTFITCLASSIQUE2("avatar.outfit.classique.2"),
        AVATAROUTFITCLASSIQUE3("avatar.outfit.classique.3"),
        AVATAROUTFITBOHEME1("avatar.outfit.boheme.1"),
        AVATAROUTFITBOHEME2("avatar.outfit.boheme.2"),
        AVATAROUTFITBOHEME3("avatar.outfit.boheme.3"),
        AVATAROUTFITSPORTIF1("avatar.outfit.sportif.1"),
        AVATAROUTFITSPORTIF2("avatar.outfit.sportif.2"),
        AVATAROUTFITSPORTIF3("avatar.outfit.sportif.3"),
    }

    fun color(token: ColorToken, dark: Boolean): Color = if (dark) dark(token) else light(token)

    fun light(token: ColorToken): Color = when (token) {
        ColorToken.SURFACEPAGE -> Light.surfacePage
        ColorToken.SURFACECARD -> Light.surfaceCard
        ColorToken.SURFACESUNKEN -> Light.surfaceSunken
        ColorToken.SURFACEINVERSE -> Light.surfaceInverse
        ColorToken.SURFACEBRANDSUBTLE -> Light.surfaceBrandSubtle
        ColorToken.SURFACEACCENTSUBTLE -> Light.surfaceAccentSubtle
        ColorToken.SURFACECELEBRATE -> Light.surfaceCelebrate
        ColorToken.TEXTPRIMARY -> Light.textPrimary
        ColorToken.TEXTSECONDARY -> Light.textSecondary
        ColorToken.TEXTMUTED -> Light.textMuted
        ColorToken.TEXTONINVERSE -> Light.textOnInverse
        ColorToken.TEXTONCELEBRATE -> Light.textOnCelebrate
        ColorToken.TEXTLINK -> Light.textLink
        ColorToken.TEXTBRAND -> Light.textBrand
        ColorToken.TEXTACCENT -> Light.textAccent
        ColorToken.BRANDPRIMARY -> Light.brandPrimary
        ColorToken.BRANDPRIMARYHOVER -> Light.brandPrimaryHover
        ColorToken.BRANDONPRIMARY -> Light.brandOnPrimary
        ColorToken.BRANDACCENT -> Light.brandAccent
        ColorToken.BRANDACCENTHOVER -> Light.brandAccentHover
        ColorToken.BRANDONACCENT -> Light.brandOnAccent
        ColorToken.BORDERSUBTLE -> Light.borderSubtle
        ColorToken.BORDERDEFAULT -> Light.borderDefault
        ColorToken.BORDERSTRONG -> Light.borderStrong
        ColorToken.BORDERACCENT -> Light.borderAccent
        ColorToken.NAVBG -> Light.navBg
        ColorToken.NAVFG -> Light.navFg
        ColorToken.NAVFGACTIVE -> Light.navFgActive
        ColorToken.TRACKBG -> Light.trackBg
        ColorToken.TRACKFILL -> Light.trackFill
        ColorToken.TRACKBGALT -> Light.trackBgAlt
        ColorToken.TRACKFILLALT -> Light.trackFillAlt
        ColorToken.FEEDBACKSUCCESSFG -> Light.feedbackSuccessFg
        ColorToken.FEEDBACKSUCCESSBG -> Light.feedbackSuccessBg
        ColorToken.FEEDBACKSUCCESSSOLID -> Light.feedbackSuccessSolid
        ColorToken.FEEDBACKSUCCESSONSOLID -> Light.feedbackSuccessOnSolid
        ColorToken.FEEDBACKERRORFG -> Light.feedbackErrorFg
        ColorToken.FEEDBACKERRORBG -> Light.feedbackErrorBg
        ColorToken.FEEDBACKERRORSOLID -> Light.feedbackErrorSolid
        ColorToken.FEEDBACKERRORONSOLID -> Light.feedbackErrorOnSolid
        ColorToken.FEEDBACKWARNINGFG -> Light.feedbackWarningFg
        ColorToken.FEEDBACKWARNINGBG -> Light.feedbackWarningBg
        ColorToken.FEEDBACKWARNINGSOLID -> Light.feedbackWarningSolid
        ColorToken.FEEDBACKWARNINGONSOLID -> Light.feedbackWarningOnSolid
        ColorToken.FEEDBACKINFOFG -> Light.feedbackInfoFg
        ColorToken.FEEDBACKINFOBG -> Light.feedbackInfoBg
        ColorToken.FEEDBACKINFOSOLID -> Light.feedbackInfoSolid
        ColorToken.FEEDBACKINFOONSOLID -> Light.feedbackInfoOnSolid
        ColorToken.FOCUSRING -> Light.focusRing
        ColorToken.SHADOWSOFT -> Light.shadowSoft
        ColorToken.SHADOWAMBIENT -> Light.shadowAmbient
        ColorToken.AVATARBG -> Light.avatarBg
        ColorToken.AVATAROUTLINE -> Light.avatarOutline
        ColorToken.AVATARSKIN1 -> Light.avatarSkin1
        ColorToken.AVATARSKIN2 -> Light.avatarSkin2
        ColorToken.AVATARSKIN3 -> Light.avatarSkin3
        ColorToken.AVATARSKIN4 -> Light.avatarSkin4
        ColorToken.AVATARSKIN5 -> Light.avatarSkin5
        ColorToken.AVATARSKIN6 -> Light.avatarSkin6
        ColorToken.AVATARSKIN7 -> Light.avatarSkin7
        ColorToken.AVATARSKIN8 -> Light.avatarSkin8
        ColorToken.AVATARHAIR1 -> Light.avatarHair1
        ColorToken.AVATARHAIR2 -> Light.avatarHair2
        ColorToken.AVATARHAIR3 -> Light.avatarHair3
        ColorToken.AVATARHAIR4 -> Light.avatarHair4
        ColorToken.AVATAROUTFITSTREETWEAR1 -> Light.avatarOutfitStreetwear1
        ColorToken.AVATAROUTFITSTREETWEAR2 -> Light.avatarOutfitStreetwear2
        ColorToken.AVATAROUTFITSTREETWEAR3 -> Light.avatarOutfitStreetwear3
        ColorToken.AVATAROUTFITGOTHIQUE1 -> Light.avatarOutfitGothique1
        ColorToken.AVATAROUTFITGOTHIQUE2 -> Light.avatarOutfitGothique2
        ColorToken.AVATAROUTFITGOTHIQUE3 -> Light.avatarOutfitGothique3
        ColorToken.AVATAROUTFITCLASSIQUE1 -> Light.avatarOutfitClassique1
        ColorToken.AVATAROUTFITCLASSIQUE2 -> Light.avatarOutfitClassique2
        ColorToken.AVATAROUTFITCLASSIQUE3 -> Light.avatarOutfitClassique3
        ColorToken.AVATAROUTFITBOHEME1 -> Light.avatarOutfitBoheme1
        ColorToken.AVATAROUTFITBOHEME2 -> Light.avatarOutfitBoheme2
        ColorToken.AVATAROUTFITBOHEME3 -> Light.avatarOutfitBoheme3
        ColorToken.AVATAROUTFITSPORTIF1 -> Light.avatarOutfitSportif1
        ColorToken.AVATAROUTFITSPORTIF2 -> Light.avatarOutfitSportif2
        ColorToken.AVATAROUTFITSPORTIF3 -> Light.avatarOutfitSportif3
    }

    fun dark(token: ColorToken): Color = when (token) {
        ColorToken.SURFACEPAGE -> Dark.surfacePage
        ColorToken.SURFACECARD -> Dark.surfaceCard
        ColorToken.SURFACESUNKEN -> Dark.surfaceSunken
        ColorToken.SURFACEINVERSE -> Dark.surfaceInverse
        ColorToken.SURFACEBRANDSUBTLE -> Dark.surfaceBrandSubtle
        ColorToken.SURFACEACCENTSUBTLE -> Dark.surfaceAccentSubtle
        ColorToken.SURFACECELEBRATE -> Dark.surfaceCelebrate
        ColorToken.TEXTPRIMARY -> Dark.textPrimary
        ColorToken.TEXTSECONDARY -> Dark.textSecondary
        ColorToken.TEXTMUTED -> Dark.textMuted
        ColorToken.TEXTONINVERSE -> Dark.textOnInverse
        ColorToken.TEXTONCELEBRATE -> Dark.textOnCelebrate
        ColorToken.TEXTLINK -> Dark.textLink
        ColorToken.TEXTBRAND -> Dark.textBrand
        ColorToken.TEXTACCENT -> Dark.textAccent
        ColorToken.BRANDPRIMARY -> Dark.brandPrimary
        ColorToken.BRANDPRIMARYHOVER -> Dark.brandPrimaryHover
        ColorToken.BRANDONPRIMARY -> Dark.brandOnPrimary
        ColorToken.BRANDACCENT -> Dark.brandAccent
        ColorToken.BRANDACCENTHOVER -> Dark.brandAccentHover
        ColorToken.BRANDONACCENT -> Dark.brandOnAccent
        ColorToken.BORDERSUBTLE -> Dark.borderSubtle
        ColorToken.BORDERDEFAULT -> Dark.borderDefault
        ColorToken.BORDERSTRONG -> Dark.borderStrong
        ColorToken.BORDERACCENT -> Dark.borderAccent
        ColorToken.NAVBG -> Dark.navBg
        ColorToken.NAVFG -> Dark.navFg
        ColorToken.NAVFGACTIVE -> Dark.navFgActive
        ColorToken.TRACKBG -> Dark.trackBg
        ColorToken.TRACKFILL -> Dark.trackFill
        ColorToken.TRACKBGALT -> Dark.trackBgAlt
        ColorToken.TRACKFILLALT -> Dark.trackFillAlt
        ColorToken.FEEDBACKSUCCESSFG -> Dark.feedbackSuccessFg
        ColorToken.FEEDBACKSUCCESSBG -> Dark.feedbackSuccessBg
        ColorToken.FEEDBACKSUCCESSSOLID -> Dark.feedbackSuccessSolid
        ColorToken.FEEDBACKSUCCESSONSOLID -> Dark.feedbackSuccessOnSolid
        ColorToken.FEEDBACKERRORFG -> Dark.feedbackErrorFg
        ColorToken.FEEDBACKERRORBG -> Dark.feedbackErrorBg
        ColorToken.FEEDBACKERRORSOLID -> Dark.feedbackErrorSolid
        ColorToken.FEEDBACKERRORONSOLID -> Dark.feedbackErrorOnSolid
        ColorToken.FEEDBACKWARNINGFG -> Dark.feedbackWarningFg
        ColorToken.FEEDBACKWARNINGBG -> Dark.feedbackWarningBg
        ColorToken.FEEDBACKWARNINGSOLID -> Dark.feedbackWarningSolid
        ColorToken.FEEDBACKWARNINGONSOLID -> Dark.feedbackWarningOnSolid
        ColorToken.FEEDBACKINFOFG -> Dark.feedbackInfoFg
        ColorToken.FEEDBACKINFOBG -> Dark.feedbackInfoBg
        ColorToken.FEEDBACKINFOSOLID -> Dark.feedbackInfoSolid
        ColorToken.FEEDBACKINFOONSOLID -> Dark.feedbackInfoOnSolid
        ColorToken.FOCUSRING -> Dark.focusRing
        ColorToken.SHADOWSOFT -> Dark.shadowSoft
        ColorToken.SHADOWAMBIENT -> Dark.shadowAmbient
        ColorToken.AVATARBG -> Dark.avatarBg
        ColorToken.AVATAROUTLINE -> Dark.avatarOutline
        ColorToken.AVATARSKIN1 -> Dark.avatarSkin1
        ColorToken.AVATARSKIN2 -> Dark.avatarSkin2
        ColorToken.AVATARSKIN3 -> Dark.avatarSkin3
        ColorToken.AVATARSKIN4 -> Dark.avatarSkin4
        ColorToken.AVATARSKIN5 -> Dark.avatarSkin5
        ColorToken.AVATARSKIN6 -> Dark.avatarSkin6
        ColorToken.AVATARSKIN7 -> Dark.avatarSkin7
        ColorToken.AVATARSKIN8 -> Dark.avatarSkin8
        ColorToken.AVATARHAIR1 -> Dark.avatarHair1
        ColorToken.AVATARHAIR2 -> Dark.avatarHair2
        ColorToken.AVATARHAIR3 -> Dark.avatarHair3
        ColorToken.AVATARHAIR4 -> Dark.avatarHair4
        ColorToken.AVATAROUTFITSTREETWEAR1 -> Dark.avatarOutfitStreetwear1
        ColorToken.AVATAROUTFITSTREETWEAR2 -> Dark.avatarOutfitStreetwear2
        ColorToken.AVATAROUTFITSTREETWEAR3 -> Dark.avatarOutfitStreetwear3
        ColorToken.AVATAROUTFITGOTHIQUE1 -> Dark.avatarOutfitGothique1
        ColorToken.AVATAROUTFITGOTHIQUE2 -> Dark.avatarOutfitGothique2
        ColorToken.AVATAROUTFITGOTHIQUE3 -> Dark.avatarOutfitGothique3
        ColorToken.AVATAROUTFITCLASSIQUE1 -> Dark.avatarOutfitClassique1
        ColorToken.AVATAROUTFITCLASSIQUE2 -> Dark.avatarOutfitClassique2
        ColorToken.AVATAROUTFITCLASSIQUE3 -> Dark.avatarOutfitClassique3
        ColorToken.AVATAROUTFITBOHEME1 -> Dark.avatarOutfitBoheme1
        ColorToken.AVATAROUTFITBOHEME2 -> Dark.avatarOutfitBoheme2
        ColorToken.AVATAROUTFITBOHEME3 -> Dark.avatarOutfitBoheme3
        ColorToken.AVATAROUTFITSPORTIF1 -> Dark.avatarOutfitSportif1
        ColorToken.AVATAROUTFITSPORTIF2 -> Dark.avatarOutfitSportif2
        ColorToken.AVATAROUTFITSPORTIF3 -> Dark.avatarOutfitSportif3
    }
}

enum class OverLearnFontFamily(val key: String) {
    LEXEND("lexend"),
    FRAUNCES("fraunces"),
    SYSTEMMONOSPACED("systemMonospaced"),
    ATKINSON("atkinson"),
    OPENDYSLEXIC("opendyslexic"),
}

data class OverLearnTextSize(val sp: androidx.compose.ui.unit.TextUnit)

object OverLearnTypography {
    val fontBody = OverLearnFontFamily.LEXEND
    val fontHeading = OverLearnFontFamily.FRAUNCES
    val fontMono = OverLearnFontFamily.SYSTEMMONOSPACED
    val textBody = OverLearnTextSize(16.sp)
    val textBodySmall = OverLearnTextSize(14.sp)
    val textLabel = OverLearnTextSize(14.sp)
    val textMeta = OverLearnTextSize(13.sp)
    val textCaption = OverLearnTextSize(12.sp)
    val textCardTitle = OverLearnTextSize(20.sp)
    val textTitle = OverLearnTextSize(22.sp)
    val textDisplay = OverLearnTextSize(24.sp)
    val textHero = OverLearnTextSize(32.sp)
    const val leadingBody = 1.6f
    const val leadingReading = 1.9f
    const val leadingTitle = 1.2f
    val weightRegular = FontWeight(400)
    val weightMedium = FontWeight(500)
    val weightHeading = FontWeight(600)
    val weightBold = FontWeight(700)
    const val trackingTitleEm = -0.01f
    val fontReadingLexend = OverLearnFontFamily.LEXEND
    val fontReadingAtkinson = OverLearnFontFamily.ATKINSON
    val fontReadingOpendyslexic = OverLearnFontFamily.OPENDYSLEXIC
}

object OverLearnSpace {
    val none = 0.dp
    val inlineXs = 4.dp
    val inlineSm = 8.dp
    val inlineTight = 10.dp
    val inlineMd = 16.dp
    val inlineLg = 20.dp
    val stackXs = 4.dp
    val stack2xs = 6.dp
    val stackSm = 12.dp
    val stackMd = 16.dp
    val stackLg = 32.dp
    val stackXl = 48.dp
    val cardPaddingBlock = 12.dp
    val cardPaddingInline = 14.dp
    val panelPadding = 16.dp
    val readingPadding = 18.dp
    val chipPaddingBlock = 6.dp
    val chipPaddingInline = 10.dp
    val pageGutter = 20.dp
    val pageTop = 28.dp
}

object OverLearnShape {
    val radiusSmall = 6.dp
    val radiusControl = 12.dp
    val radiusCard = 16.dp
    val radiusBubble = 14.dp
    val radiusPill = 9999.dp
    val borderHairline = 1.dp
    val borderControl = 1.5.dp
    val borderFocus = 3.dp
}

object OverLearnSize {
    val touchTarget = 44.dp
    val control = 48.dp
    val controlTall = 52.dp
    val navHeight = 72.dp
    val avatarLarge = 84.dp
    val thumb = 80.dp
    val avatarSmall = 52.dp
    val trackHeight = 6.dp
    val readingMeasure = 544.dp
    val pageMeasure = 1024.dp
    val childMeasure = 416.dp
    val formMeasure = 512.dp
    val cardMinMeasure = 256.dp
    val checkTarget = 20.dp
    val hidden = 1.dp
    val phoneWidth = 375.dp
    val containerMeasure = 1200.dp
    val textMeasure = 520.dp
    val sidebarMeasure = 248.dp
    val icon = 20.dp
    val iconLarge = 24.dp
    const val gridColumns = 12
}

object OverLearnBreakpoint {
    val xs = 375.dp
    val md = 768.dp
    val lg = 1024.dp
    val xl = 1440.dp
}

object OverLearnMotion {
    const val durationFastMillis = 120
    const val durationNormalMillis = 220
}

data class OverLearnShadowLayer(
    val xDp: Float,
    val yDp: Float,
    val blurDp: Float,
    val color: OverLearnTheme.ColorToken,
)

data class OverLearnShadowStyle(val layers: List<OverLearnShadowLayer>)

object OverLearnShadow {
    val none = OverLearnShadowStyle(listOf())
    val card = OverLearnShadowStyle(listOf(
        OverLearnShadowLayer(0f, 1f, 2f, OverLearnTheme.ColorToken.SHADOWSOFT),
    ))
    val raised = OverLearnShadowStyle(listOf(
        OverLearnShadowLayer(0f, 2f, 4f, OverLearnTheme.ColorToken.SHADOWSOFT),
        OverLearnShadowLayer(0f, 8f, 16f, OverLearnTheme.ColorToken.SHADOWAMBIENT),
    ))
    val overlay = OverLearnShadowStyle(listOf(
        OverLearnShadowLayer(0f, 12f, 32f, OverLearnTheme.ColorToken.SHADOWAMBIENT),
    ))
}

object OverLearnComponent {
    val buttonPrimaryBg = OverLearnTheme.ColorToken.BRANDPRIMARY
    val buttonPrimaryFg = OverLearnTheme.ColorToken.BRANDONPRIMARY
    val buttonPrimaryBgHover = OverLearnTheme.ColorToken.BRANDPRIMARYHOVER
    val buttonSecondaryBg = OverLearnTheme.ColorToken.SURFACECARD
    val buttonSecondaryFg = OverLearnTheme.ColorToken.TEXTBRAND
    val buttonSecondaryBorder = OverLearnTheme.ColorToken.BORDERSTRONG
    val buttonAccentBg = OverLearnTheme.ColorToken.BRANDACCENT
    val buttonAccentFg = OverLearnTheme.ColorToken.BRANDONACCENT
    val buttonAccentBgHover = OverLearnTheme.ColorToken.BRANDACCENTHOVER
    val buttonRadius = OverLearnShape.radiusControl
    val buttonPaddingBlock = OverLearnSpace.inlineSm
    val buttonPaddingInline = OverLearnSpace.inlineMd
    val buttonMinSize = OverLearnSize.touchTarget
    val buttonHeight = OverLearnSize.control
    val buttonHeightTall = OverLearnSize.controlTall
    val cardBg = OverLearnTheme.ColorToken.SURFACECARD
    val cardBorder = OverLearnTheme.ColorToken.BORDERSUBTLE
    val cardRadius = OverLearnShape.radiusCard
    val cardPadding = OverLearnSpace.stackMd
    val cardPaddingBlock = OverLearnSpace.cardPaddingBlock
    val cardPaddingInline = OverLearnSpace.cardPaddingInline
    val panelBg = OverLearnTheme.ColorToken.SURFACESUNKEN
    val panelRadius = OverLearnShape.radiusCard
    val panelPadding = OverLearnSpace.panelPadding
    val outlineCardBorder = OverLearnTheme.ColorToken.BORDERSTRONG
    val outlineCardWidth = OverLearnShape.borderControl
    val bubbleBg = OverLearnTheme.ColorToken.SURFACEPAGE
    val bubbleFg = OverLearnTheme.ColorToken.TEXTPRIMARY
    val bubbleRadius = OverLearnShape.radiusBubble
    val chipBg = OverLearnTheme.ColorToken.SURFACEBRANDSUBTLE
    val chipFg = OverLearnTheme.ColorToken.TEXTBRAND
    val chipRadius = OverLearnShape.radiusPill
    val chipPaddingBlock = OverLearnSpace.chipPaddingBlock
    val chipPaddingInline = OverLearnSpace.chipPaddingInline
    val celebrateBg = OverLearnTheme.ColorToken.SURFACECELEBRATE
    val celebrateFg = OverLearnTheme.ColorToken.TEXTONCELEBRATE
    val navBg = OverLearnTheme.ColorToken.NAVBG
    val navFg = OverLearnTheme.ColorToken.NAVFG
    val navFgActive = OverLearnTheme.ColorToken.NAVFGACTIVE
    val navHeight = OverLearnSize.navHeight
    val trackBg = OverLearnTheme.ColorToken.TRACKBG
    val trackFill = OverLearnTheme.ColorToken.TRACKFILL
    val trackHeight = OverLearnSize.trackHeight
    val fieldBg = OverLearnTheme.ColorToken.SURFACECARD
    val fieldBorder = OverLearnTheme.ColorToken.BORDERDEFAULT
    val fieldFg = OverLearnTheme.ColorToken.TEXTPRIMARY
    val fieldRadius = OverLearnShape.radiusControl
    val readingBg = OverLearnTheme.ColorToken.SURFACESUNKEN
    val readingFg = OverLearnTheme.ColorToken.TEXTPRIMARY
    val readingLeading = OverLearnTypography.leadingReading
    val readingMeasure = OverLearnSize.readingMeasure
    val readingFontLexend = OverLearnTypography.fontReadingLexend
    val readingFontAtkinson = OverLearnTypography.fontReadingAtkinson
    val readingFontOpendyslexic = OverLearnTypography.fontReadingOpendyslexic
    val readingPadding = OverLearnSpace.readingPadding
    val readingRadius = OverLearnShape.radiusCard
    val titleFont = OverLearnTypography.fontHeading
    val titleWeight = OverLearnTypography.weightHeading
    val titleTracking = OverLearnTypography.trackingTitleEm
    val logoMark = OverLearnTheme.ColorToken.BRANDACCENT
    val logoBubble = OverLearnTheme.ColorToken.BRANDACCENT
    val logoOnBubble = OverLearnTheme.ColorToken.BRANDONACCENT
    val logoTile = OverLearnTheme.ColorToken.SURFACEPAGE
    val pageMeasure = OverLearnSize.pageMeasure
    val childMeasure = OverLearnSize.childMeasure
    val formMeasure = OverLearnSize.formMeasure
    val cardMinMeasure = OverLearnSize.cardMinMeasure
    val checkSize = OverLearnSize.checkTarget
    val hiddenSize = OverLearnSize.hidden
    val previewWidth = OverLearnSize.phoneWidth
    val heroBg = OverLearnTheme.ColorToken.SURFACEBRANDSUBTLE
    val heroFg = OverLearnTheme.ColorToken.TEXTPRIMARY
    val highlightBg = OverLearnTheme.ColorToken.SURFACEACCENTSUBTLE
    val highlightFg = OverLearnTheme.ColorToken.TEXTPRIMARY
    val avatarBg = OverLearnTheme.ColorToken.AVATARBG
    val avatarOutline = OverLearnTheme.ColorToken.AVATAROUTLINE
    val avatarSizeLarge = OverLearnSize.avatarLarge
    val avatarSizeSmall = OverLearnSize.avatarSmall
    val cardShadow = OverLearnShadow.card
    val menuShadow = OverLearnShadow.overlay
    val menuBg = OverLearnTheme.ColorToken.SURFACECARD
    val menuBorder = OverLearnTheme.ColorToken.BORDERSUBTLE
    val menuRadius = OverLearnShape.radiusControl
    val sidebarBg = OverLearnTheme.ColorToken.NAVBG
    val sidebarFg = OverLearnTheme.ColorToken.NAVFG
    val sidebarFgActive = OverLearnTheme.ColorToken.NAVFGACTIVE
    val sidebarMeasure = OverLearnSize.sidebarMeasure
    val pageContainer = OverLearnSize.containerMeasure
    val proseMeasure = OverLearnSize.textMeasure
    val iconSize = OverLearnSize.icon
    val iconSizeLarge = OverLearnSize.iconLarge
    val gridColumns = OverLearnSize.gridColumns
    val gridGutter = OverLearnSpace.stackMd
    val bandPlainBg = OverLearnTheme.ColorToken.SURFACESUNKEN
    val bandTintBg = OverLearnTheme.ColorToken.SURFACEBRANDSUBTLE
    val subjectABg = OverLearnTheme.ColorToken.SURFACEINVERSE
    val subjectAFg = OverLearnTheme.ColorToken.TEXTONINVERSE
    val subjectATrackBg = OverLearnTheme.ColorToken.TRACKBG
    val subjectATrackFill = OverLearnTheme.ColorToken.TRACKFILL
    val subjectBBg = OverLearnTheme.ColorToken.SURFACEBRANDSUBTLE
    val subjectBFg = OverLearnTheme.ColorToken.TEXTBRAND
    val subjectBTrackBg = OverLearnTheme.ColorToken.TRACKBGALT
    val subjectBTrackFill = OverLearnTheme.ColorToken.TRACKFILLALT
    val subjectCBg = OverLearnTheme.ColorToken.SURFACECELEBRATE
    val subjectCFg = OverLearnTheme.ColorToken.TEXTONCELEBRATE
    val subjectCTrackBg = OverLearnTheme.ColorToken.TRACKBG
    val subjectCTrackFill = OverLearnTheme.ColorToken.TRACKFILL
    val featureIconTintBg = OverLearnTheme.ColorToken.SURFACEBRANDSUBTLE
    val featureIconTintFg = OverLearnTheme.ColorToken.TEXTBRAND
    val featureIconCelebrateBg = OverLearnTheme.ColorToken.SURFACECELEBRATE
    val featureIconCelebrateFg = OverLearnTheme.ColorToken.TEXTONCELEBRATE
    val planAccent = OverLearnTheme.ColorToken.SURFACECELEBRATE
    val planCheckBg = OverLearnTheme.ColorToken.SURFACECELEBRATE
    val planCheckFg = OverLearnTheme.ColorToken.TEXTONCELEBRATE
    val planDetailBg = OverLearnTheme.ColorToken.SURFACECARD
    val planDetailFg = OverLearnTheme.ColorToken.TEXTSECONDARY
    val planDetailRule = OverLearnTheme.ColorToken.BORDERACCENT
}

