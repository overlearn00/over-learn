import Foundation
import Testing

@testable import OverlearnKit

/// Ce que ces règles décident, sans base ni écran (lot A5). Mêmes cas que sur Android.
private func decoded<T: Decodable>(_ json: String, as type: T.Type = T.self) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))
}

private func filled(_ form: StaffForm, _ values: [String: String]) -> StaffForm {
    var form = form
    for (field, value) in values { form[field] = value }
    return form
}

/// La phrase du refus, ou `nil` quand la saisie passe.
private func refusal<T>(_ body: () throws -> T) -> ContentRefusal? {
    do {
        _ = try body()
        return nil
    } catch { return error as? ContentRefusal }
}

@Suite("Réglages du produit")
struct ProductSettingTests {
    private func setting(_ editor: String, _ value: String = "null") throws -> ProductSetting {
        try decoded(#"{"key":"k","value":\#(value),"description":null,"editor":\#(editor)}"#)
    }

    @Test("un réglage inconnu, en lecture seule ou une image ne se modifie pas")
    func editable() throws {
        #expect(try setting(#"{"kind":"int"}"#).isEditable)
        #expect(try !setting(#"{"kind":"int","readonly":true}"#).isEditable)
        #expect(try !setting(#"{"kind":"media"}"#).isEditable)
        let unknown = try setting(#"{"kind":"couleur","min":"bas"}"#, #""rouge""#)
        #expect(unknown.kind == nil && !unknown.isEditable && unknown.isDescribed)
        #expect(unknown.shown == "rouge")
        #expect(unknown.minimum == nil)
        #expect(try !setting("null").isDescribed)
        #expect(try setting(#"{"kind":"int"}"#).group == "contenu")
    }

    @Test("les bornes viennent de la base, et c'est elle qui refuse")
    func bounds() throws {
        let bounded = try setting(#"{"kind":"int","min":1,"max":10}"#, "5")
        #expect(bounded.minimum == 1 && bounded.maximum == 10)
        #expect(bounded.typed == "5")
        #expect(bounded.read(" 99 ") == .integer(99))
        #expect(bounded.read("4.9") == .integer(4))
        for typed in ["", "dix", "9999999999999999999999"] { #expect(bounded.read(typed) == nil) }
    }

    @Test("une adresse vide est une valeur, un texte vide n'en est pas une")
    func empty() throws {
        #expect(try setting(#"{"kind":"email"}"#).read("  ") == .text(""))
        #expect(try setting(#"{"kind":"text"}"#).read("  ") == nil)
        #expect(try setting(#"{"kind":"enum","options":["a"]}"#).read("") == nil)
        #expect(try setting(#"{"kind":"bool"}"#).read("1") == .bool(true))
        #expect(try setting(#"{"kind":"bool"}"#).read("") == .bool(false))
    }

    @Test("l'administrateur reste toujours dans les rôles")
    func roles() throws {
        let roles = try setting(
            #"{"kind":"roles","options":["admin","editor","support"]}"#, #"["admin","editor"]"#)
        #expect(roles.typed == "editor")
        #expect(roles.offeredRoles == ["editor", "support"])
        #expect(roles.read("") == .list([.text("admin")]))
        let two = ProductSetting.toggling("support", true, in: roles.typed)
        #expect(roles.read(two) == .list([.text("admin"), .text("editor"), .text("support")]))
        #expect(ProductSetting.toggling("support", false, in: two) == roles.typed)
        // Un rôle que la base ne propose pas ne part pas.
        #expect(roles.read("tutor") == .list([.text("admin")]))
    }

    @Test("enregistrer un réglage ne perd pas les autres")
    func rebase() {
        var form = filled(StaffForm(["a": "1", "b": "2"]), ["a": "10", "b": "20"])
        form.accept("a")
        #expect(!form.isDirty("a") && form.isDirty("b"))
        form.rebase(["a": "10", "b": "3"])
        #expect(form["a"] == "10" && form["b"] == "20" && form.isDirty("b"))
        form.revert()
        #expect(form["b"] == "3" && !form.isDirty)
    }
}

@Suite("Textes légaux")
struct LegalVersionTests {
    private func version(
        _ id: String = "1", _ type: String = "terms", body: String = "Corps",
        published: String = "null"
    ) throws -> LegalVersion {
        try decoded(
            """
            {"id":"\(id)","doc_type":"\(type)","version":"cgu-2","published_at":\(published),
             "title":{"fr":"Titre","en":"Title"},"body":{"fr":"\(body)","en":"Body"}}
            """)
    }

    @Test("corriger un texte légal garde ses autres langues")
    func languages() throws {
        let draft = try version()
        let form = filled(StaffForm(LegalForm.edit(draft)), [LegalForm.title: "Nouveau"])
        #expect(
            try LegalForm.patch(form, current: draft) == [
                "title": .object(["fr": .text("Nouveau"), "en": .text("Title")]),
                "body": .object(["fr": .text("Corps"), "en": .text("Body")]),
            ])
    }

    @Test("une version sans identifiant ou sans texte est refusée")
    func refusals() {
        let blank = StaffForm(LegalForm.edit(nil))
        #expect(
            refusal { try LegalForm.patch(blank, current: nil) }?.messageKey == "admin.error.slug")
        let named = filled(blank, [LegalForm.version: "cgu-3"])
        let refused = refusal { try LegalForm.patch(named, current: nil) }
        #expect(refused?.messageKey == "admin.error.frRequired")
        #expect(refused?.fields.keys.sorted() == ["body", "title"])
    }

    @Test("un brouillon changé entre-temps n'est plus celui qui a été montré")
    func changed() throws {
        let draft = try version()
        #expect(try draft.isStill(version()))
        #expect(try !draft.isStill(version(body: "Autre")))
        #expect(try !draft.isStill(version(published: #""2026-12-26T10:00:00Z""#)))
        let ranked = try LegalVersion.grouped([
            version("b", "privacy"), version("a"), version("c"), version("d", "autre"),
        ])
        #expect(ranked.map(\.id) == ["a", "c", "b", "d"])
    }
}

@Suite("Formules d'abonnement")
struct SubscriptionPlanTests {
    private func plan(_ id: String = "1", rank: Int = 0) throws -> SubscriptionPlan {
        try decoded(
            """
            {"id":"\(id)","code":"mensuel","sort_order":\(rank),"is_active":true,"is_demo":false,
             "name":{"fr":"Mensuel","en":"Monthly","ar":"شهري"},
             "features":{"fr":["Un","Deux"],"ar":["واحد"]},"amount_cents":990,"currency":"EUR",
             "billing_interval":"month","trial_days":0,"stripe_lookup_key":"mensuel_v1",
             "stripe_price_id":null}
            """)
    }

    @Test(
        "un montant se lit en centimes, sans flottant",
        arguments: [
            ("9,90", 990), ("9.90", 990), ("9,9", 990), ("12", 1200), (" 0,29 ", 29),
            ("1 234,56", 123_456), ("1\u{A0}234,56", 123_456), ("1\u{202F}234,56", 123_456),
            ("\u{FEFF}9,90", 990), ("19,99", 1999), ("0", 0),
        ])
    func amount(typed: String, cents: Int) {
        #expect(TypedAmount(typed) == .cents(cents))
    }

    @Test(
        "un montant illisible n'est jamais deviné",
        arguments: ["9,999", "1,234.56", "-1", "9,", ",5", "9 €", "dix", "99999999999", "١٢"])
    func unreadable(typed: String) {
        #expect(TypedAmount(typed) == .unreadable)
    }

    @Test("un montant vide est à décider, un montant écrit se relit")
    func roundTrip() {
        #expect(TypedAmount(" \u{A0} ") == .undecided)
        #expect(TypedAmount.typed(123_405, .fr) == "1234,05")
        #expect(TypedAmount.typed(5, .en) == "0.05")
        for cents in [0, 5, 990, 123_405] {
            for locale in OverlearnLocale.allCases {
                #expect(TypedAmount(TypedAmount.typed(cents, locale)) == .cents(cents))
            }
        }
    }

    @Test("une formule relue s'écrit sans perdre une langue que l'écran ne montre pas")
    func languages() throws {
        let plan = try plan()
        let form = StaffForm(PlanForm.edit(plan, .fr))
        #expect(form[PlanForm.amount] == "9,90")
        #expect(form[PlanForm.features(.fr)] == "Un\nDeux")
        let values = try PlanForm.patch(
            filled(form, [PlanForm.features(.fr): " Un \n\nTrois"]), current: plan)
        #expect(
            values["features"]
                == .object([
                    "fr": .list([.text("Un"), .text("Trois")]), "ar": .list([.text("واحد")]),
                ]))
        #expect(values["name"]?["ar"] == .text("شهري"))
        #expect(values["amount_cents"] == .integer(990))
        // Le rang ne change pas en corrigeant.
        #expect(values["sort_order"] == nil)
    }

    @Test("chaque refus d'une formule, dans l'ordre du site")
    func refusals() throws {
        let plan = try plan()
        let right = StaffForm(PlanForm.edit(plan, .fr))
        func key(_ field: String, _ value: String) -> String? {
            refusal { try PlanForm.patch(filled(right, [field: value]), current: plan) }?
                .messageKey
        }
        #expect(key(PlanForm.code, "Mon Code") == "admin.error.slug")
        #expect(key(PlanForm.name(.fr), " ") == "admin.error.frRequired")
        #expect(key(PlanForm.amount, "9,999") == "admin.plans.error.amount")
        #expect(key(PlanForm.trialDays, "91") == "admin.plans.error.trial")
        #expect(key(PlanForm.trialDays, "-1") == "admin.plans.error.trial")
        #expect(key(PlanForm.trialDays, "") == nil)
        #expect(key(PlanForm.lookupKey, "ab") == "admin.plans.error.lookup")
        #expect(key(PlanForm.lookupKey, "") == nil)
        #expect(key(PlanForm.amount, "") == "admin.plans.error.activeNeedsAmount")
        let undecided = filled(right, [PlanForm.amount: "", PlanForm.isActive: ""])
        #expect(try PlanForm.patch(undecided, current: plan)["amount_cents"] == .null)
    }

    @Test("déplacer échange deux rangs, et départage d'abord les rangs égaux")
    func move() throws {
        func moved(_ ranks: [Int], _ id: String, up isUp: Bool) throws -> [String] {
            let plans = try zip(["a", "b", "c", "d"], ranks).map { try plan($0, rank: $1) }
            return SubscriptionPlan.move(plans, id, up: isUp).map { "\($0.id)\($0.rank)" }
        }
        #expect(try moved([1, 5, 9], "b", up: true) == ["b1", "a5"])
        #expect(try moved([0, 0, 0], "a", up: false) == ["a1", "c2"])
        #expect(try moved([1, 2], "a", up: true).isEmpty)
        #expect(try moved([1, 2], "b", up: false).isEmpty)
        #expect(try moved([1, 2], "z", up: true).isEmpty)
    }
}

@Suite("Familles, équipe et simulation")
struct FollowUpFormTests {
    @Test("un dossier de famille se lit, et une famille absente aussi")
    func family() throws {
        let record: FamilyRecord = try decoded(
            """
            {"parent_id":"p","display_name":null,"locale":"fr","is_test_account":false,
             "created_at":"2026-01-02T03:04:05Z","consent_is_current":true,
             "subscription_status":"trialing",
             "children":[{"first_name":"Enfant","level_code":"cm1"}]}
            """)
        #expect(record.statusKey == "billing.status.trialing")
        #expect(record.consentKey == "admin.families.consent.ok")
        #expect(record.createdAt != nil && !record.isTestAccount)
        #expect(record.children.map(\.levelCode) == ["cm1"])
        #expect(try decoded("null", as: FamilyRecord?.self) == nil)
    }

    @Test("une invitation nomme un rôle, jamais choisi d'avance")
    func invitation() throws {
        let blank = StaffForm(InvitationForm.blank)
        #expect(
            refusal { try InvitationForm.request(blank) }?.messageKey == "auth.error.invalidEmail")
        let addressed = filled(blank, [InvitationForm.email: " a@exemple.test "])
        #expect(refusal { try InvitationForm.request(addressed) }?.messageKey == "common.required")
        #expect(
            try InvitationForm.request(filled(addressed, [InvitationForm.role: "editor"]))
                == ["email": .text("a@exemple.test"), "role": .text("editor")])
        #expect(Set(InvitationForm.roles) == Set(StaffRole.allCases))
    }

