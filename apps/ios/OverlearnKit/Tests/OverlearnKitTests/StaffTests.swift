import Foundation
import Testing

@testable import OverlearnKit

/**
 L'ADMINISTRATION NATIVE, SANS RÉSEAU (ADR 0092).

 Même question que pour l'espace parent : le client s'abstient-il de décider ?
 Il montre le menu du rôle, traduit les refus, et ne transforme jamais une
 réponse absente en zéro.
 */
private final class FakeMfaGateway: AuthGateway, @unchecked Sendable {
    var keys: [SecondFactor] = []
    var isVerifiedSession = false
    var failure: (any Error)?
    var sentCodes: [String] = []
    var removed: [String] = []
    var enrolledNames: [String] = []

    func restore() async -> OverlearnUser? { nil }
    func signIn(email: String, password: String) async throws -> OverlearnUser {
        OverlearnUser(id: "u-1", email: email)
    }
    func signOut() async throws {}

    func secondFactors() async throws -> [SecondFactor] {
        if let failure { throw failure }
        return keys
    }
    func sessionHasSecondFactor() async -> Bool { isVerifiedSession }
    func enrollSecondFactor(name: String) async throws -> PendingSecondFactor {
        if let failure { throw failure }
        enrolledNames.append(name)
        keys.append(SecondFactor(id: "neuve", isVerified: false))
        return PendingSecondFactor(id: "neuve", secret: "SECRET-DE-TEST")
    }
    func verifySecondFactor(id: String, code: String) async throws {
        sentCodes.append(code)
        if let failure { throw failure }
        keys = keys.map { $0.id == id ? SecondFactor(id: id, isVerified: true) : $0 }
        isVerifiedSession = true
    }
    func removeSecondFactor(id: String) async throws {
        if let failure { throw failure }
        removed.append(id)
        keys.removeAll { $0.id == id }
    }
}

private struct FakeStaff: StaffGateway {
    var rowsData = "[]"
    var calls: [String: String] = [:]
    var refusedCounts: Set<ContentStatus> = []

    func rows(_ query: AdminListQuery) async throws -> Data { Data(rowsData.utf8) }
    func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
        guard let data = calls[function] else {
            throw OverlearnRequestFailure(errorKey: "error.forbidden")
        }
        return Data(data.utf8)
    }
    func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int {
        if refusedCounts.contains(status), entity == .text {
            throw OverlearnRequestFailure(errorKey: "error.forbidden")
        }
        return 2
    }
    func update(
        table: String, values: [String: StaffJSON], column: String, equals id: String
    ) async throws {}
    func insert(
        table: String, values: [String: StaffJSON], column: String
    ) async throws -> String { "neuf" }
    func upsert(
        table: String, values: [String: StaffJSON], keys: [String], column: String
    ) async throws {}
    func remove(table: String, column: String, equals id: String) async throws {}
}

@Suite("Second facteur")
@MainActor
struct SecondFactorStoreTests {
    private let one = SecondFactor(id: "a", isVerified: true)

    @Test(
        "la forme du code",
        arguments: [
            ("123456", "123456"), (" 123 456 ", "123456"), ("12345", nil), ("1234567", nil),
            ("12345a", nil), ("١٢٣٤٥٦", nil), ("", nil),
        ] as [(String, String?)])
    func codeShape(input: String, expected: String?) {
        #expect(SecondFactorCode.normalised(input) == expected)
    }

    @Test("l'écran suit les clés confirmées et le niveau de la session")
    func screens() async {
        let gateway = FakeMfaGateway()
        let store = SecondFactorStore(gateway: gateway)
        // Une inscription abandonnée ne compte pas comme une clé.
        gateway.keys = [SecondFactor(id: "x", isVerified: false)]
        await store.load()
        #expect(store.screen == .noKey)
        gateway.keys = [one]
        await store.load()
        #expect(store.screen == .challenge([one]))
        gateway.isVerifiedSession = true
        await store.load()
        #expect(store.screen == .active([one]))
    }

