import Foundation
import Testing

@testable import OverlearnKit

/**
 LES CONTENUS, SANS RÉSEAU (lot A2).

 Les mêmes cas que sur Android : une saisie entre, une écriture ou un refus sort.
 */
private func decode<T: Decodable>(_ json: String, as type: T.Type = T.self) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))
}

private func refusal(_ body: () throws -> ContentPatch) -> ContentRefusal? {
    do {
        _ = try body()
        return nil
    } catch {
        return error as? ContentRefusal
    }
}

private let paris = "Europe/Paris"

private func exercise(_ content: String, status: String = "draft") -> String {
    """
    {"id":"ex-1","type":"reformulation","subject_code":"francais","level_code":"cm1",
     "text_id":null,"status":"\(status)","content":\(content),
     "updated_at":"2026-12-05T09:30:00+00:00","publish_at":null}
    """
}

private func body(_ prompt: String, _ choices: [(String, String)]) -> ExerciseBody {
    ExerciseBody(
        prompt: prompt, explanation: "Parce que.",
        choices: choices.map { ExerciseChoice(id: $0.0, label: $0.1) })
}

private func exerciseForm(_ labels: [String], correct: String) -> StaffForm {
    var form = ExerciseForm.blank(subject: "francais", level: "cm1")
    form["prompt"] = "Que choisir ?"
    form["explanation"] = "Parce que."
    for (slot, label) in labels.enumerated() { form[ExerciseForm.choiceField(slot)] = label }
    form["correct"] = correct
    return form
}

