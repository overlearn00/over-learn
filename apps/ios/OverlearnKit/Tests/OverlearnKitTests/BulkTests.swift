import Foundation
import Testing

@testable import OverlearnKit

/// LIRE, VÉRIFIER, IMPORTER, EXPORTER (lot A4) : tout ce qui se décide sans appareil.
@Suite("Fichiers CSV")
struct CSVFileTests {
    @Test("le séparateur est celui qui domine la première ligne")
    func separators() {
        let expected = [["a", "b", "c"], ["1", "2", "3"]]
        #expect(CSVFile.rows("a;b;c\n1;2;3") == expected)
        #expect(CSVFile.rows("a,b,c\n1,2,3") == expected)
        #expect(CSVFile.rows("a\tb\tc\n1\t2\t3") == expected)
        // À égalité, le point-virgule des tableurs français.
        #expect(CSVFile.rows("a,b;c") == [["a,b", "c"]])
    }

    @Test("la marque et les retours de Windows ne font pas partie du contenu")
    func windows() {
        #expect(
            CSVFile.rows("\u{FEFF}slug;titre\r\nun;deux\r\n") == [["slug", "titre"], ["un", "deux"]])
    }

    @Test("une cellule entre guillemets garde séparateurs, retours et guillemets")
    func quotes() {
        #expect(
            CSVFile.rows("corps;fin\n\"un ; deux\r\n\"\"trois\"\"\";x")
                == [["corps", "fin"], ["un ; deux\r\n\"trois\"", "x"]])
    }

    @Test("les lignes vides disparaissent, les cellules vides restent")
    func blanks() {
        #expect(CSVFile.rows("a;b\n\n;2\n ; \n") == [["a", "b"], ["", "2"]])
        #expect(CSVFile.rows(" \r\n\u{FEFF} ").isEmpty)
    }

    @Test("l'apostrophe d'une formule part, celle d'un mot reste")
    func apostrophes() {
        #expect(CSVFile.rows("'=1+1;'hier;'-3;'") == [["=1+1", "'hier", "-3", "'"]])
    }

    @Test("les en-têtes deviennent des clés, une cellule absente est vide")
    func objects() {
        #expect(
            CSVFile.objects([
                [" Subject  Code ", "level-code", "", "SLUG"], ["maths", "ce2", "sans nom"],
            ]) == [["subject_code": "maths", "level_code": "ce2", "slug": ""]])
        #expect(CSVFile.objects([]).isEmpty)
    }

    @Test("un fichier qui n'est pas en UTF-8 est refusé, jamais deviné")
    func encoding() throws {
        #expect(CSVFile.text(of: Data("\u{FEFF}élève".utf8)) == "élève")
        let old = try #require("élève".data(using: .isoLatin1))
        #expect(CSVFile.text(of: old) == nil)
    }

    @Test("un CSV écrit se relit à l'identique, formules comprises")
    func roundTrip() {
        let rows = [
            ["slug", "titre"], ["un", "=HYPERLINK(\"http://x.test\";\"Cliquez\")"],
            ["deux", "ligne 1\nligne 2 ; suite"], ["+33", "@nom"],
        ]
        let written = CSVFile.write(rows)
        #expect(Data(written.utf8).starts(with: Data("\u{FEFF}slug;titre\r\n".utf8)))
        #expect(Data(written.utf8).suffix(2) == Data("\r\n".utf8))
        #expect(written.contains("\"'=HYPERLINK(\"\"http"))
        #expect(CSVFile.rows(written) == rows)
    }
}

/// Rouvre l'archive : chaque entrée, avec sa somme de contrôle vérifiée.
private func entries(of archive: Data) throws -> [(name: String, text: String)] {
    let bytes = [UInt8](archive)
    func number(_ start: Int, _ length: Int) -> Int {
        (0..<length).reduce(0) { $0 | Int(bytes[start + $1]) << (8 * $1) }
    }
    var parts: [(name: String, text: String)] = []
    var index = 0
    while number(index, 4) == 0x0403_4B50 {
        let (size, nameSize) = (number(index + 18, 4), number(index + 26, 2))
        let start = index + 30 + nameSize + number(index + 28, 2)
        let content = Data(bytes[start..<(start + size)])
        #expect(Int(ZipArchive.checksum(content)) == number(index + 14, 4))
        parts.append(
            (
                String(decoding: bytes[(index + 30)..<(index + 30 + nameSize)], as: UTF8.self),
                String(decoding: content, as: UTF8.self)
            ))
        index = start + size
    }
    return parts
}

