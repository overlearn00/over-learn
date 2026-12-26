import Foundation

/**
 UNE VERSION DES CONDITIONS OU DE LA CONFIDENTIALITÉ — port de la page « Conditions et
 confidentialité ».

 Un consentement garde la VERSION acceptée, pas le texte. Une version publiée est donc
 figée : ni champ, ni bouton. La base le tient (OL037), l'écran ne fait que l'annoncer.
 */
public struct LegalVersion: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let type: String
    public let version: String
    public let title: LocalisedText?
    let body: LocalisedText?
    private let published: String?

    enum CodingKeys: String, CodingKey {
        case id, version, title, body
        case type = "doc_type"
        case published = "published_at"
    }

    public var isPublished: Bool { published != nil }
    public var publishedAt: Date? { published.flatMap(OverlearnTimestamp.date(from:)) }
    /// Un type inconnu se lit comme sur le site : des conditions générales.
    public var typeKey: String { (LegalDocumentType(rawValue: type) ?? .terms).typeKey }

    public static let types: [LegalDocumentType] = [.terms, .privacy]

    /// Même texte, dans toutes les langues, et toujours à publier.
    func isStill(_ other: LegalVersion) -> Bool {
        title == other.title && body == other.body && published == other.published
    }

    static let table = "legal_documents"

    static let query = AdminListQuery(
        table: table, columns: "id,doc_type,version,title,body,published_at",
        order: "created_at")

    static func query(id: String) -> AdminListQuery {
        var query = query
        query.filters = ["id": id]
        query.limit = 1
        return query
    }

    /// Par type, la plus récente d'abord, comme `listLegalDocuments`.
    static func grouped(_ versions: [LegalVersion]) -> [LegalVersion] {
        let known = types.map(\.rawValue)
        return known.flatMap { type in versions.filter { $0.type == type } }
            + versions.filter { !known.contains($0.type) }
    }
}

extension LegalDocumentType {
    public var typeKey: String {
        self == .privacy ? "admin.legal.type.privacy" : "admin.legal.type.terms"
    }
}

public enum LegalForm {
    public static let type = "doc_type"
    public static let version = "version"
    public static let title = "title"
    public static let body = "body"

    /// `nil` : une création, avec son type et son identifiant.
    static func edit(_ saved: LegalVersion?) -> [String: String] {
        var values = [
            title: LocalisedEdit.read(saved?.title, .fr), body: LocalisedEdit.read(saved?.body, .fr),
        ]
        if saved == nil {
            values[type] = LegalDocumentType.terms.rawValue
            values[version] = ""
        }
        return values
    }

    /// `current` est la ligne RELUE juste avant : ses autres langues restent.
    static func patch(_ form: StaffForm, current: LegalVersion?) throws -> [String: StaffJSON] {
        var patch: [String: StaffJSON] = [:]
        if current == nil {
            patch["version"] = .text(try ContentSlug.read(form, field: version))
            patch["doc_type"] = .text(form[type])
        }
        guard !form.trimmed(title).isEmpty, !form.trimmed(body).isEmpty else {
            throw ContentRefusal.french(form, [title, body])
        }
        patch["title"] = localisedJSON(LocalisedEdit.write(current?.title, .fr, form[title]))
        patch["body"] = localisedJSON(LocalisedEdit.write(current?.body, .fr, form[body]))
        return patch
    }
}
