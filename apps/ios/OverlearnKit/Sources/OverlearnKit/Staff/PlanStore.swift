import Foundation
import Observation

/**
 LES FORMULES D'ABONNEMENT. La base d'abord, par le chemin ordinaire ; puis le site, seul à
 parler à Stripe. Deux résultats, deux phrases : une formule que Stripe n'a pas suivie est
 quand même enregistrée.
 */
@Observable
@MainActor
public final class PlanListStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var plans: [SubscriptionPlan] = []
    /// `nil` : la question est partie, la réponse n'est pas revenue.
    public private(set) var stripe: StripeStates?
    /// Pourquoi la base refuserait de supprimer. `nil` : pas lu, donc pas de bouton.
    public private(set) var blockers: [String: String]?

    private let staff: StaffStore
    private let gateway: any StaffGateway
    /// Une réponse du site plus vieille que la dernière lecture ne compte plus.
    @ObservationIgnored private var reading = 0

    public init(staff: StaffStore) {
        self.staff = staff
        self.gateway = staff.gateway
    }

    public var hasSite: Bool { staff.site != nil }

    public func canResync(_ plan: SubscriptionPlan) -> Bool {
        hasSite && stripe?.isConfigured == true && stripe?[plan.code] == .unsynced
    }

    public func load() async {
        staff.handNotice(to: &state)
        await read()
        await readStripe()
    }

    func reread() async throws {
        let gateway = self.gateway
        let plans: [SubscriptionPlan] = try await gateway.list(SubscriptionPlan.query)
        blockers = try? await gateway.blockers(plans.map(\.id)) {
            try await gateway.deleteBlocker(.plan, id: $0)
        }
        self.plans = plans
        // « Synchronisée » ne survit pas à une écriture.
        reading += 1
        stripe = hasSite ? nil : StripeStates()
    }

    /// À PART : le site interroge Stripe, et la liste n'a pas à l'attendre.
    private func readStripe() async {
        guard let site = staff.site, stripe == nil else { return }
        let asked = reading
        let reply = await site.post(.planStates, [:])
        if asked == reading { stripe = StripeStates(reply) }
    }

    private func gesture(_ gesture: @MainActor () async throws -> Void) async {
        await work(gesture)
        await readStripe()
    }

    public func setActive(_ isActive: Bool, _ plan: SubscriptionPlan) async {
        await gesture {
            let current = try await gateway.plan(plan.id)
            if isActive, current.amountCents == nil {
                throw OverlearnRequestFailure(errorKey: "admin.plans.error.activeNeedsAmount")
            }
            try await write(plan.id, ["is_active": .bool(isActive)])
            state.say("admin.plans.saved")
        }
    }

    /// L'ordre est relu juste avant : un collègue a pu passer.
    public func move(_ plan: SubscriptionPlan, up isUp: Bool) async {
        await gesture {
            let plans: [SubscriptionPlan] = try await gateway.list(SubscriptionPlan.query)
            for (id, rank) in SubscriptionPlan.move(plans, plan.id, up: isUp) {
                try await write(id, ["sort_order": .integer(rank)])
            }
            state.noticeKey = nil
        }
    }

    /// Le recours d'une formule non synchronisée, dont le paiement est refusé.
    public func resync(_ plan: SubscriptionPlan) async {
        guard let site = staff.site else { return }
        await gesture {
            let reply = await site.post(.plan, ["code": .text(plan.code)])
            guard case .done(let key) = reply else {
                throw OverlearnRequestFailure(errorKey: reply.refusalKey)
            }
            state.say(key)
        }
    }

    public func delete(_ plan: SubscriptionPlan) async {
        await gesture {
            try await gateway.delete(.plan, id: plan.id)
            staff.forgetDrafts(ContentEntity.plan.table, id: plan.id)
            state.say("admin.deleted")
        }
    }

    private func write(_ id: String, _ values: [String: StaffJSON]) async throws {
        try await gateway.update(
            table: ContentEntity.plan.table, values: values, column: "id", equals: id)
    }
}

/// UNE FORMULE, à créer ou à corriger. Enregistrée, l'écran se ferme sur la liste.
@Observable
@MainActor
public final class PlanEditor: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var plan: SubscriptionPlan?
    public private(set) var isDone = false
    public var form: StaffForm { didSet { staff.keep(form, table, id: id) } }

    private let id: String?
    private let locale: OverlearnLocale
    private let staff: StaffStore
    private let gateway: any StaffGateway
    private var table: String { ContentEntity.plan.table }

    public init(id: String?, locale: OverlearnLocale, staff: StaffStore) {
        self.id = id
        self.locale = locale
        self.staff = staff
        self.gateway = staff.gateway
        self.form =
            staff.draft(ContentEntity.plan.table, id: id)
            ?? StaffForm(PlanForm.edit(nil, locale))
    }

    public var isNew: Bool { id == nil }

    public func load() async { await read() }

    func reread() async throws {
        guard let id, !isDone else { return }
        let plan = try await gateway.plan(id)
        self.plan = plan
        form.rebase(PlanForm.edit(plan, locale))
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func revert() { form.revert() }

    public func save() async {
        await work {
            form.clearMessage()
            if let id {
                // Relue juste avant d'écrire : c'est d'elle que viennent les autres langues.
                let values = try PlanForm.patch(form, current: try await gateway.plan(id))
                try await gateway.update(table: table, values: values, column: "id", equals: id)
            } else {
                var values = try PlanForm.patch(form, current: nil)
                let plans: [SubscriptionPlan] = try await gateway.list(SubscriptionPlan.query)
                values["sort_order"] = .integer(plans.count + 1)
                _ = try await gateway.insert(table: table, values: values, column: "id")
            }
            form.accept()
            let code = form.trimmed(PlanForm.code)
            let reply = await staff.site?.post(.plan, ["code": .text(code)])
            let (key, isCaution) = Self.outcome(reply)
            staff.announce(key, isCaution: isCaution)
            isDone = true
        }
    }

    /// Ces deux phrases commencent par « Formule enregistrée » : elles suffisent.
    private static let known: Set<String> = [
        "admin.plans.stripe.skipped", "admin.plans.stripe.failed",
    ]

    /// Ce que Stripe a fait d'une formule DÉJÀ enregistrée. `nil` : pas de site.
    static func outcome(_ reply: SiteReply?) -> (key: String, isCaution: Bool) {
        switch reply {
        case .done(let key): return (key, known.contains(key))
        case .refused(let key) where known.contains(key): return (key, true)
        default: return ("admin.plans.stripe.unverified", true)
        }
    }
}

extension StaffGateway {
    /// Une formule, ou le refus OL034 : supprimée depuis que la liste s'est affichée.
    func plan(_ id: String) async throws -> SubscriptionPlan {
        try await one(SubscriptionPlan.query(id: id))
    }

    func one<Row: Decodable>(_ query: AdminListQuery) async throws -> Row {
        let rows: [Row] = try await list(query)
        guard let row = rows.first else { throw OverlearnRequestFailure(errorKey: "error.OL034") }
        return row
    }
}
