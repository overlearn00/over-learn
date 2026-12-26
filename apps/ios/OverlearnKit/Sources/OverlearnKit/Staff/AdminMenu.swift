import Foundation

/**
 LE MENU DE L'ADMINISTRATION — port de `GROUPS`, `components/admin-shell.tsx`.

 Six groupes, vingt-deux entrées, dans l'ordre du site, avec le même filtre de
 rôle. `AdminMenuTests` compte et compare : une entrée oubliée se voit.
 */
public enum AdminEntry: String, Sendable, CaseIterable, Hashable, Identifiable {
    case home
    case exercises, texts, lessons, media, importContent
    case site, faq
    case subjects, levels, themes, strings, badges, avatar
    case families, journal, simulation
    case settings, plans, legal, team, security

    public var id: String { rawValue }

    /**
     LA SEULE LISTE À TOUCHER QUAND UN LOT LIVRE UN ÉCRAN.

     Une entrée absente d'ici s'affiche avec « Pas encore dans l'application »
     et ne se touche pas. L'y ajouter, avec son écran dans `AdminView`, suffit :
     le menu et les raccourcis du tableau de bord suivent tous les deux.
     */
    public static let available: Set<AdminEntry> = [
        .home, .exercises, .texts, .lessons, .media, .importContent, .site, .faq, .subjects,
        .levels, .themes, .strings, .badges, .avatar, .security,
    ]

    public var isAvailable: Bool { Self.available.contains(self) }

    public var labelKey: String {
        switch self {
        case .home: return "admin.nav.home"
        case .exercises: return "admin.nav.exercises"
        case .texts: return "admin.nav.texts"
        case .lessons: return "admin.nav.lessons"
        case .media: return "admin.nav.media"
        case .importContent: return "admin.nav.import"
        case .site: return "admin.nav.site"
        case .faq: return "admin.nav.faq"
        case .subjects: return "admin.nav.subjects"
        case .levels: return "admin.nav.levels"
        case .themes: return "admin.nav.themes"
        case .strings: return "admin.nav.strings"
        case .badges: return "admin.nav.badges"
        case .avatar: return "admin.nav.avatar"
        case .families: return "admin.nav.families"
        case .journal: return "admin.nav.journal"
        case .simulation: return "admin.nav.simulation"
        case .settings: return "admin.nav.settings"
        case .plans: return "admin.nav.plans"
        case .legal: return "admin.nav.legal"
        case .team: return "admin.nav.team"
        case .security: return "admin.nav.security"
        }
    }

    /// Le dessin du registre web (`components/icon.tsx`), embarqué par
    /// `scripts/ios-icones.mjs`. Même idée, même dessin.
    public var icon: String {
        switch self {
        case .home: return "dashboard"
        case .exercises: return "exercises"
        case .texts: return "texts"
        case .lessons: return "courses"
        case .media: return "media"
        case .importContent: return "import"
        case .site: return "site"
        case .faq: return "help"
        case .subjects: return "subjects"
        case .levels: return "levels"
        case .themes: return "themes"
        case .strings: return "strings"
        case .badges: return "award"
        case .avatar: return "avatar"
        case .families: return "home"
        case .journal: return "journal"
        case .simulation: return "simulation"
        case .settings: return "settings"
        case .plans: return "billing"
        case .legal: return "legal"
        case .team: return "children"
        case .security: return "security"
        }
    }

    public var roles: Set<StaffRole> {
        switch self {
        case .home, .exercises, .texts, .lessons, .media, .importContent, .site, .faq,
            .subjects, .levels, .themes, .strings, .badges, .avatar:
            return [.admin, .editor]
        case .families:
            return [.admin, .support]
        case .journal, .simulation, .settings, .plans, .legal, .team:
            return [.admin]
        case .security:
            return Set(StaffRole.allCases)
        }
    }

    public func isVisible(to role: StaffRole) -> Bool { roles.contains(role) }
}

public struct AdminMenuGroup: Sendable, Equatable, Identifiable {
    public let labelKey: String
    public let entries: [AdminEntry]
    public var id: String { labelKey }

    public static let all: [AdminMenuGroup] = [
        AdminMenuGroup(labelKey: "admin.nav.group.overview", entries: [.home]),
        AdminMenuGroup(
            labelKey: "admin.nav.group.content",
            entries: [.exercises, .texts, .lessons, .media, .importContent]),
        AdminMenuGroup(labelKey: "admin.nav.group.site", entries: [.site, .faq]),
        AdminMenuGroup(
            labelKey: "admin.nav.group.reference",
            entries: [.subjects, .levels, .themes, .strings, .badges, .avatar]),
        AdminMenuGroup(
            labelKey: "admin.nav.group.watch", entries: [.families, .journal, .simulation]),
        AdminMenuGroup(
            labelKey: "admin.nav.group.system",
            entries: [.settings, .plans, .legal, .team, .security]),
    ]

    /// Le menu de ce rôle. Un groupe vide disparaît avec son intitulé.
    public static func visible(to role: StaffRole) -> [AdminMenuGroup] {
        all.compactMap { group in
            let entries = group.entries.filter { $0.isVisible(to: role) }
            return entries.isEmpty
                ? nil : AdminMenuGroup(labelKey: group.labelKey, entries: entries)
        }
    }

    /**
     L'ÉCRAN D'ARRIVÉE : la première entrée visible ET construite.

     Le tableau de bord est réservé à l'administrateur et à l'éditeur. Un compte
     d'assistance ou de tutorat arrive donc, dans ce lot, sur la sécurité. La
     règle le mènera aux familles le jour où cette entrée sera disponible, sans
     toucher à ce code.
     */
    public static func landing(for role: StaffRole) -> AdminEntry {
        visible(to: role).flatMap(\.entries).first(where: \.isAvailable) ?? .security
    }
}
