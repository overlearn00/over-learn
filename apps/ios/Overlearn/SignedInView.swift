import OverlearnKit
import SwiftUI

/**
 L'ESPACE PARENT, réduit à ce que la phase I1 promet : on est connecté, on le
 voit, on peut changer de thème et se déconnecter. Les enfants, les séries et la
 progression viennent en I2 et I3.
 */
struct SignedInView: View {
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                    Text(translator("parent.area.title"))
                        .titleStyle(OverLearnTypography.textTitle, scheme)
                        .accessibilityAddTraits(.isHeader)
                    Text(translator("parent.area.intro"))
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                        .overlearnLeading(
                            OverLearnTypography.leadingBody, size: OverLearnTypography.textBody)
                }

                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        Text(translator("common.email"))
                            .font(
                                .overlearnBody(
                                    OverLearnTypography.textLabel,
                                    OverLearnTypography.weightMedium)
                            )
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                        Text(user.email ?? "")
                            .font(.overlearnBody(OverLearnTypography.textBody))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            .accessibilityIdentifier("adresse-du-compte")
                    }
                }

                ThemePickerView(translations: translations)

                Button {
                    Task { await session.signOut() }
                } label: {
                    Text(translator("common.signOut"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(session.isWorking)
                .accessibilityIdentifier("bouton-deconnexion")
            }
            .padding(OverLearnSpace.pageGutter)
            .padding(.top, OverLearnSpace.pageTop)
            .frame(maxWidth: OverLearnComponent.formMeasure)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("ecran-espace-parent")
    }
}
