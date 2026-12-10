// GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
// Régénérer : pnpm tokens:build. La CI échoue si ce fichier diverge de la source.
//
// Trois couches, comme sur le web : primitives -> semantic -> component.
// Les primitives ne sont PAS exportées : un composant n'en référence jamais une.

import CoreGraphics
import SwiftUI

public enum OverLearnTheme {
    public enum Light {
        public static let surfacePage = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let surfaceCard = Color(.sRGB, red: 1.0000, green: 1.0000, blue: 1.0000, opacity: 1.0000)
        public static let surfaceSunken = Color(.sRGB, red: 0.9451, green: 0.9216, blue: 0.8824, opacity: 1.0000)
        public static let surfaceInverse = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let surfaceBrandSubtle = Color(.sRGB, red: 0.9020, green: 0.8667, blue: 0.9255, opacity: 1.0000)
        public static let surfaceAccentSubtle = Color(.sRGB, red: 0.9608, green: 0.6392, blue: 0.5608, opacity: 1.0000)
        public static let surfaceCelebrate = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let textPrimary = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 1.0000)
        public static let textSecondary = Color(.sRGB, red: 0.3529, green: 0.3373, blue: 0.4706, opacity: 1.0000)
        public static let textMuted = Color(.sRGB, red: 0.3529, green: 0.3373, blue: 0.4706, opacity: 1.0000)
        public static let textOnInverse = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let textOnCelebrate = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let textLink = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let textBrand = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let textAccent = Color(.sRGB, red: 0.7216, green: 0.2667, blue: 0.1686, opacity: 1.0000)
        public static let brandPrimary = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let brandPrimaryHover = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let brandOnPrimary = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let brandAccent = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
        public static let brandAccentHover = Color(.sRGB, red: 0.8863, green: 0.4157, blue: 0.3137, opacity: 1.0000)
        public static let brandOnAccent = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let borderSubtle = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 0.1200)
        public static let borderDefault = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 0.2800)
        public static let borderStrong = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let borderAccent = Color(.sRGB, red: 0.5451, green: 0.4353, blue: 0.6196, opacity: 1.0000)
        public static let navBg = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let navFg = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let navFgActive = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let trackBg = Color(.sRGB, red: 0.8510, green: 0.8235, blue: 0.7686, opacity: 1.0000)
        public static let trackFill = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let trackBgAlt = Color(.sRGB, red: 0.9020, green: 0.8667, blue: 0.9255, opacity: 1.0000)
        public static let trackFillAlt = Color(.sRGB, red: 0.5451, green: 0.4353, blue: 0.6196, opacity: 1.0000)
        public static let feedbackSuccessFg = Color(.sRGB, red: 0.1843, green: 0.4902, blue: 0.4196, opacity: 1.0000)
        public static let feedbackSuccessBg = Color(.sRGB, red: 0.9412, green: 0.9686, blue: 0.9569, opacity: 1.0000)
        public static let feedbackSuccessSolid = Color(.sRGB, red: 0.1843, green: 0.4902, blue: 0.4196, opacity: 1.0000)
        public static let feedbackSuccessOnSolid = Color(.sRGB, red: 1.0000, green: 1.0000, blue: 1.0000, opacity: 1.0000)
        public static let feedbackErrorFg = Color(.sRGB, red: 0.7020, green: 0.2510, blue: 0.1843, opacity: 1.0000)
        public static let feedbackErrorBg = Color(.sRGB, red: 0.9882, green: 0.9294, blue: 0.9176, opacity: 1.0000)
        public static let feedbackErrorSolid = Color(.sRGB, red: 0.7020, green: 0.2510, blue: 0.1843, opacity: 1.0000)
        public static let feedbackErrorOnSolid = Color(.sRGB, red: 1.0000, green: 1.0000, blue: 1.0000, opacity: 1.0000)
        public static let feedbackWarningFg = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let feedbackWarningBg = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let feedbackWarningSolid = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let feedbackWarningOnSolid = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let feedbackInfoFg = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let feedbackInfoBg = Color(.sRGB, red: 0.9020, green: 0.8667, blue: 0.9255, opacity: 1.0000)
        public static let feedbackInfoSolid = Color(.sRGB, red: 0.9020, green: 0.8667, blue: 0.9255, opacity: 1.0000)
        public static let feedbackInfoOnSolid = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let focusRing = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let shadowSoft = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 0.0700)
        public static let shadowAmbient = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 0.1200)
        public static let avatarBg = Color(.sRGB, red: 0.9020, green: 0.8667, blue: 0.9255, opacity: 1.0000)
        public static let avatarOutline = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 0.3000)
        public static let avatarSkin1 = Color(.sRGB, red: 0.9647, green: 0.8745, blue: 0.7961, opacity: 1.0000)
        public static let avatarSkin2 = Color(.sRGB, red: 0.9216, green: 0.7804, blue: 0.6392, opacity: 1.0000)
        public static let avatarSkin3 = Color(.sRGB, red: 0.8510, green: 0.6627, blue: 0.4863, opacity: 1.0000)
        public static let avatarSkin4 = Color(.sRGB, red: 0.7529, green: 0.5412, blue: 0.3647, opacity: 1.0000)
        public static let avatarSkin5 = Color(.sRGB, red: 0.6275, green: 0.4157, blue: 0.2667, opacity: 1.0000)
        public static let avatarSkin6 = Color(.sRGB, red: 0.4980, green: 0.3059, blue: 0.1922, opacity: 1.0000)
        public static let avatarSkin7 = Color(.sRGB, red: 0.3686, green: 0.2157, blue: 0.1333, opacity: 1.0000)
        public static let avatarSkin8 = Color(.sRGB, red: 0.2431, green: 0.1451, blue: 0.0941, opacity: 1.0000)
        public static let avatarHair1 = Color(.sRGB, red: 0.1098, green: 0.1020, blue: 0.0902, opacity: 1.0000)
        public static let avatarHair2 = Color(.sRGB, red: 0.2431, green: 0.1451, blue: 0.0941, opacity: 1.0000)
        public static let avatarHair3 = Color(.sRGB, red: 0.4980, green: 0.3059, blue: 0.1922, opacity: 1.0000)
        public static let avatarHair4 = Color(.sRGB, red: 0.7882, green: 0.6431, blue: 0.4784, opacity: 1.0000)
        public static let avatarOutfitStreetwear1 = Color(.sRGB, red: 0.1098, green: 0.1098, blue: 0.1333, opacity: 1.0000)
        public static let avatarOutfitStreetwear2 = Color(.sRGB, red: 0.2275, green: 0.2275, blue: 0.2667, opacity: 1.0000)
        public static let avatarOutfitStreetwear3 = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
        public static let avatarOutfitGothique1 = Color(.sRGB, red: 0.0784, green: 0.0627, blue: 0.1216, opacity: 1.0000)
        public static let avatarOutfitGothique2 = Color(.sRGB, red: 0.2392, green: 0.1216, blue: 0.2471, opacity: 1.0000)
        public static let avatarOutfitGothique3 = Color(.sRGB, red: 0.5451, green: 0.4353, blue: 0.6196, opacity: 1.0000)
        public static let avatarOutfitClassique1 = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let avatarOutfitClassique2 = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let avatarOutfitClassique3 = Color(.sRGB, red: 0.7882, green: 0.6431, blue: 0.4784, opacity: 1.0000)
        public static let avatarOutfitBoheme1 = Color(.sRGB, red: 0.7882, green: 0.4824, blue: 0.3529, opacity: 1.0000)
        public static let avatarOutfitBoheme2 = Color(.sRGB, red: 0.6157, green: 0.6824, blue: 0.5608, opacity: 1.0000)
        public static let avatarOutfitBoheme3 = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let avatarOutfitSportif1 = Color(.sRGB, red: 0.2314, green: 0.2980, blue: 0.7922, opacity: 1.0000)
        public static let avatarOutfitSportif2 = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let avatarOutfitSportif3 = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
    }
    public enum Dark {
        public static let surfacePage = Color(.sRGB, red: 0.1020, green: 0.0941, blue: 0.1882, opacity: 1.0000)
        public static let surfaceCard = Color(.sRGB, red: 0.1373, green: 0.1255, blue: 0.2863, opacity: 1.0000)
        public static let surfaceSunken = Color(.sRGB, red: 0.1647, green: 0.1529, blue: 0.3137, opacity: 1.0000)
        public static let surfaceInverse = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let surfaceBrandSubtle = Color(.sRGB, red: 0.1961, green: 0.1725, blue: 0.3020, opacity: 1.0000)
        public static let surfaceAccentSubtle = Color(.sRGB, red: 0.2353, green: 0.1529, blue: 0.2000, opacity: 1.0000)
        public static let surfaceCelebrate = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let textPrimary = Color(.sRGB, red: 0.9490, green: 0.9373, blue: 0.9137, opacity: 1.0000)
        public static let textSecondary = Color(.sRGB, red: 0.7882, green: 0.7725, blue: 0.8706, opacity: 1.0000)
        public static let textMuted = Color(.sRGB, red: 0.7882, green: 0.7725, blue: 0.8706, opacity: 1.0000)
        public static let textOnInverse = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let textOnCelebrate = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let textLink = Color(.sRGB, red: 0.7255, green: 0.7529, blue: 0.8784, opacity: 1.0000)
        public static let textBrand = Color(.sRGB, red: 0.7255, green: 0.7529, blue: 0.8784, opacity: 1.0000)
        public static let textAccent = Color(.sRGB, red: 0.9608, green: 0.6392, blue: 0.5608, opacity: 1.0000)
        public static let brandPrimary = Color(.sRGB, red: 0.7255, green: 0.7529, blue: 0.8784, opacity: 1.0000)
        public static let brandPrimaryHover = Color(.sRGB, red: 0.8353, green: 0.8549, blue: 0.9333, opacity: 1.0000)
        public static let brandOnPrimary = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let brandAccent = Color(.sRGB, red: 0.9608, green: 0.6392, blue: 0.5608, opacity: 1.0000)
        public static let brandAccentHover = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
        public static let brandOnAccent = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let borderSubtle = Color(.sRGB, red: 0.9490, green: 0.9373, blue: 0.9137, opacity: 0.1400)
        public static let borderDefault = Color(.sRGB, red: 0.9490, green: 0.9373, blue: 0.9137, opacity: 0.3200)
        public static let borderStrong = Color(.sRGB, red: 0.7255, green: 0.7529, blue: 0.8784, opacity: 1.0000)
        public static let borderAccent = Color(.sRGB, red: 0.8392, green: 0.7882, blue: 0.8863, opacity: 1.0000)
        public static let navBg = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let navFg = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let navFgActive = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let trackBg = Color(.sRGB, red: 0.2275, green: 0.2118, blue: 0.3765, opacity: 1.0000)
        public static let trackFill = Color(.sRGB, red: 0.7255, green: 0.7529, blue: 0.8784, opacity: 1.0000)
        public static let trackBgAlt = Color(.sRGB, red: 0.1961, green: 0.1725, blue: 0.3020, opacity: 1.0000)
        public static let trackFillAlt = Color(.sRGB, red: 0.8392, green: 0.7882, blue: 0.8863, opacity: 1.0000)
        public static let feedbackSuccessFg = Color(.sRGB, red: 0.6235, green: 0.8471, blue: 0.7804, opacity: 1.0000)
        public static let feedbackSuccessBg = Color(.sRGB, red: 0.1176, green: 0.2314, blue: 0.2078, opacity: 1.0000)
        public static let feedbackSuccessSolid = Color(.sRGB, red: 0.6235, green: 0.8471, blue: 0.7804, opacity: 1.0000)
        public static let feedbackSuccessOnSolid = Color(.sRGB, red: 0.1176, green: 0.2314, blue: 0.2078, opacity: 1.0000)
        public static let feedbackErrorFg = Color(.sRGB, red: 0.9490, green: 0.7098, blue: 0.6667, opacity: 1.0000)
        public static let feedbackErrorBg = Color(.sRGB, red: 0.2392, green: 0.1255, blue: 0.1020, opacity: 1.0000)
        public static let feedbackErrorSolid = Color(.sRGB, red: 0.9490, green: 0.7098, blue: 0.6667, opacity: 1.0000)
        public static let feedbackErrorOnSolid = Color(.sRGB, red: 0.2392, green: 0.1255, blue: 0.1020, opacity: 1.0000)
        public static let feedbackWarningFg = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let feedbackWarningBg = Color(.sRGB, red: 0.1647, green: 0.1529, blue: 0.3137, opacity: 1.0000)
        public static let feedbackWarningSolid = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let feedbackWarningOnSolid = Color(.sRGB, red: 0.1137, green: 0.1294, blue: 0.2510, opacity: 1.0000)
        public static let feedbackInfoFg = Color(.sRGB, red: 0.8392, green: 0.7882, blue: 0.8863, opacity: 1.0000)
        public static let feedbackInfoBg = Color(.sRGB, red: 0.1961, green: 0.1725, blue: 0.3020, opacity: 1.0000)
        public static let feedbackInfoSolid = Color(.sRGB, red: 0.8392, green: 0.7882, blue: 0.8863, opacity: 1.0000)
        public static let feedbackInfoOnSolid = Color(.sRGB, red: 0.1961, green: 0.1725, blue: 0.3020, opacity: 1.0000)
        public static let focusRing = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let shadowSoft = Color(.sRGB, red: 0.0392, green: 0.0314, blue: 0.0941, opacity: 0.4500)
        public static let shadowAmbient = Color(.sRGB, red: 0.0392, green: 0.0314, blue: 0.0941, opacity: 0.6500)
        public static let avatarBg = Color(.sRGB, red: 0.1961, green: 0.1725, blue: 0.3020, opacity: 1.0000)
        public static let avatarOutline = Color(.sRGB, red: 0.9490, green: 0.9373, blue: 0.9137, opacity: 0.3200)
        public static let avatarSkin1 = Color(.sRGB, red: 0.9647, green: 0.8745, blue: 0.7961, opacity: 1.0000)
        public static let avatarSkin2 = Color(.sRGB, red: 0.9216, green: 0.7804, blue: 0.6392, opacity: 1.0000)
        public static let avatarSkin3 = Color(.sRGB, red: 0.8510, green: 0.6627, blue: 0.4863, opacity: 1.0000)
        public static let avatarSkin4 = Color(.sRGB, red: 0.7529, green: 0.5412, blue: 0.3647, opacity: 1.0000)
        public static let avatarSkin5 = Color(.sRGB, red: 0.6275, green: 0.4157, blue: 0.2667, opacity: 1.0000)
        public static let avatarSkin6 = Color(.sRGB, red: 0.4980, green: 0.3059, blue: 0.1922, opacity: 1.0000)
        public static let avatarSkin7 = Color(.sRGB, red: 0.3686, green: 0.2157, blue: 0.1333, opacity: 1.0000)
        public static let avatarSkin8 = Color(.sRGB, red: 0.2431, green: 0.1451, blue: 0.0941, opacity: 1.0000)
        public static let avatarHair1 = Color(.sRGB, red: 0.1098, green: 0.1020, blue: 0.0902, opacity: 1.0000)
        public static let avatarHair2 = Color(.sRGB, red: 0.2431, green: 0.1451, blue: 0.0941, opacity: 1.0000)
        public static let avatarHair3 = Color(.sRGB, red: 0.4980, green: 0.3059, blue: 0.1922, opacity: 1.0000)
        public static let avatarHair4 = Color(.sRGB, red: 0.7882, green: 0.6431, blue: 0.4784, opacity: 1.0000)
        public static let avatarOutfitStreetwear1 = Color(.sRGB, red: 0.1098, green: 0.1098, blue: 0.1333, opacity: 1.0000)
        public static let avatarOutfitStreetwear2 = Color(.sRGB, red: 0.2275, green: 0.2275, blue: 0.2667, opacity: 1.0000)
        public static let avatarOutfitStreetwear3 = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
        public static let avatarOutfitGothique1 = Color(.sRGB, red: 0.0784, green: 0.0627, blue: 0.1216, opacity: 1.0000)
        public static let avatarOutfitGothique2 = Color(.sRGB, red: 0.2392, green: 0.1216, blue: 0.2471, opacity: 1.0000)
        public static let avatarOutfitGothique3 = Color(.sRGB, red: 0.5451, green: 0.4353, blue: 0.6196, opacity: 1.0000)
        public static let avatarOutfitClassique1 = Color(.sRGB, red: 0.1804, green: 0.2039, blue: 0.3412, opacity: 1.0000)
        public static let avatarOutfitClassique2 = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let avatarOutfitClassique3 = Color(.sRGB, red: 0.7882, green: 0.6431, blue: 0.4784, opacity: 1.0000)
        public static let avatarOutfitBoheme1 = Color(.sRGB, red: 0.7882, green: 0.4824, blue: 0.3529, opacity: 1.0000)
        public static let avatarOutfitBoheme2 = Color(.sRGB, red: 0.6157, green: 0.6824, blue: 0.5608, opacity: 1.0000)
        public static let avatarOutfitBoheme3 = Color(.sRGB, red: 0.9569, green: 0.7882, blue: 0.3647, opacity: 1.0000)
        public static let avatarOutfitSportif1 = Color(.sRGB, red: 0.2314, green: 0.2980, blue: 0.7922, opacity: 1.0000)
        public static let avatarOutfitSportif2 = Color(.sRGB, red: 0.9804, green: 0.9686, blue: 0.9490, opacity: 1.0000)
        public static let avatarOutfitSportif3 = Color(.sRGB, red: 0.9098, green: 0.4510, blue: 0.3529, opacity: 1.0000)
    }

    /// Les couleurs semantic, nommées. Un écran demande un TOKEN et le mode
    /// courant ; il ne choisit jamais entre deux tableaux lui-même, sinon le
    /// réglage « Automatique / Clair / Sombre » devrait être relu partout.
    public enum ColorToken: String, CaseIterable, Sendable {
        case surfacePage = "surface.page"
        case surfaceCard = "surface.card"
        case surfaceSunken = "surface.sunken"
        case surfaceInverse = "surface.inverse"
        case surfaceBrandSubtle = "surface.brand-subtle"
        case surfaceAccentSubtle = "surface.accent-subtle"
        case surfaceCelebrate = "surface.celebrate"
        case textPrimary = "text.primary"
        case textSecondary = "text.secondary"
        case textMuted = "text.muted"
        case textOnInverse = "text.on-inverse"
        case textOnCelebrate = "text.on-celebrate"
        case textLink = "text.link"
        case textBrand = "text.brand"
        case textAccent = "text.accent"
        case brandPrimary = "brand.primary"
        case brandPrimaryHover = "brand.primary-hover"
        case brandOnPrimary = "brand.on-primary"
        case brandAccent = "brand.accent"
        case brandAccentHover = "brand.accent-hover"
        case brandOnAccent = "brand.on-accent"
        case borderSubtle = "border.subtle"
        case borderDefault = "border.default"
        case borderStrong = "border.strong"
        case borderAccent = "border.accent"
        case navBg = "nav.bg"
        case navFg = "nav.fg"
        case navFgActive = "nav.fg-active"
        case trackBg = "track.bg"
        case trackFill = "track.fill"
        case trackBgAlt = "track.bg-alt"
        case trackFillAlt = "track.fill-alt"
        case feedbackSuccessFg = "feedback.success.fg"
        case feedbackSuccessBg = "feedback.success.bg"
        case feedbackSuccessSolid = "feedback.success.solid"
        case feedbackSuccessOnSolid = "feedback.success.on-solid"
        case feedbackErrorFg = "feedback.error.fg"
        case feedbackErrorBg = "feedback.error.bg"
        case feedbackErrorSolid = "feedback.error.solid"
        case feedbackErrorOnSolid = "feedback.error.on-solid"
        case feedbackWarningFg = "feedback.warning.fg"
        case feedbackWarningBg = "feedback.warning.bg"
        case feedbackWarningSolid = "feedback.warning.solid"
        case feedbackWarningOnSolid = "feedback.warning.on-solid"
        case feedbackInfoFg = "feedback.info.fg"
        case feedbackInfoBg = "feedback.info.bg"
        case feedbackInfoSolid = "feedback.info.solid"
        case feedbackInfoOnSolid = "feedback.info.on-solid"
        case focusRing = "focus.ring"
        case shadowSoft = "shadow.soft"
        case shadowAmbient = "shadow.ambient"
        case avatarBg = "avatar.bg"
        case avatarOutline = "avatar.outline"
        case avatarSkin1 = "avatar.skin.1"
        case avatarSkin2 = "avatar.skin.2"
        case avatarSkin3 = "avatar.skin.3"
        case avatarSkin4 = "avatar.skin.4"
        case avatarSkin5 = "avatar.skin.5"
        case avatarSkin6 = "avatar.skin.6"
        case avatarSkin7 = "avatar.skin.7"
        case avatarSkin8 = "avatar.skin.8"
        case avatarHair1 = "avatar.hair.1"
        case avatarHair2 = "avatar.hair.2"
        case avatarHair3 = "avatar.hair.3"
        case avatarHair4 = "avatar.hair.4"
        case avatarOutfitStreetwear1 = "avatar.outfit.streetwear.1"
        case avatarOutfitStreetwear2 = "avatar.outfit.streetwear.2"
        case avatarOutfitStreetwear3 = "avatar.outfit.streetwear.3"
        case avatarOutfitGothique1 = "avatar.outfit.gothique.1"
        case avatarOutfitGothique2 = "avatar.outfit.gothique.2"
        case avatarOutfitGothique3 = "avatar.outfit.gothique.3"
        case avatarOutfitClassique1 = "avatar.outfit.classique.1"
        case avatarOutfitClassique2 = "avatar.outfit.classique.2"
        case avatarOutfitClassique3 = "avatar.outfit.classique.3"
        case avatarOutfitBoheme1 = "avatar.outfit.boheme.1"
        case avatarOutfitBoheme2 = "avatar.outfit.boheme.2"
        case avatarOutfitBoheme3 = "avatar.outfit.boheme.3"
        case avatarOutfitSportif1 = "avatar.outfit.sportif.1"
        case avatarOutfitSportif2 = "avatar.outfit.sportif.2"
        case avatarOutfitSportif3 = "avatar.outfit.sportif.3"
    }

    public static func color(_ token: ColorToken, _ scheme: ColorScheme) -> Color {
        scheme == .dark ? dark(token) : light(token)
    }

    public static func light(_ token: ColorToken) -> Color {
        switch token {
        case .surfacePage: return Light.surfacePage
        case .surfaceCard: return Light.surfaceCard
        case .surfaceSunken: return Light.surfaceSunken
        case .surfaceInverse: return Light.surfaceInverse
        case .surfaceBrandSubtle: return Light.surfaceBrandSubtle
        case .surfaceAccentSubtle: return Light.surfaceAccentSubtle
        case .surfaceCelebrate: return Light.surfaceCelebrate
        case .textPrimary: return Light.textPrimary
        case .textSecondary: return Light.textSecondary
        case .textMuted: return Light.textMuted
        case .textOnInverse: return Light.textOnInverse
        case .textOnCelebrate: return Light.textOnCelebrate
        case .textLink: return Light.textLink
        case .textBrand: return Light.textBrand
        case .textAccent: return Light.textAccent
        case .brandPrimary: return Light.brandPrimary
        case .brandPrimaryHover: return Light.brandPrimaryHover
        case .brandOnPrimary: return Light.brandOnPrimary
        case .brandAccent: return Light.brandAccent
        case .brandAccentHover: return Light.brandAccentHover
        case .brandOnAccent: return Light.brandOnAccent
        case .borderSubtle: return Light.borderSubtle
        case .borderDefault: return Light.borderDefault
        case .borderStrong: return Light.borderStrong
        case .borderAccent: return Light.borderAccent
        case .navBg: return Light.navBg
        case .navFg: return Light.navFg
        case .navFgActive: return Light.navFgActive
        case .trackBg: return Light.trackBg
        case .trackFill: return Light.trackFill
        case .trackBgAlt: return Light.trackBgAlt
        case .trackFillAlt: return Light.trackFillAlt
        case .feedbackSuccessFg: return Light.feedbackSuccessFg
        case .feedbackSuccessBg: return Light.feedbackSuccessBg
        case .feedbackSuccessSolid: return Light.feedbackSuccessSolid
        case .feedbackSuccessOnSolid: return Light.feedbackSuccessOnSolid
        case .feedbackErrorFg: return Light.feedbackErrorFg
        case .feedbackErrorBg: return Light.feedbackErrorBg
        case .feedbackErrorSolid: return Light.feedbackErrorSolid
        case .feedbackErrorOnSolid: return Light.feedbackErrorOnSolid
        case .feedbackWarningFg: return Light.feedbackWarningFg
        case .feedbackWarningBg: return Light.feedbackWarningBg
        case .feedbackWarningSolid: return Light.feedbackWarningSolid
        case .feedbackWarningOnSolid: return Light.feedbackWarningOnSolid
        case .feedbackInfoFg: return Light.feedbackInfoFg
        case .feedbackInfoBg: return Light.feedbackInfoBg
        case .feedbackInfoSolid: return Light.feedbackInfoSolid
        case .feedbackInfoOnSolid: return Light.feedbackInfoOnSolid
        case .focusRing: return Light.focusRing
        case .shadowSoft: return Light.shadowSoft
        case .shadowAmbient: return Light.shadowAmbient
        case .avatarBg: return Light.avatarBg
        case .avatarOutline: return Light.avatarOutline
        case .avatarSkin1: return Light.avatarSkin1
        case .avatarSkin2: return Light.avatarSkin2
        case .avatarSkin3: return Light.avatarSkin3
        case .avatarSkin4: return Light.avatarSkin4
        case .avatarSkin5: return Light.avatarSkin5
        case .avatarSkin6: return Light.avatarSkin6
        case .avatarSkin7: return Light.avatarSkin7
        case .avatarSkin8: return Light.avatarSkin8
        case .avatarHair1: return Light.avatarHair1
        case .avatarHair2: return Light.avatarHair2
        case .avatarHair3: return Light.avatarHair3
        case .avatarHair4: return Light.avatarHair4
        case .avatarOutfitStreetwear1: return Light.avatarOutfitStreetwear1
        case .avatarOutfitStreetwear2: return Light.avatarOutfitStreetwear2
        case .avatarOutfitStreetwear3: return Light.avatarOutfitStreetwear3
        case .avatarOutfitGothique1: return Light.avatarOutfitGothique1
        case .avatarOutfitGothique2: return Light.avatarOutfitGothique2
        case .avatarOutfitGothique3: return Light.avatarOutfitGothique3
        case .avatarOutfitClassique1: return Light.avatarOutfitClassique1
        case .avatarOutfitClassique2: return Light.avatarOutfitClassique2
        case .avatarOutfitClassique3: return Light.avatarOutfitClassique3
        case .avatarOutfitBoheme1: return Light.avatarOutfitBoheme1
        case .avatarOutfitBoheme2: return Light.avatarOutfitBoheme2
        case .avatarOutfitBoheme3: return Light.avatarOutfitBoheme3
        case .avatarOutfitSportif1: return Light.avatarOutfitSportif1
        case .avatarOutfitSportif2: return Light.avatarOutfitSportif2
        case .avatarOutfitSportif3: return Light.avatarOutfitSportif3
        }
    }

    public static func dark(_ token: ColorToken) -> Color {
        switch token {
        case .surfacePage: return Dark.surfacePage
        case .surfaceCard: return Dark.surfaceCard
        case .surfaceSunken: return Dark.surfaceSunken
        case .surfaceInverse: return Dark.surfaceInverse
        case .surfaceBrandSubtle: return Dark.surfaceBrandSubtle
        case .surfaceAccentSubtle: return Dark.surfaceAccentSubtle
        case .surfaceCelebrate: return Dark.surfaceCelebrate
        case .textPrimary: return Dark.textPrimary
        case .textSecondary: return Dark.textSecondary
        case .textMuted: return Dark.textMuted
        case .textOnInverse: return Dark.textOnInverse
        case .textOnCelebrate: return Dark.textOnCelebrate
        case .textLink: return Dark.textLink
        case .textBrand: return Dark.textBrand
        case .textAccent: return Dark.textAccent
        case .brandPrimary: return Dark.brandPrimary
        case .brandPrimaryHover: return Dark.brandPrimaryHover
        case .brandOnPrimary: return Dark.brandOnPrimary
        case .brandAccent: return Dark.brandAccent
        case .brandAccentHover: return Dark.brandAccentHover
        case .brandOnAccent: return Dark.brandOnAccent
        case .borderSubtle: return Dark.borderSubtle
        case .borderDefault: return Dark.borderDefault
        case .borderStrong: return Dark.borderStrong
        case .borderAccent: return Dark.borderAccent
        case .navBg: return Dark.navBg
        case .navFg: return Dark.navFg
        case .navFgActive: return Dark.navFgActive
        case .trackBg: return Dark.trackBg
        case .trackFill: return Dark.trackFill
        case .trackBgAlt: return Dark.trackBgAlt
        case .trackFillAlt: return Dark.trackFillAlt
        case .feedbackSuccessFg: return Dark.feedbackSuccessFg
        case .feedbackSuccessBg: return Dark.feedbackSuccessBg
        case .feedbackSuccessSolid: return Dark.feedbackSuccessSolid
        case .feedbackSuccessOnSolid: return Dark.feedbackSuccessOnSolid
        case .feedbackErrorFg: return Dark.feedbackErrorFg
        case .feedbackErrorBg: return Dark.feedbackErrorBg
        case .feedbackErrorSolid: return Dark.feedbackErrorSolid
        case .feedbackErrorOnSolid: return Dark.feedbackErrorOnSolid
        case .feedbackWarningFg: return Dark.feedbackWarningFg
        case .feedbackWarningBg: return Dark.feedbackWarningBg
        case .feedbackWarningSolid: return Dark.feedbackWarningSolid
        case .feedbackWarningOnSolid: return Dark.feedbackWarningOnSolid
        case .feedbackInfoFg: return Dark.feedbackInfoFg
        case .feedbackInfoBg: return Dark.feedbackInfoBg
        case .feedbackInfoSolid: return Dark.feedbackInfoSolid
        case .feedbackInfoOnSolid: return Dark.feedbackInfoOnSolid
        case .focusRing: return Dark.focusRing
        case .shadowSoft: return Dark.shadowSoft
        case .shadowAmbient: return Dark.shadowAmbient
        case .avatarBg: return Dark.avatarBg
        case .avatarOutline: return Dark.avatarOutline
        case .avatarSkin1: return Dark.avatarSkin1
        case .avatarSkin2: return Dark.avatarSkin2
        case .avatarSkin3: return Dark.avatarSkin3
        case .avatarSkin4: return Dark.avatarSkin4
        case .avatarSkin5: return Dark.avatarSkin5
        case .avatarSkin6: return Dark.avatarSkin6
        case .avatarSkin7: return Dark.avatarSkin7
        case .avatarSkin8: return Dark.avatarSkin8
        case .avatarHair1: return Dark.avatarHair1
        case .avatarHair2: return Dark.avatarHair2
        case .avatarHair3: return Dark.avatarHair3
        case .avatarHair4: return Dark.avatarHair4
        case .avatarOutfitStreetwear1: return Dark.avatarOutfitStreetwear1
        case .avatarOutfitStreetwear2: return Dark.avatarOutfitStreetwear2
        case .avatarOutfitStreetwear3: return Dark.avatarOutfitStreetwear3
        case .avatarOutfitGothique1: return Dark.avatarOutfitGothique1
        case .avatarOutfitGothique2: return Dark.avatarOutfitGothique2
        case .avatarOutfitGothique3: return Dark.avatarOutfitGothique3
        case .avatarOutfitClassique1: return Dark.avatarOutfitClassique1
        case .avatarOutfitClassique2: return Dark.avatarOutfitClassique2
        case .avatarOutfitClassique3: return Dark.avatarOutfitClassique3
        case .avatarOutfitBoheme1: return Dark.avatarOutfitBoheme1
        case .avatarOutfitBoheme2: return Dark.avatarOutfitBoheme2
        case .avatarOutfitBoheme3: return Dark.avatarOutfitBoheme3
        case .avatarOutfitSportif1: return Dark.avatarOutfitSportif1
        case .avatarOutfitSportif2: return Dark.avatarOutfitSportif2
        case .avatarOutfitSportif3: return Dark.avatarOutfitSportif3
        }
    }
}