@Suite("Saisie d'un exercice")
struct ExerciseFormTests {
    @Test("un trou au milieu se tasse, et la bonne réponse suit sa position")
    func compaction() throws {
        let patch = try ExerciseForm.create(exerciseForm(["Un", " ", "Trois"], correct: "c"))
        #expect(patch["correct_choice_id"] == .text("b"))
        #expect(
            patch["content"]
                == .object([
                    "fr": body("Que choisir ?", [("a", "Un"), ("b", "Trois")]).json
                ]))
        #expect(patch["text_id"] == .null)
        #expect(patch["status"] == nil)
    }

    @Test("la bonne réponse ne peut pas désigner un champ vide")
    func answerOnEmpty() {
        let refused = refusal {
            try ExerciseForm.create(exerciseForm(["Un", "", "Trois"], correct: "b"))
        }
        #expect(refused?.messageKey == "admin.error.correct")
    }

    @Test("les refus, dans l'ordre du site")
    func order() {
        var form = exerciseForm(["Un"], correct: "b")
        form["type"] = "comprehension"
        form["prompt"] = "  "
        #expect(
            refusal { try ExerciseForm.create(form) }
                == ContentRefusal("admin.error.frRequired", ["prompt": "common.required"]))
        form["prompt"] = "Que choisir ?"
        #expect(refusal { try ExerciseForm.create(form) }?.messageKey == "admin.error.choices")
        form["choice_2"] = "Trois"
        #expect(
            refusal { try ExerciseForm.create(form) }?.messageKey
                == "admin.error.comprehensionNeedsText")
        form["text_id"] = "t-1"
        #expect(refusal { try ExerciseForm.create(form) }?.messageKey == "admin.error.correct")
        form["correct"] = "c"
        #expect(refusal { try ExerciseForm.create(form) } == nil)
    }

    @Test("retirer une proposition emporte sa traduction, et elle seule")
    func translationFollows() {
        let current = [
            "fr": body("Q", [("a", "Un"), ("b", "Deux"), ("c", "Trois")]),
            "en": body("Q", [("a", "One"), ("b", "Two"), ("c", "Three")]),
        ]
        let content = ExerciseForm.content(
            exerciseForm(["Un", "", "Trois"], correct: "a"), language: .fr, current: current)
        #expect(content["en"] == body("Q", [("a", "One"), ("b", "Three")]))

        // Une proposition nouvelle n'a pas de traduction : il en manque une, et
        // c'est la base qui refuse, au lieu d'un « Three » sous « Quatre ».
        let replaced = ExerciseForm.content(
            exerciseForm(["Un", "", "Trois", "Quatre"], correct: "a"), language: .fr,
            current: current)
        #expect(replaced["en"]?.choices.count == 2)
        #expect(replaced["fr"]?.choices.count == 3)

        var typed = exerciseForm(["One", "Two", "Three"], correct: "a")
        ExerciseForm.realign(&typed, after: exerciseForm(["Un", "", "Trois"], correct: "a"))
        #expect(ExerciseForm.labels(typed) == ["One", "Three", "", "", "", ""])
        #expect(typed.values["choice_2"] == nil)
    }

    @Test("une traduction garde les identifiants français, même anciens")
    func translationIds() throws {
        let current = ["fr": body("Q", [("a", "Un"), ("c", "Trois")])]
        var form = StaffForm(["prompt": "Q", "explanation": "Because."])
        form["choice_0"] = "One"
        form["choice_1"] = "Three"
        form["choice_2"] = "Sans équivalent français"
        let patch = try ExerciseForm.update(
            form, language: .en, current: current, typeIsEditable: true, timeZone: paris)
        #expect(
            ExerciseForm.content(form, language: .en, current: current)["en"]?.choices
                == [ExerciseChoice(id: "a", label: "One"), ExerciseChoice(id: "c", label: "Three")])
        // Une traduction ne range rien et ne touche pas à la date.
        #expect(Set(patch.keys) == ["content"])
    }

    @Test("une traduction vidée est retirée, le français reste")
    func emptiedLanguage() {
        let current = ["fr": body("Q", [("a", "Un")]), "en": body("Q", [("a", "One")])]
        let content = ExerciseForm.content(StaffForm(), language: .en, current: current)
        #expect(content == ["fr": body("Q", [("a", "Un")])])
    }

    @Test("le type ne part que si la base dit qu'il peut changer")
    func type() throws {
        let form = exerciseForm(["Un", "Deux"], correct: "a")
        for editable in [true, false] {
            let patch = try ExerciseForm.update(
                form, language: .fr, current: [:], typeIsEditable: editable, timeZone: paris)
            #expect((patch["type"] != nil) == editable)
            #expect(patch["subject_code"] == .text("francais"))
        }
    }

    @Test("un exercice à six propositions les montre et les garde toutes")
    func six() throws {
        let labels = ExerciseForm.choiceIDs.map { ($0, "Choix \($0)") }
        let current = [
            "fr": body("Q", labels), "en": body("Q", labels.map { ($0.0, "Choice \($0.0)") }),
        ]
        let choices = labels.map { "{\"id\":\"\($0.0)\",\"label\":\"\($0.1)\"}" }
            .joined(separator: ",")
        let item: AdminExercise = try decode(
            exercise(
                "{\"fr\":{\"prompt\":\"Q\",\"explanation\":\"Parce que.\",\"choices\":[\(choices)]}}"))
        let form = ExerciseForm.edit(item, answer: "f", language: .fr, timeZone: paris)
        #expect(ExerciseForm.slots(form, language: .fr, saved: current) == 0..<6)
        let patch = try ExerciseForm.update(
            form, language: .fr, current: current, typeIsEditable: false, timeZone: paris)
        #expect(patch["correct_choice_id"] == .text("f"))
        #expect(patch["content"] == .object(current.mapValues { $0.json }))
    }

    @Test("quatre champs au moins en français, ceux du français dans une traduction")
    func slots() {
        func count(_ saved: Int, _ language: EditLanguage, _ form: StaffForm = StaffForm())
            -> Int
        {
            let choices = ExerciseForm.choiceIDs.prefix(saved).map { ($0, "Choix") }
            return ExerciseForm.slots(
                form, language: language, saved: ["fr": body("Q", choices)]
            ).count
        }
        #expect([0, 3, 5, 6].map { count($0, .fr) } == [4, 4, 5, 6])
        #expect([0, 3, 5, 6].map { count($0, .en) } == [0, 3, 5, 6])
        // Le français enregistré a perdu une proposition pendant la saisie.
        #expect(count(4, .fr, StaffForm(["choice_4": "Tapée"])) == 5)
    }

    @Test("le formulaire coche la POSITION de la bonne réponse enregistrée")
    func reading() throws {
        let item: AdminExercise = try decode(
            exercise(
                """
                {"fr":{"prompt":"Q","explanation":"E",
                       "choices":[{"id":"a","label":"Un"},{"id":"c","label":"Trois"}]}}
                """))
        let form = ExerciseForm.edit(item, answer: "c", language: .fr, timeZone: paris)
        #expect(form["correct"] == "b")
        #expect(form["choice_1"] == "Trois")
        // Réponse absente ou inconnue : rien n'est coché, et rien ne part ainsi.
        for unknown in [nil, "z"] as [String?] {
            let blank = ExerciseForm.edit(item, answer: unknown, language: .fr, timeZone: paris)
            #expect(blank["correct"] == "")
            let refused = refusal {
                try ExerciseForm.update(
                    blank, language: .fr, current: item.content, typeIsEditable: true,
                    timeZone: paris)
            }
            #expect(refused?.messageKey == "admin.error.correct")
        }
        let english = ExerciseForm.edit(item, answer: "c", language: .en, timeZone: paris)
        #expect(english.values["publish_at"] == nil && english.values["correct"] == nil)
    }
}

