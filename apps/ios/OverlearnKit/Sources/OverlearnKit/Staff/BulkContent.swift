import Foundation

/**
 IMPORT ET EXPORT EN MASSE (lot A4) — port de `app/admin/import`, `app/admin/export` et
 `components/import-panel.tsx`.
 */

/// Les trois contenus qu'un fichier peut porter.
public enum BulkKind: String, Sendable, CaseIterable, Identifiable {
    case text, exercise, lesson

    public var id: String { rawValue }

    /// Le titre de la carte, et l'onglet du classeur.
    public var titleKey: String {
        switch self {
        case .text: return "admin.texts.title"
        case .exercise: return "admin.exercises.title"
        case .lesson: return "admin.lessons.title"
        }
    }

    public var templateKey: String {
        switch self {
        case .text: return "admin.import.template.text"
        case .exercise: return "admin.import.template.exercise"
        case .lesson: return "admin.import.template.lesson"
        }
    }

    public var templateName: String { "overlearn-modele-\(rawValue).csv" }

    /// Ce que l'export demande à la base, tranche par tranche.
    var query: AdminListQuery {
        switch self {
        case .text: return sliced("texts", AdminText.columns, by: "slug")
        case .lesson: return sliced("lessons", AdminLesson.columns, by: "slug")
        case .exercise:
            // `id` départage les exercices nés au même instant, ceux d'un même import.
            var query = sliced("exercises", ExportedExercise.columns, by: "created_at")
            query.then = "id"
            return query
        }
    }

    private func sliced(_ table: String, _ columns: String, by order: String) -> AdminListQuery {
        // Loin sous les mille lignes auxquelles l'API coupe une réponse.
        AdminListQuery(
            table: table, columns: columns, order: order, ascending: true, limit: 500)
    }
}

public enum ExportFormat: String, Sendable, CaseIterable, Identifiable {
    case xlsx, csv

    public var id: String { rawValue }

    public func labelKey(_ kind: BulkKind) -> String {
        switch (self, kind) {
        case (.xlsx, .text): return "admin.export.xlsx.text"
        case (.xlsx, .exercise): return "admin.export.xlsx.exercise"
        case (.xlsx, .lesson): return "admin.export.xlsx.lesson"
        case (.csv, .text): return "admin.export.text"
        case (.csv, .exercise): return "admin.export.exercise"
        case (.csv, .lesson): return "admin.export.lesson"
        }
    }

    public func fileName(_ kind: BulkKind) -> String {
        "overlearn-export-\(kind.rawValue).\(rawValue)"
    }
}

// ------------------------------------------------------------------- l'export

/// Un exercice, tel que l'export le lit.
struct ExportedExercise: Decodable, Sendable {
    static let columns = "id,code,type,subject_code,level_code,content,texts(slug)"

    struct LinkedText: Decodable, Sendable { let slug: String }

    let id: String
    let code: String?
    let type: String
    let subjectCode: String
    let levelCode: String
    let content: [String: ExerciseBody]?
    let text: LinkedText?

    enum CodingKeys: String, CodingKey {
        case id, code, type, content
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case text = "texts"
    }
}

/// Ce que l'export écrira, et combien d'exercices il laisse.
struct ExportRows: Sendable, Equatable {
    var rows: [[SheetCell]]
    var leftOut = 0
}

enum BulkExport {
    /// Les colonnes `choice_1` à `choice_4` du modèle d'import.
    static let choices = 4

    static func rows(_ texts: [AdminText]) -> ExportRows {
        ExportRows(
            rows: texts.map { text in
                cells([
                    text.slug, text.subjectCode, text.levelCode, text.themeSlug,
                    french(text.title), french(text.body),
                ])
            })
    }