/// Les familles de la charte, en noms LOGIQUES. Le nom PostScript du fichier
/// embarqué est résolu côté application : il décrit le fichier, pas le token.
public enum OverLearnFontFamily: String, CaseIterable, Sendable {
    case lexend = "lexend"
    case fraunces = "fraunces"
    case systemMonospaced = "systemMonospaced"
    case atkinson = "atkinson"
    case opendyslexic = "opendyslexic"
}

/// Une taille de texte : la taille PLANCHER (la borne basse du `clamp` du web,
/// ou la valeur fixe) et le style système dont elle suit la croissance quand le
/// lecteur agrandit le texte. Les deux ensemble, jamais l’une sans l’autre.
/// Une graisse. Elle porte les DEUX formes : le nombre du CSS, qui sert à
/// retrouver le nom PostScript de la police embarquée, et la graisse de
/// SwiftUI. Sans le nombre, il faudrait deviner à rebours ce que vaut un
/// `Font.Weight` — et il ne se lit pas.
public struct OverLearnFontWeight: Sendable, Equatable {
    public let numeric: Int
    public let swiftUI: Font.Weight

    public init(numeric: Int, swiftUI: Font.Weight) {
        self.numeric = numeric
        self.swiftUI = swiftUI
    }
}

public struct OverLearnTextSize: Sendable {
    public let points: CGFloat
    public let relativeTo: Font.TextStyle

