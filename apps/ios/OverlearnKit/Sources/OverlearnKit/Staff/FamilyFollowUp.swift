import Foundation

// ------------------------------------------------------- assistance aux familles

/// L'ÉTAT D'UN COMPTE FAMILLE (`find_family`) — port de `FamilyRecord`. Ni réponse, ni
/// message, ni avatar : la base ne les rend pas.
public struct FamilyRecord: Decodable, Sendable, Equatable {
    public struct Child: Decodable, Sendable, Equatable {
        public let firstName: String
        public let levelCode: String
        enum CodingKeys: String, CodingKey {
            case firstName = "first_name"
            case levelCode = "level_code"
        }
    }

    public let displayName: String?
    private let isTest: Bool?
    private let created: String?
    private let consentIsCurrent: Bool?
    private let subscription: String?
    private let everyChild: [Child]?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case isTest = "is_test_account"
        case created = "created_at"
        case consentIsCurrent = "consent_is_current"
        case subscription = "subscription_status"
        case everyChild = "children"
    }

    public var isTestAccount: Bool { isTest == true }
    public var createdAt: Date? { created.flatMap(OverlearnTimestamp.date(from:)) }
    public var children: [Child] { everyChild ?? [] }
    public var consentKey: String {
        consentIsCurrent == true ? "admin.families.consent.ok" : "admin.families.consent.stale"
    }
    public var statusKey: String { "billing.status.\(subscription ?? "none")" }
}

/// Une adresse plausible : le site et la base jugent le reste.
enum EmailAddress {
    static func isPlausible(_ address: String) -> Bool {
        address.count <= 254 && address.matches("[^\\s@]+@[^\\s@]+")
    }
}

// -------------------------------------------------------------------- simulation

public struct SimulationTools: Decodable, Sendable, Equatable {
    public let isOpen: Bool
    private let domains: String?

    enum CodingKeys: String, CodingKey {
        case isOpen = "enabled"
        case domains = "email_domains"
    }