    /// Une ligne par section. Une leçon sans section sort quand même, sur une ligne.
    static func rows(_ lessons: [AdminLesson]) -> ExportRows {
        ExportRows(
            rows: lessons.flatMap { lesson in
                let body = lesson.content[EditLanguage.fr.rawValue] ?? LessonBody()
                let sections =
                    body.sections.isEmpty ? [LessonSection(heading: "", body: "")] : body.sections
                return sections.map { section in
                    cells([
                        lesson.slug, lesson.subjectCode, lesson.levelCode, french(lesson.title),
                        body.summary, section.heading, section.body, section.kind ?? "",
                    ])
                }
            })
    }

    /**
     UN EXERCICE À CINQ OU SIX PROPOSITIONS N'ENTRE PAS DANS LE FICHIER.

     Le modèle a quatre colonnes. Coupé à quatre, l'exercice aurait l'air entier, et le
     réimport avec « mettre à jour » effacerait les autres propositions, même en ligne.
     On le laisse de côté, et l'écran dit combien AVANT de remettre le fichier.

     `answers` : le rang de la bonne proposition, par identifiant d'exercice.
     */
    static func rows(_ exercises: [ExportedExercise], answers: [String: Int]) -> ExportRows {
        var result = ExportRows(rows: [])
        for exercise in exercises {
            let body = exercise.content?[EditLanguage.fr.rawValue] ?? ExerciseBody()
            guard body.choices.count <= choices else {
                result.leftOut += 1
                continue
            }
            let labels = (0..<choices).map {
                $0 < body.choices.count ? body.choices[$0].label : ""
            }
            let answer = answers[exercise.id] ?? 0
            result.rows.append(
                cells([
                    exercise.code ?? "", exercise.type, exercise.subjectCode, exercise.levelCode,
                    exercise.text?.slug ?? "", body.prompt,
                ]) + cells(labels)
                    // Une réponse qui manque n'est pas un zéro.
                    + [answer > 0 ? .number(answer) : .text(""), .text(body.explanation)])
        }
        return result
    }

    /// Le CSV garde les noms techniques des colonnes : c'est lui qui se réimporte.
    static func csv(_ columns: [String], _ rows: [[SheetCell]]) -> Data {
        Data(CSVFile.write([columns] + rows.map { $0.map(\.plain) }).utf8)
    }

    /// Le classeur porte des en-têtes lisibles, dans la langue de l'écran.
    static func workbook(
        _ kind: BulkKind, _ columns: [String], _ rows: [[SheetCell]], _ translator: Translator
    ) -> Data {
        let headings = columns.map { SheetCell.text(heading($0, translator)) }
        return Workbook.write(sheet: translator(kind.titleKey), [headings] + rows)
    }

    /// `choice_3` → « Proposition 3 ». Sans texte, le nom technique, jamais la clé.
    static func heading(_ column: String, _ translator: Translator) -> String {
        let prefix = "choice_"
        let rank = column.hasPrefix(prefix) ? Int(column.dropFirst(prefix.count)) : nil
        let key = "admin.export.column.\(rank == nil ? column : "choice")"
        let heading = translator(key, rank.map { ["n": .number(Double($0))] })
        return heading.isEmpty || heading == key ? column : heading
    }

    private static func cells(_ values: [String]) -> [SheetCell] { values.map(SheetCell.text) }

    private static func french(_ text: LocalisedText) -> String { LocalisedEdit.read(text, .fr) }
}

// ----------------------------------------------------------------- les modèles

/**
 LES MODÈLES À REMPLIR : les colonnes viennent de la base, les lignes d'exemple sont
 celles du site (`app/admin/import/modele`). La leçon en a deux : un tableur ne met pas
 une liste dans une cellule, et cela doit se voir.
 */
enum BulkTemplate {
    static func csv(_ kind: BulkKind, _ columns: [String]) -> Data {
        let rows = examples(kind).map { row in
            columns.indices.map { $0 < row.count ? row[$0] : "" }
        }
        return Data(CSVFile.write([columns] + rows).utf8)
    }

