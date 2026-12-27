import Foundation

/**
 CE QUE L'APPLICATION DEMANDE AU SITE (ADR 0093, lot A5).

 Trois gestes et une lecture exigent une clé secrète, qui n'entre jamais dans une
 application. Tout le reste va droit à la base. Le contrat est dans
 `docs/admin-natif-briques.md`.
 */
public enum SiteEndpoint: String, Sendable, CaseIterable {
    case invitation = "/api/admin/invitation"
    case testFamily = "/api/admin/famille-test"
    case plan = "/api/admin/formule-stripe"
    case planStates = "/api/admin/formules-etat"
}

/// La réponse du site. Rien n'y porte ce qui a été envoyé.
public enum SiteReply: Sendable, Equatable {
    /// `{"ok": "<clé>"}`
    case done(String)
    /// Une lecture : le corps, à lire par qui l'a demandée.
    case data(StaffJSON)
    /// `{"error": "<clé>"}`, une réponse illisible, ou pas de réponse du tout.
    case refused(String)

    /// Le geste a pu avoir lieu ou non : personne ne l'a dit.
    static let lost = SiteReply.refused(OverlearnErrorKeys.generic)
    static let refusedSession = 401

    static func read(status: Int, body: Data) -> SiteReply {
        guard let answer = try? JSONDecoder().decode(StaffJSON.self, from: body),
            case .object = answer
        else { return lost }
        guard status == 200 else { return key(answer, "error").map(refused) ?? lost }
        guard answer["ok"] != nil else { return .data(answer) }
        return key(answer, "ok").map(done) ?? lost
    }

    /// Une page d'erreur ou un message brut n'est pas une clé : rien n'en est montré.
    private static func key(_ answer: StaffJSON, _ field: String) -> String? {
        guard let key = answer[field]?.asText,
            key.matches("[A-Za-z][A-Za-z0-9]*(?:\\.[A-Za-z0-9_]+)+")
        else { return nil }
        return key
    }

    /// La clé du refus. Une lecture là où un geste était attendu n'en confirme aucun.
    var refusalKey: String {
        guard case .refused(let key) = self else { return OverlearnErrorKeys.generic }
        return key
    }
}

/**
 LES GESTES QUI PASSENT PAR LE SITE.

 Ils ne lèvent pas : un appel sans réponse rend `SiteReply.lost`. Le geste a pu avoir
 lieu, et l'écran relit avant de proposer un nouvel essai.
 */
public protocol SiteGateway: Sendable {
    func post(_ endpoint: SiteEndpoint, _ body: [String: StaffJSON]) async -> SiteReply
}

/**
 LE JETON NE PART QUE LÀ : à cette adresse, en HTTPS, dans l'en-tête `Authorization`. Les
 redirections ne sont pas suivies, elles l'emporteraient ailleurs.

 Rien n'est journalisé. Un corps peut porter une adresse, un mot de passe ou un code
 parental, et aucun n'est gardé ici.
 */
public final class SiteCalls: SiteGateway {
    private let address: String
    private let tokens: any AuthGateway
    private let session: URLSession

    /// `nil` si l'adresse du site manque ou ne peut pas servir.
    public convenience init?(siteURL: URL?, tokens: any AuthGateway) {
        self.init(siteURL: siteURL, tokens: tokens, configuration: .ephemeral)
    }

    init?(siteURL: URL?, tokens: any AuthGateway, configuration: URLSessionConfiguration) {
        guard let address = Self.address(siteURL) else { return nil }
        self.address = address
        self.tokens = tokens
        // Créer une famille enchaîne plusieurs écritures : elle prend quelques secondes.
        configuration.timeoutIntervalForRequest = 45
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        self.session = URLSession(
            configuration: configuration, delegate: NoRedirection(), delegateQueue: nil)
    }

    deinit { session.finishTasksAndInvalidate() }

    /// L'adresse, sans barre finale. Le jeton part avec chaque appel : il ne sort donc
    /// qu'en HTTPS.
    static func address(_ url: URL?) -> String? {
        guard let url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
            parts.scheme?.lowercased() == "https",
            parts.host?.matches("[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*") == true,
            parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil
        else { return nil }
        var address = url.absoluteString
        while address.hasSuffix("/") { address.removeLast() }
        return address
    }

    public func post(_ endpoint: SiteEndpoint, _ body: [String: StaffJSON]) async -> SiteReply {
        guard let payload = try? JSONEncoder().encode(body) else { return .lost }
        // « Par sécurité, reconnectez-vous pour faire cette action. »
        guard let token = await tokens.accessToken() else { return .refused("error.OL004") }
        guard let (status, answer) = await send(endpoint, payload, token) else { return .lost }
        // Refusé avant tout geste : un second essai, avec un jeton neuf, ne double rien.
        if status == SiteReply.refusedSession, let fresh = await tokens.renewedAccessToken(),
            fresh != token
        {
            guard let (status, answer) = await send(endpoint, payload, fresh) else {
                return .lost
            }
            return .read(status: status, body: answer)
        }
        return .read(status: status, body: answer)
    }

    private func send(
        _ endpoint: SiteEndpoint, _ payload: Data, _ token: String
    ) async -> (Int, Data)? {
        guard let url = URL(string: address + endpoint.rawValue) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = payload
        guard let (data, response) = try? await session.data(for: request),
            let status = (response as? HTTPURLResponse)?.statusCode
        else { return nil }
        return (status, data)
    }
}

/// Une redirection se lit comme une réponse, qui n'est pas un succès.
final class NoRedirection: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? { nil }
}
