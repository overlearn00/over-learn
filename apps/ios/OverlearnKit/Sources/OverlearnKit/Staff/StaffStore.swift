import Foundation
import Observation

/// Tout ce que montre le tableau de bord. Une valeur `nil` n'a pas été
/// répondue : l'écran dit « non disponible », jamais zéro.
public struct Dashboard: Sendable, Equatable {
    public var counts: [ContentEntity: StatusCounts] = [:]
    public var coverage: Coverage?
    /// `nil` : refusé ou en panne. Vide : il ne s'est rien passé.
    public var activity: [AuditEntry]?
    public var people: [String: String] = [:]

    public init() {}

    public var totals: StatusCounts {
        StatusCounts.total(ContentEntity.counted.map { counts[$0] ?? StatusCounts() })
    }

    /// Qui a agi : l'adresse, à défaut l'identifiant, et `nil` pour le système.
    public func actor(of entry: AuditEntry) -> String? {
        entry.actorId.map { people[$0] ?? $0 }
    }
}

/**
 L'ADMINISTRATION D'UN COMPTE D'ÉQUIPE, pour la durée d'une visite.

 Fabriqué quand l'aiguillage mène à l'administration et jeté avec elle : rien de
 ce qu'il tient ne survit à un retour à l'espace parent.
 */
@Observable
@MainActor
public final class StaffStore {
    /// Les huit dernières actions, comme `app/admin/page.tsx`.
    public nonisolated static let recentActions = 8

    public let secondFactor: SecondFactorStore
    /// Pour les modèles des lots A2 à A5, qui y ajoutent leurs lectures.
    public let gateway: any StaffGateway
    /// Les octets d'une illustration, pour l'aperçu d'un texte. L'équipe lit le
    /// même seau que l'enfant, avec son propre jeton.
    public let illustration: @Sendable (String) async throws -> Data

    /// Où vivent les fichiers des images (lot A4).
    let storage: any MediaStorage
    public let thumbnails: Thumbnails
    /// L'import et l'export, gardés le temps de la visite : quitter l'écran n'arrête pas
    /// un import en cours, et son résultat attend le retour.
    public private(set) var bulk: BulkStore

    public private(set) var dashboard = Dashboard()
    public private(set) var isLoading = false
    public private(set) var hasLoaded = false
    /// Le message qui accompagne l'arrivée sur un écran (« second facteur
    /// vérifié »). Il part avec le premier changement d'écran.
    public private(set) var noticeKey: String?

    /// Le site public, ou `nil` quand cette construction ne le connaît pas.
    public let siteURL: URL?
    /// Les gestes qui passent par le site, ou `nil` : leurs boutons disparaissent alors, et
    /// l'écran dit pourquoi.
    let site: (any SiteGateway)?

    public init(
        gateway: any StaffGateway, auth: any AuthGateway, siteURL: URL? = nil,
        site: (any SiteGateway)? = nil, storage: (any MediaStorage)? = nil,
        illustration: @escaping @Sendable (String) async throws -> Data = { _ in
            throw OverlearnRequestFailure(errorKey: "error.notFound")
        }
    ) {
        self.gateway = gateway
        self.illustration = illustration
        self.siteURL = siteURL
        self.site = site
        let storage = storage ?? NoMediaStorage()
        self.storage = storage
        self.thumbnails = Thumbnails(storage: storage)
        self.bulk = BulkStore(gateway: gateway)
        self.secondFactor = SecondFactorStore(gateway: auth)
    }

    /// Ce message dit une réussite incomplète.
    @ObservationIgnored private var noticeIsCaution = false

    public func announce(_ key: String?) { announce(key, isCaution: false) }

    func announce(_ key: String?, isCaution: Bool) {
        noticeKey = key
        noticeIsCaution = isCaution
    }

    /// Le message laissé par l'écran qu'on vient de quitter. Il se dit une fois.
    func handNotice(to state: inout ScreenState) {
        guard let noticeKey else { return }
        state.say(noticeKey, isCaution: noticeIsCaution)
        announce(nil)
    }

    // -------------------------------------------------- les saisies en attente

    private struct DraftKey: Hashable {
        let table: String
        /// `nil` : une ligne qui n'existe pas encore.
        let id: String?
        let language: EditLanguage
    }

    /// CE QUI EST TAPÉ ET PAS ENREGISTRÉ, le temps de la visite. Revenir à la
    /// liste ou changer d'entrée ne perd rien. En mémoire seulement : rien n'est
    /// écrit sur le téléphone. Aucun écran ne s'affiche d'après ces valeurs.
    @ObservationIgnored private var drafts: [DraftKey: StaffForm] = [:]

    /// `language` reste au français pour un formulaire qui n'en a qu'une, ou qui les
    /// montre toutes ensemble.
    func draft(_ table: String, id: String?, _ language: EditLanguage = .fr) -> StaffForm? {
        drafts[DraftKey(table: table, id: id, language: language)]
    }

    /// Garde une saisie, ou l'oublie quand elle n'a plus rien à enregistrer.
    func keep(
        _ form: StaffForm?, _ table: String, id: String?, _ language: EditLanguage = .fr
    ) {
        var form = form
        // Le reproche d'une visite passée n'a plus rien à dire à la suivante.
        form?.clearMessage()
        drafts[DraftKey(table: table, id: id, language: language)] =
            form?.isDirty == true ? form : nil
    }

    func forgetDrafts(_ table: String, id: String?) {
        drafts = drafts.filter { $0.key.table != table || $0.key.id != id }
    }

    /// À la déconnexion : le compte suivant n'a pas à lire ces textes.
    public func forgetDrafts() {
        drafts = [:]
        bulk = BulkStore(gateway: gateway)
    }

    /**
     LES MÊMES LECTURES QUE LE SITE, ENSEMBLE.

     Douze comptes, la couverture et, pour un administrateur seulement, le
     journal et les noms. Chacune échoue seule : une panne du journal ne doit pas
     vider les tuiles. Le rôle évite deux appels que la base refuserait ; il ne
     remplace pas ce refus.
     */
    public func loadDashboard(role: StaffRole) async {
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }
        let gateway = self.gateway
        async let counts = Self.counts(gateway)
        async let coverage = try? await gateway.coverage()
        async let activity = Self.activity(gateway, role)
        async let people = Self.people(gateway, role)

        var next = Dashboard()
        next.counts = await counts
        next.coverage = await coverage
        next.activity = await activity
        next.people = await people
        dashboard = next
    }

    private nonisolated static func activity(
        _ gateway: any StaffGateway, _ role: StaffRole
    ) async -> [AuditEntry]? {
        guard role == .admin else { return nil }
        return try? await gateway.journal(limit: recentActions)
    }

    private nonisolated static func people(
        _ gateway: any StaffGateway, _ role: StaffRole
    ) async -> [String: String] {
        role == .admin ? await gateway.staffNames() : [:]
    }

    private nonisolated static func counts(
        _ gateway: any StaffGateway
    ) async -> [ContentEntity: StatusCounts] {
        await withTaskGroup(of: (ContentEntity, ContentStatus, Int?).self) { group in
            for entity in ContentEntity.counted {
                for status in ContentStatus.allCases {
                    group.addTask {
                        (entity, status, try? await gateway.count(entity, status: status))
                    }
                }
            }
            var result: [ContentEntity: StatusCounts] = [:]
            for await (entity, status, count) in group {
                result[entity, default: StatusCounts()][status] = count
            }
            return result
        }
    }
}
