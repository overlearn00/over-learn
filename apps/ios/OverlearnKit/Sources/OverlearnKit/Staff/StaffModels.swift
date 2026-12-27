import Foundation

/**
 LE VOCABULAIRE DE L'ADMINISTRATION — port de `apps/web/lib/staff.ts`,
 `lib/admin.ts` et `lib/content-coverage.ts` (ADR 0092).

 Rien ici n'accorde un droit. Ces types disent quel bouton MONTRER ; la base
 relit le rôle, le second facteur et la transition à chaque écriture.
 */

/// Les quatre rôles de l'énumération `staff_role`.
public enum StaffRole: String, Sendable, CaseIterable, Codable {
    case admin, editor, tutor, support

    public var labelKey: String {
        switch self {
        case .admin: return "admin.role.admin"
        case .editor: return "admin.role.editor"
        case .tutor: return "admin.role.tutor"
        case .support: return "admin.role.support"
        }
    }
}

/// Les quatre états d'un contenu, dans l'ordre où le site les compte.
public enum ContentStatus: String, Sendable, CaseIterable, Codable {
    case draft, review, published, archived

    public var labelKey: String {
        switch self {
        case .draft: return "admin.status.draft"
        case .review: return "admin.status.review"
        case .published: return "admin.status.published"
        case .archived: return "admin.status.archived"
        }
    }
}

/// Ce que l'équipe publie, au nom que la base emploie (`p_entity`), avec sa
/// table et la colonne qui l'identifie. Port de `writeStatus`.
public enum ContentEntity: String, Sendable, CaseIterable {
    case exercise, text, lesson, theme, badge
    case avatarItem = "avatar_item"
    case media
    case faqItem = "faq_item"
    case plan

    public var table: String {
        switch self {
        case .exercise: return "exercises"
        case .text: return "texts"
        case .lesson: return "lessons"
        case .theme: return "themes"
        case .badge: return "badges"
        case .avatarItem: return "avatar_items"
        case .media: return "media"
        case .faqItem: return "faq_items"
        case .plan: return "plans"
        }
    }

    public var identifierColumn: String {
        switch self {
        case .theme: return "slug"
        case .badge: return "code"
        case .avatarItem: return "key"
        case .exercise, .text, .lesson, .media, .faqItem, .plan: return "id"
        }
    }

    /// Les trois contenus que le tableau de bord additionne.
    public static let counted: [ContentEntity] = [.exercise, .text, .lesson]
}

/**
 LES TROIS RÉGLAGES DU CIRCUIT DE PUBLICATION, lus dans `app_settings`.

 Les valeurs de repli sont celles du site. Elles ne servent qu'à choisir les
 boutons : la garde de statut de la base relit les mêmes réglages et refuse.
 */
public struct WorkflowSettings: Sendable, Equatable {
    public static let keys = [
        "content_review_required", "content_publish_roles", "content_archive_roles",
    ]

    public let reviewRequired: Bool
    public let publishRoles: [String]
    public let archiveRoles: [String]

    public init(
        reviewRequired: Bool = false, publishRoles: [String] = ["admin", "editor"],
        archiveRoles: [String] = ["admin"]
    ) {
        self.reviewRequired = reviewRequired
        self.publishRoles = publishRoles
        self.archiveRoles = archiveRoles
    }

    /// Les statuts vers lesquels un contenu peut aller, pour CE rôle. Port de
    /// `allowedTransitions`, ordre des boutons compris.
    public func transitions(from status: ContentStatus, role: StaffRole) -> [ContentStatus] {
        let canPublish = publishRoles.contains(role.rawValue)
        let canArchive = archiveRoles.contains(role.rawValue)
        switch status {
        case .draft: return canPublish && !reviewRequired ? [.review, .published] : [.review]
        case .review: return canPublish ? [.published, .draft] : [.draft]
        case .published: return canArchive ? [.draft, .archived] : [.draft]
        case .archived: return [.draft]
        }
    }
}

/// Le bouton d'une transition : son texte, et s'il retire quelque chose.
public struct TransitionAction: Sendable, Equatable {
    public let target: ContentStatus
    public let labelKey: String
    public let isDestructive: Bool

