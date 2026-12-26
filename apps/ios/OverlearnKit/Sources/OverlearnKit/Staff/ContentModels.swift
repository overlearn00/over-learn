import Foundation

/**
 LES CONTENUS VUS PAR L'ÉQUIPE — port des lectures de `apps/web/lib/admin.ts`.

 Contrairement aux modèles de l'enfant, ceux-ci portent TOUTES les langues et
 tous les statuts : on les édite, on ne les affiche pas à un élève. La bonne
 réponse n'y figure pas, parce qu'aucun client ne peut lire cette colonne ; elle
 vient de `staff_exercise_answer`.
 */

extension ExerciseType {
    public var labelKey: String {
        switch self {
        case .reformulation: return "admin.type.reformulation"
        case .comprehension: return "admin.type.comprehension"
        case .positioning: return "admin.type.positioning"
        }
    }
}

/// Un exercice dans UNE langue.
public struct ExerciseBody: Decodable, Sendable, Equatable {
    public var prompt: String
    public var explanation: String
    public var choices: [ExerciseChoice]

    public init(prompt: String = "", explanation: String = "", choices: [ExerciseChoice] = []) {
        self.prompt = prompt
        self.explanation = explanation
        self.choices = choices
    }

    private struct Choice: Decodable {
        let id: String
        let label: String
    }
    private enum CodingKeys: String, CodingKey { case prompt, explanation, choices }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        prompt = try box.decodeIfPresent(String.self, forKey: .prompt) ?? ""
        explanation = try box.decodeIfPresent(String.self, forKey: .explanation) ?? ""
        choices = try (box.decodeIfPresent([Choice].self, forKey: .choices) ?? []).map {
            ExerciseChoice(id: $0.id, label: $0.label)
        }
    }

    var json: StaffJSON {
        .object([
            "prompt": .text(prompt),
            "explanation": .text(explanation),
            "choices": .list(
                choices.map { .object(["id": .text($0.id), "label": .text($0.label)]) }),
        ])
    }
}

/// Une section de leçon : une page pour l'élève.
public struct LessonSection: Decodable, Sendable, Equatable {
    /// Les trois natures du schéma JSON (`lesson.v1.json`).
    public static let kinds = ["notion", "exemple", "astuce"]

    public var heading: String
    public var body: String
    public var kind: String?

    public init(heading: String, body: String, kind: String? = nil) {
        self.heading = heading
        self.body = body
        self.kind = kind
    }

    private enum CodingKeys: String, CodingKey { case heading, body, kind }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        heading = try box.decodeIfPresent(String.self, forKey: .heading) ?? ""
        body = try box.decodeIfPresent(String.self, forKey: .body) ?? ""
        kind = try box.decodeIfPresent(String.self, forKey: .kind)
    }

    var json: StaffJSON {
        var values: [String: StaffJSON] = ["heading": .text(heading), "body": .text(body)]
        if let kind { values["kind"] = .text(kind) }
        return .object(values)
    }
}

/// Une leçon dans UNE langue.
public struct LessonBody: Decodable, Sendable, Equatable {
    public var summary: String
    public var sections: [LessonSection]

    public init(summary: String = "", sections: [LessonSection] = []) {
        self.summary = summary
        self.sections = sections
    }

    private enum CodingKeys: String, CodingKey { case summary, sections }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        summary = try box.decodeIfPresent(String.self, forKey: .summary) ?? ""
        sections = try box.decodeIfPresent([LessonSection].self, forKey: .sections) ?? []
    }

    var json: StaffJSON {
        .object(["summary": .text(summary), "sections": .list(sections.map(\.json))])
    }
}

// ------------------------------------------------------------------ les lignes

public struct AdminExercise: Decodable, Sendable, Equatable, Identifiable {
    /// Les colonnes du site, NOMMÉES : `correct_choice_id` n'est lisible par
    /// aucun client, et `*` ferait refuser toute la lecture.
    static let columns =
        "id,type,subject_code,level_code,text_id,status,content,updated_at,publish_at"

