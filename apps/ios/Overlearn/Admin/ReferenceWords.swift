import OverlearnKit

/// Ce qui change d'une liste de référence à l'autre.
struct ReferenceWords {
    let titleKey: String
    let introKey: String
    /// Le bouton de création, et le titre de la fiche vide. Sans création, le
    /// titre de la liste.
    let newKey: String
    /// `nil` : une liste qui n'est jamais vide.
    let emptyKey: String?

    init(_ list: ReferenceList) {
        switch list {
        case .subjects:
            titleKey = "admin.subjects.title"
            introKey = "admin.subjects.intro"
            newKey = "admin.subjects.title"
            emptyKey = nil
        case .levels:
            titleKey = "admin.levels.title"
            introKey = "admin.levels.intro"
            newKey = "admin.levels.title"
            emptyKey = nil
        case .themes:
            titleKey = "admin.themes.title"
            introKey = "admin.themes.intro"
            newKey = "admin.themes.new"
            emptyKey = "admin.themes.empty"
        case .badges:
            titleKey = "admin.badges.title"
            introKey = "admin.badges.intro"
            newKey = "admin.badges.new"
            emptyKey = nil
        case .avatar:
            titleKey = "admin.avatar.title"
            introKey = "admin.avatar.intro"
            newKey = "admin.avatar.title"
            emptyKey = "admin.avatar.empty"
        case .faq:
            titleKey = "admin.faq.title"
            introKey = "admin.faq.intro"
            newKey = "admin.faq.new"
            emptyKey = "admin.faq.empty"
        }
    }
}

/// Les phrases que plusieurs écrans de l'administration écrivent.
extension Translator {
    func coverage(exercises: Int, resources: Int, waiting: Int) -> String {
        func count(_ value: Int) -> MessageVars { ["count": .number(Double(value))] }
        var parts: [String] =
            exercises + resources == 0
            ? [self("admin.home.coverage.none")]
            : [
                self("admin.home.coverage.exercises", count(exercises)),
                self("admin.home.coverage.resources", count(resources)),
            ]
        if waiting > 0 { parts.append(self("admin.home.coverage.waiting", count(waiting))) }
        return parts.joined(separator: ", ")
    }

    /// Un compte que la base n'a pas donné ne s'écrit jamais « 0 ».
    func coverage(_ content: LevelContent?) -> String {
        guard let content else { return self("admin.home.kpi.unavailable") }
        return coverage(
            exercises: content.exercises, resources: content.resources, waiting: content.waiting)
    }

    func children(_ count: Int?) -> String {
        guard let count else { return self("admin.home.kpi.unavailable") }
        return self("admin.level.children.count", ["count": .number(Double(count))])
    }

    /// Le nom d'une matière ou d'un badge cité par son code, ou ce code.
    func name(_ code: String, in cited: [ReferenceItem]) -> String {
        cited.first { $0.id == code }?.title(locale) ?? code
    }

    /// La condition d'un badge en une phrase, ou `nil`.
    func badgeRule(_ rule: StaffJSON?, subjects: [ReferenceItem]) -> String? {
        BadgeRule.sentence(rule) { name($0, in: subjects) }.map { self($0.sentenceKey, $0.vars) }
    }
}
