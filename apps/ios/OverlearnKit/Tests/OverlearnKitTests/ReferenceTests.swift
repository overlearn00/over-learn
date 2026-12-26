import Foundation
import Testing

@testable import OverlearnKit

/**
 MATIÈRES, NIVEAUX, THÈMES, BADGES, AVATAR, TEXTES D'INTERFACE, QUESTIONS ET SITE
 (lot A3) : ce qui part à la base, et ce qui est refusé avant de partir.

 Les mêmes cas que `ReferentielsTest` sur Android.
 */
private func decode<T: Decodable>(_ json: String, as type: T.Type = T.self) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))
}

private func item(_ json: String) throws -> ReferenceItem { try decode(json) }
private func json(_ text: String) throws -> StaffJSON { try decode(text) }

private func filled(_ form: StaffForm, _ fields: [String: String]) -> StaffForm {
    var form = form
    for (field, value) in fields { form[field] = value }
    return form
}

/// Ce qui part quand on ouvre cette ligne, qu'on tape ces champs et qu'on enregistre.
private func edited(
    _ list: ReferenceList, _ item: ReferenceItem?, _ fields: [String: String]
) throws -> StaffJSON {
    .object(
        try ReferenceForm.patch(
            list, filled(ReferenceForm.edit(list, item), fields), current: item))
}

private func refusal(
    _ list: ReferenceList, _ fields: [String: String]
) -> ContentRefusal? {
    do {
        _ = try edited(list, nil, fields)
        return nil
    } catch {
        return error as? ContentRefusal
    }
}

@Suite("Matières et niveaux")
struct SubjectFormTests {
    private func maths() throws -> ReferenceItem {
        try item(
            """
            {"code":"maths","label":{"fr":"Mathématiques","en":"Maths","ar":"رياضيات"},
             "short_label":{"fr":"Maths","en":"Maths"},"sort_order":3,"is_active":true}
            """)
    }

    @Test("une matière garde ses autres langues")
    func otherLanguages() throws {
        #expect(
            try edited(.subjects, maths(), ["label": " Les maths "])
                == json(
                    """
                    {"label":{"fr":"Les maths","en":"Maths","ar":"رياضيات"},
                     "short_label":{"fr":"Maths","en":"Maths"},"sort_order":3,"is_active":true}
                    """))
    }

    /// `{"en":"Maths"}` seul serait refusé par la base, comme une chaîne vide.
    @Test("un libellé court vidé est retiré en entier")
    func emptiedShortLabel() throws {
        #expect(try edited(.subjects, maths(), ["short_label": "  "])["short_label"] == .null)
    }

    @Test(
        "un rang se tronque, et n'est jamais une erreur",
        arguments: [("7", 7), (" 2.9 ", 2), ("", 0), ("abc", 0), ("nan", 0)])
    func rank(typed: String, expected: Int) throws {
        #expect(
            try edited(.subjects, maths(), ["sort_order": typed])["sort_order"]
                == .integer(expected))
        // Un nombre démesuré ne doit pas arrêter l'application.
        #expect(try edited(.subjects, maths(), ["sort_order": "1e40"])["sort_order"] != nil)
    }

    @Test("un niveau ne fait que s'ouvrir et se fermer")
    func level() throws {
        let cp = try item(
            #"{"code":"cp","label":{"fr":"CP"},"cycle":"primaire","sort_order":1,"is_active":true}"#)
        #expect(
            try edited(.levels, cp, ["is_active": ReferenceField.checked(false)])
                == .object(["is_active": .bool(false)]))
    }

    @Test("un compte sans réponse n'est pas zéro")
    func counts() throws {
        let coverage: [CoverageRow] = try decode(
            """
            [{"subject_code":"francais","level_code":"cp","published_exercises":2,
              "published_resources":1,"draft_exercises":1,"draft_resources":0},
             {"subject_code":"maths","level_code":"cp","published_exercises":3,
              "published_resources":0,"draft_exercises":0,"draft_resources":4}]
            """)
        let read = LevelCounts(
            coverage: coverage, children: [LevelChildren(levelCode: "cp", children: 4)])
        #expect(read.content("cp") == LevelContent(exercises: 5, resources: 1, waiting: 5))
        #expect(read.children("cp") == 4)
        // La base a répondu, et n'a personne à ce niveau.
        #expect(read.children("ce1") == 0)

        let silent = LevelCounts()
        #expect(silent.content("cp") == nil && silent.children("cp") == nil)

        let closed = try item(#"{"code":"cp","is_active":false}"#)
        #expect(read.isPublishedForNobody(closed))
        #expect(!read.isPublishedForNobody(try item(#"{"code":"cp","is_active":true}"#)))
        #expect(!read.isPublishedForNobody(try item(#"{"code":"ce1","is_active":false}"#)))
        #expect(!silent.isPublishedForNobody(closed))
    }
}