    public init(points: CGFloat, relativeTo: Font.TextStyle) {
        self.points = points
        self.relativeTo = relativeTo
    }
}

public enum OverLearnTypography {
    public static let fontBody = OverLearnFontFamily.lexend
    public static let fontHeading = OverLearnFontFamily.fraunces
    public static let fontMono = OverLearnFontFamily.systemMonospaced
    public static let textBody = OverLearnTextSize(points: 16, relativeTo: .body)
    public static let textBodySmall = OverLearnTextSize(points: 14, relativeTo: .subheadline)
    public static let textLabel = OverLearnTextSize(points: 14, relativeTo: .subheadline)
    public static let textMeta = OverLearnTextSize(points: 13, relativeTo: .footnote)
    public static let textCaption = OverLearnTextSize(points: 12, relativeTo: .caption)
    public static let textCardTitle = OverLearnTextSize(points: 20, relativeTo: .title3)
    public static let textTitle = OverLearnTextSize(points: 22, relativeTo: .title2)
    public static let textDisplay = OverLearnTextSize(points: 24, relativeTo: .title)
    public static let textHero = OverLearnTextSize(points: 32, relativeTo: .largeTitle)
    public static let leadingBody: CGFloat = 1.6
    public static let leadingReading: CGFloat = 1.9
    public static let leadingTitle: CGFloat = 1.2
    public static let weightRegular = OverLearnFontWeight(numeric: 400, swiftUI: .regular)
    public static let weightMedium = OverLearnFontWeight(numeric: 500, swiftUI: .medium)
    public static let weightHeading = OverLearnFontWeight(numeric: 600, swiftUI: .semibold)
    public static let weightBold = OverLearnFontWeight(numeric: 700, swiftUI: .bold)
    public static let trackingTitleEm: CGFloat = -0.01
    public static let fontReadingLexend = OverLearnFontFamily.lexend
    public static let fontReadingAtkinson = OverLearnFontFamily.atkinson
    public static let fontReadingOpendyslexic = OverLearnFontFamily.opendyslexic
}

