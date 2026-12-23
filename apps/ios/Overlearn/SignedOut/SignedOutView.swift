import OverlearnKit
import SwiftUI

/// Les écrans d'avant la connexion. Un `enum` et non des chaînes, comme
/// `ParentDestination`.
enum SignedOutDestination: Hashable {
    case signUp
    case checkInbox(String)
    case forgotPassword
    case demo
    case legal(LegalDocumentType)
}

/**
 SANS COMPTE : la connexion, et ce qu'elle ouvre.

 L'entrée est la connexion, comme au premier jour : la page vitrine du web n'est
 pas portée, et la démo est à un geste.
 */
struct SignedOutView: View {
    let session: AccountSession
    let translations: TranslationStore

    @Environment(PublicStore.self) private var site
    @Environment(\.colorScheme) private var scheme
    @State private var path: [SignedOutDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            SignInView(session: session, translations: translations)
                .pageBackground(scheme)
                .navigationDestination(for: SignedOutDestination.self) { destination in
                    view(for: destination).pageBackground(scheme)
                }
        }
        // Un refus appartient à l'écran où il est né.
        .onChange(of: path) { _, _ in session.clearError() }
        .task { await site.load() }
    }

    @ViewBuilder private func view(for destination: SignedOutDestination) -> some View {
        switch destination {
        case .signUp:
            SignUpView(session: session, translations: translations, path: $path)
        case .checkInbox(let email):
            CheckInboxView(email: email, translations: translations) { path = [] }
        case .forgotPassword:
            ForgotPasswordView(session: session, translations: translations) { path = [] }
        case .demo:
            DemoView(translations: translations, path: $path)
        case .legal(let type):
            LegalPageView(type: type, translations: translations)
        }
    }
}

/**
 L'INSCRIPTION — ou la phrase qui dit qu'elle n'est pas ouverte.

 Qui décide n'est pas cet écran : `app_settings.public_signup_open` et le
 réglage du serveur d'authentification, lus ensemble (`SiteSettings`). Si l'état
 change entre la lecture et l'envoi, c'est le serveur qui refuse, et le refus
 arrive ici sous `auth.error.signUpClosed`.
 */
struct SignUpView: View {
    let session: AccountSession
    let translations: TranslationStore
    @Binding var path: [SignedOutDestination]

