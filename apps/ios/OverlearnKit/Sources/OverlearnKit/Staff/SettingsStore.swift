import Foundation
import Observation

/**
 LES RÉGLAGES. Chacun s'enregistre seul : ce qui est tapé ailleurs dans la page attend, et
 la relecture ne l'efface pas.
 */
@Observable
@MainActor
public final class ProductSettingsStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var groups: [ProductSetting.Group] = []
    /// Le réglage dont l'écran montre le message : il se lit sous lui, pas en haut.
    public private(set) var touched: String?
    public var form: StaffForm { didSet { staff.keep(form, Self.table, id: nil) } }

    private static let table = "app_settings"
    private let staff: StaffStore
    private let gateway: any StaffGateway

    public init(staff: StaffStore) {
        self.staff = staff
        self.gateway = staff.gateway
        self.form = staff.draft(Self.table, id: nil) ?? StaffForm()
    }

    public func load() async {
        touched = nil
        await read()
    }

    func reread() async throws {
        let settings: [ProductSetting] = try await gateway.list(ProductSetting.query)
        groups = ProductSetting.grouped(settings)
        form.rebase(
            Dictionary(
                settings.filter(\.isEditable).map { ($0.key, $0.typed) },
                uniquingKeysWith: { first, _ in first }))
    }

    func refused(_ refusal: ContentRefusal) { form.refuse(refusal.messageKey) }

    public func save(_ setting: ProductSetting) async {
        guard !state.isWorking else { return }
        touched = setting.key
        await work {
            form.clearMessage()
            // Relu juste avant : la base décide si ce réglage s'écrit encore, et comment.
            let current: ProductSetting = try await gateway.one(
                ProductSetting.query(named: setting.key))
            guard current.isDescribed else {
                throw OverlearnRequestFailure(errorKey: "error.OL034")
            }
            guard current.isEditable else {
                throw OverlearnRequestFailure(errorKey: "error.forbidden")
            }
            guard let value = current.read(form[setting.key]) else {
                throw ContentRefusal(
                    form.trimmed(setting.key).isEmpty
                        ? "common.required" : OverlearnErrorKeys.generic)
            }
            try await gateway.update(
                table: Self.table, values: ["value": value], column: "key", equals: setting.key)
            form.accept(setting.key)
            state.say("admin.saved")
        }
    }
}