    /// La virgule de la base n'est pas une virgule de phrase.
    public var emailDomains: [String] {
        (domains ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// Une famille de test (`test_families()`). Les deux dates viennent de la base.
public struct TestFamily: Decodable, Sendable, Equatable, Identifiable {
    public struct Child: Decodable, Sendable, Equatable, Identifiable {
        public let id: String
        public let firstName: String
        public let levelCode: String
        enum CodingKeys: String, CodingKey {
            case id = "child_id"
            case firstName = "first_name"
            case levelCode = "level_code"
        }
    }

    public let id: String
    private let displayName: String?
    public let offsetSeconds: Int
    private let simulated: String?
    private let real: String?
    private let everyChild: [Child]?

    enum CodingKeys: String, CodingKey {
        case id = "parent_id"
        case displayName = "display_name"
        case offsetSeconds = "offset_seconds"
        case simulated = "simulated_now"
        case real = "real_now"
        case everyChild = "children"
    }

    public var name: String { displayName ?? id }
    public var simulatedNow: Date? { simulated.flatMap(OverlearnTimestamp.date(from:)) }
    public var realNow: Date? { real.flatMap(OverlearnTimestamp.date(from:)) }
    public var children: [Child] { everyChild ?? [] }
}

/// Ce que voit un enfant de test (`test_child_view`). Lecture seule.
public struct TestChildView: Decodable, Sendable, Equatable {
    public struct Badge: Decodable, Sendable, Equatable, Identifiable {
        public let code: String
        private let awarded: String?
        enum CodingKeys: String, CodingKey {
            case code
            case awarded = "awarded_at"
        }
        public var id: String { code }
        public var awardedAt: Date? { awarded.flatMap(OverlearnTimestamp.date(from:)) }
    }

    public let firstName: String
    private let chosenAvatar: AvatarChoice?
    private let simulated: String?
    public let answered: Int
    public let correct: Int
    public let distinctDays: Int
    private let everyBadge: [Badge]?

    enum CodingKeys: String, CodingKey {
        case firstName = "first_name"
        case chosenAvatar = "avatar"
        case simulated = "simulated_now"
        case answered, correct
        case distinctDays = "distinct_days"
        case everyBadge = "badges"
    }

    public var avatar: AvatarChoice { chosenAvatar ?? AvatarChoice() }
    public var simulatedNow: Date? { simulated.flatMap(OverlearnTimestamp.date(from:)) }
    public var badges: [Badge] { everyBadge ?? [] }
}

/// Ce que `delete_demo_content()` a retiré. « Supprimé » sans chiffre laisserait croire que
/// rien n'a bougé.
public struct RemovedDemo: Decodable, Sendable, Equatable {
    let exercises: Int
    let texts: Int
    let lessons: Int
    let badges: Int

    public var vars: MessageVars {
        [
            "exercises": .number(Double(exercises)), "texts": .number(Double(texts)),
            "lessons": .number(Double(lessons)), "badges": .number(Double(badges)),
        ]
    }
}

/// L'écran parle en jours, la base en secondes. Le décalage est ABSOLU.
public enum TestOffset {
    private static let day = Decimal(86_400)

    private static func days(_ seconds: Int, _ digits: Int) -> Decimal {
        var exact = Decimal(seconds) / day
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, digits, .plain)
        return rounded
    }

    /// Ce que le champ montre : « 7 », « 0.5 ».
    static func typed(_ seconds: Int) -> String { days(seconds, 8).description }

    /// Ce que la phrase dit, deux décimales au plus.
    public static func rounded(_ seconds: Int) -> Double {
        // Par le texte : `doubleValue` rend 0,32999999999999996 pour 0,33.
        Double(days(seconds, 2).description) ?? 0
    }

    /// La saisie en secondes, virgule acceptée. `nil` si elle ne veut rien dire : un champ
    /// vidé n'est pas une demande de revenir à l'heure réelle, qui a son bouton.
    static func seconds(_ typed: String) -> Int? {
        var days = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if let comma = days.firstIndex(of: ",") { days.replaceSubrange(comma...comma, with: ".") }
        guard days.matches("[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)"), let value = Double(days)
        else { return nil }
        return Int32(exactly: (value * 86_400).rounded()).map(Int.init)
    }
}

// ------------------------------------------------------ créer une famille de test

/**
 LA DEMANDE DE FAMILLE DE TEST (`/api/admin/famille-test`).

 LE MOT DE PASSE ET LE CODE PARENTAL NE SONT PAS DANS LE FORMULAIRE : un formulaire se garde
 et se relit, un secret non. Ils traversent `request` et vont dans le corps.
 */
public enum TestFamilyForm {
    public static let name = "display_name"
    public static let email = "email"
    public static let password = "password"
    public static let pin = "pin"
    public static func childName(_ rank: Int) -> String { "child_\(rank)_name" }
    public static func childLevel(_ rank: Int) -> String { "child_\(rank)_level" }

    static let rowsSetting = "max_children_per_account"
    private static let longest = 80

    /// Autant de lignes que l'offre permet d'enfants. Une fratrie de test, pas une classe :
    /// le site n'en prend pas plus de trois.
    static func rows(_ limit: Int?) -> Int { min(max(limit ?? 2, 1), 3) }

    static func blank(_ rows: Int) -> [String: String] {
        var values = [name: "", email: ""]
        for rank in 1...rows {
            values[childName(rank)] = ""
            values[childLevel(rank)] = ""
        }
        return values
    }

    static func request(
        _ form: StaffForm, rows: Int, password: String, pin: String
    ) throws -> [String: StaffJSON] {
        func require(_ condition: Bool, _ key: String, _ field: String) throws {
            if !condition { throw ContentRefusal(key, [field: key]) }
        }
        let family = form.trimmed(name)
        let address = form.trimmed(email)
        let code = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        try require(!family.isEmpty, "common.required", name)
        try require(family.count <= longest, OverlearnErrorKeys.generic, name)
        try require(EmailAddress.isPlausible(address), "auth.error.invalidEmail", email)
        try require(password.count >= 10, "auth.error.weakPassword", Self.password)
        // Au-delà, le service d'authentification ignorerait la fin.
        try require(password.utf8.count <= 72, OverlearnErrorKeys.generic, Self.password)
        try require(
            code.matches("[0-9]{4,6}"), "admin.simulation.create.pin.hint", Self.pin)

        let filled = (1...rows).filter { !form.trimmed(childName($0)).isEmpty }
        try require(!filled.isEmpty, "admin.simulation.noChild", childName(1))
        let children = try filled.map { rank -> StaffJSON in
            let first = form.trimmed(childName(rank))
            try require(first.count <= longest, OverlearnErrorKeys.generic, childName(rank))
            try require(!form[childLevel(rank)].isEmpty, "common.required", childLevel(rank))
            return .object([
                "first_name": .text(first), "level_code": .text(form[childLevel(rank)]),
            ])
        }
        return [
            "display_name": .text(family), "email": .text(address), "password": .text(password),
            // En texte : le code garde ses zéros.
            "pin": .text(code), "children": .list(children),
        ]
    }
}

// ------------------------------------------------------------------------ l'équipe

/// L'invitation d'un membre (`/api/admin/invitation`), et ce que sa liste annonce.
public enum InvitationForm {
    public static let email = "email"
    public static let role = "role"
    /// Dans l'ordre du site.
    public static let roles: [StaffRole] = [.admin, .editor, .support, .tutor]
    /// Aucun rôle choisi d'avance : le premier de la liste ouvre tout.
    static let blank = [email: "", role: ""]

    static func request(_ form: StaffForm) throws -> [String: StaffJSON] {
        let address = form.trimmed(email)
        guard EmailAddress.isPlausible(address) else {
            throw ContentRefusal("auth.error.invalidEmail", [email: "auth.error.invalidEmail"])
        }
        guard let chosen = StaffRole(rawValue: form[role]) else {
            throw ContentRefusal("common.required", [role: "common.required"])
        }
        return ["email": .text(address), "role": .text(chosen.rawValue)]
    }

    /// Il reste un administrateur, ou aucun : l'avertissement se montre.
    static func hasLastAdmin(_ members: [StaffMember]) -> Bool {
        members.filter { $0.role == StaffRole.admin.rawValue }.count <= 1
    }
}
