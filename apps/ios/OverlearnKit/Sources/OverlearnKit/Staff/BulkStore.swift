import Foundation
import Observation

/// Les lectures et les gestes de l'import et de l'export (lot A4).
extension StaffGateway {
    /// Les colonnes du modèle : la base est seule à les connaître.
    func importColumns(_ kind: BulkKind) async throws -> [String] {
        let columns: [String]? = try await value(
            "content_import_columns", ["p_kind": .text(kind.rawValue)])
        guard let columns else { throw OverlearnRequestFailure(errorKey: "error.OL035") }
        return columns
    }

    func checkImport(_ request: ImportRequest) async throws -> ImportReport {
        try await value("validate_content_import", request.parameters)
    }

    func runImport(_ request: ImportRequest) async throws -> ImportResult {
        try await value("import_content", request.parameters)
    }

    /// TOUT OU RIEN. Une tranche en erreur, ou des bonnes réponses illisibles, lèvent : un
    /// fichier partiel aurait l'air complet, et serait réimporté comme tel.
    func exportRows(_ kind: BulkKind) async throws -> ExportRows {
        switch kind {
        case .text:
            let texts: [AdminText] = try await everyRow(kind.query)
            return BulkExport.rows(texts)
        case .lesson:
            let lessons: [AdminLesson] = try await everyRow(kind.query)
            return BulkExport.rows(lessons)
        case .exercise:
            let exercises: [ExportedExercise] = try await everyRow(kind.query)
            // APRÈS les exercices : aucun de ceux qu'on a lus ne peut y manquer.
            let answers: [String: Int] = try await value("staff_exercise_answers")
            return BulkExport.rows(exercises, answers: answers)
        }
    }
}

/// Un fichier entier, en mémoire, qui attend que la personne dise où le mettre.
public struct ReadyFile: Sendable, Equatable {
    public let name: String
    public let format: ExportFormat
    public let bytes: Data
}

/// Où en est la remise d'un modèle ou d'un export.
public struct Delivery: Sendable, Equatable {
    public internal(set) var isWorking = false
    public internal(set) var file: ReadyFile?
    /// Les exercices absents du fichier. Au-dessus de zéro, on le dit d'abord.
    public internal(set) var leftOut = 0
    /// Le sélecteur du système est ouvert, ou doit l'être.
    public internal(set) var isPlacing = false
}

/**
 L'IMPORT ET L'EXPORT (lot A4). La base vérifie et écrit ; ici on lit un fichier, on
 l'envoie, et on montre sa réponse. Les étapes, et ce qui part à chacune, sont dans
 `ImportState`.
 */
@Observable
@MainActor
public final class BulkStore {
    public private(set) var imports = Dictionary(
        uniqueKeysWithValues: BulkKind.allCases.map { ($0, ImportState(kind: $0)) })
    public private(set) var delivery = Delivery()
    /// Le message de la remise : l'import a les siens, dans sa carte.
    public private(set) var noticeKey: String?
    public private(set) var failureKey: String?
    public private(set) var messageTick = 0

    private let gateway: any StaffGateway

    public init(gateway: any StaffGateway) { self.gateway = gateway }

    public func state(_ kind: BulkKind) -> ImportState {
        imports[kind] ?? ImportState(kind: kind)
    }

    /// On quitte l'écran : ce qu'il disait est oublié. Ce qui tourne encore garde sa place,
    /// et son résultat attend le retour.
    public func leave() {
        for kind in BulkKind.allCases where !state(kind).isWorking {
            imports[kind] = ImportState(kind: kind)
        }
        guard !delivery.isWorking, !delivery.isPlacing else { return }
        delivery = Delivery()
        (noticeKey, failureKey) = (nil, nil)
    }

    // ---------------------------------------------------------------- l'import

    private func change(_ kind: BulkKind, _ gesture: (inout ImportState) -> Void) {
        var state = self.state(kind)
        gesture(&state)
        imports[kind] = state
    }

