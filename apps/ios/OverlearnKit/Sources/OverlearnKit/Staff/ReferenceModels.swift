import Foundation

/**
 LES LISTES DE RÉFÉRENCE : matières, niveaux, thèmes, badges, pièces d'avatar et
 questions fréquentes. Port de `lib/pilotage.ts`, `lib/levels.ts` et `lib/faq.ts`.

 Six écrans, une seule forme : une liste courte, et une fiche. Ce qui les distingue
 est écrit ici et dans `ReferenceForm`.
 */
public enum ReferenceList: String, Sendable, CaseIterable, Hashable {
    case subjects, levels, themes, badges, avatar, faq

    public var table: String {
        switch self {
        case .subjects: return "subjects"
        case .levels: return "school_levels"
        case .themes: return ContentEntity.theme.table
        case .badges: return ContentEntity.badge.table
        case .avatar: return ContentEntity.avatarItem.table
        case .faq: return ContentEntity.faqItem.table
        }
    }

    /// Ce qui a un circuit de publication. Une matière et un niveau s'ouvrent et se
    /// ferment, sans statut.
    public var entity: ContentEntity? {
        switch self {
        case .subjects, .levels: return nil
        case .themes: return .theme
        case .badges: return .badge
        case .avatar: return .avatarItem
        case .faq: return .faqItem
        }
    }

    public var identifierColumn: String { entity?.identifierColumn ?? "code" }

    /// Une matière, un niveau ou une pièce d'avatar ne se crée pas d'un écran.
    public var canCreate: Bool {
        switch self {
        case .themes, .badges, .faq: return true
        case .subjects, .levels, .avatar: return false
        }
    }

    /// Une pièce d'avatar ne change que de statut.
    public var canEdit: Bool { self != .avatar }

    /// `content_publish_check` ne connaît pas les questions fréquentes.
    public var explainsPublishing: Bool { self == .themes || self == .badges }

    private var columns: String {
        switch self {
        case .subjects: return "code,label,short_label,sort_order,is_active"
        case .levels: return "code,label,cycle,sort_order,is_active"
        case .themes: return "slug,label,description,sort_order,is_active,status"
        case .badges: return "code,label,description,icon_name,status,sort_order,rule"
        case .avatar: return "key,category,label,shape_key,unlock_badge_code,sort_order,status"
        case .faq: return "id,question,answer,sort_order,status"
        }
    }

    public var query: AdminListQuery {
        AdminListQuery(
            table: table, columns: columns, order: self == .avatar ? "category" : "sort_order",
            then: self == .avatar ? "sort_order" : self == .faq ? "id" : nil, ascending: true)
    }

    func query(id: String) -> AdminListQuery {
        var query = query
        query.filters = [identifierColumn: id]
        query.limit = 1
        return query
    }

    /// La ligne du rang le plus haut.
    var lastQuery: AdminListQuery {
        AdminListQuery(table: table, columns: columns, order: "sort_order", limit: 1)
    }
}

/// UNE LIGNE D'UNE LISTE DE RÉFÉRENCE. Un seul type pour les six : un champ que sa
/// table n'a pas reste vide, et l'écran ne le montre pas.
public struct ReferenceItem: Decodable, Sendable, Equatable, Identifiable {
    /// Le code, l'adresse, la clé ou l'identifiant, selon la table.
    public let id: String
    public let label: LocalisedText?
    public let shortLabel: LocalisedText?
    public let description: LocalisedText?
    public let question: LocalisedText?
    public let answer: LocalisedText?
    public let sortOrder: Int
    public let isActive: Bool
    public let status: ContentStatus?
    public let cycle: String?
    public let category: String?
    public let shapeKey: String?
    public let iconName: String?
    public let unlockBadgeCode: String?
    public let rule: StaffJSON?

