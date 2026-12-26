import OverlearnKit
import SwiftUI

/**
 L'ESPACE PARENT : le sommaire, et les écrans qu'il ouvre.

 UNE CARTE PAR ENFANT, comme `/espace-parent` sur le web (décision d'Ibrahima
 du 2026-12-07 : la parité visuelle est de I2, pas de I6). Ce que la carte
 montre et ce qu'elle coûte est écrit dans `ChildCards.swift` et dans
 `ParentStore.loadOverviews()` : QUATRE APPELS PAR ENFANT (métriques, série,
 dernière activité, badges gagnés) et DEUX LECTURES PARTAGÉES pour l'écran (les
 matières, le nombre de badges publiés), parce que la vue de synthèse du lot S3
 n'est pas fusionnée. Les cartes paraissent avec le prénom et le niveau, et les
 chiffres arrivent ensuite — `docs/ios/i2-parite-visuelle.md` garde le relevé.

 Les badges sont un NOMBRE et non une image : leur illustration appartient à
 I5, avec l'avatar (décision d'Ibrahima du 2026-12-07).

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
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        NavigationStack(path: $path) {
            PageScaffold(
                titleKey: "parent.area.title", translator: translator, scheme: scheme,
                identifier: "ecran-espace-parent", introKey: "parent.area.intro",
                messageTick: store.messageTick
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

                // LES CARTES, AVANT LES DESTINATIONS. Un parent vient voir
                // ses enfants, pas un sommaire : le sommaire suit.
                if store.children.isEmpty {
                    if store.childrenAreLoaded {
                        // Sans enfant, ce qui fait avancer est d'en ajouter un :
                        // le corail passe ici, et « mode enfant » disparaît.
                        EmptyCard(
                            title: translator("parent.overview.noChildren.title"),
                            message: translator("parent.overview.noChildren"),
                            scheme: scheme, identifier: "aucun-enfant"
                        ) {
                            NavigationLink(value: ParentDestination.newChild) {
                                Text(translator("parent.overview.addChild"))
                            }
                            .buttonStyle(AccentButtonStyle(scheme: scheme))
                            .accessibilityIdentifier("lien-ajouter-enfant")
                        }
                    }
                } else {
                    VStack(spacing: OverLearnSpace.stackSm) {
                        ForEach(store.children) { child in
                            ChildOverviewCard(
                                child: child, overview: store.overviews[child.id],
                                subjects: store.subjects, badgesTotal: store.badgesTotal,
                                translator: translator,
                                locale: locale, scheme: scheme)
                        }
                    }
                }

                VStack(spacing: OverLearnSpace.stackSm) {
                    link("nav.children", .children, "lien-enfants", icone: "children")
                    link("notifications.title", .messages, "lien-messages", icone: "notifications")
                    link("nav.settings", .settings, "lien-reglages", icone: "settings")
                    link("billing.menu", .subscription, "lien-abonnement", icone: "billing")
                    // Comme le menu de compte du site : visible de l'équipe
                    // seulement, et jamais tant qu'un enfant a la main.
                    if store.canOpenAdministration {
                        Button {
                            Task { await store.openAdministration() }
                        } label: {
                            NavigationLabel(
                                key: "admin.title", icone: "dashboard", translator: translator)
                        }
                        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                        .accessibilityIdentifier("lien-administration")
                    }
                }

                // LE SEUL ACCENT DE L'ÉCRAN : repasser la main à l'enfant est
                // ce qui fait avancer un parent qui a fini de régler.
                if !store.children.isEmpty {
                    Button(action: leaveParentArea) {
                        Text(translator("nav.childMode"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-mode-enfant")
                }

                Button {
                    // UN SEUL CHEMIN DE DÉCONNEXION POUR TOUTE
                    // L'APPLICATION. Les trois drapeaux tombent, l'état de
                    // session change — c'est lui que l'application observe —
                    // et un refus est reporté là où cet écran le lit. Les deux
                    // lignes qui étaient ici étaient justes ; trois autres
                    // endroits faisaient autrement, et c'est de là que venait
                    // le constat C0.
                    Task { await store.signOut(session) }
                } label: {
                    NavigationLabel(
                        key: "common.signOut", icone: "signOut", translator: translator)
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
        // CHANGER D'ÉCRAN EFFACE LES BANNIÈRES (constat C5). « Profil
        // enregistré. » est resté affiché à travers quatre écrans et douze
        // minutes faute de ce nettoyage. Un succès posé POUR l'écran
        // d'arrivée voyage une fois, et `screenChanged()` est seul à savoir
        // lesquels.
        .onChange(of: path) { _, _ in store.screenChanged() }
        .task {
            await store.loadChildren()
            // Après les profils, et jamais avant : les cartes doivent être à
            // l'écran pendant que leurs chiffres voyagent.
            await store.loadOverviews(locale: locale)
        }
    }

    private func link(
        _ key: String, _ destination: ParentDestination, _ identifier: String, icone: String
    ) -> some View {
        NavigationLink(value: destination) {
            NavigationLabel(key: key, icone: icone, translator: translator)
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
        case .childProgress(let id):
            if let child = store.children.first(where: { $0.id == id }) {
                ChildProgressDetailView(
                    store: store, translations: translations, child: child
                ) { path.removeLast() }
            }
        case .messages:
            MessagesView(store: store, translations: translations)
        case .settings:
            SettingsView(
                user: user, session: session, translations: translations, store: store,
                path: $path)
        case .changePin:
            ChangePinView(store: store, translations: translations) { path.removeLast() }
        case .legal(let type):
            LegalPageView(type: type, translations: translations)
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
    case childProgress(String)
    case messages
    case settings
    case changePin
    case legal(LegalDocumentType)
    case licences
    case subscription
}
