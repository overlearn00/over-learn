import Foundation

/**
 LES TEXTES D'INTERFACE ET LE SITE PUBLIC — port de `searchUiStrings` et ses sœurs
 (`lib/pilotage.ts`), de `lib/site-content.ts` et du bandeau d'accueil.
 */
public struct InterfaceText: Decodable, Sendable, Equatable, Identifiable {
    public let key: String
    public let value: String
    /// Où ce texte apparaît, pour qui le corrige.
    public let context: String?
    public var id: String { key }
}

/// Ce qu'un texte valait avant une modification.
public struct InterfaceTextRevision: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let previousValue: String?
    public let changedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case previousValue = "previous_value"
        case changedAt = "changed_at"
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(String.self, forKey: .id)
        previousValue = try box.decodeIfPresent(String.self, forKey: .previousValue)
        changedAt = try box.decodeIfPresent(String.self, forKey: .changedAt)
            .flatMap(OverlearnTimestamp.date(from:))
    }
}

/// Une clé qui existe en français et pas dans la langue demandée.
struct MissingText: Decodable { let key: String }

public enum InterfaceTexts {
    static let table = "ui_strings"
    /// La page du site n'en montre pas plus.
    public static let missingLimit = 40
    private static let revisionLimit = 20
    private static let slice = 500
    private static let columns = "key,value,context"

    /// La recherche porte sur la clé et sur le texte, dans UNE langue.
    public static func search(_ text: String, _ language: EditLanguage) -> AdminListQuery {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return AdminListQuery(
            table: table, columns: columns, filters: ["lang": language.rawValue], order: "key",
            ascending: true, limit: AdminListQuery.stringsLimit,
            search: typed.isEmpty
                ? nil : AdminListQuery.Search(columns: ["key", "value"], text: typed))
    }

    static func one(_ key: String, _ language: EditLanguage) -> AdminListQuery {
        AdminListQuery(
            table: table, columns: columns, filters: ["key": key, "lang": language.rawValue],
            order: "key", limit: 1)
    }

    static func revisions(_ key: String, _ language: EditLanguage) -> AdminListQuery {
        AdminListQuery(
            table: "ui_string_revisions", columns: "id,previous_value,changed_at",
            filters: ["key": key, "lang": language.rawValue], order: "revision",
            limit: revisionLimit)
    }

    /// TOUS les textes d'une langue. À lire par `everyRow` : il y en a plus de mille.
    static func every(_ language: EditLanguage) -> AdminListQuery {
        AdminListQuery(
            table: table, columns: columns, filters: ["lang": language.rawValue], order: "key",
            ascending: true, limit: slice)
    }
}

/// Les pages du site, et les débuts de clés qui s'y écrivent. Copie de
/// `SITE_GROUPS` : la structure du site, pas du texte.
public enum SiteGroup: String, Sendable, CaseIterable, Identifiable {
    case hero, landing, schools, pricing, nav, demo, auth

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .hero: return "admin.site.group.hero"
        case .landing: return "admin.site.group.landing"
        case .schools: return "admin.site.group.schools"
        case .pricing: return "admin.site.group.pricing"
        case .nav: return "admin.site.group.nav"
        case .demo: return "admin.site.group.demo"
        case .auth: return "admin.site.group.auth"
        }
    }

    private var prefixes: [String] {
        switch self {
        case .hero:
            return ["welcome.tagline", "welcome.intro", "welcome.cta.", "site.hero.", "site.cta."]
        case .landing:
            return ["welcome.promise.", "site.how.", "site.parents.", "site.sample."]
        case .schools: return ["site.schools.", "schools.page."]
        case .pricing: return ["site.pricing."]
        case .nav: return ["site.nav.", "site.footer.", "nav.", "legal."]
        case .demo: return ["demo."]
        case .auth:
            return ["auth.signIn", "auth.signUp", "auth.reset", "auth.confirm", "signup."]
        }
    }

    public func texts(_ all: [InterfaceText]) -> [InterfaceText] {
        all.filter { text in prefixes.contains { text.key.hasPrefix($0) } }
    }
}

/// Le visuel du bandeau d'accueil : un réglage, vide ou l'identifiant d'une image.
public enum SiteHero {
    static let setting = "site_hero_media_id"

    /// Le réglage ne s'écrit que par un administrateur, et la base le vérifie. Un
    /// éditeur voit le choix en place, sans bouton qui refuserait.
    public static func canChoose(_ role: StaffRole) -> Bool { role == .admin }

    /// Ce qui empêche de choisir cette image, ou `nil`. Vide est un vrai choix.
    static func refusalKey(_ id: String, among images: [AdminMedia]) -> String? {
        if id.isEmpty { return nil }
        guard let image = images.first(where: { $0.id == id }) else { return "error.OL034" }
        return image.status == .published ? nil : "admin.site.error.heroDraft"
    }

    /// Les images publiées, et celle en place même dépubliée depuis : elle reste
    /// nommée.
    public static func choices(_ images: [AdminMedia], current: String) -> [AdminMedia] {
        images.filter { $0.status == .published || $0.id == current }
    }
}
