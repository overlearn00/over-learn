import OverlearnKit
import SwiftUI
import UniformTypeIdentifiers

/**
 CE QUI ENTRE ET SORT DU TÉLÉPHONE (lot A4).

 Les sélecteurs du système, et eux seuls : l'application ne reçoit que la photo ou le
 fichier désigné, et n'écrit qu'à l'endroit choisi. Aucune permission n'est demandée.
 */

/// Une photo choisie dans la photothèque. Son nom n'est jamais lu.
struct LibraryPhoto: Transferable {
    /// `nil` : trop lourde pour être lue.
    let bytes: Data?

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { received in
            LibraryPhoto(
                bytes: try await BoundedFile.read(
                    received.file, maximum: ImageBounds.maximumOriginalBytes))
        }
    }
}

/// Un modèle ou un export, que le système écrit là où la personne le demande.
struct BulkDocument: FileDocument {
    static let readableContentTypes: [UTType] = []
    static let writableContentTypes: [UTType] = ExportFormat.allCases.map(\.contentType)

    let bytes: Data

    init(_ file: ReadyFile) { bytes = file.bytes }

    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

extension ExportFormat {
    var contentType: UTType {
        switch self {
        case .csv: return .commaSeparatedText
        case .xlsx:
            return UTType(filenameExtension: rawValue) ?? .spreadsheet
        }
    }
}
