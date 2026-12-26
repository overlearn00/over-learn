import Foundation
import Observation

/**
 L'ASSISTANCE AUX FAMILLES.

 L'adresse et le résultat ne vivent qu'ici, en mémoire et pour cet écran : ni brouillon, ni
 journal du téléphone. La base, elle, inscrit chaque recherche : aucune ne part sans un
 geste de la personne, ni pendant la frappe, ni en revenant.
 */
@Observable
@MainActor
public final class FamilyLookupStore {
    public private(set) var state = ScreenState()
    /// Une autre adresse : le résultat affiché n'est plus le sien.
    public var address = "" { didSet { if address != oldValue { forget() } } }
    public private(set) var record: FamilyRecord?
    /// Cherchée, et absente. Une lecture qui échoue n'en dit rien.
    public private(set) var isNotFound = false
    private var levels: [ReferenceItem] = []

    private let gateway: any StaffGateway

    public init(gateway: any StaffGateway) {
        self.gateway = gateway
        state.hasLoaded = true
    }

    public var canSearch: Bool { !trimmed.isEmpty && !state.isWorking }
    private var trimmed: String { address.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func forget() {
        record = nil
        isNotFound = false
        state.failure = nil
    }

    /// Les noms des niveaux, et rien d'autre. Sans eux, le code se montre.
    public func load() async {
        levels = (try? await gateway.referenceItems(.levels)) ?? levels
    }

    public func level(_ code: String, _ locale: OverlearnLocale) -> String {
        levels.name(of: code, locale)
    }

    public func search() async {
        guard canSearch else { return }
        let asked = trimmed
        forget()
        state.isWorking = true
        defer { state.isWorking = false }
        do {
            let found: FamilyRecord? = try await gateway.value(
                "find_family", ["p_email": .text(asked)])
            // Une autre adresse a pu être tapée pendant la réponse.
            guard asked == trimmed else { return }
            record = found
            isNotFound = found == nil
        } catch {
            if asked == trimmed { state.fail(error) }
        }
    }
}

extension [ReferenceItem] {
    /// Le nom de cette ligne, à défaut son code.
    func name(of code: String, _ locale: OverlearnLocale) -> String {
        first { $0.id == code }?.title(locale) ?? code
    }
}

/// LES CENT DERNIÈRES ACTIONS, et qui les a faites.
@Observable
@MainActor
public final class JournalStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var entries: [AuditEntry] = []
    private var people: [String: String] = [:]
    public let query = AuditEntry.query(limit: AdminListQuery.journalLimit)

    private let gateway: any StaffGateway

    public init(gateway: any StaffGateway) { self.gateway = gateway }

    public func load() async { await read() }

    func reread() async throws {
        let gateway = self.gateway
        async let people = gateway.staffNames()
        let entries: [AuditEntry] = try await gateway.list(query)
        self.people = await people
        self.entries = entries
    }

    /// L'adresse, à défaut l'identifiant, et `nil` pour le système.
    public func actor(of entry: AuditEntry) -> String? {
        entry.actorId.map { people[$0] ?? $0 }
    }
}

/// L'ÉQUIPE : qui en est, inviter, retirer.
@Observable
@MainActor
public final class TeamStore: StaffScreen {
    public internal(set) var state = ScreenState()
    /// `nil` : pas lue, ou plus sûre. L'invitation attend qu'elle le soit.
    public private(set) var members: [StaffMember]?
    /// L'adresse tapée ne survit pas à l'écran.
    public var form = StaffForm(InvitationForm.blank)
    private var hasLeft = false

    private let userId: String
    private let staff: StaffStore
    private let gateway: any StaffGateway

    public init(userId: String, staff: StaffStore) {
        self.userId = userId
        self.staff = staff
        self.gateway = staff.gateway
    }

    public var hasSite: Bool { staff.site != nil }
    public var canInvite: Bool { members != nil && !state.isWorking }
    public var hasLastAdmin: Bool { members.map(InvitationForm.hasLastAdmin) ?? false }

    public func load() async { await read() }

    func reread() async throws {
        if !hasLeft { members = try await gateway.staff() }
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    /// SANS RÉPONSE, L'INVITATION A PU PARTIR. La liste est relue avant de proposer un
    /// nouvel essai : si elle ne se lit pas, le bouton reste fermé.
    public func invite() async {
        guard let site = staff.site, canInvite else { return }
        await work {
            form.clearMessage()
            let request = try InvitationForm.request(form)
            let reply = await site.post(.invitation, request)
            if case .done(let key) = reply {
                form = StaffForm(InvitationForm.blank)
                state.say(key)
                return
            }
            members = nil
            members = try? await gateway.staff()
            throw OverlearnRequestFailure(errorKey: reply.refusalKey)
        }
    }

    /// Rend vrai quand la personne a retiré son propre rôle : elle quitte l'administration.
    public func revoke(_ member: StaffMember) async -> Bool {
        let isSelf = member.isSame(as: userId)
        let isDone = await work {
            _ = try await gateway.call(
                "revoke_staff_role", ["p_user_id": .text(member.userId)])
            // Sa liste ne lui est plus lisible.
            hasLeft = isSelf
            state.say("admin.team.revoked")
        }
        return isDone && isSelf
    }
}
