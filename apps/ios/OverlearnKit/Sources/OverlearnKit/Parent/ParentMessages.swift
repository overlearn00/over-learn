import Foundation

/**
 LES MESSAGES DU PARENT, ET LE RÉSULTAT D'UN POSITIONNEMENT.

 Des formes de lignes, rien de plus : les heures calmes et le plafond sont
 appliqués par `queue_notification`, en base. L'écran les lit pour les dire.
 */
public struct ParentNotification: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: String
    /// L'enfant dont parle le message. Le PRÉNOM n'est pas dans la ligne :
    /// l'écran le prend dans les profils du compte.
    public let childId: String?
    public let createdAt: Date?
    public let isRead: Bool

    private struct Payload: Decodable {
        let child_id: String?
    }

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case payload
        case createdAt = "created_at"
        case readAt = "read_at"
    }

    public init(id: String, kind: String, childId: String?, createdAt: Date?, isRead: Bool) {
        self.id = id
        self.kind = kind
        self.childId = childId
        self.createdAt = createdAt
        self.isRead = isRead
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        kind = try container.decode(String.self, forKey: .kind)
        childId = try container.decodeIfPresent(Payload.self, forKey: .payload)?.child_id
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
            .flatMap(OverlearnTimestamp.date(from:))
        isRead = try container.decodeIfPresent(String.self, forKey: .readAt) != nil
    }

    /**
     La phrase du message, ou `nil` pour un genre qui n'en a pas.

     La base connaît deux autres genres (`weekly-summary`, `inactivity`) que
     rien n'écrit encore et qui n'ont pas de texte : les afficher donnerait une
     carte vide, avec une date et rien au-dessus.
     */
    public var textKey: String? {
        kind == "badge" ? "notifications.badge" : nil
    }
}

/// Les heures calmes et le plafond hebdomadaire, lus dans `app_settings`. Les
/// replis sont ceux de la page web.
public struct NotificationRules: Sendable, Equatable {
    public let quietStart: Int
    public let quietEnd: Int
    public let maxPerWeek: Int

    static let settingKeys = [
        "notifications_quiet_hours_start",
        "notifications_quiet_hours_end",
        "notifications_max_per_week",
    ]

    public init(quietStart: Int = 21, quietEnd: Int = 8, maxPerWeek: Int = 3) {
        self.quietStart = quietStart
        self.quietEnd = quietEnd
        self.maxPerWeek = maxPerWeek
    }

    init(settings: [AppSettingRow]) {
        func value(_ key: String) -> Int? { settings.first { $0.key == key }?.int }
        self.init(
            quietStart: value(Self.settingKeys[0]) ?? 21,
            quietEnd: value(Self.settingKeys[1]) ?? 8,
            maxPerWeek: value(Self.settingKeys[2]) ?? 3)
    }
}

/// Une ligne d'`app_settings`. La valeur est un `jsonb` : un nombre, un
/// booléen, ou autre chose que ces écrans ne lisent pas.
struct AppSettingRow: Decodable, Sendable {
    let key: String
    let int: Int?
    let bool: Bool?

    enum CodingKeys: String, CodingKey {
        case key
        case value
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        int = try? container.decode(Int.self, forKey: .value)
        bool = try? container.decode(Bool.self, forKey: .value)
    }
}

struct NotificationPrefsRow: Decodable, Sendable {
    struct Prefs: Decodable, Sendable {
        let inApp: Bool?

        enum CodingKeys: String, CodingKey { case inApp = "in_app" }
    }

    let prefs: Prefs?

    enum CodingKeys: String, CodingKey { case prefs = "notification_prefs" }
}

struct PlacementRow: Decodable, Sendable {
    private struct Result: Decodable {
        let suggested_level: String?
    }

    let suggestedLevel: String?
    let endedAt: Date?

    enum CodingKeys: String, CodingKey {
        case result
        case endedAt = "ended_at"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        suggestedLevel = try container.decodeIfPresent(Result.self, forKey: .result)?
            .suggested_level
        endedAt = try container.decodeIfPresent(String.self, forKey: .endedAt)
            .flatMap(OverlearnTimestamp.date(from:))
    }

    var placement: FinishedPlacement {
        FinishedPlacement(suggestedLevelCode: suggestedLevel, endedAt: endedAt)
    }
}
