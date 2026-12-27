import Foundation
import Testing

@testable import OverlearnKit

/// Le site : il rend les réponses préparées, dans l'ordre, et garde ce qui est parti.
final class RecordingSite: SiteGateway, @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [SiteReply]
    private var log: [(endpoint: SiteEndpoint, body: [String: StaffJSON])] = []

    init(_ replies: [SiteReply] = []) { self.replies = replies }

    var sent: [(endpoint: SiteEndpoint, body: [String: StaffJSON])] { lock.withLock { log } }

    func post(_ endpoint: SiteEndpoint, _ body: [String: StaffJSON]) async -> SiteReply {
        lock.withLock {
            log.append((endpoint, body))
            return replies.isEmpty ? .lost : replies.removeFirst()
        }
    }
}

@Suite("Écrans de suivi")
@MainActor
struct FollowUpStoreTests {
    private func staff(_ gateway: RecordingStaff, _ site: RecordingSite? = nil) -> StaffStore {
        StaffStore(gateway: gateway, auth: NoAuth(), site: site)
    }

    // ---------------------------------------------------------------- formules

    private static let plan = """
        [{"id":"f-1","code":"mensuel","name":{"fr":"Mensuel"},"features":{"fr":[]},
          "amount_cents":990,"currency":"EUR","billing_interval":"month","trial_days":0,
          "is_active":false,"is_demo":false,"sort_order":1,"stripe_lookup_key":null,
          "stripe_price_id":null}]
        """

    @Test("la liste se montre avant Stripe, et un état périmé ne reste pas")
    func planList() async {
        let gateway = RecordingStaff()
        gateway.tables = ["plans": Self.plan]
        let site = RecordingSite([
            .data(.object(["stripe": .bool(true), "plans": .object(["mensuel": .text("unsynced")])])),
            .done("admin.plans.stripe.synced"),
        ])
        let list = PlanListStore(staff: staff(gateway, site))
        await list.load()
        #expect(list.stripe?["mensuel"] == .unsynced)
        #expect(list.blockers == [:])
        #expect(list.canResync(list.plans[0]))
        await list.resync(list.plans[0])
        #expect(list.state.noticeKey == "admin.plans.stripe.synced")
        // La relecture n'a pas eu de réponse : inconnu, pas « synchronisée ».
        #expect(list.stripe?["mensuel"] == .unknown)
        #expect(site.sent.map(\.endpoint) == [.planStates, .plan, .planStates])
    }

    @Test("sans site, un état est inconnu ; sans motif lu, rien ne se supprime")
    func planListWithoutSite() async {
        let gateway = RecordingStaff()
        gateway.tables = ["plans": Self.plan]
        gateway.refused = ["content_delete_check": OverlearnRequestFailure(errorKey: "error.OL035")]
        let list = PlanListStore(staff: staff(gateway))
        await list.load()
        #expect(list.plans.count == 1 && list.blockers == nil)
        #expect(list.stripe?["mensuel"] == .unknown)
        #expect(!list.canResync(list.plans[0]))
    }