    @Environment(PublicStore.self) private var site
    @Environment(\.colorScheme) private var scheme
    @State private var email = ""
    @State private var password = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        if site.settings.signUpOpen {
            open
        } else {
            closed
        }
    }

    private var closed: some View {
        PageScaffold(
            titleKey: "signup.closed.title", translator: translator, scheme: scheme,
            identifier: "ecran-inscription-fermee", introKey: "signup.closed.body"
        ) {
            if site.settings.demoOpen {
                NavigationLink(value: SignedOutDestination.demo) {
                    Text(translator("site.cta.demo"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-demo")
            }
            haveAccount
        }
    }

    private var open: some View {
        PageScaffold(
            titleKey: "auth.signUp.title", translator: translator, scheme: scheme,
            identifier: "ecran-inscription", introKey: "auth.signUp.intro"
        ) {
            StatusMessage(
                key: session.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    TokenField(
                        titleKey: "common.email", text: $email, translator: translator,
                        scheme: scheme, keyboard: .emailAddress, remplissage: .adresse,
                        identifier: "champ-adresse")
                    TokenField(
                        titleKey: "common.password", text: $password, translator: translator,
                        scheme: scheme, isSecure: true, remplissage: .nouveauMotDePasse,
                        identifier: "champ-mot-de-passe")
                    ChildProse(
                        text: translator("common.passwordHint"), scheme: scheme,
                        size: OverLearnTypography.textMeta, color: .textMuted)

                    Button {
                        Task {
                            if await session.signUp(email: email, password: password) {
                                path = [.checkInbox(email)]
                            }
                        }
                    } label: {
                        Text(translator("auth.signUp.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(session.isWorking)
                    .accessibilityIdentifier("bouton-inscription")
                }
            }

            haveAccount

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

    private var haveAccount: some View {
        Button { path = [] } label: { Text(translator("auth.signUp.haveAccount")) }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-deja-inscrit")
    }
}

/// « Vérifiez votre boîte » — `/verifier-courriel`. Le lien du courriel active
/// le compte dans le navigateur ; le parent revient ici se connecter.
struct CheckInboxView: View {
    let email: String
    let translations: TranslationStore
    let signIn: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "auth.confirm.title", translator: translator, scheme: scheme,
            identifier: "ecran-verifier-courriel"
        ) {
            ChildProse(
                text: translator("auth.confirm.body", ["email": .text(email)]), scheme: scheme,
                color: .textSecondary)
            Button(action: signIn) { Text(translator("auth.signIn.title")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-revenir-connexion")
        }
    }
}

/**
 LE MOT DE PASSE OUBLIÉ — `/mot-de-passe-oublie`.

 L'application demande l'envoi du courriel ; son lien ouvre la page web
 `/nouveau-mot-de-passe`, qui existe déjà. Aucun lien profond.

 LA RÉPONSE EST LA MÊME QUE LE COMPTE EXISTE OU NON : la dire autrement
 apprendrait à n'importe qui quelles adresses ont un compte. Seule une demande
 qui n'est jamais partie (pas de réseau) se dit.
 */
struct ForgotPasswordView: View {
    let session: AccountSession
    let translations: TranslationStore
    let signIn: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var email = ""
    @State private var isSent = false

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "auth.reset.request.title", translator: translator, scheme: scheme,
            identifier: "ecran-mot-de-passe-oublie", introKey: "auth.reset.request.body"
        ) {
            StatusMessage(
                key: session.errorKey, tone: .error, translator: translator, scheme: scheme)
            if isSent {
                StatusMessage(
                    key: "auth.reset.request.sent", tone: .success, translator: translator,
                    scheme: scheme, identifier: "message-succes")
            }

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    TokenField(
                        titleKey: "common.email", text: $email, translator: translator,
                        scheme: scheme, keyboard: .emailAddress, remplissage: .adresse,
                        identifier: "champ-adresse")
                    Button {
                        Task { isSent = await session.requestPasswordReset(email: email) }
                    } label: {
                        Text(translator("auth.reset.request.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(session.isWorking || email.isEmpty)
                    .accessibilityIdentifier("bouton-envoyer-lien")
                }
            }

            Button(action: signIn) { Text(translator("auth.signIn.title")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-revenir-connexion")
        }
    }
}

/// Un texte légal publié — `/mentions/[type]`. Le titre et le corps viennent du
/// document : c'est un texte opposable, pas une phrase d'interface.
struct LegalPageView: View {
    let type: LegalDocumentType
    let translations: TranslationStore
    /// Fourni quand la page est une feuille : sans barre de navigation, il lui
    /// faut sa propre sortie.
    var close: (() -> Void)?

    @Environment(PublicStore.self) private var site
    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }
    private var page: LegalPage? { site.legalPages[type] }

    var body: some View {
        PageScaffold(
            titleKey: type == .terms ? "legal.terms.link" : "legal.privacy.link",
            title: page?.name(locale),
            translator: translator, scheme: scheme, identifier: "ecran-texte-legal"
        ) {
            if let page {
                ChildProse(
                    text: page.publishedAt.map {
                        translator(
                            "legal.publishedOn",
                            [
                                "version": .text(page.version),
                                "date": .text(OverlearnFormat.date($0, locale)),
                            ])
                    } ?? translator("consent.version", ["version": .text(page.version)]),
                    scheme: scheme, size: OverLearnTypography.textBodySmall,
                    color: .textMuted)

                ForEach(Array(page.blocks(locale).enumerated()), id: \.offset) { _, block in
                    switch block {
                    case .heading(let text):
                        Text(applyTypography(text, locale))
                            .titleStyle(OverLearnTypography.textCardTitle, scheme)
                            .accessibilityAddTraits(.isHeader)
                    case .paragraph(let text):
                        ChildProse(text: applyTypography(text, locale), scheme: scheme)
                    }
                }
            } else if site.errorKey != nil {
                StatusMessage(
                    key: site.errorKey, tone: .error, translator: translator, scheme: scheme,
                    retry: { Task { await site.loadLegalPage(type) } })
            } else {
                ChildProse(
                    text: translator("common.loading"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }

            if let close {
                Button(action: close) { Text(translator("common.back")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-retour")
            }
        }
        .task { await site.loadLegalPage(type) }
    }
}
