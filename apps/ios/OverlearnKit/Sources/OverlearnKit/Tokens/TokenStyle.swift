import SwiftUI

/**
 LES TOKENS, EMPLOYÉS DEPUIS UNE VUE.

 Toutes les conversions délicates sont ici, et nulle part ailleurs : une vue qui
 calculerait elle-même un interligne ou choisirait un `relativeTo:` décide
 d'accessibilité, et cette décision n'appartient pas à un écran.

 Ce fichier ne contient AUCUNE valeur : il lit `Tokens.swift`, qui est généré.
 */

extension Font {
    /**
     Une police de la charte, à une taille et une graisse de token.

     `relativeTo:` fait grandir la police embarquée avec le réglage de taille de
     texte du système (Dynamic Type) : c'est ce qui remplace les `clamp()` du
     web. Sans lui, un texte de 16 points resterait à 16 points pour un lecteur
     qui a demandé des caractères plus grands.
     */
    public static func overlearn(
        _ family: OverLearnFontFamily,
        _ size: OverLearnTextSize,
        _ weight: OverLearnFontWeight = OverLearnTypography.weightRegular
    ) -> Font {
        guard let name = OverlearnFonts.postScriptName(family, weight: weight.numeric) else {
            // La pile système : le `mono` de la charte, qui n'est pas embarqué.
            return .system(size: size.points, weight: weight.swiftUI, design: .monospaced)
        }
        return .custom(name, size: size.points, relativeTo: size.relativeTo)
            .weight(weight.swiftUI)
    }

    /// Un titre : Fraunces, sa graisse et sa taille, en un seul appel — pour
    /// qu'un écran n'ait jamais à nommer une police.
    public static func overlearnTitle(_ size: OverLearnTextSize) -> Font {
        overlearn(OverLearnTypography.fontHeading, size, OverLearnTypography.weightHeading)
    }

    /// Un texte courant : Lexend.
    public static func overlearnBody(
        _ size: OverLearnTextSize = OverLearnTypography.textBody,
        _ weight: OverLearnFontWeight = OverLearnTypography.weightRegular
    ) -> Font {
        overlearn(OverLearnTypography.fontBody, size, weight)
    }
}

extension OverLearnTextSize {
    /**
     LA MÊME TAILLE DE TOKEN, AU CONFORT DE LECTURE DE L'ENFANT.

     Le facteur vient de `children.reading_preferences`, borné par
     `set_reading_preferences` (ADR 0059) : ce n'est donc pas une taille écrite
     en dur, c'est un token multiplié par un réglage de la base. `relativeTo:`
     est conservé, pour que Dynamic Type continue d'agir par-dessus — un enfant
     qui a grossi le texte du système ET agrandi sa lecture obtient les deux.
     */
    public func scaled(by factor: Double) -> OverLearnTextSize {
        OverLearnTextSize(points: points * CGFloat(factor), relativeTo: relativeTo)
    }
}

extension View {
    /**
     L'ESPACEMENT DES LETTRES du confort de lecture.

     La valeur enregistrée est en `em`, comme le CSS du web (`letter-spacing`) :
     en points, cela vaut `valeur × taille`. La conversion est écrite ici, à côté
     de celle de l'interligne, et pas dans un écran.
     */
    public func overlearnTracking(_ letter: Double, size: OverLearnTextSize) -> some View {
        tracking(CGFloat(letter) * size.points)
    }

    /**
     L'interligne d'un token, en points.

     Les tokens portent un MULTIPLICATEUR (1,6 à 1,9 : les bornes de la charte
     dys), comme le CSS. SwiftUI veut un espacement ENTRE les lignes, qui vaut
     donc `(multiplicateur − 1) × taille`. La conversion est écrite une fois
     ici ; une vue qui la refaisait finirait par écrire 8 points en dur.
     */
    public func overlearnLeading(_ multiplier: CGFloat, size: OverLearnTextSize) -> some View {
        lineSpacing((multiplier - 1) * size.points)
    }

    /// Une ombre de token. Plusieurs couches s'empilent, comme en CSS.
    public func overlearnShadow(
        _ style: OverLearnShadowStyle, _ scheme: ColorScheme
    ) -> some View {
        style.layers.reduce(AnyView(self)) { view, layer in
            AnyView(
                view.shadow(
                    color: OverLearnTheme.color(layer.color, scheme),
                    radius: layer.radius,
                    x: layer.x,
                    y: layer.y
                ))
        }
    }

    /// La cible tactile minimale de la charte (44 points). Jamais écrite en
    /// dur : elle vient de `semantic.size.touch-target`.
    public func overlearnTouchTarget() -> some View {
        frame(minWidth: OverLearnSize.touchTarget, minHeight: OverLearnSize.touchTarget)
    }
}

extension ShapeStyle where Self == Color {
    /// Une couleur de token, dans le mode courant.
    public static func overlearn(
        _ token: OverLearnTheme.ColorToken, _ scheme: ColorScheme
    ) -> Color {
        OverLearnTheme.color(token, scheme)
    }
}
