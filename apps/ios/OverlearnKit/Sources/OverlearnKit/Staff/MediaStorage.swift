import Foundation

/**
 LE STOCKAGE DES IMAGES, VU DE L'ÉQUIPE (lot A4).

 À part de `StaffGateway`, qui ne parle qu'à la base. Le seau est privé, et chaque appel
 part avec le jeton du membre de l'équipe : c'est le stockage qui vérifie son rôle.
 */
public protocol MediaStorage: Sendable {
    /// Une adresse d'une heure par fichier, en UN appel. Un chemin que le stockage n'a pas
    /// est absent de la réponse.
    func addresses(of paths: [String]) async throws -> [String: URL]
    func read(_ address: URL) async throws -> Data
    func upload(_ bytes: Data, as format: ImageFormat, to path: String) async throws
    /// Un échec ne remonte pas : la fiche, elle, est déjà partie.
    func remove(_ path: String) async
}

/// Sans stockage, aucune vignette et aucun envoi : l'aperçu d'un test, par exemple.
struct NoMediaStorage: MediaStorage {
    func addresses(of paths: [String]) async throws -> [String: URL] { [:] }
    func read(_ address: URL) async throws -> Data {
        throw OverlearnRequestFailure(errorKey: "error.notFound")
    }
    func upload(_ bytes: Data, as format: ImageFormat, to path: String) async throws {
        throw OverlearnRequestFailure(errorKey: "admin.media.uploadFailed")
    }
    func remove(_ path: String) async {}
}

public final class SupabaseMediaStorage: MediaStorage {
    /// Assez pour parcourir une liste, trop court pour circuler.
    static let addressLifetime = 3600
    private static let bucket = "media"

    private let root: URL
    private let publishableKey: String
    private let tokens: any AuthGateway

    public init(config: OverlearnConfig, tokens: any AuthGateway) {
        self.root = config.supabaseURL.appendingPathComponent("storage/v1")
        self.publishableKey = config.publishableKey
        self.tokens = tokens
    }

    private struct SignRequest: Encodable {
        let expiresIn: Int
        let paths: [String]
    }

    private struct SignedPath: Decodable {
        let path: String?
        /// `null` pour un fichier absent, relative au stockage sinon.
        let signedURL: String?
    }

    public func addresses(of paths: [String]) async throws -> [String: URL] {
        if paths.isEmpty { return [:] }
        let body = try JSONEncoder().encode(
            SignRequest(expiresIn: Self.addressLifetime, paths: paths))
        let reply = try await send(
            "adresses media", "POST", "object/sign/\(Self.bucket)", body, "application/json")
        do {
            return try JSONDecoder().decode([SignedPath].self, from: reply)
                .reduce(into: [:]) { result, signed in
                    guard let path = signed.path, let relative = signed.signedURL else { return }
                    result[path] = URL(string: root.absoluteString + relative)
                }
        } catch {
            throw OverlearnRequestFailure(postgrest: error, appel: "adresses media")
        }
    }