    @Test("une lecture en panne ne propose pas d'inscrire une clé")
    func unreadable() async {
        let gateway = FakeMfaGateway()
        gateway.failure = URLError(.notConnectedToInternet)
        let store = SecondFactorStore(gateway: gateway)
        await store.load()
        #expect(store.screen == .failed)
        #expect(store.errorKey == "error.offline")
    }

    @Test("un code mal formé ne part pas")
    func malformedStaysHere() async {
        let gateway = FakeMfaGateway()
        let store = SecondFactorStore(gateway: gateway)
        #expect(await store.verify(factorId: "a", code: "12 34") == false)
        #expect(gateway.sentCodes.isEmpty)
        #expect(store.errorKey == "admin.mfa.badCode")
        #expect(store.messageTick == 1)
    }

    @Test("tout refus du code se dit de la même façon, sauf la panne de réseau")
    func refusedCode() async {
        let gateway = FakeMfaGateway()
        gateway.keys = [one]
        let store = SecondFactorStore(gateway: gateway)
        gateway.failure = OverlearnAuthFailure(code: "mfa_challenge_expired")
        #expect(await store.verify(factorId: "a", code: "123456") == false)
        #expect(store.errorKey == "admin.mfa.badCode")
        gateway.failure = URLError(.timedOut)
        #expect(await store.verify(factorId: "a", code: "123456") == false)
        #expect(store.errorKey == "error.offline")
    }

    @Test("inscrire retire d'abord les inscriptions abandonnées, puis confirme")
    func enrolment() async {
        let gateway = FakeMfaGateway()
        gateway.keys = [SecondFactor(id: "abandon", isVerified: false)]
        let store = SecondFactorStore(
            gateway: gateway, clock: { Date(timeIntervalSince1970: 1) })
        await store.startEnrolling()
        #expect(gateway.removed == ["abandon"])
        #expect(gateway.enrolledNames == ["overlearn-1000"])
        #expect(
            store.screen
                == .enrolling(PendingSecondFactor(id: "neuve", secret: "SECRET-DE-TEST")))
        // Un code refusé garde la clé à l'écran : elle ne se remontre pas.
        #expect(await store.confirmEnrolment(code: "12") == false)
        #expect(
            store.screen
                == .enrolling(PendingSecondFactor(id: "neuve", secret: "SECRET-DE-TEST")))
        #expect(await store.confirmEnrolment(code: "123 456"))
        #expect(gateway.sentCodes == ["123456"])
        #expect(gateway.isVerifiedSession)
    }

    @Test("quitter l'écran oublie le secret")
    func forgets() async {
        let store = SecondFactorStore(gateway: FakeMfaGateway())
        await store.startEnrolling()
        store.forgetSecret()
        #expect(store.screen == .loading)
    }

    @Test("le secret ne s'imprime nulle part")
    func secretIsNotPrinted() {
        let pending = PendingSecondFactor(id: "neuve", secret: "SECRET-DE-TEST")
        var dumped = ""
        dump(pending, to: &dumped)
        for text in ["\(pending)", String(reflecting: pending), dumped] {
            #expect(!text.contains("SECRET-DE-TEST"))
        }
    }

    @Test("retirer une clé exige d'en avoir présenté une")
    func removal() async {
        let gateway = FakeMfaGateway()
        gateway.keys = [one]
        let store = SecondFactorStore(gateway: gateway)
        #expect(await store.remove(factorId: "a") == false)
        #expect(gateway.removed.isEmpty)
        #expect(store.errorKey == "admin.mfa.needsVerification")

        gateway.isVerifiedSession = true
        #expect(await store.remove(factorId: "a"))
        #expect(gateway.removed == ["a"])
        #expect(store.screen == .noKey)

        // Et si le serveur le dit lui-même, la phrase est la même.
        gateway.failure = OverlearnAuthFailure(code: "insufficient_aal")
        #expect(await store.remove(factorId: "a") == false)
        #expect(store.errorKey == "admin.mfa.needsVerification")
    }
}

@Suite("Menu de l'administration")
struct AdminMenuTests {
    @Test("six groupes, vingt-deux entrées, chacune une fois")
    func complete() {
        #expect(AdminMenuGroup.all.count == 6)
        let entries = AdminMenuGroup.all.flatMap(\.entries)
        #expect(entries.count == 22)
        #expect(entries == AdminEntry.allCases)
    }