@Suite("Saisie d'un texte et d'une leçon")
struct ReadingFormTests {
    private func text(status: String = "draft") throws -> AdminText {
        try decode(
            """
            {"id":"t-1","slug":"au-marche","subject_code":"francais","level_code":"cm1",
             "theme_slug":"argent","status":"\(status)","title":{"fr":"Au marché","en":"Market"},
             "body":{"fr":"Il fait beau.","en":"Sunny."},"media_id":"m-1",
             "updated_at":"2026-12-05T09:30:00+00:00","publish_at":"2027-09-01T06:00:00+00:00"}
            """)
    }

    @Test(
        "l'identifiant d'adresse",
        arguments: [
            ("au-marche", true), ("texte-2", true), ("Au-marche", false), ("au marche", false),
            ("au--marche", false), ("-marche", false), ("marché", false), ("", false),
            ("marche\n", false),
        ])
    func slug(value: String, isValid: Bool) {
        #expect(ContentSlug.isValid(value) == isValid)
    }

    @Test("créer un texte : l'identifiant d'abord, le français ensuite")
    func createText() throws {
        var form = TextForm.blank(subject: "francais", level: "cm1", theme: "argent")
        form["slug"] = "Au marché"
        #expect(refusal { try TextForm.create(form) }?.messageKey == "admin.error.slug")
        form["slug"] = " au-marche "
        #expect(refusal { try TextForm.create(form) }?.fields.count == 2)
        form["heading"] = "Au marché"
        form["body"] = "Il fait beau."
        let patch = try TextForm.create(form)
        #expect(patch["slug"] == .text("au-marche"))
        #expect(patch["title"] == .object(["fr": .text("Au marché")]))
    }

    @Test("une traduction vidée est retirée, et ne touche ni à la date ni à l'image")
    func translateText() throws {
        let item = try text()
        var form = TextForm.edit(item, language: .en, timeZone: paris)
        form["heading"] = ""
        let patch = try TextForm.update(form, language: .en, current: item, timeZone: paris)
        #expect(Set(patch.keys) == ["title", "body"])
        #expect(patch["title"] == .object(["fr": .text("Au marché")]))
        #expect(patch["body"] == .object(["fr": .text("Il fait beau."), "en": .text("Sunny.")]))
    }

    @Test("l'identifiant ne part que sur un brouillon, et l'image se retire")
    func frenchText() throws {
        let draft = try text()
        var form = TextForm.edit(draft, language: .fr, timeZone: paris)
        form["slug"] = "autre-adresse"
        form["media_id"] = ""
        let patch = try TextForm.update(form, language: .fr, current: draft, timeZone: paris)
        #expect(patch["slug"] == .text("autre-adresse"))
        #expect(patch["media_id"] == .null)
        #expect(patch["publish_at"] == .text("2027-09-01 08:00:00 Europe/Paris"))

        // Publié entre-temps par quelqu'un d'autre : le statut relu décide.
        let published = try text(status: "published")
        let late = try TextForm.update(form, language: .fr, current: published, timeZone: paris)
        #expect(late["slug"] == nil)
        #expect(TextForm.edit(published, language: .fr, timeZone: paris).values["slug"] == nil)
    }