private struct OpenedWorkbook {
    static let sheet = "xl/worksheets/sheet1.xml"
    static let strings = "xl/sharedStrings.xml"
    let parts: [(name: String, text: String)]

    init(_ archive: Data) throws { parts = try entries(of: archive) }

    subscript(_ name: String) -> String { parts.first { $0.name == name }?.text ?? "" }

    /// Une cellule par sa référence : le texte passe par sa table.
    func cell(_ reference: String) throws -> String {
        let pattern = try Regex("<c r=\"\(reference)\"([^>]*)><v>([^<]*)</v></c>")
        let found = try #require(self[Self.sheet].firstMatch(of: pattern))
        let value = String(found.output[2].substring ?? "")
        guard found.output[1].substring?.contains("t=\"s\"") == true else { return value }
        let texts = self[Self.strings].matches(
            of: try Regex("<si><t xml:space=\"preserve\">([^<]*)</t></si>"))
        return String(texts[try #require(Int(value))].output[1].substring ?? "")
    }
}

@Suite("Classeurs")
struct WorkbookTests {
    private let rows: [[SheetCell]] = [
        [.text("Identifiant"), .text("Bonne réponse")], [.text("été & <hiver>"), .number(3)],
        [.text("=1+1"), .text("a\u{7}b")],
    ]

    @Test("un classeur porte ses sept parties et ses cellules")
    func parts() throws {
        let book = try OpenedWorkbook(Workbook.write(sheet: "Textes", rows))
        #expect(
            book.parts.map(\.name) == [
                "[Content_Types].xml", "_rels/.rels", "xl/workbook.xml",
                "xl/_rels/workbook.xml.rels", "xl/styles.xml", OpenedWorkbook.strings,
                OpenedWorkbook.sheet,
            ])
        for part in book.parts {
            let isReadable = XMLParser(data: Data(part.text.utf8)).parse()
            #expect(isReadable, "\(part.name) n'est pas du XML")
        }
        #expect(try book.cell("A1") == "Identifiant")
        #expect(try book.cell("A2") == "été &amp; &lt;hiver&gt;")
        // Un nombre est un nombre, une formule reste un texte.
        let sheet = book[OpenedWorkbook.sheet]
        #expect(sheet.contains(#"<c r="B2"><v>3</v></c>"#))
        #expect(try book.cell("A3") == "=1+1")
        #expect(!sheet.contains("<f>"))
        // XML interdit le caractère de contrôle : Excel refuserait le fichier.
        #expect(try book.cell("B3") == "ab")
        #expect(sheet.contains(#"<autoFilter ref="A1:B3"/>"#))
    }

    @Test("une chaîne répétée ne s'écrit qu'une fois, et deux exports sont identiques")
    func shared() throws {
        let rows = Array(repeating: [SheetCell.text("maths")], count: 3)
        let book = Workbook.write(sheet: "Leçons", rows)
        #expect(
            try OpenedWorkbook(book)[OpenedWorkbook.strings]
                .contains(#"count="3" uniqueCount="1""#))
        #expect(book == Workbook.write(sheet: "Leçons", rows))
    }

    @Test("les colonnes et l'onglet se nomment comme le tableur l'attend")
    func names() {
        #expect([0, 25, 26, 51, 52].map(Workbook.columnName) == ["A", "Z", "AA", "AZ", "BA"])
        #expect(Workbook.sheetName("Textes/Leçons") == "Textes Leçons")
        #expect(Workbook.sheetName(String(repeating: "a", count: 80)).count == 31)
        #expect(Workbook.sheetName(" [] ") == "Export")
    }

    @Test("la somme de contrôle est celle de la norme")
    func checksum() {
        #expect(ZipArchive.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
    }

    #if os(macOS)
        /// Notre lecteur pourrait partager l'erreur de notre écrivain : celui du système,
        /// non.
        @Test("l'archive s'ouvre avec l'outil du système")
        func systemReader() throws {
            let file = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(UUID().uuidString).xlsx")
            try Workbook.write(sheet: "Textes", rows).write(to: file)
            defer { try? FileManager.default.removeItem(at: file) }
            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            unzip.arguments = ["-tq", file.path]
            unzip.standardOutput = FileHandle.nullDevice
            try unzip.run()
            unzip.waitUntilExit()
            #expect(unzip.terminationStatus == 0)
        }
    #endif
}

/// Une base qui coupe ses réponses sans le dire, et qui note ce qu'on lui demande.
private final class SlicingStaff: StaffGateway, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [(function: String, parameters: [String: StaffJSON])] = []
    private var starts: [Int] = []
    var rows: [String] = []
    /// La première ligne d'une tranche refusée.
    var refusedStart: Int?
    var functions: [String: String] = [:]
    var refusals: [String: String] = [:]

    var calls: [(function: String, parameters: [String: StaffJSON])] { lock.withLock { log } }
    var offsets: [Int] { lock.withLock { starts } }

    func rows(_ query: AdminListQuery) async throws -> Data {
        lock.withLock { starts.append(query.offset) }
        if query.offset == refusedStart { throw OverlearnRequestFailure(errorKey: "error.generic") }
        let slice = rows.dropFirst(query.offset).prefix(min(query.limit, 2))
        return Data("[\(slice.joined(separator: ","))]".utf8)
    }
    func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
        lock.withLock { log.append((function, parameters)) }
        if let key = refusals[function] { throw OverlearnRequestFailure(errorKey: key) }
        return Data((functions[function] ?? "null").utf8)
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

private let columns: [BulkKind: [String]] = [
    .text: ["slug", "subject_code", "level_code", "theme_slug", "title_fr", "body_fr"],
    .exercise: [
        "code", "type", "subject_code", "level_code", "text_slug", "prompt_fr", "choice_1",
        "choice_2", "choice_3", "choice_4", "correct", "explanation_fr",
    ],
    .lesson: [
        "slug", "subject_code", "level_code", "title_fr", "summary_fr", "section_heading_fr",
        "section_body_fr", "section_kind",
    ],
]

private func json(_ columns: [String]?) -> String {
    let data = columns.flatMap { try? JSONEncoder().encode($0) }
    return data.map { String(decoding: $0, as: UTF8.self) } ?? "null"
}

@Suite("Modèles et export")
@MainActor
struct BulkExportTests {
    private func exercise(_ id: String, choices count: Int) -> String {
        let letters = ["a", "b", "c", "d", "e", "f"]
        let choices = (0..<count).map { #"{"id":"\#(letters[$0])","label":"choix \#($0)"}"# }
        return """
            {"id":"\(id)","code":"ex-\(id)","type":"comprehension","subject_code":"maths",
             "level_code":"ce2","texts":{"slug":"un-texte"},"content":{"fr":{"prompt":"Consigne",
             "explanation":"Parce que","choices":[\(choices.joined(separator: ","))]}}}
            """
    }

    private func makeGateway(_ kind: BulkKind, _ rows: [String]) -> SlicingStaff {
        let gateway = SlicingStaff()
        gateway.rows = rows
        gateway.functions["content_import_columns"] = json(columns[kind])
        gateway.functions["staff_exercise_answers"] = #"{"1":2,"2":5,"3":0}"#
        return gateway
    }

    @Test("chaque modèle a ses colonnes, et un exemple qui les remplit")
    func templates() throws {
        for kind in BulkKind.allCases {
            let expected = try #require(columns[kind])
            let text = try #require(CSVFile.text(of: BulkTemplate.csv(kind, expected)))
            let rows = CSVFile.rows(text)
            #expect(rows.first == expected)
            #expect(rows.dropFirst().allSatisfy { $0.count == expected.count })
            let examples = CSVFile.objects(rows)
            switch kind {
            case .text: #expect(examples.map { $0["slug"] } == ["les-abeilles-du-quartier"])
            case .exercise:
                #expect(examples.map { $0["code"] } == [""])
                #expect(examples.map { $0["correct"] } == ["1"])
            case .lesson:
                // Une ligne par section, et la même leçon.
                #expect(examples.map { $0["section_kind"] } == ["notion", "exemple"])
                #expect(Set(examples.map { $0["slug"] }).count == 1)
            }
        }
    }

    @Test("un exercice sort avec le rang de sa bonne réponse")
    func answers() async throws {
        let export = try await makeGateway(
            .exercise, [exercise("1", choices: 3), exercise("3", choices: 4)]
        ).exportRows(.exercise)
        #expect(export.leftOut == 0)
        #expect(
            export.rows[0].map(\.plain) == [
                "ex-1", "comprehension", "maths", "ce2", "un-texte", "Consigne", "choix 0",
                "choix 1", "choix 2", "", "2", "Parce que",
            ])
        #expect(export.rows[0][10] == .number(2))
        // Une réponse inconnue reste vide : ce n'est pas un zéro.
        #expect(export.rows[1][10] == .text(""))
    }

    @Test("au-delà de quatre propositions, l'exercice est compté, et dit avant le fichier")
    func leftOut() async throws {
        let gateway = makeGateway(
            .exercise,
            [
                exercise("1", choices: 4), exercise("2", choices: 5), exercise("3", choices: 6),
            ])
        let bulk = BulkStore(gateway: gateway)
        await bulk.export(.exercise, as: .csv, Translator(strings: [:], locale: .fr))
        #expect(bulk.delivery.leftOut == 2 && !bulk.delivery.isPlacing)
        let bytes = try #require(bulk.delivery.file?.bytes)
        let text = try #require(CSVFile.text(of: bytes))
        #expect(CSVFile.objects(CSVFile.rows(text)).map { $0["code"] } == ["ex-1"])

        bulk.exportWithoutThem()
        #expect(bulk.delivery.isPlacing)
        bulk.pickerClosed()
        bulk.placed()
        // Le fichier est remis : rien n'en reste ici.
        #expect(bulk.delivery == Delivery() && bulk.noticeKey == "admin.saved")
    }

    @Test("une leçon donne une ligne par section, et une ligne si elle n'en a pas")
    func lessons() async throws {
        let export = try await makeGateway(
            .lesson,
            [
                """
                {"id":"1","slug":"l","subject_code":"maths","level_code":"ce2","status":"draft",
                 "title":{"fr":"T"},"content":{"fr":{"summary":"R","sections":[
                 {"heading":"H1","body":"C1","kind":"notion"},{"heading":"H2","body":"C2"}]}}}
                """,
                """
                {"id":"2","slug":"vide","subject_code":"maths","level_code":"ce2",
                 "status":"draft","title":{"en":"T"},"content":{}}
                """,
            ]
        ).exportRows(.lesson)
        #expect(
            export.rows.map { $0.map(\.plain) } == [
                ["l", "maths", "ce2", "T", "R", "H1", "C1", "notion"],
                ["l", "maths", "ce2", "T", "R", "H2", "C2", ""],
                ["vide", "maths", "ce2", "", "", "", "", ""],
            ])
    }

    @Test("le CSV garde les noms techniques, le classeur porte ceux de l'écran")
    func headings() throws {
        let columns = ["slug", "choice_3", "correct"]
        let rows: [[SheetCell]] = [[.text("=x"), .text("c"), .number(1)]]
        #expect(
            BulkExport.csv(columns, rows)
                == Data("\u{FEFF}slug;choice_3;correct\r\n'=x;c;1\r\n".utf8))
        let translator = Translator(
            strings: [
                "admin.export.column.slug": "Identifiant",
                "admin.export.column.choice": "Proposition {n}",
                "admin.exercises.title": "Exercices",
            ], locale: .fr, bundled: [:])
        let book = try OpenedWorkbook(
            BulkExport.workbook(.exercise, columns, rows, translator))
        // Un libellé absent : le nom de la colonne, jamais la clé.
        #expect(
            try ["A1", "B1", "C1"].map(book.cell) == ["Identifiant", "Proposition 3", "correct"])
        #expect(book["xl/workbook.xml"].contains(#"name="Exercices""#))
    }

    @Test("une table se lit jusqu'à une tranche vide, dans un ordre qui départage")
    func slices() async throws {
        let rows = (1...5).map { exercise("\($0)", choices: 2) }
        let gateway = makeGateway(.exercise, rows)
        let export = try await gateway.exportRows(.exercise)
        #expect(export.rows.compactMap(\.first?.plain) == (1...5).map { "ex-\($0)" })
        #expect(gateway.offsets == [0, 2, 4, 5])
        #expect(BulkKind.exercise.query.then == "id")
        #expect(BulkKind.allCases.allSatisfy { $0.query.ascending })
    }

    @Test("une tranche ou des réponses en erreur font échouer l'export entier")
    func failures() async {
        let rows = (1...5).map { exercise("\($0)", choices: 2) }
        let cut = makeGateway(.exercise, rows)
        cut.refusedStart = 2
        let silent = makeGateway(.exercise, rows)
        silent.refusals["staff_exercise_answers"] = "error.forbidden"
        for (gateway, key) in [(cut, "error.generic"), (silent, "error.forbidden")] {
            let bulk = BulkStore(gateway: gateway)
            await bulk.export(.exercise, as: .xlsx, Translator(strings: [:], locale: .fr))
            #expect(bulk.delivery == Delivery() && bulk.failureKey == key)
        }
    }

    @Test("les fichiers portent les mêmes noms que ceux du site")
    func names() {
        #expect(ExportFormat.xlsx.fileName(.lesson) == "overlearn-export-lesson.xlsx")
        #expect(ExportFormat.csv.fileName(.text) == "overlearn-export-text.csv")
        #expect(BulkKind.exercise.templateName == "overlearn-modele-exercise.csv")
    }

    @Test("un genre que la base ne connaît pas ne donne pas de modèle")
    func unknownKind() async {
        let bulk = BulkStore(gateway: SlicingStaff())
        await bulk.prepareTemplate(.text)
        #expect(bulk.failureKey == "error.OL035" && bulk.delivery.file == nil)
    }
}