    public init(from status: ContentStatus, to target: ContentStatus) {
        self.target = target
        self.isDestructive = target == .archived
        switch target {
        case .review: labelKey = "admin.action.review"
        case .published: labelKey = "admin.action.publish"
        case .archived: labelKey = "admin.action.archive"
        case .draft:
            labelKey = status == .published ? "admin.action.unpublish" : "admin.action.draft"
        }
    }
}

// ------------------------------------------------------------ tableau de bord

/**
 UN COMPTE PAR STATUT, OÙ UN REFUS N'EST PAS UN ZÉRO.

 Un statut absent du dictionnaire n'a pas été répondu. L'écran dit alors « non
 disponible » : annoncer zéro quand la question n'a pas eu de réponse a déjà
 trompé l'équipe une fois (revue de la phase D, `lib/admin.ts`).
 */
public struct StatusCounts: Sendable, Equatable {
    public private(set) var values: [ContentStatus: Int]

    public init(_ values: [ContentStatus: Int] = [:]) { self.values = values }

    public subscript(_ status: ContentStatus) -> Int? {
        get { values[status] }
        set { values[status] = newValue }
    }

    /// La somme de plusieurs tables. Une seule réponse manquante, et le total
    /// de ce statut manque aussi.
    public static func total(_ all: [StatusCounts]) -> StatusCounts {
        var sum = StatusCounts()
        guard !all.isEmpty else { return sum }
        for status in ContentStatus.allCases {
            let counts = all.map { $0[status] }
            if counts.contains(where: { $0 == nil }) { continue }
            sum[status] = counts.compactMap { $0 }.reduce(0, +)
        }
        return sum
    }
}

/// Une ligne de `content_coverage` : une matière à un niveau.
public struct CoverageRow: Decodable, Sendable, Equatable {
    public let subjectCode: String
    public let subjectLabel: LocalisedText?
    public let levelCode: String
    public let levelLabel: LocalisedText?
    public let publishedExercises: Int
    public let publishedResources: Int
    public let draftExercises: Int
    public let draftResources: Int

    enum CodingKeys: String, CodingKey {
        case subjectCode = "subject_code"
        case subjectLabel = "subject_label"
        case levelCode = "level_code"
        case levelLabel = "level_label"
        case publishedExercises = "published_exercises"
        case publishedResources = "published_resources"
        case draftExercises = "draft_exercises"
        case draftResources = "draft_resources"
    }

    public init(
        subjectCode: String, subjectLabel: LocalisedText?, levelCode: String,
        levelLabel: LocalisedText?, publishedExercises: Int = 0, publishedResources: Int = 0,
        draftExercises: Int = 0, draftResources: Int = 0
    ) {
        self.subjectCode = subjectCode
        self.subjectLabel = subjectLabel
        self.levelCode = levelCode
        self.levelLabel = levelLabel
        self.publishedExercises = publishedExercises
        self.publishedResources = publishedResources
        self.draftExercises = draftExercises
        self.draftResources = draftResources
    }

    /// Un trou : rien de publié, ni question ni ressource.
    public var isGap: Bool { publishedExercises + publishedResources == 0 }
    /// Ce qui est écrit et n'est pas en ligne.
    public var waiting: Int { draftExercises + draftResources }
}

/// La grille de couverture : une matière par rangée, un niveau par colonne,
/// dans l'ORDRE où la base les rend.
public struct Coverage: Sendable, Equatable {
    public struct Heading: Sendable, Equatable, Identifiable {
        public let id: String
        public let label: LocalisedText?
    }

    public let subjects: [Heading]
    public let levels: [Heading]
    private let cells: [String: CoverageRow]

    public init(_ rows: [CoverageRow]) {
        var subjects: [Heading] = []
        var levels: [Heading] = []
        var cells: [String: CoverageRow] = [:]
        for row in rows {
            if !subjects.contains(where: { $0.id == row.subjectCode }) {
                subjects.append(Heading(id: row.subjectCode, label: row.subjectLabel))
            }
            if !levels.contains(where: { $0.id == row.levelCode }) {
                levels.append(Heading(id: row.levelCode, label: row.levelLabel))
            }
            cells[Self.key(row.subjectCode, row.levelCode)] = row
        }
        self.subjects = subjects
        self.levels = levels
        self.cells = cells
    }