    private func lesson(_ filled: [Int], half: Int? = nil) -> StaffForm {
        var form = LessonForm.blank(subject: "francais", level: "cm1")
        form["slug"] = "les-fractions"
        form["heading"] = "Les fractions"
        form["summary"] = "Partager en parts égales."
        for number in filled {
            form[LessonForm.headingField(number)] = "Titre \(number)"
            form[LessonForm.bodyField(number)] = "Contenu \(number)"
        }
        if let half { form[LessonForm.headingField(half)] = "Titre seul" }
        return form
    }

    @Test("un trou au milieu n'emporte pas les sections suivantes")
    func hole() {
        var form = lesson([1, 3])
        form[LessonForm.kindField(1)] = "astuce"
        form[LessonForm.kindField(3)] = "inconnue"
        #expect(
            LessonForm.sections(form) == [
                LessonSection(heading: "Titre 1", body: "Contenu 1", kind: "astuce"),
                LessonSection(heading: "Titre 3", body: "Contenu 3"),
            ])
    }

    @Test("une section à moitié remplie est refusée, dans toutes les langues")
    func half() throws {
        #expect(LessonForm.sectionCount(lesson([1], half: 2)) == 1)
        var form = lesson([1], half: 2)
        form["section_heading_4"] = "  "
        form["section_body_4"] = "Un contenu seul"
        // Une nature sans rien d'écrit n'est pas une section.
        form["section_kind_5"] = "astuce"
        let expected = ContentRefusal(
            "common.required",
            ["section_body_2": "common.required", "section_heading_4": "common.required"])
        #expect(refusal { try LessonForm.create(form) } == expected)

        let saved: AdminLesson = try decode(
            """
            {"id":"l-1","slug":"les-fractions","subject_code":"maths","level_code":"cm1",
             "status":"draft","title":{"fr":"Fractions"},
             "content":{"fr":{"summary":"R","sections":[{"heading":"H","body":"B"}]}},
             "updated_at":null,"publish_at":null}
            """)
        for language in EditLanguage.allCases {
            let refused = refusal {
                try LessonForm.update(form, language: language, current: saved, timeZone: paris)
            }
            #expect(refused == expected)
        }

        // L'identifiant se dit avant elle, et le français obligatoire après.
        form["slug"] = "Les Fractions"
        #expect(refusal { try LessonForm.create(form) }?.messageKey == "admin.error.slug")
        #expect(
            refusal { try LessonForm.create(lesson([])) }
                == ContentRefusal(
                    "admin.error.frRequired",
                    ["section_heading_1": "common.required", "section_body_1": "common.required"])
        )
    }

    @Test("les emplacements : six au moins, vingt au plus")
    func slots() {
        #expect(LessonForm.slots(StaffForm()) == 6)
        #expect(LessonForm.slots(lesson([1, 5])) == 7)
        // Une section entamée compte : le champ suivant doit rester là.
        #expect(LessonForm.slots(lesson([1], half: 6)) == 8)
        #expect(LessonForm.slots(lesson(Array(1...20))) == 20)
        #expect(LessonForm.sectionCount(lesson(Array(1...21))) == 20)
    }

    @Test("une leçon vidée dans une langue la perd, et garde le français")
    func emptiedLesson() {
        let french = LessonBody(
            summary: "Résumé", sections: [LessonSection(heading: "T", body: "C")])
        let current = ["fr": french, "en": french]
        #expect(
            LessonForm.content(StaffForm(), language: .en, current: current) == ["fr": french])
    }
}