    @Test("une formule sans montant ne se met pas en vente")
    func activation() async {
        let gateway = RecordingStaff()
        gateway.tables = [
            "plans": Self.plan.replacingOccurrences(
                of: #""amount_cents":990"#, with: #""amount_cents":null"#)
        ]
        let list = PlanListStore(staff: staff(gateway))
        await list.load()
        await list.setActive(true, list.plans[0])
        #expect(list.state.failure?.key == "admin.plans.error.activeNeedsAmount")
        #expect(gateway.writes.isEmpty)
    }

    @Test("deux résultats, deux phrases : enregistrée n'est pas synchronisée")
    func planOutcome() async {
        let cases: [(SiteReply?, String, Bool)] = [
            (.done("admin.plans.stripe.synced"), "admin.plans.stripe.synced", false),
            (.refused("admin.plans.stripe.failed"), "admin.plans.stripe.failed", true),
            (.refused("admin.plans.stripe.skipped"), "admin.plans.stripe.skipped", true),
            (.lost, "admin.plans.stripe.unverified", true),
            (.refused("error.OL032"), "admin.plans.stripe.unverified", true),
            (nil, "admin.plans.stripe.unverified", true),
        ]
        for (reply, key, isCaution) in cases {
            let gateway = RecordingStaff()
            gateway.tables = ["plans": Self.plan]
            let staff = staff(gateway, reply.map { RecordingSite([$0]) })
            let editor = PlanEditor(id: "f-1", locale: .fr, staff: staff)
            await editor.load()
            editor.form[PlanForm.amount] = "12"
            await editor.save()
            #expect(editor.isDone && editor.state.failure == nil)
            #expect(gateway.writes.map { $0["amount_cents"] } == [.integer(1200)])
            var state = ScreenState()
            staff.handNotice(to: &state)
            #expect(state.noticeKey == key && state.isCaution == isCaution)
            #expect(staff.draft("plans", id: "f-1") == nil)
        }
    }

    @Test("une formule créée prend le rang suivant, et un refus garde la saisie")
    func planCreation() async {
        let gateway = RecordingStaff()
        gateway.tables = ["plans": Self.plan]
        let staff = staff(gateway)
        let editor = PlanEditor(id: nil, locale: .fr, staff: staff)
        editor.form[PlanForm.code] = "annuel"
        await editor.save()
        #expect(editor.form.messageKey == "admin.error.frRequired" && !editor.isDone)
        #expect(PlanEditor(id: nil, locale: .fr, staff: staff).form[PlanForm.code] == "annuel")
        editor.form[PlanForm.name(.fr)] = "Annuel"
        await editor.save()
        #expect(editor.isDone)
        #expect(gateway.writes.map { $0["sort_order"] } == [.integer(2)])
    }

    // ---------------------------------------------------------------- réglages

    private static let settings = """
        [{"key":"a","value":5,"editor":{"kind":"int","group":"famille","min":1,"max":10}},
         {"key":"b","value":"x","editor":{"kind":"text","group":"site"}},
         {"key":"c","value":true,"editor":{"kind":"bool","group":"famille"}}]
        """

    @Test("chaque réglage s'enregistre seul, et son refus reste près de lui")
    func savedOneByOne() async {
        let gateway = RecordingStaff()
        gateway.tables = ["app_settings": Self.settings]
        let store = ProductSettingsStore(staff: staff(gateway))
        await store.load()
        #expect(store.groups.map(\.id) == ["famille", "site"])
        #expect(store.groups.first?.settings.map(\.key) == ["a", "c"])
        let first = store.groups[0].settings[0]
        store.form["a"] = "99"
        store.form["b"] = "autre"
        gateway.refusal = OverlearnRequestFailure(errorKey: "error.OL034")
        await store.save(first)
        #expect(store.state.failure?.key == "error.OL034" && store.touched == "a")
        #expect(store.form.isDirty("a"))
        gateway.refusal = nil
        await store.save(first)
        #expect(gateway.writes == [["value": .integer(99)]])
        #expect(!store.form.isDirty("c") && store.form["b"] == "autre")
        store.form["a"] = ""
        await store.save(first)
        #expect(store.form.messageKey == "common.required")
    }

    // ------------------------------------------------------------ textes légaux

    private static func legal(_ body: String, published: String = "null") -> String {
        """
        [{"id":"l-1","doc_type":"terms","version":"cgu-2","title":{"fr":"Titre"},
          "body":{"fr":"\(body)"},"published_at":\(published)}]
        """
    }

    @Test("seule part la version qui est à l'écran, enregistrée et inchangée")
    func publication() async {
        let gateway = RecordingStaff()
        gateway.tables = ["legal_documents": Self.legal("Un")]
        let editor = LegalEditor(id: "l-1", staff: staff(gateway))
        await editor.load()
        #expect(editor.canPublish)
        editor.form[LegalForm.title] = "Autre titre"
        #expect(!editor.canPublish)
        await editor.publish()
        #expect(!gateway.calls.contains("publish_legal_document"))
        editor.revert()

        gateway.tables = ["legal_documents": Self.legal("Deux")]
        await editor.publish()
        #expect(editor.state.failure?.key == "admin.legal.publish.changed")
        #expect(!gateway.calls.contains("publish_legal_document"))
        // Le nouveau texte est montré : le publier est un autre geste.
        #expect(editor.form[LegalForm.body] == "Deux")
        await editor.publish()
        #expect(gateway.calls.contains("publish_legal_document") && editor.isDone)
    }

    @Test("une version publiée n'a ni champ ni bouton")
    func frozen() async {
        let gateway = RecordingStaff()
        gateway.tables = [
            "legal_documents": Self.legal("Un", published: #""2026-12-01T10:00:00Z""#)
        ]
        let editor = LegalEditor(id: "l-1", staff: staff(gateway))
        await editor.load()
        #expect(!editor.canEdit && !editor.canPublish)
        await editor.save()
        #expect(gateway.writes.isEmpty)
    }

    // ---------------------------------------------------------------- familles

    @Test("une recherche ne part que sur un geste, et son résultat suit l'adresse")
    func families() async {
        let gateway = RecordingStaff()
        let store = FamilyLookupStore(gateway: gateway)
        await store.load()
        store.address = "a@exemple.test"
        #expect(!gateway.calls.contains("find_family"))
        await store.search()
        #expect(store.isNotFound && store.record == nil)
        store.address = "b@exemple.test"
        #expect(!store.isNotFound)
        gateway.refused = ["find_family": OverlearnRequestFailure(errorKey: "error.OL033")]
        await store.search()
        // Pas lu n'est pas « introuvable ».
        #expect(!store.isNotFound && store.state.failure?.key == "error.OL033")
    }

    // ------------------------------------------------------------------ équipe

    private static let members = """
        [{"user_id":"u-1","email":"a@exemple.test","role":"admin","since":"2026-01-01T00:00:00Z"}]
        """

    private func invited(_ store: TeamStore) async {
        store.form[InvitationForm.email] = "b@exemple.test"
        store.form[InvitationForm.role] = "editor"
        await store.invite()
    }

    @Test("sans réponse, l'équipe est relue avant un nouvel essai")
    func lostInvitation() async {
        let gateway = RecordingStaff()
        gateway.functions["staff_list"] = Self.members
        let site = RecordingSite([.lost, .done("admin.team.invited")])
        let store = TeamStore(userId: "U-1", staff: staff(gateway, site))
        await store.load()
        #expect(store.hasLastAdmin)
        await invited(store)
        #expect(store.state.failure?.key == "error.generic")
        #expect(store.canInvite && gateway.calls.filter { $0 == "staff_list" }.count == 2)
        #expect(store.form[InvitationForm.email] == "b@exemple.test")
        await invited(store)
        #expect(store.state.noticeKey == "admin.team.invited" && !store.form.isDirty)

        gateway.refused = ["staff_list": OverlearnRequestFailure(errorKey: "error.offline")]
        await invited(store)
        #expect(!store.canInvite)
    }

    @Test("retirer son propre rôle fait quitter l'administration")
    func ownRole() async {
        let gateway = RecordingStaff()
        gateway.functions["staff_list"] = Self.members
        let store = TeamStore(userId: "U-1", staff: staff(gateway))
        await store.load()
        gateway.refused = ["revoke_staff_role": OverlearnRequestFailure(errorKey: "error.lastAdmin")]
        #expect(await store.revoke(store.members![0]) == false)
        #expect(store.state.failure?.key == "error.lastAdmin")
        gateway.refused = ["staff_list": OverlearnRequestFailure(errorKey: "error.OL032")]
        #expect(await store.revoke(store.members![0]))
        #expect(store.state.failure == nil)
    }

    // -------------------------------------------------------------- simulation

    @Test("outils fermés : rien d'autre n'est demandé")
    func closed() async {
        let gateway = RecordingStaff()
        gateway.functions["simulation_state"] = #"{"enabled":false,"email_domains":""}"#
        let store = SimulationStore(staff: staff(gateway))
        await store.load()
        #expect(store.tools?.isOpen == false && store.families.isEmpty)
        #expect(gateway.calls == ["simulation_state"])
    }

    @Test("déplacer l'heure, sans confondre un champ vide et l'heure réelle")
    func time() async {
        let gateway = RecordingStaff()
        gateway.functions["simulation_state"] = #"{"enabled":true,"email_domains":"a.test"}"#
        gateway.functions["test_families"] = """
            [{"parent_id":"p-1","display_name":"Test","offset_seconds":604800,
              "simulated_now":"2027-01-02T10:00:00Z","real_now":"2026-12-26T10:00:00Z",
              "children":[]}]
            """
        gateway.functions["delete_demo_content"] =
            #"{"exercises":3,"texts":2,"lessons":1,"badges":0}"#
        let store = SimulationStore(staff: staff(gateway))
        await store.load()
        #expect(store.offsets["p-1"] == "7")
        store.offsets["p-1"] = " "
        await store.setTime(store.families[0])
        #expect(store.offsets.messageKey == "common.required" && store.touched == "p-1")
        #expect(!gateway.calls.contains("set_test_time_offset"))
        store.offsets["p-1"] = "7,5"
        await store.setTime(store.families[0])
        #expect(gateway.calls.contains("set_test_time_offset"))
        #expect(store.state.noticeKey == "admin.simulation.timeSet")
        await store.deleteDemo()
        #expect(store.state.noticeVars?["exercises"] == .number(3) && store.touched == nil)
    }

    @Test("les secrets partent avec la demande, et nulle part ailleurs")
    func testFamily() async {
        let gateway = RecordingStaff()
        gateway.functions["simulation_state"] = #"{"enabled":true,"email_domains":"a.test"}"#
        gateway.tables = [
            "app_settings": #"[{"key":"max_children_per_account","value":4,"editor":{}}]"#,
            "school_levels": #"[{"code":"cm1","label":{"fr":"CM1"},"is_active":true}]"#,
        ]
        let site = RecordingSite([.refused("admin.simulation.emailTaken")])
        let editor = TestFamilyEditor(staff: staff(gateway, site))
        await editor.load()
        #expect(editor.rows == 3)
        let secret = String(repeating: "x", count: 10)
        let code = String(repeating: "0", count: 4)
        // Un champ mal rempli ne part pas : l'écran garde les deux secrets.
        #expect(await editor.create(password: secret, pin: code) == false)
        #expect(site.sent.isEmpty)
        editor.form[TestFamilyForm.name] = "Famille"
        editor.form[TestFamilyForm.email] = "a@a.test"
        editor.form[TestFamilyForm.childName(1)] = "Enfant"
        editor.form[TestFamilyForm.childLevel(1)] = "cm1"
        #expect(await editor.create(password: secret, pin: code))
        #expect(editor.state.failure?.key == "admin.simulation.emailTaken" && !editor.isDone)
        #expect(site.sent.first?.body["password"] == .text(secret))
        #expect(!editor.form.values.values.contains(secret))
        #expect(!editor.form.values.values.contains(code))
    }
}