    private enum CodingKeys: String, CodingKey {
        case id, slug, key, code, label, description, question, answer, status, cycle, category,
            rule
        case shortLabel = "short_label"
        case sortOrder = "sort_order"
        case isActive = "is_active"
        case shapeKey = "shape_key"
        case iconName = "icon_name"
        case unlockBadgeCode = "unlock_badge_code"
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) throws -> String? {
            try box.decodeIfPresent(String.self, forKey: key)
        }
        func localised(_ key: CodingKeys) throws -> LocalisedText? {
            try box.decodeIfPresent(LocalisedText.self, forKey: key)
        }
        id = try text(.code) ?? text(.slug) ?? text(.key) ?? box.decode(String.self, forKey: .id)
        label = try localised(.label)
        shortLabel = try localised(.shortLabel)
        description = try localised(.description)
        question = try localised(.question)
        answer = try localised(.answer)
        sortOrder = try box.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        isActive = try box.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        status = try text(.status).flatMap(ContentStatus.init(rawValue:))
        cycle = try text(.cycle)
        category = try text(.category)
        shapeKey = try text(.shapeKey)
        iconName = try text(.iconName)
        unlockBadgeCode = try text(.unlockBadgeCode)
        rule = try box.decodeIfPresent(StaffJSON.self, forKey: .rule)
    }

    public func title(_ locale: OverlearnLocale) -> String {
        localised(question ?? label, locale, fallback: id)
    }

    /// Les langues dans lesquelles cette question est écrite.
    public var languages: [EditLanguage] {
        EditLanguage.allCases.filter { !LocalisedEdit.read(question, $0).isEmpty }
    }
}

// -------------------------------------------------------------------- les niveaux

/// Ce qu'un niveau contient, toutes matières confondues.
public struct LevelContent: Sendable, Equatable {
    public var exercises = 0
    public var resources = 0
    public var waiting = 0

    public var published: Int { exercises + resources }
}

/// Une ligne de `children_count_by_level`.
struct LevelChildren: Decodable, Sendable, Equatable {
    let levelCode: String
    let children: Int

    enum CodingKeys: String, CodingKey {
        case levelCode = "level_code"
        case children
    }
}

/**
 LES DEUX COMPTES D'UN NIVEAU. Chacun est `nil` quand la base n'a pas répondu :
 fermer un niveau en lisant « 0 enfant » à tort serait la pire des erreurs.
 */
public struct LevelCounts: Sendable, Equatable {
    private var contents: [String: LevelContent]?
    private var enrolled: [String: Int]?

    init(coverage: [CoverageRow]? = nil, children: [LevelChildren]? = nil) {
        if let coverage {
            var sums: [String: LevelContent] = [:]
            for row in coverage {
                var sum = sums[row.levelCode] ?? LevelContent()
                sum.exercises += row.publishedExercises
                sum.resources += row.publishedResources
                sum.waiting += row.waiting
                sums[row.levelCode] = sum
            }
            contents = sums
        }
        if let children {
            enrolled = Dictionary(
                children.map { ($0.levelCode, $0.children) }, uniquingKeysWith: +)
        }
    }

    public func content(_ level: String) -> LevelContent? {
        contents.map { $0[level] ?? LevelContent() }
    }

    public func children(_ level: String) -> Int? { enrolled.map { $0[level] ?? 0 } }

    /// Fermé alors qu'il a du contenu en ligne : le dire, sans l'empêcher.
    public func isPublishedForNobody(_ level: ReferenceItem) -> Bool {
        !level.isActive && (content(level.id)?.published ?? 0) > 0
    }
}

// ------------------------------------------------------- la condition d'un badge

/// Les trois conditions que la base sait évaluer (`badge_rule_is_met`), et rien
/// d'autre : un badge d'un genre inconnu existerait sans que personne le gagne.
public enum BadgeRuleKind: String, Sendable, CaseIterable {
    case correctAnswers = "correct_answers"
    case streakDays = "streak_days"
    case subjectMastery = "subject_mastery"

    public var labelKey: String {
        switch self {
        case .correctAnswers: return "admin.badge.rule.correct_answers"
        case .streakDays: return "admin.badge.rule.streak_days"
        case .subjectMastery: return "admin.badge.rule.subject_mastery"
        }
    }
}

