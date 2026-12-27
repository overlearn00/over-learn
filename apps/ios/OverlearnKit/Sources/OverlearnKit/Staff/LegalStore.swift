import Foundation
import Observation

@Observable
@MainActor
public final class LegalVersionsStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var versions: [LegalVersion] = []

    private let staff: StaffStore

    public init(staff: StaffStore) { self.staff = staff }

    public func load() async {
        staff.handNotice(to: &state)
        await read()
    }

    func reread() async throws {
        versions = LegalVersion.grouped(try await staff.gateway.list(LegalVersion.query))
    }
}

/**
 UNE VERSION, à écrire, à corriger, puis à publier.

 PUBLIER EST IRRÉVERSIBLE. La version qui part est donc celle qui est à l'écran : rien de
 tapé et pas enregistré, et rien qu'un collègue ait changé depuis la lecture.
 */
@Observable
@MainActor
public final class LegalEditor: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var version: LegalVersion?
    public private(set) var isDone = false
    public var form: StaffForm { didSet { staff.keep(form, LegalVersion.table, id: id) } }

    private let id: String?
    private let staff: StaffStore
    private let gateway: any StaffGateway

    public init(id: String?, staff: StaffStore) {
        self.id = id
        self.staff = staff
        self.gateway = staff.gateway
        self.form =
            staff.draft(LegalVersion.table, id: id)
            ?? StaffForm(id == nil ? LegalForm.edit(nil) : [:])
    }

    public var isNew: Bool { id == nil }
    /// Une version publiée est figée : ni champ, ni bouton.
    public var canEdit: Bool { isNew || version?.isPublished == false }
    public var canPublish: Bool { version?.isPublished == false && !form.isDirty }

    public func load() async { await read() }

    func reread() async throws {
        guard let id, !isDone else { return }
        show(try await gateway.one(LegalVersion.query(id: id)))
    }

    private func show(_ version: LegalVersion) {
        self.version = version
        if version.isPublished {
            form = StaffForm()
        } else {
            form.rebase(LegalForm.edit(version))
        }
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func revert() { form.revert() }

    public func save() async {
        guard canEdit else { return }
        await work {
            form.clearMessage()
            guard let id else {
                let values = try LegalForm.patch(form, current: nil)
                _ = try await gateway.insert(
                    table: LegalVersion.table, values: values, column: "id")
                form.accept()
                leave("admin.created")
                return
            }
            // Relue juste avant d'écrire : c'est d'elle que viennent les autres langues.
            let current: LegalVersion = try await gateway.one(LegalVersion.query(id: id))
            let values = try LegalForm.patch(form, current: current)
            try await gateway.update(
                table: LegalVersion.table, values: values, column: "id", equals: id)
            form.accept()
            // Elle reste ouverte : la publier est le geste suivant.
            state.say("admin.saved")
        }
    }

    public func publish() async {
        guard let shown = version, canPublish else { return }
        await work {
            let current: LegalVersion = try await gateway.one(LegalVersion.query(id: shown.id))
            guard current.isStill(shown) else {
                // Le nouveau texte se montre : c'est lui qu'on demande de relire.
                show(current)
                throw OverlearnRequestFailure(errorKey: "admin.legal.publish.changed")
            }
            do {
                _ = try await gateway.call("publish_legal_document", ["p_id": .text(shown.id)])
            } catch {
                // Sans réponse, la publication a pu avoir lieu : l'écran montre ce qui est.
                try? await reread()
                throw error
            }
            leave("admin.statusChanged")
        }
    }

    private func leave(_ key: String) {
        staff.announce(key)
        isDone = true
    }
}
