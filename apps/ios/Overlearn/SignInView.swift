import OverlearnKit
import SwiftUI

/**
 LA CONNEXION.

 Ce que cet écran NE fait pas, et c'est l'essentiel : il ne valide rien. Pas de
 longueur de mot de passe, pas de forme d'adresse. Ces règles vivent dans
 Supabase (`config.toml`) et dans la base ; les écrire aussi ici en ferait deux,
 et deux règles finissent par diverger. L'écran appelle, et le serveur refuse ou
 accepte — un refus devient une CLÉ de texte, jamais un message anglais.
 */
struct SignInView: View {
    let session: AccountSession
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var email = ""
    @State private var password = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                Text(translator("auth.signIn.title"))
                    .titleStyle(OverLearnTypography.textTitle, scheme)
                    .accessibilityAddTraits(.isHeader)

                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                        TokenField(
                            titleKey: "common.email", text: $email, translator: translator,
                            scheme: scheme, keyboard: .emailAddress, identifier: "champ-adresse")
                        TokenField(
                            titleKey: "common.password", text: $password, translator: translator,
                            scheme: scheme, isSecure: true, identifier: "champ-mot-de-passe")

                        if let errorKey = session.errorKey {
                            Text(translator(errorKey))
                                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                                .foregroundStyle(OverLearnTheme.color(.textAccent, scheme))
                                .accessibilityIdentifier("message-erreur")
                        }

                        // LE SEUL ACCENT DE L'ÉCRAN : le bouton qui fait
                        // avancer (charte v2).
                        Button {
                            Task { await session.signIn(email: email, password: password) }
                        } label: {
                            Text(translator("auth.signIn.submit"))
                        }
                        .buttonStyle(AccentButtonStyle(scheme: scheme))
                        .disabled(session.isWorking)
                        .accessibilityIdentifier("bouton-connexion")
                    }
                }

                ThemePickerView(translations: translations)
            }
            .padding(OverLearnSpace.pageGutter)
            .padding(.top, OverLearnSpace.pageTop)
            // Une largeur de lecture bornée : les mêmes écrans sur iPad,
            // respirant mieux, et sans écran spécifique (ADR 0047).
            .frame(maxWidth: OverLearnComponent.formMeasure)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("ecran-connexion")
    }
}
