import OverlearnKit
import SwiftUI

/**
 LES MESSAGES DU PARENT — port de `/espace-parent/messages`.

 La liste, « Tout marquer comme lu », et la préférence. Les heures calmes et le
 plafond hebdomadaire sont DITS ici et appliqués en base (`queue_notification`).
 */
struct MessagesView: View {
    let store: ParentStore
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var inApp = true

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    /// Un genre sans texte n'a rien à dire : il ne fait pas de carte vide.
    private var messages: [ParentNotification]? {
        store.notifications?.filter { $0.textKey != nil }
    }

    var body: some View {
        PageScaffold(
            titleKey: "notifications.title", translator: translator, scheme: scheme,
            identifier: "ecran-messages", messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)
            StatusMessage(
                key: store.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")

            if let messages {
                if messages.isEmpty {
                    EmptyCard(
                        title: translator("notifications.empty.title"),
                        message: translator("notifications.empty"), scheme: scheme,
                        identifier: "messages-vides")
                } else {
                    list(messages)
                }
            } else if store.errorKey == nil {
                ChildProse(
                    text: translator("common.loading"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }

            preferences
        }
        .task {
            await store.loadNotifications()
            inApp = store.receivesNotifications
        }
    }

    @ViewBuilder private func list(_ messages: [ParentNotification]) -> some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            ForEach(messages) { message in
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                        Text(text(of: message))
                            .font(
                                .overlearnBody(
                                    OverLearnTypography.textBody,
                                    // Un message non lu pèse un peu plus. Rien
                                    // d'autre ne le distingue sur le web, et
                                    // aucun texte n'existe pour le dire.
                                    message.isRead
                                        ? OverLearnTypography.weightRegular
                                        : OverLearnTypography.weightMedium)
                            )
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        if let date = message.createdAt {
                            Text(OverlearnFormat.dateTime(date, locale))
                                .font(.overlearnBody(OverLearnTypography.textMeta))
                                .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("message-\(message.id)")
            }
        }

        // Le corail de l'écran, tant qu'il reste quelque chose à lire.
        Button {
            Task { await store.markNotificationsRead() }
        } label: {
            Text(translator("notifications.mark.read"))
        }
        .buttonStyle(AccentButtonStyle(scheme: scheme))
        .disabled(store.isWorking || messages.allSatisfy(\.isRead))
        .accessibilityIdentifier("bouton-tout-lu")
    }

    private func text(of message: ParentNotification) -> String {
        let child = store.children.first { $0.id == message.childId }?.firstName ?? ""
        switch message.textKey {
        case "notifications.badge":
            return translator("notifications.badge", ["child": .text(child)])
        default:
            return ""
        }
    }

    private var preferences: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                TokenCheckbox(
                    titleKey: "notifications.prefs", isOn: $inApp, translator: translator,
                    scheme: scheme, identifier: "case-messages")
                Button {
                    Task { await store.setReceivesNotifications(inApp) }
                } label: {
                    Text(translator("common.save"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(store.isWorking || store.notificationRules == nil)
                .accessibilityIdentifier("bouton-enregistrer-messages")

                if let rules = store.notificationRules {
                    ChildProse(
                        text: translator(
                            "notifications.quiet",
                            [
                                "start": .number(Double(rules.quietStart)),
                                "end": .number(Double(rules.quietEnd)),
                                "max": .number(Double(rules.maxPerWeek)),
                            ]),
                        scheme: scheme, size: OverLearnTypography.textBodySmall,
                        color: .textSecondary)
                }
            }
        }
    }
}