    public let id: String
    public let type: ExerciseType
    public let subjectCode: String
    public let levelCode: String
    public let textId: String?
    public let status: ContentStatus
    public let content: [String: ExerciseBody]
    public let updatedAt: String?
    public let publishAt: String?

    enum CodingKeys: String, CodingKey {
        case id, type, status, content
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case textId = "text_id"
        case updatedAt = "updated_at"
        case publishAt = "publish_at"
    }
}

public struct AdminText: Decodable, Sendable, Equatable, Identifiable {
    static let columns =
        "id,slug,subject_code,level_code,theme_slug,status,title,body,media_id,updated_at,publish_at"

    public let id: String
    public let slug: String
    public let subjectCode: String
    public let levelCode: String
    public let themeSlug: String
    public let status: ContentStatus
    public let title: LocalisedText
    public let body: LocalisedText
    public let mediaId: String?
    public let updatedAt: String?
    public let publishAt: String?

    enum CodingKeys: String, CodingKey {
        case id, slug, status, title, body
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case themeSlug = "theme_slug"
        case mediaId = "media_id"
        case updatedAt = "updated_at"
        case publishAt = "publish_at"
    }
}

public struct AdminLesson: Decodable, Sendable, Equatable, Identifiable {
    static let columns =
        "id,slug,subject_code,level_code,status,title,content,updated_at,publish_at"

    public let id: String
    public let slug: String
    public let subjectCode: String
    public let levelCode: String
    public let status: ContentStatus
    public let title: LocalisedText
    public let content: [String: LessonBody]
    public let updatedAt: String?
    public let publishAt: String?

    enum CodingKeys: String, CodingKey {
        case id, slug, status, title, content
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case updatedAt = "updated_at"
        case publishAt = "publish_at"
    }
}

/// Un des trois contenus de ce lot. Un seul type pour l'écran d'édition : ce qui
/// les distingue est leur formulaire, pas leur circuit de publication.
public enum ContentItem: Sendable, Equatable {
    case exercise(AdminExercise)
    case text(AdminText)
    case lesson(AdminLesson)

    public var id: String {
        switch self {
        case .exercise(let item): return item.id
        case .text(let item): return item.id
        case .lesson(let item): return item.id
        }
    }

    public var status: ContentStatus {
        switch self {
        case .exercise(let item): return item.status
        case .text(let item): return item.status
        case .lesson(let item): return item.status
        }
    }

    public var subjectCode: String {
        switch self {
        case .exercise(let item): return item.subjectCode
        case .text(let item): return item.subjectCode
        case .lesson(let item): return item.subjectCode
        }
    }

    public var levelCode: String {
        switch self {
        case .exercise(let item): return item.levelCode
        case .text(let item): return item.levelCode
        case .lesson(let item): return item.levelCode
        }
    }

    public var updatedAt: Date? {
        let text: String?
        switch self {
        case .exercise(let item): text = item.updatedAt
        case .text(let item): text = item.updatedAt
        case .lesson(let item): text = item.updatedAt
        }
        return text.flatMap(OverlearnTimestamp.date(from:))
    }

    /// Le nom dans une liste. Un exercice n'a pas de titre : sa consigne
    /// FRANÇAISE en tient lieu, à défaut son identifiant.
    public func title(_ locale: OverlearnLocale) -> String {
        switch self {
        case .exercise(let item):
            let prompt = item.content[EditLanguage.fr.rawValue]?.prompt ?? ""
            return prompt.isEmpty ? item.id : prompt
        case .text(let item): return localised(item.title, locale, fallback: item.slug)
        case .lesson(let item): return localised(item.title, locale, fallback: item.slug)
        }
    }