    @Test("l'avertissement du dernier administrateur")
    func lastAdmin() {
        let admin = StaffMember(userId: "ab-1", email: nil, role: "admin")
        let editor = StaffMember(userId: "2", email: nil, role: "editor")
        #expect(InvitationForm.hasLastAdmin([admin, editor]))
        #expect(!InvitationForm.hasLastAdmin([admin, admin]))
        #expect(admin.name == "ab-1")
        #expect(admin.isSame(as: "AB-1") && !admin.isSame(as: "2"))
    }

    @Test("les domaines de test s'écrivent en phrase")
    func domains() throws {
        let tools: SimulationTools = try decoded(
            #"{"enabled":true,"email_domains":"a.test, b.test,,c.test"}"#)
        #expect(tools.emailDomains == ["a.test", "b.test", "c.test"])
        #expect(OverlearnFormat.list(tools.emailDomains, .fr) == "a.test, b.test ou c.test")
    }

    @Test("des jours aux secondes, et retour")
    func offset() {
        #expect(TestOffset.seconds("7") == 604_800)
        #expect(TestOffset.seconds("0,5") == 43_200)
        #expect(TestOffset.seconds(" -1 ") == -86_400)
        for typed in ["", " ", "sept", "1,2,3", "99999999", "1e999999999"] {
            #expect(TestOffset.seconds(typed) == nil, "\(typed)")
        }
        #expect(TestOffset.typed(604_800) == "7")
        #expect(TestOffset.typed(43_200) == "0.5")
        #expect(TestOffset.typed(0) == "0")
        #expect(TestOffset.typed(864_000) == "10")
        #expect(TestOffset.rounded(28_800) == 0.33)
        for seconds in [1, 28_800, 100_000, -5_000] {
            #expect(TestOffset.seconds(TestOffset.typed(seconds)) == seconds)
        }
    }

    @Test("autant de lignes d'enfant que l'offre en permet, trois au plus")
    func rows() {
        #expect([nil, 0, 8].map(TestFamilyForm.rows) == [2, 1, 3])
    }

    @Test("le formulaire de famille ne porte ni mot de passe ni code")
    func noSecret() {
        let fields = TestFamilyForm.blank(3).keys
        #expect(!fields.contains(TestFamilyForm.password) && !fields.contains(TestFamilyForm.pin))
    }

    @Test("une famille de test, et chacun de ses refus")
    func testFamily() throws {
        let secret = String(repeating: "x", count: 10)
        let code = String(repeating: "0", count: 4)
        let right = filled(
            StaffForm(TestFamilyForm.blank(2)),
            [
                TestFamilyForm.name: "Famille", TestFamilyForm.email: "a@exemple.test",
                TestFamilyForm.childName(2): "Enfant", TestFamilyForm.childLevel(2): "cm1",
            ])
        func key(
            _ changes: [String: String] = [:], password: String? = nil, pin: String? = nil
        ) -> String? {
            refusal {
                try TestFamilyForm.request(
                    filled(right, changes), rows: 2, password: password ?? secret,
                    pin: pin ?? code)
            }?.messageKey
        }
        #expect(key() == nil)
        #expect(key([TestFamilyForm.name: ""]) == "common.required")
        #expect(key([TestFamilyForm.email: "a"]) == "auth.error.invalidEmail")
        #expect(key(password: "court") == "auth.error.weakPassword")
        #expect(key(password: String(repeating: "é", count: 40)) == "error.generic")
        #expect(key(pin: "12a4") == "admin.simulation.create.pin.hint")
        #expect(key([TestFamilyForm.childName(2): ""]) == "admin.simulation.noChild")
        #expect(key([TestFamilyForm.childLevel(2): ""]) == "common.required")

        let body = try TestFamilyForm.request(right, rows: 2, password: secret, pin: code)
        #expect(
            body["children"]
                == .list([.object(["first_name": .text("Enfant"), "level_code": .text("cm1")])]))
        // Le code garde ses zéros : il part en texte.
        #expect(body["pin"] == .text(code))
    }

    @Test("le détail d'une action, dans l'ordre du site")
    func journal() throws {
        func detail(_ details: String) throws -> AuditEntry.Detail? {
            try decoded(#"{"id":"1","action":"x","details":\#(details)}"#, as: AuditEntry.self)
                .detail
        }
        #expect(
            try detail(#"{"from":"draft","to":"published","role":"admin"}"#)
                == .change(from: "draft", to: "published"))
        #expect(
            try detail(#"{"from":5,"to":["admin","editor"]}"#)
                == .change(from: "5", to: "admin, editor"))
        #expect(try detail(#"{"role":"editor"}"#) == .value("editor"))
        #expect(try detail(#"{"version":"cgu-2"}"#) == .value("cgu-2"))
        #expect(try detail(#"{"revision":3}"#) == .revision(3))
        for silent in [#"{"title":"Un titre"}"#, "null", "[1,2]"] {
            #expect(try detail(silent) == nil)
        }
    }
}
