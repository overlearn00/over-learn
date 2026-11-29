import OverlearnKit
import SwiftUI

/**
 LES COMPOSANTS, HABILLÉS PAR LA COUCHE COMPOSANT DES TOKENS.

 Aucune couleur, aucune taille, aucun espacement n'est écrit ici : tout vient
 d'`OverLearnComponent`, qui pointe vers la couche semantic, qui pointe vers les
 primitives (ADR 0003). C'est la seule raison pour laquelle Aïda peut changer le
 corail sans qu'on relise un écran.

 Les règles dys de la charte sont tenues ici, une fois pour toutes : cible
 tactile de 44 points, interligne de 1,6 à 1,9, ni italique, ni capitales, ni
 texte justifié.
 */

/// Le bouton qui FAIT AVANCER. Corail, et un seul par écran : c'est la règle
/// « un seul accent par écran » de la charte.
struct AccentButtonStyle: ButtonStyle {
    let scheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.buttonAccentFg, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(
                        OverLearnTheme.color(
                            configuration.isPressed
                                ? OverLearnComponent.buttonAccentBgHover
                                : OverLearnComponent.buttonAccentBg,
                            scheme))
            )
            .opacity(isEnabled ? 1 : 0.6)
            .animation(.easeOut(duration: OverLearnMotion.durationFast), value: configuration.isPressed)
    }
}

/// Le bouton qui n'avance pas : contour, jamais corail.
struct SecondaryButtonStyle: ButtonStyle {
    let scheme: ColorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.buttonSecondaryFg, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.buttonSecondaryBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.buttonSecondaryBorder, scheme),
                        lineWidth: OverLearnShape.borderControl)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Un champ de saisie. La hauteur vient du token de contrôle, donc au-dessus de
/// la cible tactile de la charte.
struct TokenField: View {
    let titleKey: String
    let text: Binding<String>
    let translator: Translator
    let scheme: ColorScheme
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            Text(translator(titleKey))
                .font(.overlearnBody(OverLearnTypography.textLabel, OverLearnTypography.weightMedium))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            Group {
                if isSecure {
                    SecureField("", text: text)
                } else {
                    TextField("", text: text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .font(.overlearnBody(OverLearnTypography.textBody))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.fieldFg, scheme))
            .padding(.horizontal, OverLearnSpace.inlineMd)
            .frame(minHeight: OverLearnSize.control)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.fieldBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.fieldBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            // L'étiquette est déjà au-dessus du champ : VoiceOver doit la lire
            // AVEC le champ, sinon il annonce « champ de texte » et rien de plus.
            .accessibilityLabel(translator(titleKey))
            .accessibilityIdentifier(identifier)
        }
    }
}

/// Une carte : fond, rayon et ombre de token.
struct TokenCard<Content: View>: View {
    let scheme: ColorScheme
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.vertical, OverLearnComponent.cardPaddingBlock)
            .padding(.horizontal, OverLearnComponent.cardPaddingInline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.cardBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.cardBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            .overlearnShadow(OverLearnComponent.cardShadow, scheme)
    }
}

extension View {
    /// Le fond de page de la charte : un gris chaud, JAMAIS un blanc pur
    /// (lisibilité dys). La valeur vient du token, donc d'Aïda.
    func pageBackground(_ scheme: ColorScheme) -> some View {
        background(
            OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme)
                .ignoresSafeArea()
        )
    }

    /// Un titre de la charte : Fraunces, et seulement pour les titres.
    func titleStyle(_ size: OverLearnTextSize, _ scheme: ColorScheme) -> some View {
        font(.overlearnTitle(size))
            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            // Ni italique, ni capitales, ni justification : les trois interdits
            // dys de la charte. `.leading` est l'alignement, pas une décoration.
            .multilineTextAlignment(.leading)
    }
}