    @Test("le filtre de rôle du site")
    func roles() {
        func entries(_ role: StaffRole) -> [AdminEntry] {
            AdminMenuGroup.visible(to: role).flatMap(\.entries)
        }
        #expect(entries(.admin) == AdminEntry.allCases)
        #expect(entries(.editor).count == 15)
        #expect(!entries(.editor).contains(.families))
        #expect(entries(.support) == [.families, .security])
        #expect(entries(.tutor) == [.security])
        #expect(AdminMenuGroup.visible(to: .tutor).map(\.labelKey) == ["admin.nav.group.system"])
    }

    @Test("l'écran d'arrivée est la première entrée du rôle")
    func landing() {
        #expect(
            StaffRole.allCases.map(AdminMenuGroup.landing) == StaffRole.allCases.map { role -> AdminEntry in
                switch role {
                case .admin, .editor: return .home
                case .support: return .families
                case .tutor: return .security
                }
            })
    }

    @Test("chaque entrée a son texte français")
    func labels() {
        for key in AdminEntry.allCases.map(\.labelKey) + AdminMenuGroup.all.map(\.labelKey) {
            #expect(BundledFallback.french[key] != nil, "\(key) manque")
        }
    }
}

@Suite("Tableau de bord de l'équipe")
@MainActor
struct DashboardTests {
    private static let coverage = """
        [{"subject_code":"fr","subject_label":{"fr":"Français"},"level_code":"cm2",
          "level_label":{"fr":"CM2"},"sort_order":2,"published_exercises":0,
          "published_resources":0,"draft_exercises":1,"draft_resources":2},
         {"subject_code":"fr","subject_label":{"fr":"Français"},"level_code":"cm1",
          "level_label":{"fr":"CM1"},"sort_order":1,"published_exercises":4,
          "published_resources":1,"draft_exercises":0,"draft_resources":0}]
        """
    private static let journal = """
        [{"id":"1","actor_id":"u-1","action":"status_changed","entity_type":"exercise",
          "entity_id":"ex-1","details":{"title":"  Les homophones ","from":1},
          "occurred_at":"2026-12-05T09:30:00+00:00"},
         {"id":"2","actor_id":null,"action":"setting_changed","entity_type":"setting",
          "entity_id":"max","details":[1,2],"occurred_at":"2026-12-05T09:30:00+00:00"},
         {"id":"3","actor_id":"u-9","action":"status_changed","entity_type":"text",
          "entity_id":"t-1","details":{"title":"  "},
          "occurred_at":"2026-12-05T09:30:00+00:00"}]
        """

    private func store(_ gateway: FakeStaff) -> StaffStore {
        StaffStore(gateway: gateway, auth: FakeMfaGateway())
    }

    @Test("les lectures du site, pour un administrateur")
    func admin() async {
        let staff = store(
            FakeStaff(
                rowsData: Self.journal,
                calls: [
                    "content_coverage": Self.coverage,
                    "staff_list": #"[{"user_id":"u-1","email":"a@b.test","role":"admin"}]"#,
                ]))
        await staff.loadDashboard(role: .admin)
        let data = staff.dashboard
        #expect(staff.hasLoaded)
        #expect(data.totals[.published] == 6)
        #expect(data.coverage?.gaps == 1)
        // L'ordre des colonnes est celui de la base.
        #expect(data.coverage?.levels.map(\.id) == ["cm2", "cm1"])
        #expect(data.coverage?.cell(subject: "fr", level: "cm2")?.waiting == 3)
        #expect(data.activity?.map(\.subject) == ["Les homophones", "max", "t-1"])
        #expect(data.activity.map { $0.map(data.actor(of:)) } == ["a@b.test", nil, "u-9"])
    }

    @Test("un refus n'est pas un zéro")
    func refusalIsNotZero() async {
        let staff = store(FakeStaff(refusedCounts: [.draft]))
        await staff.loadDashboard(role: .admin)
        #expect(staff.dashboard.totals[.draft] == nil)
        #expect(staff.dashboard.totals[.review] == 6)
        #expect(staff.dashboard.counts[.exercise]?[.draft] == 2)
        #expect(staff.dashboard.coverage == nil)
    }

