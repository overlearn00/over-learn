import Foundation
import PostgREST

/// Une valeur JSON à envoyer : les écritures de l'administration portent des
/// textes par langue, des listes et des nombres dans la même ligne.
public enum StaffJSON: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case integer(Int)
    case text(String)
    case list([StaffJSON])
    case object([String: StaffJSON])

    public func encode(to encoder: any Encoder) throws {
        var box = encoder.singleValueContainer()
        switch self {
        case .null: try box.encodeNil()
        case .bool(let value): try box.encode(value)
        case .number(let value): try box.encode(value)
        case .integer(let value): try box.encode(value)
        case .text(let value): try box.encode(value)
        case .list(let value): try box.encode(value)
        case .object(let value): try box.encode(value)
        }
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.singleValueContainer()
        if box.decodeNil() {
            self = .null
        } else if let value = try? box.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? box.decode(Int.self) {
            self = .integer(value)
        } else if let value = try? box.decode(Double.self) {
            self = .number(value)
        } else if let value = try? box.decode(String.self) {
            self = .text(value)
        } else if let value = try? box.decode([StaffJSON].self) {
            self = .list(value)
        } else {
            self = .object(try box.decode([String: StaffJSON].self))
        }
    }

    /// Une valeur d'un objet, lue selon son type. `nil` : absente, ou d'un autre
    /// type.
    subscript(_ key: String) -> StaffJSON? {
        guard case .object(let values) = self else { return nil }
        return values[key]
    }

    var asText: String? {
        guard case .text(let value) = self else { return nil }
        return value
    }

    var asInteger: Int? {
        guard case .integer(let value) = self else { return nil }
        return value
    }

    var asFlag: Bool? {
        guard case .bool(let value) = self else { return nil }
        return value
    }

    var asList: [StaffJSON]? {
        guard case .list(let values) = self else { return nil }
        return values
    }

    /// En mots simples, et vide quand il n'y a rien à dire.
    var inWords: String {
        switch self {
        case .null: return ""
        case .bool(let value): return String(value)
        case .number(let value): return String(value)
        case .integer(let value): return String(value)
        case .text(let value): return value
        case .list(let values): return values.map(\.inWords).joined(separator: ", ")
        case .object:
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        }
    }
}

/**
 UNE LISTE DE L'ADMINISTRATION : table, colonnes, filtres, ordre, plafond.

 Le site ne pagine pas : il plafonne, et invite à affiner les filtres quand le
 plafond est atteint. Les plafonds sont les siens.
 */
public struct AdminListQuery: Sendable, Equatable {
    /**
     Un texte cherché dans plusieurs colonnes.

     PostgREST sépare ses conditions par des virgules et les groupe par des
     parenthèses : tapé tel quel, « Bonjour, (toi) » casserait la requête. Le motif
     part donc entre guillemets.
     */
    public struct Search: Sendable, Equatable {
        public let columns: [String]
        public let text: String

        public init(columns: [String], text: String) {
            self.columns = columns
            self.text = text
        }

        /// Ce que PostgREST reçoit dans `or=(…)`.
        var condition: String {
            let quoted =
                text
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            return columns.map { "\($0).ilike.\"%\(quoted)%\"" }.joined(separator: ",")
        }
    }

    /// `listAdminExercises` et ses sœurs.
    public static let contentLimit = 200
    /// `listAuditLog`, page du journal.
    public static let journalLimit = 100
    /// `searchUiStrings`.
    public static let stringsLimit = 60

    public let table: String
    public let columns: String
    public var filters: [String: String]
    public var order: String
    /// La seconde colonne de tri, croissante : sans elle, deux lignes de même rang
    /// changeraient de place d'une lecture à l'autre.
    public var then: String?
    public var ascending: Bool
    public var limit: Int
    public var search: Search?
    /// La première ligne voulue, pour lire une table par tranches (`everyRow`).
    public var offset = 0

