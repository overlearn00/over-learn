import Foundation
import Observation

/// Une liste de référence. Elle est courte : elle se lit en entier.
@Observable
@MainActor
public final class ReferenceListStore: StaffScreen {
    public let list: ReferenceList
    public internal(set) var state = ScreenState()
    public private(set) var items: [ReferenceItem] = []
    /// Les matières qu'une condition cite, ou les badges qui débloquent une pièce.
    public private(set) var cited: [ReferenceItem] = []
    public private(set) var counts = LevelCounts()
    public private(set) var workflow = WorkflowSettings()
    /// Pourquoi la base refuserait : de publier, ou de supprimer une question.
    public private(set) var blockers: [String: String] = [:]

    private let gateway: any StaffGateway
    private let staff: StaffStore

    public init(list: ReferenceList, staff: StaffStore) {
        self.list = list
        self.staff = staff
        self.gateway = staff.gateway
    }

    public func load() async { await read() }

    func reread() async throws {
        let (gateway, list) = (self.gateway, self.list)
        async let cited = gateway.itemsCited(by: list)
        async let workflow = gateway.workflowSettings()
        let items = try await gateway.referenceItems(list)
        let blockers = try await gateway.blockers(list, items.map(\.id))
        let others = try await (cited, workflow)
        if list == .levels { counts = await gateway.levelCounts() }
        self.items = items
        self.blockers = blockers
        (self.cited, self.workflow) = others
    }

    public func announce(_ key: String) { state.say(key) }

    public func setStatus(_ status: ContentStatus, of item: ReferenceItem) async {
        guard let entity = list.entity else { return }
        await work {
            try await gateway.setStatus(status, of: entity, id: item.id)
            state.say("admin.statusChanged")
        }
    }

    /// Échange une question avec sa voisine : la base le fait en une seule fois.
    public func move(_ item: ReferenceItem, up isUp: Bool) async {
        await work {
            try await gateway.moveQuestion(id: item.id, up: isUp)
            state.say("admin.faq.moved")
        }
    }

    public func delete(_ item: ReferenceItem) async {
        guard let entity = list.entity else { return }
        await work {
            try await gateway.delete(entity, id: item.id)
            staff.forgetDrafts(list.table, id: item.id)
            state.say("admin.faq.deleted")
        }
    }
}

/**
 UNE LIGNE D'UNE LISTE DE RÉFÉRENCE : la créer, puis la modifier sur place.

 Un seul formulaire, en français, sauf une question fréquente qui montre ses deux
 langues ensemble. Ce qui est tapé reste dans `StaffStore` le temps de la visite.
 */
@Observable
@MainActor
public final class ReferenceEditor: StaffScreen {
    public let list: ReferenceList
    public internal(set) var state = ScreenState()
    /// `nil` tant que la ligne n'existe pas en base.
    public private(set) var item: ReferenceItem?
    public private(set) var cited: [ReferenceItem] = []
    public private(set) var counts = LevelCounts()
    public private(set) var workflow = WorkflowSettings()
    public private(set) var blocker: String?
    public var form: StaffForm {
        didSet { staff.keep(form, list.table, id: id) }
    }

    private var id: String?
    private let gateway: any StaffGateway
    private let staff: StaffStore

    public init(list: ReferenceList, id: String?, staff: StaffStore) {
        self.list = list
        self.id = id
        self.staff = staff
        self.gateway = staff.gateway
        self.form = staff.draft(list.table, id: id) ?? ReferenceForm.edit(list, nil)
    }

    public var isNew: Bool { id == nil }

    public func load() async { await read() }

    func reread() async throws {
        let (gateway, list) = (self.gateway, self.list)
        async let cited = gateway.itemsCited(by: list)
        async let workflow = gateway.workflowSettings()
        if let id {
            let item = try await gateway.referenceItem(list, id: id)
            blocker = try await gateway.blockers(list, [id])[id]
            if list == .levels { counts = await gateway.levelCounts() }
            self.item = item
            if !form.isDirty { form = ReferenceForm.edit(list, item) }
        }
        (self.cited, self.workflow) = try await (cited, workflow)
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func save() async {
        await work {
            form.clearMessage()
            if let id {
                // Relue juste avant d'écrire : c'est d'elle que viennent les autres
                // langues.
                let current = try await gateway.referenceItem(list, id: id)
                let values = try ReferenceForm.patch(list, form, current: current)
                try await gateway.update(
                    table: list.table, values: values, column: list.identifierColumn, equals: id)
                accept("admin.saved")
            } else {
                var values = try ReferenceForm.patch(list, form, current: nil)
                if list == .faq {
                    values["sort_order"] = .integer(
                        ReferenceForm.nextRank(after: try await gateway.highestRank(list)))
                }
                let created = try await gateway.insert(
                    table: list.table, values: values, column: list.identifierColumn)
                staff.forgetDrafts(list.table, id: nil)
                id = created
                accept("admin.created")
            }
        }
    }

    private func accept(_ key: String) {
        form.accept()
        state.say(list == .faq ? "admin.faq.saved" : key)
    }

    public func setStatus(_ status: ContentStatus) async {
        guard let id, let entity = list.entity else { return }
        await work {
            form.clearMessage()
            try await gateway.setStatus(status, of: entity, id: id)
            state.say("admin.statusChanged")
        }
    }
}