    @Test("un éditeur ne demande ni le journal ni l'équipe")
    func editor() async {
        let staff = store(FakeStaff(rowsData: Self.journal))
        await staff.loadDashboard(role: .editor)
        #expect(staff.dashboard.activity == nil)
        #expect(staff.dashboard.people.isEmpty)
    }
}

@Suite("Briques de l'administration")
struct StaffBlocksTests {
    @Test("les transitions du site")
    func transitions() {
        let free = WorkflowSettings()
        let reviewed = WorkflowSettings(reviewRequired: true, publishRoles: ["admin"])
        #expect(free.transitions(from: .draft, role: .editor) == [.review, .published])
        #expect(reviewed.transitions(from: .draft, role: .admin) == [.review])
        #expect(reviewed.transitions(from: .review, role: .editor) == [.draft])
        #expect(free.transitions(from: .review, role: .editor) == [.published, .draft])
        #expect(free.transitions(from: .published, role: .editor) == [.draft])
        #expect(free.transitions(from: .published, role: .admin) == [.draft, .archived])
        #expect(free.transitions(from: .archived, role: .admin) == [.draft])
    }

    @Test("le bouton d'une transition")
    func transitionLabels() {
        #expect(
            TransitionAction(from: .published, to: .draft).labelKey == "admin.action.unpublish")
        #expect(TransitionAction(from: .review, to: .draft).labelKey == "admin.action.draft")
        #expect(TransitionAction(from: .published, to: .archived).isDestructive)
    }

    @Test("les réglages du circuit, et leur repli")
    func workflowSettings() async throws {
        let rows = """
            [{"key":"content_review_required","value":true},
             {"key":"content_publish_roles","value":["admin"]},
             {"key":"max_children_per_account","value":2}]
            """
        #expect(
            try await FakeStaff(rowsData: rows).workflowSettings()
                == WorkflowSettings(reviewRequired: true, publishRoles: ["admin"]))
        #expect(try await FakeStaff().workflowSettings() == WorkflowSettings())
    }

    @Test("le motif de publication vient de la base")
    func blocker() async throws {
        let blocked = FakeStaff(calls: ["content_publish_check": #""il manque l'explication""#])
        #expect(
            try await blocked.publishBlocker(.exercise, id: "ex-1") == "il manque l'explication")
        let free = FakeStaff(calls: ["content_publish_check": "null"])
        #expect(try await free.publishBlocker(.exercise, id: "ex-1") == nil)
    }

    @Test("un refus garde la saisie et désigne le champ")
    func formKeepsValues() {
        var form = StaffForm(["title": "Ancien"])
        #expect(!form.isDirty)
        form["title"] = "Nouveau"
        form["body"] = "Long texte"
        form.refuse("error.generic", fields: ["title": "error.OL031", "body": "error.OL031"])
        #expect(form["title"] == "Nouveau")
        #expect(form["body"] == "Long texte")
        form["title"] = "Corrigé"
        #expect(form.fieldErrors == ["body": "error.OL031"])
        form.refuse("error.generic")
        #expect(form.revision == 2)
        form.accept()
        #expect(!form.isDirty && form.messageKey == nil)
    }

    @Test("une langue vidée est retirée, les autres restent")
    func localisedEdit() {
        let text = ["fr": "Bonjour", "en": "Hello"]
        #expect(LocalisedEdit.write(text, .en, "  ") == ["fr": "Bonjour"])
        #expect(LocalisedEdit.write(nil, .fr, " Salut ") == ["fr": "Salut"])
        #expect(LocalisedEdit.read(["fr": "Bonjour"], .en) == "")
    }

    @Test("les filtres absents ne partent pas")
    func filters() {
        #expect(ContentFilters().columns.isEmpty)
        #expect(
            ContentFilters(status: .draft, levelCode: "cm1").columns
                == ["status": "draft", "level_code": "cm1"])
        let query = AdminListQuery(table: "exercises", columns: "id")
        #expect(query.isTruncated(shown: 200))
        #expect(!query.isTruncated(shown: 199))
    }
}