/**
 LA CONDITION D'UN BADGE — port de `buildBadgeRule` et `describeBadgeRule`.

 Le schéma `badge-rule` de la base refuse tout champ de trop et toute valeur hors
 bornes : ses bornes ne sont pas recopiées ici.
 */
public enum BadgeRule {
    /// Une phrase à écrire : sa clé, et ses valeurs.
    public struct Sentence: Sendable, Equatable {
        public let sentenceKey: String
        public let vars: MessageVars
    }

    public static func kind(_ rule: StaffJSON?) -> BadgeRuleKind? {
        rule?["type"]?.asText.flatMap(BadgeRuleKind.init(rawValue:))
    }

    private static func isWithoutHints(_ rule: StaffJSON?) -> Bool {
        rule?["without_hints"] == .bool(true)
    }

    /// La matière d'un compte de bonnes réponses, que la phrase ne dit pas.
    public static func unspokenSubject(_ rule: StaffJSON?) -> String? {
        kind(rule) == .correctAnswers ? rule?["subject_code"]?.asText : nil
    }

    /// `nil` : pas de condition, ou d'un genre que l'application ne connaît pas.
    public static func sentence(
        _ rule: StaffJSON?, subjectName: (String) -> String
    ) -> Sentence? {
        func number(_ field: String) -> MessageValue {
            .number(Double(rule?[field]?.asInteger ?? 0))
        }
        switch kind(rule) {
        case .streakDays:
            return Sentence(
                sentenceKey: "badge.rule.streak", vars: ["count": number("count")])
        case .subjectMastery:
            let subject = subjectName(rule?["subject_code"]?.asText ?? "")
            return Sentence(
                sentenceKey: "badge.rule.mastery",
                vars: [
                    "pct": number("threshold_pct"), "subject": .text(subject),
                    "min": number("min_answers"),
                ])
        case .correctAnswers:
            return Sentence(
                sentenceKey: isWithoutHints(rule)
                    ? "badge.rule.correctNoHints" : "badge.rule.correct",
                vars: ["count": number("count")])
        case nil:
            return nil
        }
    }

    /**
     Les champs du formulaire, avec les valeurs que le site propose à un nouveau
     badge. Un badge déjà là, sans condition ou d'un genre inconnu, n'en présélectionne
     aucune : enregistrer un nouveau nom lui en donnerait une sans prévenir.
     */
    static func fields(_ rule: StaffJSON?, isNew: Bool) -> [String: String] {
        func number(_ field: String, _ fallback: Int) -> String {
            String(rule?[field]?.asInteger ?? fallback)
        }
        let chosen: BadgeRuleKind? = isNew ? .correctAnswers : kind(rule)
        return [
            ReferenceField.ruleKind: chosen?.rawValue ?? "",
            ReferenceField.ruleCount: number("count", 1),
            ReferenceField.ruleWithoutHints: ReferenceField.checked(isWithoutHints(rule)),
            ReferenceField.ruleSubject: rule?["subject_code"]?.asText ?? "",
            ReferenceField.ruleThreshold: number("threshold_pct", 80),
            ReferenceField.ruleMinAnswers: number("min_answers", 10),
        ]
    }

    /// Seuls les champs du genre choisi partent : la base refuse les autres.
    static func write(_ kind: BadgeRuleKind, _ form: StaffForm) -> StaffJSON {
        let subject = form.trimmed(ReferenceField.ruleSubject)
        var rule: [String: StaffJSON] = ["type": .text(kind.rawValue)]
        switch kind {
        case .streakDays:
            rule["count"] = .integer(form.integer(ReferenceField.ruleCount))
        case .subjectMastery:
            rule["subject_code"] = .text(subject)
            rule["threshold_pct"] = .integer(form.integer(ReferenceField.ruleThreshold))
            rule["min_answers"] = .integer(form.integer(ReferenceField.ruleMinAnswers))
        case .correctAnswers:
            rule["count"] = .integer(form.integer(ReferenceField.ruleCount))
            if form.isChecked(ReferenceField.ruleWithoutHints) {
                rule["without_hints"] = .bool(true)
            }
            if !subject.isEmpty { rule["subject_code"] = .text(subject) }
        }
        return .object(rule)
    }
}
