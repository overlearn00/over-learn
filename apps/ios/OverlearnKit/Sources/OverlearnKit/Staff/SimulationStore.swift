import Foundation
import Observation

/// LES FAMILLES DE TEST ET LE CONTENU DE DÉMONSTRATION. La base refuse tout cela sur le
/// compte d'une vraie famille, et ferme l'ensemble en production.
@Observable
@MainActor
public final class SimulationStore: StaffScreen {
    public internal(set) var state = ScreenState()
    /// `nil` : pas encore lu. Les outils ne se montrent que s'ils sont ouverts.
    public private(set) var tools: SimulationTools?
    public private(set) var families: [TestFamily] = []
    /// La famille dont l'écran montre le message. `nil` : en haut de la page.
    public private(set) var touched: String?
    /// Le décalage tapé pour chaque famille, en jours, par identifiant.
    public var offsets = StaffForm()
    private var levels: [ReferenceItem] = []

    private let staff: StaffStore
    private let gateway: any StaffGateway

    public init(staff: StaffStore) {
        self.staff = staff
        self.gateway = staff.gateway
    }

    public var hasSite: Bool { staff.site != nil }

    public func level(_ code: String, _ locale: OverlearnLocale) -> String {
        levels.name(of: code, locale)
    }

    public func load() async {
        touched = nil
        staff.handNotice(to: &state)
        await read()
    }

    /// OUTILS FERMÉS : rien d'autre n'est demandé, et l'écran ne montre que sa phrase.
    func reread() async throws {
        let gateway = self.gateway
        let tools: SimulationTools = try await gateway.value("simulation_state")
        guard tools.isOpen else {
            self.tools = tools
            families = []
            return
        }
        async let levels = gateway.referenceItems(.levels)
        let families: [TestFamily] = try await gateway.value("test_families")
        self.levels = try await levels
        self.families = families
        self.tools = tools
        offsets.rebase(
            Dictionary(
                families.map { ($0.id, TestOffset.typed($0.offsetSeconds)) },
                uniquingKeysWith: { first, _ in first }))
    }

    func refused(_ refusal: ContentRefusal) { offsets.refuse(refusal.messageKey) }

    private func gesture(
        _ family: TestFamily?, _ gesture: @MainActor () async throws -> Void
    ) async {
        guard !state.isWorking else { return }
        touched = family?.id
        offsets.clearMessage()
        await work(gesture)
    }

    public func setTime(_ family: TestFamily) async {
        await gesture(family) {
            guard let seconds = TestOffset.seconds(offsets[family.id]) else {
                throw ContentRefusal(
                    offsets.trimmed(family.id).isEmpty
                        ? "common.required" : OverlearnErrorKeys.generic)
            }
            try await move(family, by: seconds)
        }
    }

    public func returnToRealTime(_ family: TestFamily) async {
        await gesture(family) {
            try await move(family, by: 0)
        }
    }

    private func move(_ family: TestFamily, by seconds: Int) async throws {
        _ = try await gateway.call(
            "set_test_time_offset",
            ["p_parent_id": .text(family.id), "p_offset_seconds": .integer(seconds)])
        offsets[family.id] = TestOffset.typed(seconds)
        offsets.accept(family.id)
        state.say("admin.simulation.timeSet")
    }

    public func reset(_ family: TestFamily) async {
        await gesture(family) {
            _ = try await gateway.call("reset_test_family", ["p_parent_id": .text(family.id)])
            state.say("admin.simulation.wasReset")
        }
    }

    public func deleteDemo() async {
        await gesture(nil) {
            let removed: RemovedDemo = try await gateway.value("delete_demo_content")
            state.say("admin.simulation.demo.deleted", removed.vars)
        }
    }
}

/// CRÉER UNE FAMILLE DE TEST. Le site le fait : il faut une clé que l'application n'a pas.
@Observable
@MainActor
public final class TestFamilyEditor: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var isDone = false
    public private(set) var domains: [String] = []
    public private(set) var levels: [ReferenceItem] = []
    public private(set) var rows = 1
    /// NI MOT DE PASSE, NI CODE PARENTAL, et pas de brouillon : voir `create`.
    public var form = StaffForm()

    private let staff: StaffStore

    public init(staff: StaffStore) { self.staff = staff }

    public func load() async { await read() }

    func reread() async throws {
        guard !isDone else { return }
        let gateway = staff.gateway
        async let levels = gateway.referenceItems(.levels)
        async let tools: SimulationTools = gateway.value("simulation_state")
        async let limits: [ProductSetting] = gateway.list(
            ProductSetting.query(named: TestFamilyForm.rowsSetting))
        let limit = try await limits.first?.value?.asInteger
        (self.levels, domains) = try await (levels, tools.emailDomains)
        rows = TestFamilyForm.rows(limit)
        form.rebase(TestFamilyForm.blank(rows))
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    /**
     LE MOT DE PASSE ET LE CODE PARENTAL TRAVERSENT CETTE FONCTION, RIEN DE PLUS. Ils
     n'entrent ni dans l'état, ni dans un brouillon, ni dans un journal.

     Rend vrai si la demande est partie : l'écran vide alors les deux champs, quelle que
     soit la réponse. Un champ mal rempli ne part pas.
     */
    public func create(password: String, pin: String) async -> Bool {
        guard let site = staff.site else { return false }
        var hasLeft = false
        await work {
            form.clearMessage()
            let request = try TestFamilyForm.request(
                form, rows: rows, password: password, pin: pin)
            hasLeft = true
            let reply = await site.post(.testFamily, request)
            guard case .done(let key) = reply else {
                throw OverlearnRequestFailure(errorKey: reply.refusalKey)
            }
            staff.announce(key)
            isDone = true
        }
        return hasLeft
    }
}

/// Ce que voit un enfant de test. Aucun geste n'est possible d'ici.
@Observable
@MainActor
public final class TestChildStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var view: TestChildView?
    /// La forme de chaque pièce d'avatar, pour le même dessin que chez l'enfant.
    public private(set) var shapes: [String: String] = [:]

    private let id: String
    private let gateway: any StaffGateway

    public init(id: String, gateway: any StaffGateway) {
        self.id = id
        self.gateway = gateway
    }

    public func load() async { await read() }

    func reread() async throws {
        let gateway = self.gateway
        async let pieces = gateway.referenceItems(.avatar)
        let view: TestChildView? = try await gateway.value(
            "test_child_view", ["p_child_id": .text(id)])
        guard let view else { throw OverlearnRequestFailure(errorKey: "error.OL034") }
        shapes = try await pieces.reduce(into: [:]) { $0[$1.id] = $1.shapeKey }
        self.view = view
    }
}