/// Espacements. Les mêmes que le web, en points.
public enum OverLearnSpace {
    public static let none: CGFloat = 0
    public static let inlineXs: CGFloat = 4
    public static let inlineSm: CGFloat = 8
    public static let inlineTight: CGFloat = 10
    public static let inlineMd: CGFloat = 16
    public static let inlineLg: CGFloat = 20
    public static let stackXs: CGFloat = 4
    public static let stack2xs: CGFloat = 6
    public static let stackSm: CGFloat = 12
    public static let stackMd: CGFloat = 16
    public static let stackLg: CGFloat = 32
    public static let stackXl: CGFloat = 48
    public static let cardPaddingBlock: CGFloat = 12
    public static let cardPaddingInline: CGFloat = 14
    public static let panelPadding: CGFloat = 16
    public static let readingPadding: CGFloat = 18
    public static let chipPaddingBlock: CGFloat = 6
    public static let chipPaddingInline: CGFloat = 10
    public static let pageGutter: CGFloat = 20
    public static let pageTop: CGFloat = 28
}

/// Rayons et filets.
public enum OverLearnShape {
    public static let radiusSmall: CGFloat = 6
    public static let radiusControl: CGFloat = 12
    public static let radiusCard: CGFloat = 16
    public static let radiusBubble: CGFloat = 14
    public static let radiusPill: CGFloat = 9999
    public static let borderHairline: CGFloat = 1
    public static let borderControl: CGFloat = 1.5
    public static let borderFocus: CGFloat = 3
}