    private static func examples(_ kind: BulkKind) -> [[String]] {
        switch kind {
        case .text:
            return [
                [
                    "les-abeilles-du-quartier", "francais", "ce2", "nature-et-environnement",
                    "Les abeilles du quartier",
                    "Au printemps, les abeilles reviennent sur le balcon de Sarah. Elle a posé "
                        + "un pot de lavande, et elles ne s'en lassent pas.",
                ]
            ]
        case .exercise:
            return [
                [
                    // Le code reste vide : qui part de zéro crée, et la base le pose.
                    "", "reformulation", "francais", "ce2", "",
                    "Consigne : « Relève deux indices du printemps. » Quelle reformulation est "
                        + "correcte ?",
                    "Je dois trouver deux signes qui montrent que le printemps arrive.",
                    "Je dois recopier le premier paragraphe.", "Je dois compter les abeilles.",
                    "", "1",
                    "« Relever des indices » veut dire trouver des signes dans le texte, pas "
                        + "recopier ni compter.",
                ]
            ]
        case .lesson:
            let lesson = [
                "lire-un-pourcentage", "maths", "ce2", "Lire un pourcentage",
                "À quoi sert un pourcentage, et comment le lire sans se tromper.",
            ]
            return [
                lesson + [
                    "Ce qu'un pourcentage raconte",
                    "Un pourcentage compare une partie à un tout ramené à cent. « 20 % des "
                        + "élèves » veut dire : sur cent élèves, vingt.",
                    "notion",
                ],
                lesson + [
                    "Un exemple chiffré",
                    "Un pull coûte 40 euros, soldé à 25 %. La remise vaut 10 euros, donc le pull "
                        + "coûte 30 euros.",
                    "exemple",
                ],
            ]
        }
    }
}

// ------------------------------------------------------------------- l'import

/// Une ligne du rapport, ou une ligne refusée au moment d'écrire.
public struct ImportLine: Decodable, Sendable, Equatable {
    public let line: Int
    public let isAccepted: Bool
    public let errors: [String]

    enum CodingKeys: String, CodingKey {
        case line, errors
        case isAccepted = "ok"
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        line = try box.decode(Int.self, forKey: .line)
        isAccepted = try box.decodeIfPresent(Bool.self, forKey: .isAccepted) ?? false
        errors = try box.decodeIfPresent([String].self, forKey: .errors) ?? []
    }
}

/// La réponse de `validate_content_import`.
public struct ImportReport: Decodable, Sendable, Equatable {
    public let total: Int
    public let valid: Int
    public let rejected: Int
    /// Les contenus déjà en ligne qui seraient modifiés tout de suite.
    public let publishedUpdates: Int
    public let refused: [ImportLine]

    enum CodingKeys: String, CodingKey {
        case total, valid, rejected, rows
        case publishedUpdates = "published_updates"
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        total = try box.decode(Int.self, forKey: .total)
        valid = try box.decode(Int.self, forKey: .valid)
        rejected = try box.decode(Int.self, forKey: .rejected)
        publishedUpdates = try box.decodeIfPresent(Int.self, forKey: .publishedUpdates) ?? 0
        refused = try (box.decodeIfPresent([ImportLine].self, forKey: .rows) ?? [])
            .filter { !$0.isAccepted }
    }
}

/// La réponse de `import_content`.
public struct ImportResult: Decodable, Sendable, Equatable {
    public let imported: Int
    public let created: Int
    public let updated: Int
    public let rejected: [ImportLine]

    enum CodingKeys: String, CodingKey { case imported, created, updated, rejected }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        imported = try box.decode(Int.self, forKey: .imported)
        created = try box.decodeIfPresent(Int.self, forKey: .created) ?? 0
        updated = try box.decodeIfPresent(Int.self, forKey: .updated) ?? 0
        rejected = try box.decodeIfPresent([ImportLine].self, forKey: .rejected) ?? []
    }
}

