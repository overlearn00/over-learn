import OverlearnKit
import SwiftUI

/// Les versions enregistrées d'un contenu — port de `historique/page.tsx`.
struct ContentHistoryView: View {
    let translations: TranslationStore
    /// Le contenu a changé : l'écran d'édition doit oublier ce qui y était tapé.
    let restored: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var history: ContentHistoryStore

    init(
        entity: ContentEntity, id: String, role: StaffRole, staff: StaffStore,
        translations: TranslationStore, restored: @escaping () -> Void
    ) {
        self.translations = translations
        self.restored = restored
        _history = State(
            initialValue: ContentHistoryStore(
                entity: entity, id: id, role: role, gateway: staff.gateway))
    }

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "admin.history.title", translator: translator, scheme: scheme,
            identifier: "ecran-historique", introKey: "admin.history.note",
            messageTick: history.messageTick
        ) {
            StatusMessage(
                key: history.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")
            StatusMessage(
                key: history.failure?.key, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur",
                retry: history.hasLoaded ? nil : { Task { await history.load() } })

            if history.hasLoaded {
                if history.revisions.isEmpty {
                    AdminText(
                        text: translator("admin.history.empty"), scheme: scheme,
                        color: .textSecondary
                    )
                    .accessibilityIdentifier("liste-vide")
                }
                LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    ForEach(history.revisions) { card($0) }
                }
            } else if history.failure == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            }
        }
        .refreshable { await history.load() }
        .task { await history.load() }
    }

    private func card(_ revision: ContentRevision) -> some View {
        let name = translator("admin.history.revision", ["n": .number(Double(revision.revision))])
        let author = history.author(of: revision) ?? translator("admin.journal.system")
        let preview = revision.preview(locale)
        return TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                Text(name)
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)
                if let date = revision.changedAt {
                    AdminText(
                        text: translator(
                            "admin.updatedAt",
                            ["date": .text(OverlearnFormat.dateTime(date, locale))]),
                        scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textBodySmall)
                }
                AdminText(
                    text: translator("admin.history.author", ["who": .text(author)]),
                    scheme: scheme, color: .textSecondary, size: OverLearnTypography.textBodySmall)
                if !preview.isEmpty { AdminText(text: preview, scheme: scheme) }
                Button {
                    Task { if await history.restore(revision) { restored() } }
                } label: {
                    Text(translator("admin.history.restore"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(history.isWorking)
                .accessibilityLabel("\(translator("admin.history.restore")), \(name)")
                .accessibilityIdentifier("restaurer-\(revision.revision)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("version-\(revision.revision)")
    }
}