/// Tailles et mesures de lecture.
public enum OverLearnSize {
    public static let touchTarget: CGFloat = 44
    public static let control: CGFloat = 48
    public static let controlTall: CGFloat = 52
    public static let navHeight: CGFloat = 72
    public static let avatarLarge: CGFloat = 84
    public static let thumb: CGFloat = 80
    public static let avatarSmall: CGFloat = 52
    public static let trackHeight: CGFloat = 6
    public static let readingMeasure: CGFloat = 544
    public static let pageMeasure: CGFloat = 1024
    public static let childMeasure: CGFloat = 416
    public static let formMeasure: CGFloat = 512
    public static let cardMinMeasure: CGFloat = 256
    public static let checkTarget: CGFloat = 20
    public static let hidden: CGFloat = 1
    public static let phoneWidth: CGFloat = 375
    public static let containerMeasure: CGFloat = 1200
    public static let textMeasure: CGFloat = 520
    public static let sidebarMeasure: CGFloat = 248
    public static let icon: CGFloat = 20
    public static let iconLarge: CGFloat = 24
    public static let gridColumns = 12
}

/// Largeurs de référence. iOS range ses écrans par CLASSE DE TAILLE, pas par
/// largeur : ces quatre valeurs ne servent donc qu'à retrouver les décisions du
/// web (une colonne latérale au-delà de 1024) et ne doivent jamais remplacer
/// `horizontalSizeClass`.
public enum OverLearnBreakpoint {
    public static let xs: CGFloat = 375
    public static let md: CGFloat = 768
    public static let lg: CGFloat = 1024
    public static let xl: CGFloat = 1440
}