@Suite("Thèmes")
struct ThemeFormTests {
    private let sea = ["identifier": "la-mer", "label": "La mer", "sort_order": "4"]

    @Test("un thème se crée avec son identifiant")
    func creation() throws {
        #expect(
            try edited(.themes, nil, sea)
                == json(
                    #"{"slug":"la-mer","label":{"fr":"La mer"},"sort_order":4,"description":null}"#))
        #expect(
            refusal(.themes, sea.merging(["identifier": "La mer"]) { $1 })
                == ContentRefusal("admin.error.slug", ["identifier": "admin.error.slug"]))
        #expect(
            refusal(.themes, sea.merging(["label": " "]) { $1 })
                == ContentRefusal("admin.error.frRequired", ["label": "common.required"]))
    }

    @Test("l'identifiant ne repart pas, et la description se retire")
    func edition() throws {
        let city = try item(
            """
            {"slug":"ville","label":{"fr":"La ville"},
             "description":{"fr":"Rues","en":"Streets"},
             "sort_order":1,"is_active":true,"status":"published"}
            """)
        #expect(
            try edited(.themes, city, ["description": ""])
                == json(
                    #"{"label":{"fr":"La ville"},"description":null,"sort_order":1,"is_active":true}"#
                ))
    }
}

@Suite("Badges")
struct BadgeFormTests {
    private let new = [
        "identifier": "premier-pas", "label": "Premier pas",
        "description": "Réponds juste une fois.",
    ]

    private func rule(_ fields: [String: String]) throws -> StaffJSON? {
        try edited(.badges, nil, new.merging(fields) { $1 })["rule"]
    }

    @Test("chaque genre n'envoie que ses champs")
    func kinds() throws {
        let all = [
            "rule_count": "7", "rule_without_hints": ReferenceField.checked(true),
            "rule_subject": "maths", "rule_threshold": "90", "rule_min_answers": "20",
        ]
        func rule(_ kind: String) throws -> StaffJSON? {
            try self.rule(all.merging(["rule_kind": kind]) { $1 })
        }
        #expect(
            try self.rule(all)
                == json(
                    #"{"type":"correct_answers","count":7,"without_hints":true,"subject_code":"maths"}"#
                ))
        #expect(try rule("streak_days") == json(#"{"type":"streak_days","count":7}"#))
        #expect(
            try rule("subject_mastery")
                == json(
                    """
                    {"type":"subject_mastery","subject_code":"maths","threshold_pct":90,
                     "min_answers":20}
                    """))
        // Les valeurs proposées : une bonne réponse, avec ou sans indice, partout.
        #expect(try self.rule([:]) == json(#"{"type":"correct_answers","count":1}"#))
    }

    @Test("un taux de réussite demande sa matière")
    func mastery() {
        #expect(
            refusal(.badges, new.merging(["rule_kind": "subject_mastery"]) { $1 })
                == ContentRefusal("common.required", ["rule_subject": "common.required"]))
    }

    @Test("la condition se dit en une phrase")
    func sentences() throws {
        func sentence(_ rule: String) throws -> BadgeRule.Sentence? {
            BadgeRule.sentence(try json(rule)) { $0 == "maths" ? "Maths" : $0 }
        }
        #expect(
            try sentence(#"{"type":"streak_days","count":3}"#)
                == BadgeRule.Sentence(sentenceKey: "badge.rule.streak", vars: ["count": 3]))
        #expect(
            try sentence(
                """
                {"type":"subject_mastery","subject_code":"maths","threshold_pct":80,
                 "min_answers":10}
                """)
                == BadgeRule.Sentence(
                    sentenceKey: "badge.rule.mastery",
                    vars: ["pct": 80, "subject": "Maths", "min": 10]))
        #expect(
            try sentence(#"{"type":"correct_answers","count":5,"without_hints":true}"#)
                == BadgeRule.Sentence(
                    sentenceKey: "badge.rule.correctNoHints", vars: ["count": 5]))
        let limited = #"{"type":"correct_answers","count":5,"subject_code":"maths"}"#
        #expect(
            try sentence(limited)
                == BadgeRule.Sentence(sentenceKey: "badge.rule.correct", vars: ["count": 5]))
        #expect(BadgeRule.unspokenSubject(try json(limited)) == "maths")
        #expect(try sentence(#"{"type":"inconnu","count":5}"#) == nil)
        #expect(BadgeRule.sentence(nil) { $0 } == nil)
    }

    /// Une condition que l'écran ne sait pas dire n'est pas remplacée en silence.
    @Test("renommer un badge sans condition ne lui en donne pas")
    func decorative() throws {
        let gold = try item(
            """
            {"code":"or","label":{"fr":"Or"},"description":{"fr":"Bravo"},"icon_name":"medal",
             "status":"draft","sort_order":1,"rule":null}
            """)
        #expect(gold.rule == nil)
        let patch = try edited(.badges, gold, ["label": "Argent", "icon_name": ""])
        #expect(patch["rule"] == nil)
        // Une icône vidée n'est pas envoyée ; une nouvelle prend l'étoile.
        #expect(patch["icon_name"] == nil)
        #expect(try edited(.badges, nil, new)["icon_name"] == .text("star"))
    }
}

