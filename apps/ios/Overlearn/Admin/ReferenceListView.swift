import OverlearnKit
import SwiftUI

/**
 LES SIX LISTES DE RÉFÉRENCE — port de `app/admin/matieres`, `niveaux`, `themes`,
 `badges`, `avatar` et `faq`. Une ligne de tableau devient une carte.
 */
struct ReferenceListView: View {
    let kind: ReferenceList
    let role: StaffRole
    let translations: TranslationStore
    let go: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var list: ReferenceListStore

    init(
        kind: ReferenceList, role: StaffRole, staff: StaffStore, translations: TranslationStore,
        go: @escaping (AdminRoute) -> Void
    ) {
        self.kind = kind
        self.role = role
        self.translations = translations
        self.go = go
        _list = State(initialValue: ReferenceListStore(list: kind, staff: staff))
    }

    private var translator: Translator { translations.translator }
    private var words: ReferenceWords { ReferenceWords(kind) }

    var body: some View {
        PageScaffold(
            titleKey: words.titleKey, translator: translator, scheme: scheme,
            identifier: "liste-\(kind.rawValue)", introKey: words.introKey,
            messageTick: list.state.messageTick
        ) {
            ScreenMessages(state: list.state, translator: translator, scheme: scheme) {
                Task { await list.load() }
            }
            if kind.canCreate {
                Button { go(.reference(kind, id: nil)) } label: { Text(translator(words.newKey)) }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-creer")
            }
            if list.state.hasLoaded { results }
        }
        .refreshable { await list.load() }
        // Relue à chaque retour sur la liste.
        .task { await list.load() }
    }

    @ViewBuilder private var results: some View {
        if list.items.isEmpty, let emptyKey = words.emptyKey {
            AdminText(text: translator(emptyKey), scheme: scheme, color: .textSecondary)
                .accessibilityIdentifier("liste-vide")
        } else {
            LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ForEach(list.items) { item in
                    ReferenceRow(
                        item: item, role: role, list: list, translator: translator,
                        scheme: scheme
                    ) { go(.reference(kind, id: item.id)) }
                }
            }
            ListFooter(
                shown: list.items.count, query: kind.query, translator: translator,
                scheme: scheme)
        }
    }
}

private struct ReferenceRow: View {
    let item: ReferenceItem
    let role: StaffRole
    let list: ReferenceListStore
    let translator: Translator
    let scheme: ColorScheme
    let edit: () -> Void