@Suite("Date de mise en ligne")
struct PublishAtTests {
    @Test("vide, mal remplie et juste sont trois cas")
    func threeCases() {
        #expect(PublishAt.parse("  ", timeZone: paris) == .empty)
        #expect(
            PublishAt.parse("2026-12-01T08:00", timeZone: paris)
                == .at("2026-12-01 08:00:00 Europe/Paris"))
        for wrong in ["2026-12-01", "01/12/2026 08:00", "2026-12-01T08:00:00", "demain"] {
            #expect(PublishAt.parse(wrong, timeZone: paris) == .invalid)
        }
    }

    @Test("absente du formulaire, elle n'est pas écrite ; vide, elle est effacée")
    func absent() throws {
        #expect(try PublishAt.patch(StaffForm(), timeZone: paris) == [:])
        #expect(
            try PublishAt.patch(StaffForm(["publish_at": ""]), timeZone: paris)
                == ["publish_at": .null])
        let wrong = refusal {
            try PublishAt.patch(StaffForm(["publish_at": "hier"]), timeZone: paris)
        }
        #expect(wrong?.messageKey == "admin.error.publishAt")
    }

    @Test(
        "l'heure du compte, été comme hiver, et minuit s'écrit 00",
        arguments: [
            ("2026-12-01T07:00:00+00:00", "Europe/Paris", "2026-12-01T08:00"),
            ("2026-07-01T06:00:00+00:00", "Europe/Paris", "2026-07-01T08:00"),
            ("2026-11-30T23:00:00+00:00", "Europe/Paris", "2026-12-01T00:00"),
            // Le téléphone est ailleurs ; le compte, lui, est à Montréal.
            ("2026-12-01T13:00:00+00:00", "America/Montreal", "2026-12-01T08:00"),
        ])
    func accountZone(stored: String, zone: String, typed: String) throws {
        #expect(PublishAt.typed(from: stored, timeZone: zone) == typed)
        // Et l'aller-retour par le sélecteur de date ne déplace rien.
        let date = try #require(PublishAt.date(from: typed, timeZone: zone))
        #expect(date == OverlearnTimestamp.date(from: stored))
        #expect(PublishAt.typed(from: date, timeZone: zone) == typed)
    }

    @Test("rien d'enregistré, rien dans le champ")
    func nothing() {
        #expect(PublishAt.typed(from: nil, timeZone: paris) == "")
        #expect(PublishAt.date(from: "", timeZone: paris) == nil)
    }
}

@Suite("Historique")
struct RevisionTests {
    private func preview(_ snapshot: String) throws -> String {
        let revision: ContentRevision = try decode(
            """
            {"id":"r-1","revision":3,"changed_at":"2026-12-05T09:30:00+00:00",
             "changed_by":null,"snapshot":\(snapshot)}
            """)
        #expect(revision.revision == 3 && revision.changedAt != nil)
        return revision.preview(.fr)
    }

    @Test("ce qu'on reconnaît d'une version")
    func previews() throws {
        #expect(try preview(#"{"content":{"fr":{"prompt":"Que choisir ?"}}}"#) == "Que choisir ?")
        #expect(
            try preview(#"{"title":{"fr":"Au marché"},"body":{"fr":"Il fait beau."}}"#)
                == "Au marché — Il fait beau.")
        #expect(
            try preview(
                #"{"slug":"x","title":{"fr":"Fractions"},"content":{"fr":{"summary":"Partager."}}}"#)
                == "Fractions — Partager.")
        let long = try preview(
            #"{"body":{"fr":"\#(String(repeating: "a", count: 200))"}}"#)
        #expect(long.count == 160 && long.hasSuffix("…"))
        // Une photo illisible perd son repère, pas sa ligne.
        #expect(try preview(#"{"content":"ancien format"}"#) == "")
    }
}

// ------------------------------------------------------------------ les modèles

/// Une base minuscule : des réponses par table et par fonction, et ce qu'on y a
/// écrit.
final class RecordingStaff: StaffGateway, @unchecked Sendable {
    private let lock = NSLock()
    var tables: [String: String] = [:]
    var functions: [String: String] = [
        "staff_exercise_answer": #""a""#, "exercise_is_untouched": "true",
        "content_publish_check": "null", "content_delete_check": "null",
        "paginate_body": #"["Page un.","Page deux."]"#,
    ]
    var refusal: OverlearnRequestFailure?
    /// Les fonctions que la base refuse, et pourquoi.
    var refused: [String: OverlearnRequestFailure] = [:]
    /// Une panne des lectures, à part des refus d'écriture.
    var readFailure: OverlearnRequestFailure?
    private var log: [String] = []
    private var patches: [ContentPatch] = []

    var writes: [ContentPatch] { lock.withLock { patches } }
    var calls: [String] { lock.withLock { log } }