    /// Cette langue n'est pas écrite : les enfants verront le français.
    public func isMissing(_ language: EditLanguage) -> Bool {
        switch self {
        case .exercise(let item): return item.content[language.rawValue] == nil
        case .text(let item):
            return item.title[language.rawValue] == nil && item.body[language.rawValue] == nil
        case .lesson(let item): return item.content[language.rawValue] == nil
        }
    }
}

// -------------------------------------------------------------- les référentiels

public struct AdminTheme: Decodable, Sendable, Equatable, Identifiable {
    public let slug: String
    public let label: LocalisedText?
    public var id: String { slug }

    public func name(_ locale: OverlearnLocale) -> String {
        localised(label, locale, fallback: slug)
    }
}

/// Une image de la bibliothèque, brouillons compris.
public struct AdminMedia: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let path: String
    public let alt: LocalisedText?
    /// `nil` quand la lecture ne l'a pas demandé.
    public let status: ContentStatus?

    public func name(_ locale: OverlearnLocale) -> String {
        localised(alt, locale, fallback: path)
    }
}

/// Ce que les listes déroulantes d'un formulaire proposent.
public struct ContentReferences: Sendable, Equatable {
    public var subjects: [Subject] = []
    public var levels: [SchoolLevel] = []
    public var themes: [AdminTheme] = []
    public var texts: [AdminText] = []
    public var media: [AdminMedia] = []

    public init() {}

    public func subjectName(_ code: String, _ locale: OverlearnLocale) -> String {
        subjects.first { $0.code == code }?.name(locale) ?? code
    }

    public func levelName(_ code: String, _ locale: OverlearnLocale) -> String {
        levels.first { $0.code == code }?.name(locale) ?? code
    }

    public func themeName(_ slug: String, _ locale: OverlearnLocale) -> String {
        themes.first { $0.slug == slug }?.name(locale) ?? slug
    }
}

// ----------------------------------------------------------------- l'historique

/// Une version enregistrée AVANT une modification.
public struct ContentRevision: Decodable, Sendable, Equatable, Identifiable {
    public static let limit = 100
    /// Un repère pour reconnaître une version, pas une lecture.
    static let previewLength = 160

    public let id: String
    public let revision: Int
    public let changedAt: Date?
    public let changedBy: String?
    let snapshot: Snapshot?

    enum CodingKeys: String, CodingKey {
        case id, revision, snapshot
        case changedAt = "changed_at"
        case changedBy = "changed_by"
    }

    struct Snapshot: Decodable, Sendable, Equatable {
        struct Body: Decodable, Sendable, Equatable {
            let prompt: String?
            let summary: String?
        }
        let slug: String?
        let title: LocalisedText?
        let body: LocalisedText?
        let content: [String: Body]?
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(String.self, forKey: .id)
        revision = try box.decode(Int.self, forKey: .revision)
        changedAt = try box.decodeIfPresent(String.self, forKey: .changedAt)
            .flatMap(OverlearnTimestamp.date(from:))
        changedBy = try box.decodeIfPresent(String.self, forKey: .changedBy)
        // Une photo d'un ancien format ne doit pas faire disparaître
        // l'historique entier : elle perd son repère, et reste restaurable.
        snapshot = try? box.decodeIfPresent(Snapshot.self, forKey: .snapshot)
    }

    /// CE QU'ON VERRA SI ON RESTAURE : le titre, puis le début du texte.
    public func preview(_ locale: OverlearnLocale) -> String {
        guard let snapshot else { return "" }
        let title = localised(snapshot.title, locale, fallback: snapshot.slug ?? "")
        let french = snapshot.content?[EditLanguage.fr.rawValue]
        let body = french?.prompt ?? french?.summary ?? localised(snapshot.body, locale)
        let line = [title, body].filter { !$0.isEmpty }.joined(separator: " — ")
        return line.count > Self.previewLength
            ? line.prefix(Self.previewLength - 1) + "…" : line
    }
}