    public init(
        table: String, columns: String, filters: [String: String] = [:],
        order: String = "updated_at", then: String? = nil, ascending: Bool = false,
        limit: Int = contentLimit, search: Search? = nil
    ) {
        self.table = table
        self.columns = columns
        self.filters = filters
        self.order = order
        self.then = then
        self.ascending = ascending
        self.limit = limit
        self.search = search
    }

    /// Le plafond est atteint : il y en a peut-être d'autres.
    public func isTruncated(shown: Int) -> Bool { shown >= limit }
}

/// Les trois filtres des listes de contenu, « Tous » valant `nil`.
public struct ContentFilters: Sendable, Equatable {
    public var status: ContentStatus?
    public var subjectCode: String?
    public var levelCode: String?

    public init(
        status: ContentStatus? = nil, subjectCode: String? = nil, levelCode: String? = nil
    ) {
        self.status = status
        self.subjectCode = subjectCode
        self.levelCode = levelCode
    }

    public var columns: [String: String] {
        var result: [String: String] = [:]
        result["status"] = status?.rawValue
        result["subject_code"] = subjectCode
        result["level_code"] = levelCode
        return result
    }
}

/**
 LA PASSERELLE DE L'ADMINISTRATION : SEPT GESTES, ET RIEN DE PLUS.

 Elle rend les octets de PostgREST, et les lectures typées sont des extensions
 (en bas de ce fichier pour le lot A1). Un lot suivant ajoute donc ses lectures
 dans SON fichier, sans toucher à ce protocole ni à ses doublures.

 Aucun rôle n'est vérifié ici. Chaque appel part avec le jeton du membre de
 l'équipe : la RLS et les fonctions de la base regardent son rôle et son second
 facteur, et un refus revient avec son code `OLxxx`.
 */
public protocol StaffGateway: Sendable {
    func rows(_ query: AdminListQuery) async throws -> Data
    func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data
    /// Le nombre de lignes, compté par Postgres. Lève si la réponse ne le porte
    /// pas : zéro serait une réponse crédible, donc un mensonge.
    func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int
    /// Modifie UNE ligne, ou lève : zéro ligne modifiée est un refus (`StaffWrite`).
    func update(
        table: String, values: [String: StaffJSON], column: String, equals id: String
    ) async throws
    /// Crée une ligne et rend son identifiant, lu dans `column` : l'écran continue
    /// dessus.
    func insert(
        table: String, values: [String: StaffJSON], column: String
    ) async throws -> String
    /// Crée la ligne, ou remplace celle qui porte déjà ces `keys`. Lève quand rien
    /// n'est écrit, comme `update`.
    func upsert(
        table: String, values: [String: StaffJSON], keys: [String], column: String
    ) async throws
    /// Supprime UNE ligne, ou lève. Seulement là où le site supprime sans fonction :
    /// un contenu passe par `delete`, qui demande d'abord à la base.
    func remove(table: String, column: String, equals id: String) async throws
}

/**
 LA PREUVE QU'UNE ÉCRITURE A EU LIEU.

 Quand la RLS cache une ligne, PostgREST la modifie zéro fois et ne rend AUCUNE
 erreur : l'écran annonçait « Modifications enregistrées. » sans que rien n'ait
 changé. Chaque écriture redemande donc l'identifiant de la ligne, et rien
 d'autre : une ligne d'exercice entière serait refusée, la bonne réponse n'étant
 lisible par aucun client.
 */
enum StaffWrite {
    /// L'identifiant de la ligne écrite, ou un refus quand aucune ne l'a été.
    static func identifier(in rows: Data, column: String) throws -> String {
        guard
            let id = try JSONDecoder().decode([[String: String]].self, from: rows).first?[column]
        else { throw OverlearnRequestFailure(errorKey: "error.forbidden") }
        return id
    }
}

public final class SupabaseStaffGateway: StaffGateway {
    private let client: PostgrestClient
    private let tokens: any AuthGateway

