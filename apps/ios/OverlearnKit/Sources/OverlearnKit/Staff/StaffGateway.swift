import Foundation
import PostgREST

/// Une valeur JSON à envoyer : les écritures de l'administration portent des
/// textes par langue, des listes et des nombres dans la même ligne.
public enum StaffJSON: Encodable, Sendable, Equatable {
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
}

/**
 UNE LISTE DE L'ADMINISTRATION : table, colonnes, filtres, ordre, plafond.

 Le site ne pagine pas : il plafonne, et invite à affiner les filtres quand le
 plafond est atteint. Les plafonds sont les siens.
 */
public struct AdminListQuery: Sendable, Equatable {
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
    public var ascending: Bool
    public var limit: Int

    public init(
        table: String, columns: String, filters: [String: String] = [:],
        order: String = "updated_at", ascending: Bool = false, limit: Int = contentLimit
    ) {
        self.table = table
        self.columns = columns
        self.filters = filters
        self.order = order
        self.ascending = ascending
        self.limit = limit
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
 LA PASSERELLE DE L'ADMINISTRATION : CINQ GESTES, ET RIEN DE PLUS.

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
    func update(
        table: String, values: [String: StaffJSON], column: String, equals id: String
    ) async throws
    /// Crée une ligne et rend son identifiant : l'écran continue dessus.
    func insert(table: String, values: [String: StaffJSON]) async throws -> String
}

private struct CreatedRow: Decodable { let id: String }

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
            let response: PostgrestResponse<Void> =
                try await request
                .order(query.order, ascending: query.ascending)
                .limit(query.limit)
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
            let _: PostgrestResponse<Void> =
                try await client
                .from(table)
                .update(values, returning: .minimal)
                .eq(column, value: id)
                .execute()
        }
    }

    public func insert(table: String, values: [String: StaffJSON]) async throws -> String {
        try await perform("création \(table)") { client in
            let response: PostgrestResponse<CreatedRow> =
                try await client
                .from(table)
                .insert(values, returning: .representation)
                .select("id")
                .single()
                .execute()
            return response.value.id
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

    public func value<T: Decodable>(
        _ function: String, _ parameters: [String: StaffJSON] = [:]
    ) async throws -> T {
        try decode(try await call(function, parameters))
    }

    // --------------------------------------------------- tableau de bord (A1)

    public func coverage() async throws -> Coverage {
        Coverage(
            try await value("content_coverage", ["p_include_closed": .bool(false)])
                as [CoverageRow])
    }

    public func journal(limit: Int) async throws -> [AuditEntry] {
        try await list(
            AdminListQuery(
                table: "admin_audit_log",
                columns: "id,actor_id,action,entity_type,entity_id,details,occurred_at",
                order: "occurred_at", limit: limit))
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