    private var kind: ReferenceList { list.list }
    private var locale: OverlearnLocale { translator.locale }
    private var title: String { item.title(locale) }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(title)
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .accessibilityAddTraits(.isHeader)
                    AdminText(
                        text: kind == .faq ? localised(item.answer, locale, fallback: "") : item.id,
                        scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textBodySmall)
                }
                ForEach(columns, id: \.title) { column in
                    AdminColumn(title: column.title, value: column.value, scheme: scheme)
                }
                state
                gestures
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(item.id)")
    }

    // --------------------------------------------------------------- colonnes

    /// Les colonnes de chaque tableau du site.
    private var columns: [(title: String, value: String)] {
        let order: (title: String, value: String) = (
            translator("admin.table.order"),
            OverlearnFormat.number(Double(item.sortOrder), locale)
        )
        switch kind {
        case .subjects:
            return filled("admin.subject.shortLabel", item.shortLabel) + [order]
        case .levels:
            return [
                (translator("admin.level.cycle"), translator("admin.cycle.\(item.cycle ?? "")")),
                (
                    translator("admin.level.coverage"),
                    translator.coverage(list.counts.content(item.id))
                ),
                (
                    translator("admin.level.children"),
                    translator.children(list.counts.children(item.id))
                ),
            ]
        case .themes:
            return filled("admin.table.description", item.description) + [order]
        case .badges:
            var columns: [(title: String, value: String)] = []
            if let rule = translator.badgeRule(item.rule, subjects: list.cited) {
                columns.append((translator("admin.table.rule"), rule))
            }
            // La phrase ne dit pas qu'un compte se limite à une matière.
            if let subject = BadgeRule.unspokenSubject(item.rule) {
                columns.append(
                    (
                        translator("admin.badge.rule.subject"),
                        translator.name(subject, in: list.cited)
                    ))
            }
            return columns + [order]
        case .avatar:
            return [
                (
                    translator("admin.table.category"),
                    translator("admin.avatar.category.\(item.category ?? "")")
                ),
                (translator("admin.table.code"), item.shapeKey ?? ""),
                (
                    translator("admin.table.unlock"),
                    item.unlockBadgeCode.map { translator.name($0, in: list.cited) }
                        ?? translator("admin.avatar.unlock.none")
                ),
            ]
        case .faq:
            let languages = item.languages.map { translator($0.labelKey) }
            return [
                (translator("admin.table.languages"), languages.joined(separator: " · ")), order,
            ]
        }
    }

    /// Une colonne vide ne se montre pas.
    private func filled(_ key: String, _ text: LocalisedText?) -> [(title: String, value: String)] {
        let value = localised(text, locale, fallback: "")
        return value.isEmpty ? [] : [(translator(key), value)]
    }

    // ------------------------------------------------------------------- état

    /// Le statut, et « Proposé » ou « Fermé » pour ce qui se ferme.
    @ViewBuilder private var state: some View {
        if let status = item.status {
            StatusTag(status: status, translator: translator, scheme: scheme)
        }
        if !item.isActive {
            TokenChip(
                text: translator("admin.table.inactive"), scheme: scheme,
                foreground: .textSecondary, background: .surfaceSunken
            )
            .accessibilityIdentifier("etat-ferme")
        } else if kind == .subjects || kind == .levels {
            TokenChip(
                text: kind == .subjects
                    ? translator("admin.subject.active") : translator("admin.level.open"),
                scheme: scheme, foreground: .feedbackSuccessFg, background: .feedbackSuccessBg
            )
            .accessibilityIdentifier("etat-propose")
        }
        if kind == .levels, list.counts.isPublishedForNobody(item) {
            AdminText(
                text: translator("admin.level.closed.warning"), scheme: scheme,
                color: .feedbackWarningFg, size: OverLearnTypography.textBodySmall
            )
            .accessibilityIdentifier("publie-pour-personne")
        }
    }

    // ----------------------------------------------------------------- gestes

    @ViewBuilder private var gestures: some View {
        if kind.canEdit {
            button(translator("admin.action.edit"), "modifier-\(item.id)", edit)
        }
        if kind == .faq {
            // Les deux restent offerts aux bouts de la liste, comme sur le site : la
            // base laisse alors l'ordre tel qu'il est.
            button(translator("admin.faq.up"), "monter-\(item.id)") {
                Task { await list.move(item, up: true) }
            }
            button(translator("admin.faq.down"), "descendre-\(item.id)") {
                Task { await list.move(item, up: false) }
            }
        }
        if let status = item.status {
            TransitionButtons(
                status: status, role: role, settings: list.workflow,
                publishBlocker: kind.explainsPublishing ? list.blockers[item.id] : nil,
                isWorking: list.state.isWorking, translator: translator, scheme: scheme
            ) { status in Task { await list.setStatus(status, of: item) } }
        }
        if kind == .faq {
            DeleteButton(
                titleKey: "admin.faq.delete", message: translator("admin.faq.delete.warning"),
                blocker: list.blockers[item.id], isWorking: list.state.isWorking,
                translator: translator, scheme: scheme
            ) { Task { await list.delete(item) } }
        }
    }

    /// VoiceOver nomme la ligne avec le geste.
    private func button(
        _ name: String, _ identifier: String, _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { Text(name) }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .disabled(list.state.isWorking)
            .accessibilityLabel("\(name), \(title)")
            .accessibilityIdentifier(identifier)
    }
}
