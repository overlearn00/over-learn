import Foundation

/**
 LIRE UN FICHIER CHOISI, AVEC UNE LIMITE.

 La taille annoncée peut manquer ou mentir (un fichier d'iCloud pas encore descendu). On
 lit donc par tranches, et on s'arrête dès que la limite est passée : la mémoire ne reçoit
 jamais plus.
 */
public enum BoundedFile {
    /// Les octets du fichier, ou `nil` s'il dépasse `maximum`.
    public static func read(_ url: URL, maximum: Int) async throws -> Data? {
        // Une file, et non une tâche : attendre un téléchargement d'iCloud bloque le fil.
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try coordinated(url, maximum) })
            }
        }
    }

    private static func coordinated(_ url: URL, _ maximum: Int) throws -> Data? {
        // Le droit de lire ce fichier, donné par le sélecteur du système.
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        var failure: NSError?
        var result: Result<Data?, any Error>?
        NSFileCoordinator().coordinate(
            readingItemAt: url, options: .withoutChanges, error: &failure
        ) { url in
            result = Result { try bytes(of: url, maximum) }
        }
        guard let result else { throw failure ?? CocoaError(.fileReadUnknown) }
        return try result.get()
    }

    private static func bytes(of url: URL, _ maximum: Int) throws -> Data? {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var bytes = Data()
        while let slice = try file.read(upToCount: 1 << 20), !slice.isEmpty {
            bytes.append(slice)
            if bytes.count > maximum { return nil }
        }
        return bytes
    }
}
