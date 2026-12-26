import Foundation

/// Les sept natures de réglage que l'écran sait dessiner (`SettingKind`).
public enum SettingKind: String, Sendable {
    case integer = "int"
    case flag = "bool"
    case choice = "enum"
    case text, roles, media, email
}

/**
 UN RÉGLAGE, ET CE QUE LA BASE DIT DE SON CHAMP — port de `SettingRow` et de `toJson`,
 page « Réglages ».

 RIEN N'EST CONNU D'AVANCE ICI : ni une clé, ni une borne. `app_settings.editor` dit quel
 champ dessiner, et la base refuse une valeur hors borne. Un réglage ajouté par migration
 apparaît donc sans nouvelle version de l'application.
 */
public struct ProductSetting: Decodable, Sendable, Equatable, Identifiable {
    public let key: String
    let value: StaffJSON?
    public let description: String?
    /// Brut : une forme nouvelle ne doit pas rendre toute la liste illisible.
    private let editor: StaffJSON?

    public var id: String { key }

    /// La base décrit-elle ce réglage ? Sinon, le site refuse de l'écrire.
    var isDescribed: Bool {
        if case .object = editor { return true }
        return false
    }
    /// `nil` : une nature que cette version ne connaît pas.
    public var kind: SettingKind? { editor?["kind"]?.asText.flatMap(SettingKind.init(rawValue:)) }
    public var isReadOnly: Bool { editor?["readonly"]?.asFlag == true }
    public var minimum: Int? { editor?["min"]?.asInteger }
    public var maximum: Int? { editor?["max"]?.asInteger }
    public var options: [String] { (editor?["options"]?.asList ?? []).compactMap(\.asText) }
    public var group: String { editor?["group"]?.asText ?? "contenu" }

    /// Une image se choisit là où on les voit, sur « Contenu du site ».
    public var isEditable: Bool { kind != nil && kind != .media && !isReadOnly }

    /// La valeur, en mots simples.
    public var shown: String { value?.inWords ?? "" }

    // ----------------------------------------------------------------- les rôles

    private static let admin = StaffRole.admin.rawValue

    /// `admin` n'est pas une case à cocher : il y est toujours.
    public var offeredRoles: [String] { options.filter { $0 != Self.admin } }

    public static func roles(_ typed: String) -> Set<String> {
        Set(typed.split(separator: ",").map(String.init))
    }

    public static func toggling(_ role: String, _ isOn: Bool, in typed: String) -> String {
        var chosen = roles(typed)
        if isOn { chosen.insert(role) } else { chosen.remove(role) }
        return chosen.sorted().joined(separator: ",")
    }

    // ---------------------------------------------------------------- la saisie

    /// Ce que le formulaire porte. Les rôles y sont séparés par des virgules.
    var typed: String {
        switch kind {
        case .flag: return ReferenceField.checked(value?.asFlag == true)
        case .roles:
            return (value?.asList ?? []).compactMap(\.asText).filter { $0 != Self.admin }
                .sorted().joined(separator: ",")
        default: return shown
        }
    }

    /// La saisie dans le type de la base, ou `nil` si elle ne veut rien dire. Une adresse
    /// vide est une valeur, « ne rien afficher » ; un texte vide n'en est pas une.
    func read(_ typed: String) -> StaffJSON? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .flag: return .bool(!typed.isEmpty)
        case .integer:
            // Tronqué, comme sur le site.
            guard trimmed.matches("[+-]?[0-9]+(?:\\.[0-9]*)?") else { return nil }
            return trimmed.split(separator: ".").first.flatMap { Int($0) }.map(StaffJSON.integer)
        case .roles:
            let chosen = Self.roles(typed)
            return .list(
                ([Self.admin] + offeredRoles.filter(chosen.contains)).map(StaffJSON.text))
        case .email: return .text(trimmed)
        case .choice, .text: return trimmed.isEmpty ? nil : .text(trimmed)
        case .media, nil: return nil
        }
    }

    // ----------------------------------------------------------------- la liste

    public struct Group: Sendable, Equatable, Identifiable {
        public let id: String
        public internal(set) var settings: [ProductSetting]
    }

    /// Les groupes dans l'ordre où ils apparaissent.
    static func grouped(_ settings: [ProductSetting]) -> [Group] {
        settings.reduce(into: []) { groups, setting in
            if let place = groups.firstIndex(where: { $0.id == setting.group }) {
                groups[place].settings.append(setting)
            } else {
                groups.append(Group(id: setting.group, settings: [setting]))
            }
        }
    }

    static let query = AdminListQuery(
        table: "app_settings", columns: "key,value,description,editor", order: "key",
        ascending: true)

    static func query(named key: String) -> AdminListQuery {
        var query = query
        query.filters = ["key": key]
        query.limit = 1
        return query
    }
}