/// Durées d'animation, en SECONDES (l'unité de SwiftUI ; le CSS les écrit en
/// millisecondes).
public enum OverLearnMotion {
    public static let durationFast: Double = 0.12
    public static let durationNormal: Double = 0.22
}

/// Une couche d’ombre. `blur` est le flou CSS ; SwiftUI veut un RAYON, qui en
/// vaut la moitié — la conversion est écrite ici une fois, et pas dans une vue.
public struct OverLearnShadowLayer: Sendable {
    public let x: CGFloat
    public let y: CGFloat
    public let blur: CGFloat
    public let color: OverLearnTheme.ColorToken

    public var radius: CGFloat { blur / 2 }

    public init(x: CGFloat, y: CGFloat, blur: CGFloat, color: OverLearnTheme.ColorToken) {
        self.x = x
        self.y = y
        self.blur = blur
        self.color = color
    }
}

public struct OverLearnShadowStyle: Sendable {
    public let layers: [OverLearnShadowLayer]

    public init(layers: [OverLearnShadowLayer]) { self.layers = layers }
}

public enum OverLearnShadow {
    public static let none = OverLearnShadowStyle(layers: [])
    public static let card = OverLearnShadowStyle(layers: [
        OverLearnShadowLayer(x: 0, y: 1, blur: 2, color: .shadowSoft),
    ])
    public static let raised = OverLearnShadowStyle(layers: [
        OverLearnShadowLayer(x: 0, y: 2, blur: 4, color: .shadowSoft),
        OverLearnShadowLayer(x: 0, y: 8, blur: 16, color: .shadowAmbient),
    ])
    public static let overlay = OverLearnShadowStyle(layers: [
        OverLearnShadowLayer(x: 0, y: 12, blur: 32, color: .shadowAmbient),
    ])
}