    func rows(_ query: AdminListQuery) async throws -> Data {
        if let readFailure { throw readFailure }
        lock.withLock { log.append("\(query.table) \(query.filters.sorted { $0.key < $1.key })") }
        return Data((tables[query.table] ?? "[]").utf8)
    }
    func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
        lock.withLock { log.append(function) }
        if let refusal = refused[function] { throw refusal }
        return Data((functions[function] ?? "null").utf8)
    }
    func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int { 0 }
    func update(
        table: String, values: [String: StaffJSON], column: String, equals id: String
    ) async throws {
        if let refusal { throw refusal }
        lock.withLock { patches.append(values) }
    }
    func insert(
        table: String, values: [String: StaffJSON], column: String
    ) async throws -> String {
        if let refusal { throw refusal }
        lock.withLock { patches.append(values) }
        return "ex-1"
    }
    func upsert(
        table: String, values: [String: StaffJSON], keys: [String], column: String
    ) async throws {
        if let refusal { throw refusal }
        lock.withLock {
            log.append("upsert \(table) \(keys.joined(separator: ","))")
            patches.append(values)
        }
    }
    func remove(table: String, column: String, equals id: String) async throws {
        if let refusal { throw refusal }
        lock.withLock { log.append("remove \(table) \(id)") }
    }
}

final class NoAuth: AuthGateway, @unchecked Sendable {
    func restore() async -> OverlearnUser? { nil }
    func signIn(email: String, password: String) async throws -> OverlearnUser {
        OverlearnUser(id: "u-1", email: email)
    }
    func signOut() async throws {}
}

@Suite("Édition d'un contenu")
@MainActor
struct ContentEditorTests {
    private static let saved = exercise(
        """
        {"fr":{"prompt":"Que choisir ?","explanation":"Parce que.",
               "choices":[{"id":"a","label":"Un"},{"id":"b","label":"Deux"}]}}
        """)

    private func makeGateway() -> RecordingStaff {
        let gateway = RecordingStaff()
        gateway.tables = [
            "exercises": "[\(Self.saved)]",
            "subjects": #"[{"code":"francais","label":{"fr":"Français"}}]"#,
            "school_levels": #"[{"code":"cm1","label":{"fr":"CM1"},"is_active":true}]"#,
        ]
        return gateway
    }

    private func makeEditor(
        _ gateway: RecordingStaff, _ entity: ContentEntity = .exercise, id: String? = "ex-1"
    ) -> ContentEditor {
        ContentEditor(
            entity: entity, id: id, authorId: "u-1", timeZone: nil,
            staff: StaffStore(gateway: gateway, auth: NoAuth()))
    }

    @Test("la bonne réponse vient de la fonction, jamais de la table")
    func answer() async {
        let gateway = makeGateway()
        let editor = makeEditor(gateway)
        await editor.load()
        #expect(editor.phase == .ready)
        #expect(editor.form["correct"] == "a")
        #expect(gateway.calls.contains("staff_exercise_answer"))
        #expect(!AdminExercise.columns.contains("correct"))
        #expect(!AdminExercise.columns.contains("*"))
    }

    @Test("un refus garde la saisie, qu'il vienne du téléphone ou de la base")
    func refusals() async {
        let gateway = makeGateway()
        let editor = makeEditor(gateway)
        await editor.load()
        editor.form["prompt"] = "Une consigne de quinze lignes"
        editor.form["choice_1"] = ""
        await editor.save()
        #expect(editor.form.messageKey == "admin.error.choices")
        #expect(editor.form["prompt"] == "Une consigne de quinze lignes")
        #expect(gateway.writes.isEmpty)

        editor.form["choice_1"] = "Deux"
        gateway.refusal = OverlearnRequestFailure(errorKey: "error.OL066")
        await editor.save()
        #expect(editor.failure?.key == "error.OL066")
        #expect(editor.form.messageKey == nil)
        #expect(editor.form["prompt"] == "Une consigne de quinze lignes")
        #expect(editor.form.isDirty)

        gateway.refusal = nil
        await editor.save()
        #expect(editor.noticeKey == "admin.saved" && editor.failure == nil)
        #expect(!editor.form.isDirty)
        #expect(gateway.writes.count == 1)
    }