    public var isEmpty: Bool { cells.isEmpty }
    public var gaps: Int { cells.values.filter(\.isGap).count }

    public func cell(subject: String, level: String) -> CoverageRow? {
        cells[Self.key(subject, level)]
    }

    private static func key(_ subject: String, _ level: String) -> String {
        "\(subject)\u{1F}\(level)"
    }
}

/// Une ligne du journal (`admin_audit_log`).
public struct AuditEntry: Decodable, Sendable, Equatable, Identifiable {
    /// Ce que la ligne dit de plus : une phrase à trous, ou une valeur telle quelle.
    public enum Detail: Sendable, Equatable {
        case change(from: String, to: String)
        case revision(Int)
        case value(String)
    }

    public let id: String
    public let actorId: String?
    public let action: String
    public let subject: String?
    public let detail: Detail?
    public let occurredAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, action, details
        case actorId = "actor_id"
        case entityId = "entity_id"
        case occurredAt = "occurred_at"
    }

    public init(
        id: String, actorId: String?, action: String, subject: String?, detail: Detail? = nil,
        occurredAt: Date?
    ) {
        self.id = id
        self.actorId = actorId
        self.action = action
        self.subject = subject
        self.detail = detail
        self.occurredAt = occurredAt
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(String.self, forKey: .id)
        actorId = try box.decodeIfPresent(String.self, forKey: .actorId)
        action = try box.decode(String.self, forKey: .action)
        // Le `jsonb` change de forme avec l'action : illisible, il ne casse pas la liste.
        let details = try? box.decodeIfPresent(StaffJSON.self, forKey: .details)
        detail = details.flatMap(Self.detail)
        let title = details?["title"]?.asText?.trimmingCharacters(in: .whitespacesAndNewlines)
        let entity = try box.decodeIfPresent(String.self, forKey: .entityId)
        subject = (title?.isEmpty == false ? title : nil) ?? entity
        occurredAt = try box.decodeIfPresent(String.self, forKey: .occurredAt)
            .flatMap(OverlearnTimestamp.date(from:))
    }

    static func query(limit: Int) -> AdminListQuery {
        AdminListQuery(
            table: "admin_audit_log",
            columns: "id,actor_id,action,entity_type,entity_id,details,occurred_at",
            order: "occurred_at", limit: limit)
    }

    /// Port de `detail`, page du journal, dans le même ordre. Le titre n'y est pas : il
    /// est déjà le sujet de la ligne.
    private static func detail(_ details: StaffJSON) -> Detail? {
        if let from = details["from"], let to = details["to"] {
            return .change(from: from.inWords, to: to.inWords)
        }
        if let value = details["role"] ?? details["version"] { return .value(value.inWords) }
        return details["revision"].map { .revision($0.asInteger ?? 0) }
    }

    /// La phrase de l'action. Les valeurs viennent de la base, et sont déclarées
    /// dans `apps/ios/cles-dynamiques.json`.
    public var actionKey: String { "admin.journal.action.\(action)" }
}

/// Un membre de l'équipe (`staff_list()`).
public struct StaffMember: Decodable, Sendable, Equatable, Identifiable {
    public let userId: String
    public let email: String?
    public let role: String
    private let since: String?

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case email, role, since
    }

    public init(userId: String, email: String?, role: String, since: String? = nil) {
        self.userId = userId
        self.email = email
        self.role = role
        self.since = since
    }

    public var id: String { userId }
    public var name: String { email ?? userId }
    public var joinedAt: Date? { since.flatMap(OverlearnTimestamp.date(from:)) }

    /// La même personne. Le téléphone écrit un identifiant en majuscules, la base en
    /// minuscules.
    public func isSame(as userId: String) -> Bool {
        self.userId.caseInsensitiveCompare(userId) == .orderedSame
    }
}
