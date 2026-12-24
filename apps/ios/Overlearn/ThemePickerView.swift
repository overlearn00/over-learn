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
    /// L'espace de l'enfant le nomme avec ses mots (« Couleurs de l'écran »).
    var title: String?

    @Environment(ThemeStore.self) private var theme
    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(title ?? translator("theme.title"))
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
                        // L'IDENTIFIANT EST POSÉ EN DERNIER, sur la vue que
                        // XCUITest rend vraiment. Posé en premier, avant
                        // `.buttonStyle` et `.background`, il restait sur une
                        // vue interne que l'arbre d'accessibilité n'expose pas :
                        // les trois boutons étaient à l'écran, et
                        // `theme-dark` n'existait pour personne.
                        .accessibilityIdentifier("theme-\(setting.rawValue)")
                    }
                }

                Text(translator("theme.hint"))
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textMeta)
            }
        }
        // PAS D'IDENTIFIANT SUR LA CARTE. Posé ici, il DESCENDAIT sur les trois
        // boutons qu'elle contient et remplaçait le leur : l'arbre
        // d'accessibilité ne montrait que trois boutons `reglage-theme`, et
        // `theme-dark` n'existait pour personne. Les identifiants des boutons
        // sont ce que la suite cherche ; celui de la carte ne servait à rien.
    }
}