    @Test("changer de langue garde ce qui est tapé dans l'autre")
    func languages() async {
        let editor = makeEditor(makeGateway())
        await editor.load()
        editor.form["prompt"] = "Nouvelle consigne"
        editor.language = .en
        #expect(editor.languageIsMissing)
        editor.form["prompt"] = "New prompt"
        editor.language = .fr
        #expect(editor.form["prompt"] == "Nouvelle consigne")
        await editor.save()
        editor.language = .en
        #expect(editor.form["prompt"] == "New prompt")
    }

    @Test("créer, puis continuer sur ce qui vient de naître")
    func creation() async {
        let gateway = makeGateway()
        let editor = makeEditor(gateway, id: nil)
        await editor.load()
        #expect(editor.form["subject_code"] == "francais" && editor.isNew)
        editor.form["prompt"] = "Que choisir ?"
        editor.form["explanation"] = "Parce que."
        editor.form["choice_0"] = "Un"
        editor.form["choice_1"] = "Deux"
        await editor.save()
        #expect(editor.noticeKey == "admin.created")
        #expect(!editor.isNew && editor.item?.id == "ex-1")
        #expect(gateway.writes.first?["created_by"] == .text("u-1"))
        #expect(editor.form.values["publish_at"] == "")
    }

    @Test("un contenu supprimé entre-temps se dit, sans perdre la saisie")
    func gone() async {
        let gateway = makeGateway()
        let editor = makeEditor(gateway)
        await editor.load()
        editor.form["prompt"] = "Tapé"
        gateway.tables["exercises"] = "[]"
        await editor.save()
        #expect(editor.failure?.key == "error.OL034")
        #expect(editor.form["prompt"] == "Tapé")
    }

    @Test("quitter l'écran garde la saisie, l'enregistrer l'oublie")
    func drafts() async {
        let gateway = makeGateway()
        let staff = StaffStore(gateway: gateway, auth: NoAuth())
        func visit(_ id: String?) async -> ContentEditor {
            let editor = ContentEditor(
                entity: .exercise, id: id, authorId: "u-1", timeZone: nil, staff: staff)
            await editor.load()
            return editor
        }
        let first = await visit("ex-1")
        first.form["prompt"] = "Tapé puis quitté"
        first.language = .en
        first.form["prompt"] = "Typed"

        let back = await visit("ex-1")
        #expect(back.form["prompt"] == "Tapé puis quitté" && back.form.isDirty)
        // Un nouvel exercice ne récupère pas la saisie d'un autre.
        let new = await visit(nil)
        #expect(new.form["prompt"] == "")
        new.form["prompt"] = "Pas encore créé"
        #expect(await visit(nil).form["prompt"] == "Pas encore créé")

        await back.save()
        #expect(back.noticeKey == "admin.saved")
        let saved = await visit("ex-1")
        #expect(saved.form["prompt"] == "Que choisir ?" && !saved.form.isDirty)
        // L'anglais, lui, n'a pas été enregistré.
        saved.language = .en
        #expect(saved.form["prompt"] == "Typed")

        staff.forgetDrafts()
        let after = await visit("ex-1")
        after.language = .en
        #expect(after.form["prompt"] == "")
    }

