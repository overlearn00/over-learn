import OverlearnKit
import SwiftUI

/**
 LA LISTE DES EXERCICES, DES TEXTES OU DES LEÇONS — port de `exercices/page.tsx` et
 de ses deux sœurs.

 Le tableau devient une carte par contenu. Les filtres s'appliquent dès qu'on les
 change : sur un téléphone, un bouton « Afficher » serait un geste de plus.
 */
struct ContentListView: View {
    let entity: ContentEntity
    let role: StaffRole
    let staff: StaffStore
    let translations: TranslationStore
    let go: (ContentRoute) -> Void
    let open: (AdminEntry) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var list: ContentListStore

    init(
        entity: ContentEntity, status: ContentStatus?, role: StaffRole, staff: StaffStore,
        translations: TranslationStore, go: @escaping (ContentRoute) -> Void,
        open: @escaping (AdminEntry) -> Void
    ) {
        self.entity = entity
        self.role = role
        self.staff = staff
        self.translations = translations
        self.go = go
        self.open = open
        let list = ContentListStore(entity: entity, gateway: staff.gateway)
        list.filters.status = status
        _list = State(initialValue: list)
    }

    private var translator: Translator { translations.translator }
    private var words: ContentWords { ContentWords(entity) }

    var body: some View {
        PageScaffold(
            titleKey: words.titleKey, translator: translator, scheme: scheme,
            identifier: "liste-\(entity.rawValue)", messageTick: list.messageTick
        ) {
            StatusMessage(
                key: list.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")
            StatusMessage(
                key: list.failure?.key, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur",
                retry: list.failure?.isOffline == true || !list.hasLoaded
                    ? { Task { await list.load() } } : nil)

            Button { go(.create(entity)) } label: { Text(translator(words.newKey)) }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-creer")

            if list.hasLoaded {
                filters
                results
                AdminLink(
                    title: translator(words.exportKey), entry: .importContent,
                    translator: translator, scheme: scheme, identifier: "lien-export", open: open)
            } else if list.failure == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            }
        }
        .refreshable { await list.load() }
        // Relue à chaque retour sur la liste, et à chaque changement de filtre.
        .task(id: list.filters) { await list.load() }
        // « Élément supprimé » vient de l'écran d'édition, qui n'existe plus.
        .onChange(of: staff.noticeKey, initial: true) { _, key in
            guard let key else { return }
            list.announce(key)
            staff.announce(nil)
        }
    }

    // ---------------------------------------------------------------- filtres

    private var filters: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            SectionTitle(key: "admin.filter.legend", translator: translator, scheme: scheme)
            StatusFilter(filters: $list.filters, translator: translator, scheme: scheme)
            CodeFilter(
                titleKey: "admin.subject", selection: $list.filters.subjectCode,
                options: list.references.subjectOptions(translator.locale),
                translator: translator, scheme: scheme, identifier: "filtre-matiere")
            CodeFilter(
                titleKey: "admin.level", selection: $list.filters.levelCode,
                options: list.references.levelOptions(translator), translator: translator,
                scheme: scheme, identifier: "filtre-niveau")
        }
    }

    // --------------------------------------------------------------- résultats

    @ViewBuilder private var results: some View {
        if list.items.isEmpty {
            AdminText(text: translator(words.emptyKey), scheme: scheme, color: .textSecondary)
                .accessibilityIdentifier("liste-vide")
        } else {
            // Deux cents cartes : seules celles qu'on voit se dessinent.
            LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ForEach(list.items, id: \.id) { item in
                    ContentRow(
                        item: item, references: list.references,
                        transitions: list.workflow.transitions(from: item.status, role: role),
                        isWorking: list.isWorking, translator: translator, scheme: scheme,
                        edit: { go(.edit(entity, id: item.id)) },
                        history: { go(.history(entity, id: item.id)) },
                        change: { status in Task { await list.setStatus(status, of: item) } })
                }
            }
            ListFooter(
                shown: list.items.count,
                query: AdminListQuery(table: entity.table, columns: "id"),
                translator: translator, scheme: scheme)
        }
    }
}

/// Une ligne du tableau : ce que c'est, où ça en est, ce qu'on peut en faire.
private struct ContentRow: View {
    let item: ContentItem
    let references: ContentReferences
    let transitions: [ContentStatus]
    let isWorking: Bool
    let translator: Translator
    let scheme: ColorScheme
    let edit: () -> Void
    let history: () -> Void
    let change: (ContentStatus) -> Void

    @State private var toConfirm: TransitionAction?

    private var locale: OverlearnLocale { translator.locale }
    private var title: String { item.title(locale) }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(title)
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .lineLimit(4)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(details, id: \.self) { line in
                        AdminText(
                            text: line, scheme: scheme, color: .textSecondary,
                            size: OverLearnTypography.textBodySmall)
                    }
                }
                StatusTag(status: item.status, translator: translator, scheme: scheme)
                Button(action: edit) { Text(translator("admin.action.edit")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityLabel("\(translator("admin.action.edit")), \(title)")
                    .accessibilityIdentifier("modifier-\(item.id)")
                actions
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(item.id)")
        .confirmDestructive(
            item: $toConfirm, translator: translator,
            title: { translator($0.labelKey) }, message: title
        ) { change($0.target) }
    }

    /// L'historique et les statuts, derrière un seul bouton : cinq boutons par
    /// carte rendraient la liste illisible.
    private var actions: some View {
        Menu {
            Button(translator("admin.action.history"), action: history)
            ForEach(transitions, id: \.self) { target in
                let action = TransitionAction(from: item.status, to: target)
                Button(
                    translator(action.labelKey), role: action.isDestructive ? .destructive : nil
                ) {
                    if action.isDestructive { toConfirm = action } else { change(target) }
                }
            }
        } label: {
            HStack(spacing: OverLearnSpace.inlineSm) {
                Text(translator("admin.table.actions"))
                MenuMark(scheme: scheme)
            }
            // Le contour des autres boutons : sans lui, « Actions » se lisait comme
            // du texte.
            .secondaryButtonLook(scheme)
            .contentShape(Rectangle())
        }
        .disabled(isWorking)
        .accessibilityLabel("\(translator("admin.table.actions")), \(title)")
        .accessibilityIdentifier("actions-\(item.id)")
    }

    private var details: [String] {
        var lines: [String] = []
        switch item {
        case .exercise(let exercise):
            lines.append(translator(exercise.type.labelKey))
            lines.append(references.subjectName(exercise.subjectCode, locale))
        case .text(let text):
            lines.append(references.themeName(text.themeSlug, locale))
        case .lesson(let lesson):
            lines.append(references.subjectName(lesson.subjectCode, locale))
            let sections = lesson.content[EditLanguage.fr.rawValue]?.sections.count ?? 0
            lines.append(
                translator("admin.lesson.section.count", ["count": .number(Double(sections))]))
        }
        lines.append(references.levelName(item.levelCode, locale))
        if let updatedAt = item.updatedAt {
            lines.append(
                translator(
                    "admin.updatedAt", ["date": .text(OverlearnFormat.date(updatedAt, locale))]))
        }
        return lines
    }
}
