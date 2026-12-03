import OverlearnKit
import SwiftUI

/**
 L'ESPACE PARENT : le sommaire, et les écrans qu'il ouvre.

 CE QU'IL N'EST PAS ENCORE, et c'est une limite de périmètre assumée : le
 tableau de bord du web montre, par enfant, ses métriques, sa série, ses badges
 et sa dernière activité. Ce n'est pas la phase I2 (le plan les place en I3 et
 I5), et le relevé I0 a mesuré ce que cela coûterait tel quel : cinq lectures
 par enfant, huit en comptant l'avatar. Le constat et la décision à prendre sont
 écrits dans `docs/ios/i2-tableau-de-bord.md` — pas de fonction d'agrégation
 écrite ici, parce qu'elle serait du SQL, et le SQL s'arrête pour audit.

 Un `NavigationStack` plutôt que des feuilles empilées : le geste de retour de
 l'iPhone fonctionne alors sans qu'on l'écrive, et VoiceOver annonce la
 profondeur.
 */
struct ParentAreaView: View {
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore
    let store: ParentStore
    let leaveParentArea: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var path: [ParentDestination] = []

    private var translator: Translator { translations.translator }

    var body: some View {
        NavigationStack(path: $path) {
            PageScaffold(
                titleKey: "parent.area.title", translator: translator, scheme: scheme,
                identifier: "ecran-espace-parent", introKey: "parent.area.intro"
            ) {
                StatusMessage(
                    key: store.noticeKey, tone: .success, translator: translator,
                    scheme: scheme, identifier: "message-succes")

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
                        Text(
                            translator(
                                "children.count",
                                [
                                    "count": .number(
                                        Double(store.account?.childrenCount ?? 0)),
                                    "max": .number(Double(store.account?.maxChildren ?? 0)),
                                ])
                        )
                        .font(.overlearnBody(OverLearnTypography.textMeta))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    }
                }

                VStack(spacing: OverLearnSpace.stackSm) {
                    link("nav.children", .children, "lien-enfants")
                    link("nav.settings", .settings, "lien-reglages")
                    link("billing.menu", .subscription, "lien-abonnement")
                }

                // LE SEUL ACCENT DE L'ÉCRAN : repasser la main à l'enfant est
                // ce qui fait avancer un parent qui a fini de régler.
                Button(action: leaveParentArea) {
                    Text(translator("nav.childMode"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-mode-enfant")

                Button {
                    Task {
                        // La déconnexion efface les trois drapeaux : un oubli
                        // ici laisserait le verrou ouvert pour le compte
                        // suivant sur le même appareil (ADR 0050).
                        store.flags.clearAll()
                        await session.signOut()
                    }
                } label: {
                    Text(translator("common.signOut"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(session.isWorking)
                .accessibilityIdentifier("bouton-deconnexion")
            }
            .pageBackground(scheme)
            .navigationDestination(for: ParentDestination.self) { destination in
                view(for: destination)
                    .pageBackground(scheme)
            }
        }
        .task { await store.loadChildren() }
    }

    private func link(_ key: String, _ destination: ParentDestination, _ identifier: String)
        -> some View
    {
        NavigationLink(value: destination) {
            Text(translator(key))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private func view(for destination: ParentDestination) -> some View {
        switch destination {
        case .children:
            ChildrenListView(store: store, translations: translations, path: $path)
        case .newChild:
            ChildFormView(
                store: store, translations: translations, child: nil,
                titleKey: "children.add.title", introKey: nil,
                identifier: "ecran-nouvel-enfant", showsDeletion: false
            ) { path.removeLast() }
        case .editChild(let id):
            ChildFormView(
                store: store, translations: translations,
                child: store.children.first { $0.id == id },
                titleKey: "children.edit.title", introKey: nil,
                identifier: "ecran-modifier-enfant", showsDeletion: true
            ) { path.removeLast() }
        case .settings:
            SettingsView(
                user: user, session: session, translations: translations, store: store,
                path: $path)
        case .changePin:
            ChangePinView(store: store, translations: translations) { path.removeLast() }
        case .licences:
            LicencesView(translations: translations)
        case .subscription:
            SubscriptionView(store: store, translations: translations)
        }
    }
}

/// Les destinations de l'espace parent. Un `enum` et non des chaînes : une
/// destination mal orthographiée ne compile pas.
enum ParentDestination: Hashable {
    case children
    case newChild
    case editChild(String)
    case settings
    case changePin
    case licences
    case subscription
}