    @Test("créer, supprimer ou restaurer oublie la saisie")
    func forgottenDrafts() async throws {
        let gateway = makeGateway()
        gateway.tables["content_revisions"] =
            #"[{"id":"r-1","revision":1,"changed_at":null,"changed_by":null,"snapshot":null}]"#
        let staff = StaffStore(gateway: gateway, auth: NoAuth())
        func visit(_ id: String?) async -> ContentEditor {
            let editor = ContentEditor(
                entity: .exercise, id: id, authorId: "u-1", timeZone: nil, staff: staff)
            await editor.load()
            return editor
        }
        let new = await visit(nil)
        for (field, value) in [
            "prompt": "Q", "explanation": "E", "choice_0": "Un", "choice_1": "Deux",
        ] { new.form[field] = value }
        await new.save()
        #expect(!new.isNew)
        #expect(await visit(nil).form["prompt"] == "")

        let deleted = await visit("ex-1")
        deleted.form["prompt"] = "Tapé"
        #expect(await deleted.delete())
        #expect(await visit("ex-1").form["prompt"] == "Que choisir ?")

        // L'éditeur resté sous l'historique oublie aussi, à son retour.
        let under = await visit("ex-1")
        under.form["prompt"] = "Tapé avant de restaurer"
        let history = ContentHistoryStore(
            entity: .exercise, id: "ex-1", role: .editor, staff: staff)
        await history.load()
        await history.restore(try #require(history.revisions.first))
        #expect(history.noticeKey == "admin.history.restored")
        await under.load()
        #expect(under.form["prompt"] == "Que choisir ?")
    }

    @Test("les filtres partent à la base, et rien d'autre")
    func filters() async {
        let gateway = makeGateway()
        let list = ContentListStore(entity: .exercise, gateway: gateway)
        list.filters = ContentFilters(status: .draft, levelCode: "cm1")
        await list.load()
        #expect(list.items.map(\.id) == ["ex-1"])
        #expect(list.items.first?.title(.en) == "Que choisir ?")
        #expect(gateway.calls.contains { $0.hasPrefix("exercises") && $0.contains("draft") })
    }

    // ------------------------------------------------------------------ l'aperçu

    @Test("l'aperçu d'un exercice joue la saisie, et n'écrit rien")
    func exercisePreview() async throws {
        let gateway = makeGateway()
        let editor = makeEditor(gateway)
        await editor.load()
        editor.form["prompt"] = "Pas encore enregistrée"
        editor.form["correct"] = "b"
        let preview = try #require(await editor.preview())
        let store = ChildStore(gateway: preview.gateway, child: preview.child)
        #expect(await store.startSeries(kind: .practice, subjectCode: nil))
        guard case .question(let question, _) = store.stage else {
            Issue.record("pas de question")
            return
        }
        #expect(question.prompt == "Pas encore enregistrée")
        await store.answer(exerciseId: question.id, choiceId: "a")
        guard case .question(_, let left) = store.stage else {
            Issue.record("l'essai restant n'est pas proposé")
            return
        }
        #expect(left == 1)
        await store.answer(exerciseId: question.id, choiceId: "b")
        guard case .feedback(let feedback) = store.stage else {
            Issue.record("pas d'explication")
            return
        }
        #expect(feedback.wasCorrect && feedback.correctLabel == "Deux")
        await store.continueAfterFeedback()
        guard case .finished = store.stage else {
            Issue.record("la série ne finit pas")
            return
        }
        #expect(gateway.writes.isEmpty)
    }

    @Test("un brouillon sans proposition n'a pas d'aperçu")
    func nothingToPreview() async {
        let editor = makeEditor(makeGateway(), id: nil)
        await editor.load()
        #expect(!editor.canPreview)
        #expect(await editor.preview() == nil)
    }

    @Test("l'aperçu d'un texte suit les pages de la base, et n'enregistre pas la lecture")
    func textPreview() async throws {
        let gateway = makeGateway()
        let editor = makeEditor(gateway, .text, id: nil)
        await editor.load()
        editor.form["heading"] = "Au marché"
        editor.form["body"] = "Page un.\n\nPage deux."
        let preview = try #require(await editor.preview())
        let store = ReadingStore(gateway: preview.gateway, child: preview.child)
        await store.open(try #require(preview.entry))
        #expect(store.reading?.total == 2)
        #expect(store.reading?.entry.title == "Au marché")
        await store.bigger()
        #expect(gateway.calls.contains("paginate_body"))
        #expect(!gateway.calls.contains { $0.contains("reading_progress") })
        #expect(gateway.writes.isEmpty)
    }

    @Test("une section de leçon fait une page, avec sa mention")
    func lessonPreview() async throws {
        let editor = makeEditor(makeGateway(), .lesson, id: nil)
        await editor.load()
        editor.form["summary"] = "Partager."
        editor.form["section_heading_1"] = "Un tiers"
        editor.form["section_body_1"] = "Une part sur trois."
        editor.form["section_kind_1"] = "notion"
        let preview = try #require(await editor.preview())
        let store = ReadingStore(gateway: preview.gateway, child: preview.child)
        await store.open(try #require(preview.entry))
        #expect(store.reading?.current?.kind == "notion")
        #expect(store.reading?.current?.heading == "Un tiers")
    }
}
