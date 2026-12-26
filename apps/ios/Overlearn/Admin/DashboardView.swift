import OverlearnKit
import SwiftUI

/**
 LE TABLEAU DE BORD — port de `app/admin/page.tsx`.

 Les mêmes nombres, par les mêmes appels. Deux choses changent de FORME sur un
 téléphone : la grille de couverture devient une carte par matière, et le
 journal une liste. Un tableau de douze colonnes ne se lit pas sur 390 points.
 */
struct DashboardView: View {
    let role: StaffRole
    let staff: StaffStore
    let translations: TranslationStore
    let open: (AdminEntry) -> Void
    let create: (ContentEntity) -> Void
    /// Un nombre ouvre sa liste, déjà filtrée sur ce statut.
    let filter: (ContentEntity, ContentStatus) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translator.locale }
    private var data: Dashboard { staff.dashboard }

    var body: some View {
        PageScaffold(
            titleKey: "admin.title", translator: translator, scheme: scheme,
            identifier: "ecran-tableau-de-bord", introKey: "admin.intro"
        ) {
            StatusMessage(
                key: staff.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")

            if staff.hasLoaded {
                tiles
                coverage
                counts
                quickActions
                if role == .admin { activity }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            }
        }
        .refreshable { await staff.loadDashboard(role: role) }
        .task { await staff.loadDashboard(role: role) }
    }

    // ---------------------------------------------------------------- tuiles

    private var tiles: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: OverLearnSpace.inlineMd),
            // En très gros caractères, deux tuiles côte à côte coupent les mots.
            count: typeSize.isAccessibilitySize ? 1 : 2)
        let totals = data.totals
        return LazyVGrid(columns: columns, spacing: OverLearnSpace.stackSm) {
            tile("admin.home.kpi.published", totals[.published], "tuile-publie")
            tile("admin.home.kpi.review", totals[.review], "tuile-relecture")
            tile("admin.home.kpi.draft", totals[.draft], "tuile-brouillons")
            tile("admin.home.kpi.gaps", data.coverage?.gaps, "tuile-cases-vides")
        }
    }

    private func tile(_ key: String, _ value: Int?, _ identifier: String) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                AdminText(
                    text: translator(key), scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textLabel)
                if let value {
                    Text(OverlearnFormat.number(Double(value), locale))
                        .titleStyle(OverLearnTypography.textTitle, scheme)
                } else {
                    AdminText(
                        text: translator("admin.home.kpi.unavailable"), scheme: scheme,
                        color: .textSecondary, size: OverLearnTypography.textBodySmall)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    // ------------------------------------------------------------ couverture

    @ViewBuilder private var coverage: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            SectionTitle(
                key: "admin.home.coverage.title", translator: translator, scheme: scheme)
            AdminText(
                text: translator("admin.home.coverage.intro"), scheme: scheme,
                color: .textSecondary)

            if let coverage = data.coverage {
                if coverage.isEmpty {
                    AdminText(text: translator("admin.home.coverage.none"), scheme: scheme)
                } else {
                    AdminText(
                        text: translator(
                            "admin.home.coverage.gaps",
                            ["count": .number(Double(coverage.gaps))]), scheme: scheme
                    )
                    .accessibilityIdentifier("couverture-resume")
                    ForEach(coverage.subjects) { subject in
                        subjectCard(subject, coverage)
                    }
                }
            } else {
                StatusMessage(
                    key: "admin.home.kpi.unavailable", tone: .info, translator: translator,
                    scheme: scheme, identifier: "couverture-indisponible")
            }
        }
    }

    private func subjectCard(_ subject: Coverage.Heading, _ coverage: Coverage) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(localised(subject.label, locale, fallback: subject.id))
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)
                ForEach(coverage.levels) { level in
                    if let cell = coverage.cell(subject: subject.id, level: level.id) {
                        VStack(alignment: .leading, spacing: 0) {
                            AdminText(
                                text: localised(level.label, locale, fallback: level.id),
                                scheme: scheme)
                            AdminText(
                                text: describe(cell), scheme: scheme,
                                color: cell.isGap ? .feedbackErrorFg : .textSecondary,
                                size: OverLearnTypography.textBodySmall)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("couverture-\(subject.id)")
    }

    private func describe(_ cell: CoverageRow) -> String {
        func count(_ key: String, _ value: Int) -> String {
            translator(key, ["count": .number(Double(value))])
        }
        var parts: [String] =
            cell.isGap
            ? [translator("admin.home.coverage.none")]
            : [
                count("admin.home.coverage.exercises", cell.publishedExercises),
                count("admin.home.coverage.resources", cell.publishedResources),
            ]
        if cell.waiting > 0 {
            parts.append(count("admin.home.coverage.waiting", cell.waiting))
        }
        return parts.joined(separator: ", ")
    }

    // ------------------------------------------------------ nombre par statut

    private var counts: some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            countCard("admin.counts.exercises", .exercise, .exercises)
            countCard("admin.counts.texts", .text, .texts)
            countCard("admin.lessons.title", .lesson, .lessons)
        }
    }

    private func countCard(
        _ titleKey: String, _ entity: ContentEntity, _ entry: AdminEntry
    ) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                SectionTitle(key: titleKey, translator: translator, scheme: scheme)
                ForEach(ContentStatus.allCases, id: \.self) { status in
                    Button { filter(entity, status) } label: {
                        AdminText(
                            text: describe(entity, status), scheme: scheme, color: .textLink
                        )
                        .frame(
                            maxWidth: .infinity, minHeight: OverLearnSize.touchTarget,
                            alignment: .leading
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("compte-\(entity.rawValue)-\(status.rawValue)")
                }
                AdminLink(
                    title: translator(entry.labelKey), entry: entry, translator: translator,
                    scheme: scheme, identifier: "lien-\(entry.rawValue)", open: open)
            }
        }
    }

    private func describe(_ entity: ContentEntity, _ status: ContentStatus) -> String {
        let label = MessageValue.text(translator(status.labelKey))
        guard let count = data.counts[entity]?[status] else {
            return translator("admin.counts.unavailable", ["label": label])
        }
        return translator(
            "admin.counts.value", ["label": label, "count": .number(Double(count))])
    }

    // ------------------------------------------------------- actions rapides

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            SectionTitle(key: "admin.home.quick.title", translator: translator, scheme: scheme)
            quick(translator("admin.exercises.new"), .exercises, isAccent: true) { _ in
                create(.exercise)
            }
            quick(translator("admin.texts.new"), .texts) { _ in create(.text) }
            quick(translator("admin.lessons.new"), .lessons) { _ in create(.lesson) }
            quick(translator("admin.nav.import"), .importContent, open: open)
            quick(translator("admin.nav.site"), .site, open: open)
        }
    }

    private func quick(
        _ title: String, _ entry: AdminEntry, isAccent: Bool = false,
        open: @escaping (AdminEntry) -> Void
    ) -> some View {
        AdminLink(
            title: title, entry: entry, translator: translator, scheme: scheme,
            isAccent: isAccent, identifier: "commencer-\(entry.rawValue)", open: open)
    }

    // ------------------------------------------------------ dernières actions

    private var activity: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            SectionTitle(
                key: "admin.home.activity.title", translator: translator, scheme: scheme)
            if let entries = data.activity {
                if entries.isEmpty {
                    AdminText(text: translator("admin.home.activity.empty"), scheme: scheme)
                } else {
                    AdminText(
                        text: translator(
                            "admin.table.rows", ["count": .number(Double(entries.count))]),
                        scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textMeta)
                    ForEach(entries) { activityCard($0) }
                }
            } else {
                StatusMessage(
                    key: "admin.home.kpi.unavailable", tone: .info, translator: translator,
                    scheme: scheme, identifier: "journal-indisponible")
            }
            AdminLink(
                title: translator("admin.home.activity.more"), entry: .journal,
                translator: translator, scheme: scheme, identifier: "lien-journal", open: open)
        }
    }

    private func activityCard(_ entry: AuditEntry) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                AdminText(text: translator(entry.actionKey), scheme: scheme)
                if let subject = entry.subject {
                    AdminText(
                        text: subject, scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textBodySmall)
                }
                AdminText(
                    text: data.actor(of: entry) ?? translator("admin.journal.system"),
                    scheme: scheme, color: .textSecondary, size: OverLearnTypography.textMeta)
                if let date = entry.occurredAt {
                    AdminText(
                        text: OverlearnFormat.dateTime(date, locale), scheme: scheme,
                        color: .textMuted, size: OverLearnTypography.textMeta)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("action-\(entry.id)")
    }
}