@Suite("Questions fréquentes")
struct QuestionFormTests {
    @Test("une question demande son français, et part sans rang")
    func creation() throws {
        #expect(ReferenceForm.nextRank(after: nil) == 10)
        #expect(ReferenceForm.nextRank(after: 60) == 70)
        #expect(
            try edited(.faq, nil, ["question_fr": "Combien ?", "answer_fr": "Rien."])
                == json(#"{"question":{"fr":"Combien ?"},"answer":{"fr":"Rien."}}"#))
        #expect(
            refusal(.faq, ["question_fr": "Combien ?"])
                == ContentRefusal("admin.error.frRequired", ["answer_fr": "common.required"]))
    }

    @Test("une question garde la langue que l'écran ne montre pas")
    func otherLanguages() throws {
        let question = try item(
            """
            {"id":"q1","question":{"fr":"Qui ?","en":"Who?","ar":"من؟"},
             "answer":{"fr":"Nous.","en":"Us."},"sort_order":10,"status":"published"}
            """)
        #expect(question.languages == [.fr, .en])
        #expect(
            try edited(.faq, question, ["question_fr": "Qui êtes-vous ?", "question_en": ""])
                == json(
                    """
                    {"question":{"fr":"Qui êtes-vous ?","ar":"من؟"},
                     "answer":{"fr":"Nous.","en":"Us."}}
                    """))
    }
}

