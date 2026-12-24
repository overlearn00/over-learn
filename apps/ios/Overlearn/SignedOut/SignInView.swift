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

    @Environment(PublicStore.self) private var site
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
                        // LE GESTIONNAIRE DE MOTS DE PASSE A LE DROIT DE
                        // TRAVAILLER ICI, et c'est voulu : un parent qui laisse
                        // son trousseau remplir son adresse et son mot de passe
                        // en choisit un plus solide. Seul le CODE PARENTAL est
                        // exclu du remplissage (voir `TokenFieldFill`), parce
                        // que là, c'est l'enfant qui tient le téléphone.
                        TokenField(
                            titleKey: "common.email", text: $email, translator: translator,
                            scheme: scheme, keyboard: .emailAddress, remplissage: .adresse,
                            identifier: "champ-adresse")
                        TokenField(
                            titleKey: "common.password", text: $password, translator: translator,
                            scheme: scheme, isSecure: true, remplissage: .motDePasseExistant,
                            identifier: "champ-mot-de-passe")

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

                links

                ThemePickerView(translations: translations)

                // Le choix de langue du web, présent dès qu'il y en a deux.
                if site.languages.count > 1 {
                    TokenPicker(
                        titleKey: "settings.language.title", selection: language,
                        options: site.languages.map {
                            (value: $0.code, label: $0.name(translator.locale))
                        },
                        translator: translator, scheme: scheme, identifier: "choix-langue")
                }

                legal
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

    private var links: some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            NavigationLink(value: SignedOutDestination.forgotPassword) {
                Text(translator("auth.signIn.forgotPassword"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("lien-mot-de-passe-oublie")

            // Inscriptions fermées : la démo passe devant, comme sur le site.
            // « Créer un compte » reste, et mène à l'écran qui le dit — le site
            // y arrive par sa page d'accueil, que l'application n'a pas.
            if site.settings.signUpOpen {
                NavigationLink(value: SignedOutDestination.signUp) {
                    Text(translator("auth.signIn.noAccount"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-inscription")
            } else {
                NavigationLink(value: SignedOutDestination.demo) {
                    Text(translator("auth.signIn.tryDemo"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-demo")
                NavigationLink(value: SignedOutDestination.signUp) {
                    Text(translator("welcome.cta.signUp"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-inscription")
            }
        }
    }

    private var legal: some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            NavigationLink(value: SignedOutDestination.legal(.terms)) {
                Text(translator("legal.terms.link"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("lien-conditions")
            NavigationLink(value: SignedOutDestination.legal(.privacy)) {
                Text(translator("legal.privacy.link"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("lien-confidentialite")
        }
    }

    /// La langue de l'APPAREIL, faute de compte : celle du compte prendra le
    /// relais à la connexion (`ParentFlowView`).
    private var language: Binding<String> {
        Binding(
            get: { translations.locale.rawValue },
            set: { code in
                Task { await translations.use(OverlearnLocale(tolerant: code)) }
            })
    }
}
