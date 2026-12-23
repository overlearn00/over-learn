import OverlearnKit
import SwiftUI

/**
 LA MISE EN ROUTE : consentement, code parental, premier profil.

 Trois écrans, dans cet ordre, et l'ordre est tenu par `account_state()` — pas
 par un compteur d'étapes côté application. Un parent qui tue l'application
 après le consentement revient exactement là où il s'était arrêté, parce que
 c'est la base qui se souvient.
 */

/**
 LE CONSENTEMENT, AVANT TOUT LE RESTE.

 DEUX CASES ET NON UNE. Les conditions générales et le traitement des données
 d'un enfant mineur ne sont pas le même accord, et un consentement groupé ne
 vaut rien devant la CNIL. Aucune n'est cochée d'avance — une case pré-cochée
 n'est pas un consentement.

 Les deux VERSIONS acceptées partent avec l'appel et sont RE-VÉRIFIÉES par la
 base : si un nouveau texte est publié pendant que l'écran est ouvert,
 l'enregistrement est refusé (OL005) au lieu de tracer un accord sur un texte
 que personne n'a lu. La date, elle, est posée sur l'horloge RÉELLE par
 `record_consent` — elle est opposable, et un compte de test ne la déplace pas.
 */
struct ConsentView: View {
    let store: ParentStore
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var acceptsTerms = false
    @State private var acceptsPrivacy = false
    @State private var openedDocument: LegalDocumentType?

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "consent.title", translator: translator, scheme: scheme,
            identifier: "ecran-consentement", introKey: "consent.intro",
            messageTick: store.messageTick
        ) {
            // Un consentement déjà donné, mais sur d'anciennes versions : on le
            // dit, sinon le parent croit à un bug.
            if (store.account?.childrenCount ?? 0) > 0 {
                StatusMessage(
                    key: "consent.updated.notice", tone: .info, translator: translator,
                    scheme: scheme, identifier: "message-renouvellement")
            }

            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                        TokenCheckbox(
                            titleKey: "consent.accept.terms", isOn: $acceptsTerms,
                            translator: translator, scheme: scheme,
                            identifier: "case-cgu")
                        readButton(.terms)
                    }

                    VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                        TokenCheckbox(
                            titleKey: "consent.accept.privacy", isOn: $acceptsPrivacy,
                            translator: translator, scheme: scheme,
                            identifier: "case-confidentialite")
                        readButton(.privacy)
                    }

                    Text(
                        translator(
                            "consent.version",
                            [
                                "version": .text(
                                    "\(store.account?.termsVersion ?? "") / \(store.account?.privacyVersion ?? "")"
                                )
                            ])
                    )
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))

                    // LE SEUL ACCENT DE L'ÉCRAN.
                    Button {
                        Task {
                            _ = await store.recordConsent(
                                acceptsTerms: acceptsTerms, acceptsPrivacy: acceptsPrivacy)
                        }
                    } label: {
                        Text(translator("consent.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-consentement")
                }
            }
        }
        .task { await store.loadLegalDocuments() }
        .sheet(item: $openedDocument) { type in
            LegalPageView(type: type, translations: translations) { openedDocument = nil }
                .pageBackground(scheme)
        }
    }

    /// Le texte se LIT avant de s'accepter : le web ouvre `/mentions/…`, ici une
    /// feuille, pour ne pas perdre les cases déjà cochées.
    private func readButton(_ type: LegalDocumentType) -> some View {
        Button { openedDocument = type } label: {
            Text(
                translator(
                    "consent.read",
                    ["title": .text(store.legalTitle(type.rawValue, locale))]))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityIdentifier("lire-\(type.rawValue)")
    }
}

/**
 LE CODE PARENTAL, CHOISI À LA MISE EN ROUTE.

 Le format (quatre à six chiffres) est vérifié ici ET en base. Ce n'est pas un
 doublon de règle : la base refuse, point final ; l'application évite d'envoyer
 une saisie dont elle sait qu'elle sera refusée — et sur CET écran, envoyer un
 code mal formé n'aurait même pas d'importance, puisqu'aucun compteur ne tourne
 encore. Sur l'écran de changement, si : cinq hésitations verrouilleraient le
 compte un quart d'heure.
 */
struct CreatePinView: View {
    let store: ParentStore
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var pin = ""
    @State private var confirmation = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "onboarding.pin.title", translator: translator, scheme: scheme,
            identifier: "ecran-creation-code", introKey: "onboarding.pin.intro",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    TokenField(
                        titleKey: "onboarding.pin.field", text: $pin, translator: translator,
                        scheme: scheme, isSecure: true, keyboard: .numberPad,
                        identifier: "champ-code")
                    TokenField(
                        titleKey: "onboarding.pin.confirmField", text: $confirmation,
                        translator: translator, scheme: scheme, isSecure: true,
                        keyboard: .numberPad, identifier: "champ-code-confirmation")

                    Button {
                        Task { _ = await store.createPin(pin, confirmation: confirmation) }
                    } label: {
                        Text(translator("onboarding.pin.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-enregistrer-code")
                }
            }
        }
    }
}

/**
 LE PREMIER PROFIL ENFANT.

 Prénom et niveau scolaire, rien d'autre — c'est la règle du projet sur les
 données d'un enfant, et elle se voit dans le formulaire : il n'y a pas de
 troisième champ à ne pas remplir.

 Le trigger `children_require_onboarding` refuse la création sans consentement
 (OL003) et sans code parental (OL006). L'écran n'a donc rien à vérifier : s'il
 est atteint, c'est que `account_state()` l'a autorisé.

 IL N'EST PAS UNE IMPASSE, et c'est la correction du constat C3. Un parent qui
 vient d'effacer les données de son dernier enfant retombe ici : sans sortie, il
 ne pouvait plus atteindre les Réglages, la déconnexion ni la suppression de son
 compte, et devait créer un profil fictif pour s'en aller. Le web laisse sortir
 (`/bienvenue/enfant` est rendu dans `Shell` avec `signedIn`, et le logotype de
 la barre haute pointe vers `/espace-parent`), et la règle 5.1.1(v) de l'App
 Store exige qu'un compte créé dans l'application puisse y être supprimé sans
 condition.

 La sortie passe par la PORTE DU CODE, comme toutes les autres : c'est
 `ParentFlowView.openParentArea()` qui est au bout de cette fermeture, donc le
 verrou de l'ADR 0050 n'a pas de second chemin à garder.
 */
struct FirstChildView: View {
    let store: ParentStore
    let translations: TranslationStore
    let openParentArea: () -> Void

    var body: some View {
        ChildFormView(
            store: store, translations: translations, child: nil,
            titleKey: "onboarding.firstChild.title",
            introKey: "onboarding.firstChild.intro",
            identifier: "ecran-premier-enfant",
            showsDeletion: false,
            openParentArea: openParentArea,
            dismiss: nil)
    }
}