@Suite("Import")
@MainActor
struct BulkImportTests {
    private nonisolated static let file = Data("slug;title_fr\nun;Titre\ndeux;Autre".utf8)
    private static let report = """
        {"total":2,"valid":1,"rejected":1,"published_updates":1,"rows":[
         {"line":2,"ok":true,"errors":[]},{"line":3,"ok":false,"errors":["Le thème manque."]}]}
        """

    private func makeGateway(report: String = Self.report) -> SlicingStaff {
        let gateway = SlicingStaff()
        gateway.functions = [
            "validate_content_import": report,
            "import_content": #"{"rows":2,"created":1,"updated":0,"imported":1,"rejected":[]}"#,
        ]
        return gateway
    }

    private func checked(_ gateway: SlicingStaff) async -> BulkStore {
        let bulk = BulkStore(gateway: gateway)
        await bulk.choose(.text) { Self.file }
        return bulk
    }

    @Test("ce qui s'importe est exactement ce qui a été vérifié")
    func sameRequest() async {
        let gateway = makeGateway()
        let bulk = await checked(gateway)
        let state = bulk.state(.text)
        #expect(state.canConfirm && !state.updatesExisting)
        #expect(state.report?.publishedUpdates == 1)
        #expect(state.report?.refused.map(\.line) == [3])
        await bulk.confirm(.text)
        #expect(gateway.calls.map(\.function) == ["validate_content_import", "import_content"])
        #expect(gateway.calls[0].parameters == gateway.calls[1].parameters)
        #expect(
            gateway.calls[0].parameters == [
                "p_kind": .text("text"), "p_update_existing": .bool(false),
                "p_rows": .list([
                    .object(["slug": .text("un"), "title_fr": .text("Titre")]),
                    .object(["slug": .text("deux"), "title_fr": .text("Autre")]),
                ]),
            ])
        #expect(bulk.state(.text).result?.created == 1)
    }

    @Test("changer la case jette le rapport et revérifie le fichier gardé")
    func option() async {
        let gateway = makeGateway()
        let bulk = await checked(gateway)
        await bulk.setUpdatesExisting(true, .text)
        #expect(gateway.calls.count == 2)
        #expect(gateway.calls[1].parameters["p_update_existing"] == .bool(true))
        #expect(gateway.calls[1].parameters["p_rows"] == gateway.calls[0].parameters["p_rows"])
        // Sans fichier, il n'y a rien à vérifier.
        await bulk.setUpdatesExisting(true, .lesson)
        #expect(gateway.calls.count == 2)
        #expect(bulk.state(.lesson).updatesExisting && !bulk.state(.lesson).isWorking)
    }

    @Test("pendant un appel, ni la case ni un second appui ne comptent")
    func once() async throws {
        var state = ImportState(kind: .text)
        state.choose()
        state.read([["slug": "un"]])
        let request = try #require(state.toCheck)
        state.accept(try JSONDecoder().decode(ImportReport.self, from: Data(Self.report.utf8)),
            for: request)
        #expect(state.toCheck == nil)
        #expect(state.confirm() == request)
        let working = state
        #expect(state.confirm() == nil)
        state.setUpdatesExisting(true)
        #expect(state == working)

        // Importé, le fichier est oublié : la case ne le renvoie pas.
        let gateway = makeGateway()
        let bulk = await checked(gateway)
        await bulk.confirm(.text)
        await bulk.confirm(.text)
        await bulk.setUpdatesExisting(true, .text)
        #expect(gateway.calls.count == 2)
    }

    @Test("aucune ligne prête, aucun bouton")
    func nothingValid() async {
        let gateway = makeGateway(report: #"{"total":2,"valid":0,"rejected":2,"rows":[]}"#)
        let bulk = await checked(gateway)
        #expect(bulk.state(.text).report != nil && !bulk.state(.text).canConfirm)
        await bulk.confirm(.text)
        #expect(gateway.calls.count == 1)
    }

    @Test("un refus reste affiché, et le rapport avec lui")
    func refusal() async {
        let gateway = makeGateway()
        gateway.refusals["import_content"] = "error.OL033"
        let bulk = await checked(gateway)
        await bulk.confirm(.text)
        let state = bulk.state(.text)
        #expect(state.failureKey == "error.OL033" && state.report != nil && state.canConfirm)
    }

    @Test("un fichier illisible, vide ou trop lourd n'appelle pas la base")
    func unreadable() async throws {
        let gateway = makeGateway()
        let bulk = BulkStore(gateway: gateway)
        let old = try #require("slug;titre\nun;Été".data(using: .isoLatin1))
        let files: [(Data?, String)] = [
            (old, "admin.import.badEncoding"), (Data("slug;titre\n".utf8), "admin.import.empty"),
            (nil, "error.OL051"),
        ]
        for (file, key) in files {
            await bulk.choose(.text) { file }
            #expect(bulk.state(.text).failureKey == key && !bulk.state(.text).isWorking)
        }
        #expect(gateway.calls.isEmpty)
    }

    @Test("une leçon refusée pour une ligne l'est tout entière")
    func wholeLesson() throws {
        let report = try JSONDecoder().decode(
            ImportReport.self,
            from: Data(
                """
                {"total":3,"valid":0,"rejected":3,"published_updates":0,"rows":[
                 {"line":2,"ok":false,"errors":["Le titre de la section manque."]},
                 {"line":3,"ok":false,"errors":["Une autre ligne de cette leçon est refusée."]},
                 {"line":4,"ok":false,"errors":["Une autre ligne de cette leçon est refusée."]}]}
                """.utf8))
        #expect(report.refused.map(\.line) == [2, 3, 4])
        let result = try JSONDecoder().decode(
            ImportResult.self,
            from: Data(
                """
                {"rows":3,"created":0,"updated":0,"imported":0,"rejected":[
                 {"line":2,"errors":["a"]},{"line":3,"errors":["b"]},{"line":4,"errors":["b"]}]}
                """.utf8))
        #expect(result.imported == 0 && result.rejected.count == 3)
    }

    @Test("un fichier choisi ne se lit jamais au-delà de sa limite")
    func bounded() async throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).csv")
        try Self.file.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(try await BoundedFile.read(file, maximum: Self.file.count) == Self.file)
        #expect(try await BoundedFile.read(file, maximum: Self.file.count - 1) == nil)
        let missing = file.appendingPathExtension("absent")
        await #expect(throws: (any Error).self) {
            try await BoundedFile.read(missing, maximum: 10)
        }
    }
}