    /**
     Choisir un fichier le fait vérifier aussitôt, comme sur le site.

     `bytes` rend `nil` quand le fichier dépasse la limite : la base répondrait qu'il a
     trop de lignes.
     */
    public func choose(
        _ kind: BulkKind, bytes: @escaping @Sendable () async throws -> Data?
    ) async {
        guard !state(kind).isWorking else { return }
        change(kind) { $0.choose() }
        do {
            guard let data = try await bytes() else {
                throw OverlearnRequestFailure(errorKey: "error.OL051")
            }
            let rows = try await Self.rows(of: data)
            change(kind) { $0.read(rows) }
        } catch {
            return refuse(kind, error)
        }
        await check(kind)
    }

    public func setUpdatesExisting(_ isOn: Bool, _ kind: BulkKind) async {
        change(kind) { $0.setUpdatesExisting(isOn) }
        await check(kind)
    }

    private func check(_ kind: BulkKind) async {
        guard let request = state(kind).toCheck else { return }
        do {
            let report = try await gateway.checkImport(request)
            change(kind) { $0.accept(report, for: request) }
        } catch {
            refuse(kind, error)
        }
    }

    public func confirm(_ kind: BulkKind) async {
        var state = self.state(kind)
        guard let request = state.confirm() else { return }
        imports[kind] = state
        do {
            let result = try await gateway.runImport(request)
            change(kind) { $0.finish(result) }
        } catch {
            refuse(kind, error)
        }
    }

    private func refuse(_ kind: BulkKind, _ error: any Error) {
        change(kind) { $0.fail(ContentFailure(error).key) }
    }

    /// Hors du fil principal : dix mégaoctets se lisent en plus d'une image.
    private nonisolated static func rows(of data: Data) async throws -> [[String: String]] {
        try ImportState.rows(of: data)
    }

    // ----------------------------------------------------- les modèles et l'export

    public func prepareTemplate(_ kind: BulkKind) async {
        let gateway = self.gateway
        await prepare {
            let columns = try await gateway.importColumns(kind)
            return (
                ReadyFile(
                    name: kind.templateName, format: .csv, bytes: BulkTemplate.csv(kind, columns)),
                0
            )
        }
    }

    /// Les en-têtes du classeur sont dans la langue de l'écran.
    public func export(
        _ kind: BulkKind, as format: ExportFormat, _ translator: Translator
    ) async {
        let gateway = self.gateway
        await prepare {
            let columns = try await gateway.importColumns(kind)
            let export = try await gateway.exportRows(kind)
            let bytes =
                format == .csv
                ? BulkExport.csv(columns, export.rows)
                : BulkExport.workbook(kind, columns, export.rows, translator)
            return (
                ReadyFile(name: format.fileName(kind), format: format, bytes: bytes),
                export.leftOut
            )
        }
    }

    /// Le fichier se fabrique en entier avant qu'on demande où le mettre.
    private func prepare(
        _ make: @escaping @Sendable () async throws -> (ReadyFile, leftOut: Int)
    ) async {
        guard !delivery.isWorking else { return }
        delivery = Delivery(isWorking: true)
        (noticeKey, failureKey) = (nil, nil)
        do {
            let (file, leftOut) = try await make()
            delivery = Delivery(file: file, leftOut: leftOut, isPlacing: leftOut == 0)
        } catch {
            delivery = Delivery()
            fail(error)
        }
    }

    /// Prévenue, la personne veut quand même le fichier des autres exercices.
    public func exportWithoutThem() {
        delivery.leftOut = 0
        delivery.isPlacing = delivery.file != nil
    }

    /// Le sélecteur se ferme ; ce qu'il a fait est dit par l'un des trois gestes suivants.
    public func pickerClosed() { delivery.isPlacing = false }

    /// Le fichier est à sa place : l'application n'en garde rien.
    public func placed() {
        delivery = Delivery()
        noticeKey = "admin.saved"
        messageTick += 1
    }

    public func placingFailed(_ error: any Error) {
        delivery = Delivery()
        fail(error)
    }

    public func abandon() {
        if !delivery.isWorking { delivery = Delivery() }
    }

    private func fail(_ error: any Error) {
        failureKey = ContentFailure(error).key
        messageTick += 1
    }
}
