import OverlearnKit
import SwiftUI

/**
 LE RÉGLAGE « AUTOMATIQUE / CLAIR / SOMBRE » (ADR 0044).

 Les trois libellés viennent de `ui_strings` : aucun n'est écrit ici. Les
 boutons font 44 points de haut, parce que c'est la cible tactile de la charte
 dys — et elle vient d'un token, pas d'un nombre tapé dans cette vue.
 */
struct ThemePickerView: View {
    let translations: TranslationStore

    @Environment(ThemeStore.self) private var theme
    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(translator("theme.title"))
                    .font(
                        .overlearnBody(
                            OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                    )
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))

                HStack(spacing: OverLearnSpace.inlineSm) {
                    ForEach(ThemeSetting.allCases) { setting in
                        Button {
                            theme.setting = setting
                        } label: {
                            Text(translator(setting.labelKey))
                                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: OverLearnSize.touchTarget)
                        }
                        // L'identifiant est posé SUR LE BOUTON, avant l'habillage :
                        // posé après `.background(...)`, il atterrissait sur un
                        // conteneur que XCUITest ne rend pas, et la suite ne
                        // trouvait plus les trois boutons de thème.
                        .accessibilityIdentifier("theme-\(setting.rawValue)")
                        .buttonStyle(.plain)
                        .foregroundStyle(
                            OverLearnTheme.color(
                                theme.setting == setting
                                    ? OverLearnComponent.chipFg : .textSecondary, scheme)
                        )
                        .background(
                            RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                                .fill(
                                    OverLearnTheme.color(
                                        theme.setting == setting
                                            ? OverLearnComponent.chipBg
                                            : OverLearnComponent.panelBg, scheme))
                        )
                        // VoiceOver doit dire lequel est choisi : sans ce trait,
                        // les trois boutons s'annoncent à l'identique.
                        .accessibilityAddTraits(
                            theme.setting == setting ? [.isButton, .isSelected] : .isButton)
                    }
                }

                Text(translator("theme.hint"))
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textMeta)
            }
        }
        .accessibilityIdentifier("reglage-theme")
    }
}