/// Un appel, et tout ce qu'il emporte. Les deux fonctions prennent les mêmes.
struct ImportRequest: Sendable, Equatable {
    let kind: BulkKind
    let rows: [[String: String]]
    let updatesExisting: Bool

    var parameters: [String: StaffJSON] {
        [
            "p_kind": .text(kind.rawValue),
            "p_rows": .list(rows.map { .object($0.mapValues(StaffJSON.text)) }),
            "p_update_existing": .bool(updatesExisting),
        ]
    }
}

/**
 OÙ EN EST L'IMPORT D'UN GENRE.

 CE QUI S'IMPORTE EST EXACTEMENT CE QUI A ÉTÉ VÉRIFIÉ : `confirm` rend la demande de la
 vérification, pas les lignes et la case du moment. Un rapport ne peut donc pas décrire
 autre chose que ce qui va s'écrire.
 */
public struct ImportState: Sendable, Equatable {
    public let kind: BulkKind
    /// Décochée au départ : un vieux fichier réimporté par mégarde n'écrase rien.
    public private(set) var updatesExisting = false
    public private(set) var isWorking = false
    public private(set) var report: ImportReport?
    public private(set) var result: ImportResult?
    public private(set) var failureKey: String?
    /// Les lignes du fichier choisi, gardées pour vérifier à nouveau.
    private var rows: [[String: String]] = []
    private var checked: ImportRequest?

    public init(kind: BulkKind) { self.kind = kind }

    /// Un fichier est choisi : tout ce qui parlait du précédent s'efface.
    mutating func choose() {
        forget()
        rows = []
        isWorking = true
    }

    /// Le contenu du fichier, ou ce qui empêche de le lire. Illisible ou vide, il n'y a
    /// rien à demander à la base.
    static func rows(of bytes: Data) throws -> [[String: String]] {
        guard let text = CSVFile.text(of: bytes) else {
            throw OverlearnRequestFailure(errorKey: "admin.import.badEncoding")
        }
        let rows = CSVFile.objects(CSVFile.rows(text))
        guard !rows.isEmpty else { throw OverlearnRequestFailure(errorKey: "admin.import.empty") }
        return rows
    }

    mutating func read(_ rows: [[String: String]]) { self.rows = rows }

    /// La case change : le rapport décrivait l'autre choix, il disparaît. Le site
    /// redemande le fichier ; ici on l'a gardé, et `toCheck` le renvoie.
    mutating func setUpdatesExisting(_ isOn: Bool) {
        guard !isWorking, isOn != updatesExisting else { return }
        forget()
        updatesExisting = isOn
        isWorking = !rows.isEmpty
    }

    private mutating func forget() {
        (report, result, failureKey, checked) = (nil, nil, nil, nil)
    }

    /// Ce qui part à la vérification, ou `nil` s'il n'y a pas de fichier.
    var toCheck: ImportRequest? {
        guard isWorking, !rows.isEmpty, checked == nil else { return nil }
        return ImportRequest(kind: kind, rows: rows, updatesExisting: updatesExisting)
    }

    mutating func accept(_ report: ImportReport, for request: ImportRequest) {
        isWorking = false
        self.report = report
        checked = request
    }

    public var canConfirm: Bool { !isWorking && checked != nil && (report?.valid ?? 0) > 0 }

    /// Ce qui part à l'import. `nil` au second appui : le premier est en cours.
    mutating func confirm() -> ImportRequest? {
        guard canConfirm else { return nil }
        isWorking = true
        failureKey = nil
        return checked
    }

    /// Importé : le fichier est oublié, sinon la case le renverrait.
    mutating func finish(_ result: ImportResult) {
        forget()
        rows = []
        isWorking = false
        self.result = result
    }

    /// Le refus reste affiché ; le rapport aussi, s'il y en avait un.
    mutating func fail(_ key: String) {
        isWorking = false
        failureKey = key
    }
}
