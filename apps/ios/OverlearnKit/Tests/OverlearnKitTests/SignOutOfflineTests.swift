import Auth
import Foundation
import Testing

@testable import OverlearnKit

/// Le Trousseau, en mémoire : un exécutable de test n'en a pas.
private final class MemoryStorage: AuthLocalStorage {
    private let lock = NSLock()
    nonisolated(unsafe) private var values: [String: Data] = [:]

    func store(key: String, value: Data) throws { lock.withLock { values[key] = value } }
    func retrieve(key: String) throws -> Data? { lock.withLock { values[key] } }
    func remove(key: String) throws { lock.withLock { values[key] = nil } }
}

/**
 SE DÉCONNECTER SANS RÉSEAU.

 La vraie bibliothèque, dans la version épinglée, avec un réseau qui ne répond
 qu'à la connexion : c'est son comportement qui est mesuré, pas une imitation.
 */
@Suite("Déconnexion sans réseau")
@MainActor
struct SignOutOfflineTests {
    nonisolated private static let session = """
        {
          "access_token": "jeton-de-test",
          "token_type": "bearer",
          "expires_in": 3600,
          "expires_at": 4102444800,
          "refresh_token": "rafraichissement-de-test",
          "user": {
            "id": "f33d3ec9-a2ee-47c4-80e1-5bd919f3d8b8",
            "aud": "authenticated",
            "role": "authenticated",
            "email": "parent@example.test",
            "app_metadata": {},
            "user_metadata": {},
            "created_at": "2026-01-01T10:00:00.000000Z",
            "updated_at": "2026-01-01T10:00:00.000000Z"
          }
        }
        """

    private func makeGateway(_ storage: MemoryStorage) throws -> SupabaseAuthGateway {
        let url = try #require(URL(string: "https://exemple.test/auth/v1"))
        return SupabaseAuthGateway(
            client: AuthClient(
                url: url,
                localStorage: storage,
                logger: nil,
                fetch: { request in
                    guard let asked = request.url, asked.path.hasSuffix("/token"),
                        let response = HTTPURLResponse(
                            url: asked, statusCode: 200, httpVersion: nil, headerFields: nil)
                    else { throw URLError(.notConnectedToInternet) }
                    return (Data(Self.session.utf8), response)
                },
                autoRefreshToken: false
            ))
    }

    @Test("sans réseau, l'appareil oublie la session et l'écran le montre")
    func offlineSignOut() async throws {
        let gateway = try makeGateway(MemoryStorage())
        let session = AccountSession(gateway: gateway)
        await session.signIn(email: "parent@example.test", password: "mot-de-passe-de-test")
        #expect(await gateway.restore() != nil)

        await session.signOut()

        #expect(await gateway.restore() == nil)
        #expect(session.state == .signedOut)
        #expect(session.errorKey == nil)
    }
}
