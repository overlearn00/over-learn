import OverlearnKit
import SwiftUI

/**
 LE CONFORT DE LECTURE — un seul panneau, deux endroits.

 Le lecteur le replie sous le texte ; l'écran de réglages de l'enfant
 (`/enfant/reglages` sur le web) le montre ouvert. C'est le MÊME panneau :
 taille, interligne, espacement des lettres, vitesse de la voix et police,
 avec les crans et les bornes de la base (`set_reading_preferences`, ADR 0059).

 PAS DE CURSEUR : un curseur se manque au doigt, et la charte dys demande des
 cibles de 44 points. Le bouton qui ne peut plus rien faire est DÉSACTIVÉ
 plutôt que silencieux — un bouton qui ne répond pas se touche trois fois.

 Aucune borne n'est écrite ici : `ReadingComfort` les tient, et c'est la base
 qui les a dites.
 */
struct ComfortPanel: View {
    let reading: ReadingStore
    let translations: TranslationStore
    /// Replié sous le texte (le lecteur), ou posé ouvert (les réglages).
    let collapsible: Bool
    @Binding var isExpanded: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.layoutDirection) private var direction

    private var translator: Translator { translations.translator }
    private var preferences: ReadingPreferences { reading.preferences }

    var body: some View {
        if collapsible {
            DisclosureGroup(isExpanded: $isExpanded) {
                reglages
                    .padding(.top, OverLearnSpace.stackSm)
            } label: {
                Text(translator("reading.settings"))
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .frame(minHeight: OverLearnSize.touchTarget)
            }
            .accessibilityIdentifier("confort-de-lecture")
        } else {
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    Text(translator("reading.settings"))
                        .font(
                            .overlearnBody(
                                OverLearnTypography.textLabel,
                                OverLearnTypography.weightMedium)
                        )
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    reglages
                }
            }
            .accessibilityIdentifier("confort-de-lecture")
        }
    }

    @ViewBuilder private var reglages: some View {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                // LA TAILLE DU TEXTE N'EST ICI QUE HORS DU LECTEUR : dans le
                // lecteur, elle est déjà dans la barre du haut, sous les yeux
                // de l'enfant qui lit. Deux endroits pour le même réglage, sur
                // le même écran, feraient douter du premier.
                if !collapsible {
                    stepper(
                        labelKey: "reading.text.size", identifier: "taille",
                        canLower: preferences.size > ReadingComfort.size.lowerBound,
                        canRaise: preferences.size < ReadingComfort.size.upperBound
                    ) { direction in
                        if direction < 0 {
                            await reading.smaller()
                        } else {
                            await reading.bigger()
                        }
                    }
                }
                stepper(
                    labelKey: "reading.line.height", identifier: "interligne",
                    canLower: preferences.line > ReadingComfort.line.lowerBound,
                    canRaise: preferences.line < ReadingComfort.line.upperBound
                ) { direction in
                    await reading.stepLine(direction)
                }
                stepper(
                    labelKey: "reading.letter.spacing", identifier: "espacement",
                    canLower: preferences.letter > ReadingComfort.letter.lowerBound,
                    canRaise: preferences.letter < ReadingComfort.letter.upperBound
                ) { direction in
                    await reading.stepLetter(direction)
                }
                stepper(
                    labelKey: "speech.rate", identifier: "vitesse",
                    canLower: preferences.rate > ReadingComfort.rate.lowerBound,
                    canRaise: preferences.rate < ReadingComfort.rate.upperBound
                ) { direction in
                    await reading.stepRate(direction)
                }

                // La police au long, et non le seul bouton « dys » de la barre :
                // les trois sont proposées, et aucune n'est présentée comme un
                // remède (ADR 0034).
                Text(translator("reading.font"))
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
                    ForEach(ReadingFont.allCases, id: \.rawValue) { font in
                        Button {
                            Task { await reading.apply(preferences.with(font: font)) }
                        } label: {
                            Text(translator(font.labelKey))
                                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                                .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                                .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                                .frame(minHeight: OverLearnSize.touchTarget)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(
                            OverLearnTheme.color(
                                preferences.font == font
                                    ? OverLearnComponent.chipFg : .textSecondary, scheme)
                        )
                        .background(police(font))
                        .accessibilityAddTraits(
                            preferences.font == font ? [.isButton, .isSelected] : .isButton)
                        .accessibilityIdentifier("police-\(font.rawValue)")
                    }
                }
            }
    }

    @ViewBuilder private func police(_ font: ReadingFont) -> some View {
        if preferences.font == font {
            RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                .fill(OverLearnTheme.color(OverLearnComponent.chipBg, scheme))
        }
    }

    /**
     UN RÉGLAGE, DEUX BOUTONS, ET SON NOM À CÔTÉ.

     Pas de curseur : un curseur se manque au doigt, et la charte dys demande
     des cibles de 44 points. Le bouton qui ne peut plus rien faire est
     DÉSACTIVÉ plutôt que silencieux — un bouton qui ne répond pas se touche
     trois fois.
     */
    @ViewBuilder private func stepper(
        labelKey: String, identifier: String, canLower: Bool, canRaise: Bool,
        _ action: @escaping (Double) async -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
            Text(translator(labelKey))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
                Button {
                    Task { await action(-1) }
                } label: {
                    Text(translator("reading.size.smaller"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(!canLower)
                .accessibilityLabel(translator("reading.size.smaller.label"))
                .accessibilityIdentifier("bouton-\(identifier)-moins")

                Button {
                    Task { await action(1) }
                } label: {
                    Text(translator("reading.size.bigger"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(!canRaise)
                .accessibilityLabel(translator("reading.size.bigger.label"))
                .accessibilityIdentifier("bouton-\(identifier)-plus")
            }
        }
    }
}


/**
 UNE PHRASE RENDUE AVEC LE CONFORT EN COURS.

 L'écran de réglages en a besoin : juger un interligne sans rien lire est
 impossible, et c'est pour cela que le web pose une phrase d'exemple sous les
 réglages. La même police, le même interligne, le même espacement que le
 lecteur — sinon l'exemple ment.
 */
struct ReadingProse: View {
    let text: String
    let preferences: ReadingPreferences
    let scheme: ColorScheme

    private var size: OverLearnTextSize {
        OverLearnTypography.textBody.scaled(by: preferences.size)
    }

    var body: some View {
        Text(text)
            .font(.overlearn(preferences.font.family, size))
            .overlearnTracking(preferences.letter, size: size)
            .overlearnLeading(preferences.line, size: size)
            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