/// LA COUCHE COMPOSANT. Un composant lit ici, et jamais dans les couches du
/// dessus : c’est la règle de l’ADR 0003, et c’est ce qui permet de changer le
/// bouton primaire sans relire les écrans.
///
/// Un token de couleur reste un TOKEN (il change avec le mode) ; les autres
/// portent la valeur du token semantic visé.
public enum OverLearnComponent {
    public static let buttonPrimaryBg = OverLearnTheme.ColorToken.brandPrimary
    public static let buttonPrimaryFg = OverLearnTheme.ColorToken.brandOnPrimary
    public static let buttonPrimaryBgHover = OverLearnTheme.ColorToken.brandPrimaryHover
    public static let buttonSecondaryBg = OverLearnTheme.ColorToken.surfaceCard
    public static let buttonSecondaryFg = OverLearnTheme.ColorToken.textBrand
    public static let buttonSecondaryBorder = OverLearnTheme.ColorToken.borderStrong
    public static let buttonAccentBg = OverLearnTheme.ColorToken.brandAccent
    public static let buttonAccentFg = OverLearnTheme.ColorToken.brandOnAccent
    public static let buttonAccentBgHover = OverLearnTheme.ColorToken.brandAccentHover
    public static let buttonRadius = OverLearnShape.radiusControl
    public static let buttonPaddingBlock = OverLearnSpace.inlineSm
    public static let buttonPaddingInline = OverLearnSpace.inlineMd
    public static let buttonMinSize = OverLearnSize.touchTarget
    public static let buttonHeight = OverLearnSize.control
    public static let buttonHeightTall = OverLearnSize.controlTall
    public static let cardBg = OverLearnTheme.ColorToken.surfaceCard
    public static let cardBorder = OverLearnTheme.ColorToken.borderSubtle
    public static let cardRadius = OverLearnShape.radiusCard
    public static let cardPadding = OverLearnSpace.stackMd
    public static let cardPaddingBlock = OverLearnSpace.cardPaddingBlock
    public static let cardPaddingInline = OverLearnSpace.cardPaddingInline
    public static let panelBg = OverLearnTheme.ColorToken.surfaceSunken
    public static let panelRadius = OverLearnShape.radiusCard
    public static let panelPadding = OverLearnSpace.panelPadding
    public static let outlineCardBorder = OverLearnTheme.ColorToken.borderStrong
    public static let outlineCardWidth = OverLearnShape.borderControl
    public static let bubbleBg = OverLearnTheme.ColorToken.surfacePage
    public static let bubbleFg = OverLearnTheme.ColorToken.textPrimary
    public static let bubbleRadius = OverLearnShape.radiusBubble
    public static let chipBg = OverLearnTheme.ColorToken.surfaceBrandSubtle
    public static let chipFg = OverLearnTheme.ColorToken.textBrand
    public static let chipRadius = OverLearnShape.radiusPill
    public static let chipPaddingBlock = OverLearnSpace.chipPaddingBlock
    public static let chipPaddingInline = OverLearnSpace.chipPaddingInline
    public static let celebrateBg = OverLearnTheme.ColorToken.surfaceCelebrate
    public static let celebrateFg = OverLearnTheme.ColorToken.textOnCelebrate
    public static let navBg = OverLearnTheme.ColorToken.navBg
    public static let navFg = OverLearnTheme.ColorToken.navFg
    public static let navFgActive = OverLearnTheme.ColorToken.navFgActive
    public static let navHeight = OverLearnSize.navHeight
    public static let trackBg = OverLearnTheme.ColorToken.trackBg
    public static let trackFill = OverLearnTheme.ColorToken.trackFill
    public static let trackHeight = OverLearnSize.trackHeight
    public static let fieldBg = OverLearnTheme.ColorToken.surfaceCard
    public static let fieldBorder = OverLearnTheme.ColorToken.borderDefault
    public static let fieldFg = OverLearnTheme.ColorToken.textPrimary
    public static let fieldRadius = OverLearnShape.radiusControl
    public static let readingBg = OverLearnTheme.ColorToken.surfaceSunken
    public static let readingFg = OverLearnTheme.ColorToken.textPrimary
    public static let readingLeading = OverLearnTypography.leadingReading
    public static let readingMeasure = OverLearnSize.readingMeasure
    public static let readingFontLexend = OverLearnTypography.fontReadingLexend
    public static let readingFontAtkinson = OverLearnTypography.fontReadingAtkinson
    public static let readingFontOpendyslexic = OverLearnTypography.fontReadingOpendyslexic
    public static let readingPadding = OverLearnSpace.readingPadding
    public static let readingRadius = OverLearnShape.radiusCard
    public static let titleFont = OverLearnTypography.fontHeading
    public static let titleWeight = OverLearnTypography.weightHeading
    public static let titleTracking = OverLearnTypography.trackingTitleEm
    public static let logoMark = OverLearnTheme.ColorToken.brandAccent
    public static let logoBubble = OverLearnTheme.ColorToken.brandAccent
    public static let logoOnBubble = OverLearnTheme.ColorToken.brandOnAccent
    public static let logoTile = OverLearnTheme.ColorToken.surfacePage
    public static let pageMeasure = OverLearnSize.pageMeasure
    public static let childMeasure = OverLearnSize.childMeasure
    public static let formMeasure = OverLearnSize.formMeasure
    public static let cardMinMeasure = OverLearnSize.cardMinMeasure
    public static let checkSize = OverLearnSize.checkTarget
    public static let hiddenSize = OverLearnSize.hidden
    public static let previewWidth = OverLearnSize.phoneWidth
    public static let heroBg = OverLearnTheme.ColorToken.surfaceBrandSubtle
    public static let heroFg = OverLearnTheme.ColorToken.textPrimary
    public static let highlightBg = OverLearnTheme.ColorToken.surfaceAccentSubtle
    public static let highlightFg = OverLearnTheme.ColorToken.textPrimary
    public static let avatarBg = OverLearnTheme.ColorToken.avatarBg
    public static let avatarOutline = OverLearnTheme.ColorToken.avatarOutline
    public static let avatarSizeLarge = OverLearnSize.avatarLarge
    public static let avatarSizeSmall = OverLearnSize.avatarSmall
    public static let cardShadow = OverLearnShadow.card
    public static let menuShadow = OverLearnShadow.overlay
    public static let menuBg = OverLearnTheme.ColorToken.surfaceCard
    public static let menuBorder = OverLearnTheme.ColorToken.borderSubtle
    public static let menuRadius = OverLearnShape.radiusControl
    public static let sidebarBg = OverLearnTheme.ColorToken.navBg
    public static let sidebarFg = OverLearnTheme.ColorToken.navFg
    public static let sidebarFgActive = OverLearnTheme.ColorToken.navFgActive
    public static let sidebarMeasure = OverLearnSize.sidebarMeasure
    public static let pageContainer = OverLearnSize.containerMeasure
    public static let proseMeasure = OverLearnSize.textMeasure
    public static let iconSize = OverLearnSize.icon
    public static let iconSizeLarge = OverLearnSize.iconLarge
    public static let gridColumns = OverLearnSize.gridColumns
    public static let gridGutter = OverLearnSpace.stackMd
    public static let bandPlainBg = OverLearnTheme.ColorToken.surfaceSunken
    public static let bandTintBg = OverLearnTheme.ColorToken.surfaceBrandSubtle
    public static let subjectABg = OverLearnTheme.ColorToken.surfaceInverse
    public static let subjectAFg = OverLearnTheme.ColorToken.textOnInverse
    public static let subjectATrackBg = OverLearnTheme.ColorToken.trackBg
    public static let subjectATrackFill = OverLearnTheme.ColorToken.trackFill
    public static let subjectBBg = OverLearnTheme.ColorToken.surfaceBrandSubtle
    public static let subjectBFg = OverLearnTheme.ColorToken.textBrand
    public static let subjectBTrackBg = OverLearnTheme.ColorToken.trackBgAlt
    public static let subjectBTrackFill = OverLearnTheme.ColorToken.trackFillAlt
    public static let subjectCBg = OverLearnTheme.ColorToken.surfaceCelebrate
    public static let subjectCFg = OverLearnTheme.ColorToken.textOnCelebrate
    public static let subjectCTrackBg = OverLearnTheme.ColorToken.trackBg
    public static let subjectCTrackFill = OverLearnTheme.ColorToken.trackFill
    public static let featureIconTintBg = OverLearnTheme.ColorToken.surfaceBrandSubtle
    public static let featureIconTintFg = OverLearnTheme.ColorToken.textBrand
    public static let featureIconCelebrateBg = OverLearnTheme.ColorToken.surfaceCelebrate
    public static let featureIconCelebrateFg = OverLearnTheme.ColorToken.textOnCelebrate
    public static let planAccent = OverLearnTheme.ColorToken.surfaceCelebrate
    public static let planCheckBg = OverLearnTheme.ColorToken.surfaceCelebrate
    public static let planCheckFg = OverLearnTheme.ColorToken.textOnCelebrate
    public static let planDetailBg = OverLearnTheme.ColorToken.surfaceCard
    public static let planDetailFg = OverLearnTheme.ColorToken.textSecondary
    public static let planDetailRule = OverLearnTheme.ColorToken.borderAccent
}

