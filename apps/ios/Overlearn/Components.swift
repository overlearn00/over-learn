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

// ---------------------------------------------------------------------------
// AJOUTS DE LA PHASE I2 (espace parent).
//
// Mêmes règles qu'au-dessus, et pour les mêmes raisons : pas une couleur, pas
// une taille, pas un espacement écrit ici. Tout vient de la couche composant.
// ---------------------------------------------------------------------------

/**
 Le bouton d'un geste DESTRUCTEUR.

 Il n'est pas corail, et c'est une décision de charte, pas une préférence : le
 corail habille le bouton qui fait AVANCER, et un seul par écran. Supprimer un
 profil n'est pas avancer. Le ton d'erreur des tokens dit « attention » sans
 emprunter l'accent du produit — et le LIBELLÉ dit ce que le bouton fait
 (« Oui, supprimer ce profil »), parce que la couleur seule n'informe personne.
 */
struct DangerButtonStyle: ButtonStyle {
    let scheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(.feedbackErrorOnSolid, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(OverLearnTheme.color(.feedbackErrorSolid, scheme))
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.6)
    }
}

/**
 UN MESSAGE DE REFUS OU DE SUCCÈS, à partir d'une CLÉ.

 Il ne prend jamais un message, seulement une clé `ui_strings` : c'est la seule
 façon qu'Aïda puisse corriger une phrase sans qu'on recompile. Et il s'annonce
 à VoiceOver comme une alerte — un message qui n'apparaît qu'à l'écran laisse un
 parent aveugle devant un formulaire qui ne part pas.
 */
struct StatusMessage: View {
    enum Tone { case error, success, info }

    let key: String?
    let tone: Tone
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String?

    private var colours: (OverLearnTheme.ColorToken, OverLearnTheme.ColorToken) {
        switch tone {
        case .error: return (.feedbackErrorBg, .feedbackErrorFg)
        case .success: return (.feedbackSuccessBg, .feedbackSuccessFg)
        case .info: return (.feedbackInfoBg, .feedbackInfoFg)
        }
    }

    var body: some View {
        if let key, !key.isEmpty {
            let (background, foreground) = colours
            Text(translator(key))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(foreground, scheme))
                .overlearnLeading(
                    OverLearnTypography.leadingBody, size: OverLearnTypography.textBodySmall)
                .padding(.vertical, OverLearnSpace.stackXs)
                .padding(.horizontal, OverLearnSpace.inlineMd)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: OverLearnComponent.panelRadius)
                        .fill(OverLearnTheme.color(background, scheme))
                )
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier(identifier ?? "message-\(tone == .error ? "erreur" : "info")")
        }
    }
}

/**
 Un choix dans une liste (niveau scolaire, langue).

 `Picker` avec le style `.menu` plutôt qu'une roue : la roue prend la moitié de
 l'écran pour douze niveaux, et son libellé courant n'est pas lisible par
 VoiceOver sans la déplier. Le menu annonce « Niveau scolaire, CM1, bouton ».
 */
struct TokenPicker: View {
    let titleKey: String
    let selection: Binding<String>
    let options: [(value: String, label: String)]
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            Text(translator(titleKey))
                .font(
                    .overlearnBody(
                        OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

            Picker(translator(titleKey), selection: selection) {
                ForEach(options, id: \.value) { option in
                    Text(option.label).tag(option.value)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .font(.overlearnBody(OverLearnTypography.textBody))
            .tint(OverLearnTheme.color(.textPrimary, scheme))
            .padding(.horizontal, OverLearnSpace.inlineMd)
            .frame(maxWidth: .infinity, minHeight: OverLearnSize.control, alignment: .leading)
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
            .accessibilityLabel(translator(titleKey))
            .accessibilityIdentifier(identifier)
        }
    }
}

/**
 Une case à cocher.

 `Toggle` et non une image que l'on tape : le `Toggle` porte déjà le trait
 d'accessibilité « interrupteur » et son état, et il suit le réglage de taille
 de texte. La cible tactile vient du token, comme partout.
 */
struct TokenCheckbox: View {
    let titleKey: String
    let isOn: Binding<Bool>
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String

    var body: some View {
        Toggle(isOn: isOn) {
            Text(translator(titleKey))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .overlearnLeading(
                    OverLearnTypography.leadingBody, size: OverLearnTypography.textBodySmall)
        }
        .tint(OverLearnTheme.color(.brandPrimary, scheme))
        .frame(minHeight: OverLearnSize.touchTarget)
        .accessibilityIdentifier(identifier)
    }
}

/// Un intertitre de section. Fraunces, parce que c'est un titre.
struct SectionTitle: View {
    let key: String
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        Text(translator(key))
            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/**
 LA COQUILLE D'UN ÉCRAN : gouttière, largeur de lecture, défilement.

 Elle existe pour qu'aucun écran n'écrive sa propre marge. La largeur bornée
 (`formMeasure`) est ce qui rend les mêmes écrans lisibles sur iPad sans écran
 spécifique (ADR 0047) : un formulaire étalé sur 1 024 points donne des lignes
 que l'œil ne suit plus.
 */
struct PageScaffold<Content: View>: View {
    let titleKey: String
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String
    var introKey: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                    Text(translator(titleKey))
                        .titleStyle(OverLearnTypography.textTitle, scheme)
                        .accessibilityAddTraits(.isHeader)
                    if let introKey {
                        Text(translator(introKey))
                            .font(.overlearnBody(OverLearnTypography.textBody))
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                            .overlearnLeading(
                                OverLearnTypography.leadingBody,
                                size: OverLearnTypography.textBody)
                    }
                }
                content
            }
            .padding(OverLearnSpace.pageGutter)
            .padding(.top, OverLearnSpace.pageTop)
            .frame(maxWidth: OverLearnComponent.formMeasure)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier(identifier)
    }
}