@Suite("Textes d'interface et site")
struct SiteContentTests {
    @Test(
        "une recherche garde sa ponctuation entière",
        arguments: [
            (" Bonjour, (toi) ", #"%Bonjour, (toi)%"#), (#"dit "oui""#, #"%dit \"oui\"%"#),
            (#"a\b"#, #"%a\\b%"#),
        ])
    func search(typed: String, pattern: String) {
        #expect(
            InterfaceTexts.search(typed, .fr).search?.condition
                == "key.ilike.\"\(pattern)\",value.ilike.\"\(pattern)\"")
    }

    @Test("une recherche vide montre les soixante premiers")
    func emptySearch() {
        let query = InterfaceTexts.search("  ", .en)
        #expect(query.search == nil && query.filters == ["lang": "en"])
        #expect(query.isTruncated(shown: 60) && !query.isTruncated(shown: 59))
    }

    @Test("chaque texte du site va dans sa page")
    func groups() throws {
        let all: [InterfaceText] = try [
            "auth.signInTitle", "demo.start", "legal.terms", "parent.home", "site.cta.title",
            "site.faqTitle", "site.pricing.year", "welcome.intro", "welcome.promise.1",
        ].map { try decode(#"{"key":"\#($0)","value":"x"}"#) }
        let found = SiteGroup.allCases.map { group in group.texts(all).map(\.key) }
        #expect(
            found == [
                ["site.cta.title", "welcome.intro"], ["welcome.promise.1"], [],
                ["site.pricing.year"], ["legal.terms"], ["demo.start"], ["auth.signInTitle"],
            ])
    }

    @Test("le bandeau se choisit par un administrateur, parmi les images publiées")
    func hero() throws {
        #expect(StaffRole.allCases.filter(SiteHero.canChoose) == [.admin])
        let images: [AdminMedia] = try decode(
            """
            [{"id":"1","path":"a.png","alt":{"fr":"Une classe"},"status":"published"},
             {"id":"2","path":"b.png","alt":null,"status":"draft"}]
            """)
        #expect(SiteHero.refusalKey("", among: images) == nil)
        #expect(SiteHero.refusalKey("1", among: images) == nil)
        #expect(SiteHero.refusalKey("2", among: images) == "admin.site.error.heroDraft")
        #expect(SiteHero.refusalKey("3", among: images) == "error.OL034")
        #expect(SiteHero.choices(images, current: "").map(\.id) == ["1"])
        // Dépubliée depuis, l'image en place reste nommée.
        #expect(SiteHero.choices(images, current: "2").map(\.id) == ["1", "2"])
    }
}

@Suite("Écritures et longues lectures")
struct StaffWriteTests {
    /// Un serveur qui coupe à deux cents, plus tôt que ce qu'on demande.
    private struct LongTable: StaffGateway {
        let total: Int

        func rows(_ query: AdminListQuery) async throws -> Data {
            let end = min(query.offset + min(query.limit, 200), total)
            let rows = (query.offset..<end).map { ["key": "cle.\($0)", "value": "x"] }
            return try JSONEncoder().encode(rows)
        }
        func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
            Data()
        }
        func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int { 0 }
        func update(
            table: String, values: [String: StaffJSON], column: String, equals id: String
        ) async throws {}
        func insert(
            table: String, values: [String: StaffJSON], column: String
        ) async throws -> String { "" }
        func upsert(
            table: String, values: [String: StaffJSON], keys: [String], column: String
        ) async throws {}
        func remove(table: String, column: String, equals id: String) async throws {}
    }

    @Test("plus de mille textes se lisent tous")
    func everyRow() async throws {
        let texts: [InterfaceText] = try await LongTable(total: 1187)
            .everyRow(InterfaceTexts.every(.fr))
        #expect(texts.count == 1187 && texts.last?.key == "cle.1186")
    }

    @Test("une écriture qui ne change aucune ligne est un refus")
    func zeroRows() throws {
        #expect(
            try StaffWrite.identifier(in: Data(#"[{"slug":"ville"}]"#.utf8), column: "slug")
                == "ville")
        #expect(throws: OverlearnRequestFailure(errorKey: "error.forbidden")) {
            try StaffWrite.identifier(in: Data("[]".utf8), column: "slug")
        }
    }

    @Test("chaque liste se lit dans son ordre, et une ligne par son identifiant")
    func queries() {
        #expect(ReferenceList.avatar.query.order == "category")
        #expect(ReferenceList.avatar.query.then == "sort_order")
        #expect(ReferenceList.faq.query.then == "id")
        #expect(ReferenceList.themes.query(id: "ville").filters == ["slug": "ville"])
        #expect(ReferenceList.allCases.filter { !$0.canEdit } == [.avatar])
        #expect(ReferenceList.allCases.filter(\.canCreate) == [.themes, .badges, .faq])
    }
}

@Suite("Écrans de référence")
@MainActor
struct ReferenceStoreTests {
    private func makeGateway() -> RecordingStaff {
        let gateway = RecordingStaff()
        gateway.tables = [
            "themes":
                #"[{"slug":"ville","label":{"fr":"La ville"},"sort_order":1,"is_active":true,"status":"draft"}]"#,
            "faq_items":
                #"[{"id":"q1","question":{"fr":"Qui ?"},"answer":{"fr":"Nous."},"sort_order":60,"status":"draft"}]"#,
            "ui_strings": #"[{"key":"common.save","value":"Enregistrer","context":null}]"#,
            "media": #"[{"id":"m1","path":"a.png","alt":null,"status":"draft"}]"#,
        ]
        gateway.functions["ui_strings_missing"] = #"[{"key":"nav.home","french":"Accueil"}]"#
        return gateway
    }

    private func makeStaff(_ gateway: RecordingStaff) -> StaffStore {
        StaffStore(gateway: gateway, auth: NoAuth())
    }