    public init(config: OverlearnConfig, tokens: any AuthGateway) {
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: ["apikey": config.publishableKey],
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            // Voir SupabaseParentGateway : une panne se dit tout de suite.
            retryEnabled: false
        )
        self.tokens = tokens
    }

    private func perform<T>(
        _ name: String, _ work: (PostgrestClient) async throws -> T
    ) async throws -> T {
        guard let token = await tokens.accessToken() else {
            #if DEBUG
                OverlearnLog.refusal(call: name, reason: "aucun jeton d'accès (session absente)")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        do {
            return try await work(client.setAuth(token))
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error, appel: name)
        }
    }

    public func rows(_ query: AdminListQuery) async throws -> Data {
        try await perform("liste \(query.table)") { client in
            var request = client.from(query.table).select(query.columns)
            for (column, value) in query.filters.sorted(by: { $0.key < $1.key }) {
                request = request.eq(column, value: value)
            }
            if let search = query.search { request = request.or(search.condition) }
            var sorted = request.order(query.order, ascending: query.ascending)
            if let then = query.then { sorted = sorted.order(then) }
            let response: PostgrestResponse<Void> =
                try await sorted
                .range(from: query.offset, to: query.offset + query.limit - 1)
                .execute()
            return response.data
        }
    }

    public func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
        try await perform(function) { client in
            let response: PostgrestResponse<Void> =
                parameters.isEmpty
                ? try await client.rpc(function).execute()
                : try await client.rpc(function, params: parameters).execute()
            return response.data
        }
    }

    public func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int {
        try await perform("compte \(entity.table)") { client in
            // Une colonne nommée, jamais `*` : certaines colonnes (la bonne
            // réponse d'un exercice) ne sont lisibles par aucun client.
            let response: PostgrestResponse<Void> =
                try await client
                .from(entity.table)
                .select(entity.identifierColumn, head: true, count: .exact)
                .eq("status", value: status.rawValue)
                .execute()
            guard let count = response.count else {
                throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
            }
            return count
        }
    }

    public func update(
        table: String, values: [String: StaffJSON], column: String, equals id: String
    ) async throws {
        try await perform("écriture \(table)") { client in
            let response: PostgrestResponse<Void> =
                try await client
                .from(table)
                .update(values, returning: .representation)
                .eq(column, value: id)
                .select(column)
                .execute()
            _ = try StaffWrite.identifier(in: response.data, column: column)
        }
    }

    public func insert(
        table: String, values: [String: StaffJSON], column: String
    ) async throws -> String {
        try await perform("création \(table)") { client in
            let response: PostgrestResponse<Void> =
                try await client
                .from(table)
                .insert(values, returning: .representation)
                .select(column)
                .execute()
            return try StaffWrite.identifier(in: response.data, column: column)
        }
    }

    public func upsert(
        table: String, values: [String: StaffJSON], keys: [String], column: String
    ) async throws {
        try await perform("écriture \(table)") { client in
            let response: PostgrestResponse<Void> =
                try await client
                .from(table)
                .upsert(values, onConflict: keys.joined(separator: ","))
                .select(column)
                .execute()
            _ = try StaffWrite.identifier(in: response.data, column: column)
        }
    }

    public func remove(table: String, column: String, equals id: String) async throws {
        try await perform("suppression \(table)") { client in
            let response: PostgrestResponse<Void> =
                try await client
                .from(table)
                .delete(returning: .representation)
                .eq(column, value: id)
                .select(column)
                .execute()
            _ = try StaffWrite.identifier(in: response.data, column: column)
        }
    }
}

// ------------------------------------------------------- les lectures typées

/// Une ligne d'`app_settings`, dont la valeur est un booléen, une liste, ou autre
/// chose que cette lecture ignore.
private struct WorkflowRow: Decodable {
    let key: String
    let flag: Bool?
    let roles: [String]?
    enum CodingKeys: String, CodingKey { case key, value }
    init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        key = try box.decode(String.self, forKey: .key)
        flag = try? box.decode(Bool.self, forKey: .value)
        roles = try? box.decode([String].self, forKey: .value)
    }
}