    /// L'adresse est signée : elle s'emploie sans en-tête.
    public func read(_ address: URL) async throws -> Data {
        let bytes = try await perform("lecture media", URLRequest(url: address))
        guard !bytes.isEmpty else {
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        return bytes
    }

    public func upload(_ bytes: Data, as format: ImageFormat, to path: String) async throws {
        _ = try await send(
            "envoi media", "POST", "object/\(Self.bucket)/\(path)", bytes, format.mimeType,
            refusalKey: "admin.media.uploadFailed")
    }

    public func remove(_ path: String) async {
        do {
            let body = try JSONEncoder().encode(["prefixes": [path]])
            _ = try await send(
                "retrait media", "DELETE", "object/\(Self.bucket)", body, "application/json")
        } catch {
            // Sans le chemin : un nom de fichier peut porter un prénom.
            #if DEBUG
                OverlearnLog.refusal(
                    call: "retrait media", reason: "une image sans fiche est restée au stockage")
            #endif
        }
    }

    private func send(
        _ name: String, _ method: String, _ path: String, _ body: Data, _ contentType: String,
        refusalKey: String = OverlearnErrorKeys.generic
    ) async throws -> Data {
        guard let token = await tokens.accessToken() else {
            #if DEBUG
                OverlearnLog.refusal(call: name, reason: "aucun jeton d'accès (session absente)")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        var request = URLRequest(url: root.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        // Le chemin porte un suffixe au hasard : remplacer un fichier serait un accident.
        request.setValue("false", forHTTPHeaderField: "x-upsert")
        request.httpBody = body
        return try await perform(name, request, refusalKey: refusalKey)
    }

    private func perform(
        _ name: String, _ request: URLRequest, refusalKey: String = OverlearnErrorKeys.generic
    ) async throws -> Data {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await OverlearnHTTP.transfer.data(for: request)
        } catch {
            throw OverlearnRequestFailure(postgrest: error, appel: name)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            #if DEBUG
                OverlearnLog.refusal(call: name, reason: "réponse \(status) du stockage")
            #endif
            throw OverlearnRequestFailure(errorKey: refusalKey)
        }
        return data
    }
}

/**
 LES VIGNETTES, EN MÉMOIRE SEULEMENT.

 Une image en brouillon n'a rien à faire sur le téléphone d'un membre de l'équipe : rien
 n'est écrit sur le disque, et tout part avec la visite.
 */
public actor Thumbnails {
    private final class Held {
        let picture: Picture
        init(_ picture: Picture) { self.picture = picture }
    }

    private let storage: any MediaStorage
    private let now: @Sendable () -> ContinuousClock.Instant
    private let pictures = NSCache<NSString, Held>()
    private var addresses: [String: URL] = [:]
    /// Les chemins déjà demandés. Sans adresse, le stockage n'a pas le fichier.
    private var asked: Set<String> = []
    /// Un peu avant que le stockage ne ferme les adresses.
    private var renewal: ContinuousClock.Instant?
    private var signing: Task<Void, any Error>?

    init(
        storage: any MediaStorage,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        self.storage = storage
        self.now = now
        // Une centaine de vignettes.
        pictures.totalCostLimit = 16 * 1024 * 1024
    }

    /// La vignette, ou `nil` si elle ne se lit pas. `paths` : toute la liste, signée d'un
    /// coup. `side` : son plus grand côté, en pixels.
    public func picture(_ path: String, among paths: [String], side: Int) async -> Picture? {
        let key = "\(side) \(path)" as NSString
        if let held = pictures.object(forKey: key) { return held.picture }
        guard let signed = try? await address(of: path, among: paths),
            let bytes = try? await storage.read(signed),
            let picture = await Self.decode(bytes, side)
        else { return nil }
        pictures.setObject(
            Held(picture), forKey: key, cost: picture.image.bytesPerRow * picture.image.height)
        return picture
    }

    /// La liste vient d'être relue : un fichier absent tout à l'heure est peut-être là.
    func renew() {
        addresses = [:]
        asked = []
        renewal = nil
    }

    private func address(of path: String, among paths: [String]) async throws -> URL? {
        if let renewal, now() >= renewal { renew() }
        while !asked.contains(path) {
            // Toutes les lignes demandent en même temps : une seule signature part.
            try await (signing ?? sign(Set(paths).union([path]))).value
        }
        return addresses[path]
    }

    private func sign(_ paths: Set<String>) -> Task<Void, any Error> {
        let task = Task {
            defer { signing = nil }
            let signed = try await storage.addresses(of: paths.sorted())
            addresses.merge(signed) { $1 }
            asked.formUnion(paths)
            renewal = renewal ?? now().advanced(by: .seconds(55 * 60))
        }
        signing = task
        return task
    }

    /// Hors de l'acteur : décoder une image n'arrête pas les autres.
    private nonisolated static func decode(_ bytes: Data, _ side: Int) async -> Picture? {
        ImageCleaner.thumbnail(bytes, side: side)
    }
}