    @Test("un refus garde la saisie, et quitter la fiche aussi")
    func drafts() async {
        let gateway = makeGateway()
        let staff = makeStaff(gateway)
        let editor = ReferenceEditor(list: .themes, id: "ville", staff: staff)
        await editor.load()
        editor.form["label"] = "La grande ville"
        gateway.refusal = OverlearnRequestFailure(errorKey: "error.forbidden")
        await editor.save()
        #expect(editor.state.failure?.key == "error.forbidden")
        #expect(editor.form["label"] == "La grande ville")

        let back = ReferenceEditor(list: .themes, id: "ville", staff: staff)
        await back.load()
        #expect(back.form["label"] == "La grande ville")
        // La saisie d'un thème n'est pas celle d'un nouveau thème.
        #expect(ReferenceEditor(list: .themes, id: nil, staff: staff).form["label"] == "")

        gateway.refusal = nil
        await back.save()
        #expect(back.state.noticeKey == "admin.saved" && !back.form.isDirty)
        #expect(gateway.writes.last?["label"] == .object(["fr": .text("La grande ville")]))
    }

    @Test("une nouvelle question prend le dernier rang")
    func newQuestion() async {
        let gateway = makeGateway()
        let editor = ReferenceEditor(list: .faq, id: nil, staff: makeStaff(gateway))
        await editor.load()
        await editor.save()
        #expect(editor.form.messageKey == "admin.error.frRequired")
        #expect(gateway.writes.isEmpty)
        editor.form["question_fr"] = "Combien ?"
        editor.form["answer_fr"] = "Rien."
        await editor.save()
        #expect(gateway.writes.last?["sort_order"] == .integer(70))
        #expect(editor.state.noticeKey == "admin.faq.saved" && !editor.isNew)
    }

    @Test("un motif non lu n'est pas « prêt à publier »")
    func unreadBlocker() async {
        let gateway = makeGateway()
        let list = ReferenceListStore(list: .themes, staff: makeStaff(gateway))
        gateway.functions["content_publish_check"] = #""il manque un texte""#
        await list.load()
        #expect(list.blockers == ["ville": "il manque un texte"])
        gateway.functions["content_publish_check"] = "{illisible"
        await list.load()
        #expect(list.state.failure != nil)
    }

    @Test("monter une question passe par la base")
    func move() async throws {
        let gateway = makeGateway()
        let list = ReferenceListStore(list: .faq, staff: makeStaff(gateway))
        await list.load()
        await list.move(try #require(list.items.first), up: true)
        #expect(gateway.calls.contains("move_faq_item"))
        #expect(list.state.noticeKey == "admin.faq.moved")
    }

    @Test("un texte vide ne part pas, un texte corrigé remplace le sien")
    func interfaceText() async {
        let gateway = makeGateway()
        let editor = InterfaceTextEditor(key: "common.save", language: .fr, staff: makeStaff(gateway))
        await editor.load()
        #expect(editor.form["value"] == "Enregistrer")
        editor.form["value"] = "  "
        await editor.save()
        #expect(editor.form.messageKey == "admin.error.frRequired" && gateway.writes.isEmpty)
        editor.form["value"] = "Garder {nom"
        gateway.refusal = OverlearnRequestFailure(errorKey: "error.OL061")
        await editor.save()
        #expect(editor.state.failure?.key == "error.OL061")
        #expect(editor.form["value"] == "Garder {nom")
        gateway.refusal = nil
        editor.form["value"] = "Garder"
        await editor.save()
        #expect(gateway.calls.contains("upsert ui_strings key,lang"))
        #expect(
            gateway.writes.last
                == ["key": .text("common.save"), "lang": .text("fr"), "value": .text("Garder")])
    }

    @Test("le français ne sert de référence que pour une autre langue")
    func frenchReference() async {
        let editor = InterfaceTextEditor(
            key: "common.save", language: .fr, staff: makeStaff(makeGateway()))
        await editor.load()
        #expect(editor.reference == nil)
        editor.language = .en
        await editor.load()
        #expect(editor.reference?.value == "Enregistrer")
    }

    @Test("les traductions manquantes ne se demandent pas pour le français")
    func missing() async {
        let gateway = makeGateway()
        let store = InterfaceTextsStore(gateway: gateway)
        await store.load()
        #expect(store.missing.isEmpty && !gateway.calls.contains("ui_strings_missing"))
        store.request.language = .en
        await store.load()
        #expect(store.missing == ["nav.home"])
    }

    @Test("une image dépubliée entre-temps n'est pas choisie")
    func hero() async {
        let gateway = makeGateway()
        let store = SiteStore(gateway: gateway)
        store.chosenHero = "m1"
        await store.saveHero()
        #expect(store.state.failure?.key == "admin.site.error.heroDraft")
        #expect(store.chosenHero == "m1" && gateway.writes.isEmpty)
    }
}