extension StaffGateway {
    /// Décode une réponse. Illisible, elle est notre faute : clé générique.
    public func decode<T: Decodable>(_ data: Data, as type: T.Type = T.self) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func list<Row: Decodable>(_ query: AdminListQuery) async throws -> [Row] {
        try decode(try await rows(query))
    }

    /**
     TOUTES les lignes, tranche par tranche.

     PostgREST coupe une réponse à mille lignes SANS erreur : au-delà, une seule
     lecture perdrait la fin en silence. On avance de ce qui est vraiment arrivé et
     on s'arrête sur une tranche vide, pas sur une tranche courte : le serveur peut
     couper plus tôt que demandé.
     */
    public func everyRow<Row: Decodable>(_ query: AdminListQuery) async throws -> [Row] {
        var query = query
        var all: [Row] = []
        while true {
            query.offset = all.count
            let slice: [Row] = try await list(query)
            if slice.isEmpty { return all }
            all += slice
        }
    }

    public func value<T: Decodable>(
        _ function: String, _ parameters: [String: StaffJSON] = [:]
    ) async throws -> T {
        try decode(try await call(function, parameters))
    }

    // --------------------------------------------------- tableau de bord (A1)

    public func coverage() async throws -> Coverage {
        Coverage(try await coverageRows(includingClosed: false))
    }

    func coverageRows(includingClosed: Bool) async throws -> [CoverageRow] {
        try await value("content_coverage", ["p_include_closed": .bool(includingClosed)])
    }

    public func journal(limit: Int) async throws -> [AuditEntry] {
        try await list(AuditEntry.query(limit: limit))
    }

    /// L'adresse de chaque membre. Pas répondue, le journal montre des identifiants.
    func staffNames() async -> [String: String] {
        ((try? await staff()) ?? []).reduce(into: [:]) { $0[$1.userId] = $1.email }
    }

    public func staff() async throws -> [StaffMember] {
        try await value("staff_list")
    }

    // ------------------------------------- publier, retirer, supprimer (A2-A5)

    public func workflowSettings() async throws -> WorkflowSettings {
        // Trois lignes sur une table publique d'une trentaine de réglages : les
        // lire toutes évite un cinquième geste (`in`) pour ce seul appel.
        let rows: [WorkflowRow] = try await list(
            AdminListQuery(
                table: "app_settings", columns: "key,value", order: "key", ascending: true))
        let byKey = Dictionary(rows.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        let fallback = WorkflowSettings()
        return WorkflowSettings(
            reviewRequired: byKey["content_review_required"]?.flag == true,
            publishRoles: byKey["content_publish_roles"]?.roles ?? fallback.publishRoles,
            archiveRoles: byKey["content_archive_roles"]?.roles ?? fallback.archiveRoles)
    }

    /// Le motif qui empêche de publier, ou `nil`. La même fonction que celle de
    /// la garde de statut : l'écran ne peut pas promettre ce qu'elle refusera.
    public func publishBlocker(_ entity: ContentEntity, id: String) async throws -> String? {
        try await value(
            "content_publish_check", ["p_entity": .text(entity.rawValue), "p_id": .text(id)])
    }

    /// Le motif qui empêche de supprimer, ou `nil`.
    public func deleteBlocker(_ entity: ContentEntity, id: String) async throws -> String? {
        try await value(
            "content_delete_check", ["p_entity": .text(entity.rawValue), "p_id": .text(id)])
    }

    public func setStatus(_ status: ContentStatus, of entity: ContentEntity, id: String)
        async throws
    {
        try await update(
            table: entity.table, values: ["status": .text(status.rawValue)],
            column: entity.identifierColumn, equals: id)
    }

    public func delete(_ entity: ContentEntity, id: String) async throws {
        _ = try await call(
            "delete_content", ["p_entity": .text(entity.rawValue), "p_id": .text(id)])
    }
}
