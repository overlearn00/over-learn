import Foundation
import Testing

@testable import OverlearnKit

/// Une porte d'authentification de test : aucun réseau, donc une suite qui
/// tourne en quelques millisecondes et qui ne dépend pas d'un projet Supabase
/// joignable.
private final class FakeGateway: AuthGateway, @unchecked Sendable {
    var stored: OverlearnUser?
    var failure: OverlearnAuthFailure?
    var signOutFailure: OverlearnAuthFailure?
    var signInCalls = 0
    var transportFailure: URLError?
    var resetAddresses: [String] = []

    init(stored: OverlearnUser? = nil) { self.stored = stored }

    func restore() async -> OverlearnUser? { stored }

    func signIn(email: String, password: String) async throws -> OverlearnUser {
        signInCalls += 1
        if let failure { throw failure }
        let user = OverlearnUser(id: "u-1", email: email)
        stored = user
        return user
    }

    func signOut() async throws {
        if let signOutFailure { throw signOutFailure }
        stored = nil
    }

    func signUp(email: String, password: String) async throws -> OverlearnUser? {
        if let failure { throw failure }
        return nil
    }

    func requestPasswordReset(email: String) async throws {
        if let transportFailure { throw transportFailure }
        resetAddresses.append(email)
    }
}

@Suite("Session du compte")
@MainActor
struct AccountSessionTests {
    @Test("au lancement, l'état est inconnu avant d'avoir lu le Trousseau")
    func initialState() {
        let session = AccountSession(gateway: FakeGateway())
        #expect(session.state == .unknown)
        // « inconnu » et non « déconnecté » : afficher l'écran de connexion
        // avant d'avoir lu le Trousseau ferait clignoter l'application à chaque
        // lancement d'un parent déjà connecté.
    }

    @Test("une session en Trousseau est retrouvée au lancement")
    func restoreSignedIn() async {
        let gateway = FakeGateway(stored: OverlearnUser(id: "u-1", email: "parent@example.test"))
        let session = AccountSession(gateway: gateway)
        await session.restore()
        #expect(session.state == .signedIn(OverlearnUser(id: "u-1", email: "parent@example.test")))
    }

    @Test("sans session, l'état devient déconnecté")
    func restoreSignedOut() async {
        let session = AccountSession(gateway: FakeGateway())
        await session.restore()
        #expect(session.state == .signedOut)
    }

    @Test("la connexion réussie porte l'utilisateur")
    func signIn() async {
        let session = AccountSession(gateway: FakeGateway())
        await session.signIn(email: "parent@example.test", password: "motdepasse")
        #expect(session.user?.email == "parent@example.test")
        #expect(session.errorKey == nil)
    }

    @Test("un refus devient une CLÉ de texte, jamais un message de serveur")
    func signInRefused() async {
        let gateway = FakeGateway()
        gateway.failure = OverlearnAuthFailure(code: "invalid_credentials")
        let session = AccountSession(gateway: gateway)
        await session.signIn(email: "parent@example.test", password: "faux")
        #expect(session.errorKey == "auth.error.invalidCredentials")
        #expect(session.state == .unknown)
    }

    @Test("un code de refus inconnu retombe sur la clé générique")
    func signInUnknownRefusal() async {
        let gateway = FakeGateway()
        gateway.failure = OverlearnAuthFailure(code: "chose_inconnue")
        let session = AccountSession(gateway: gateway)
        await session.signIn(email: "a@b.test", password: "x")
        #expect(session.errorKey == "auth.error.generic")
    }

    @Test("la déconnexion ramène à l'état déconnecté")
    func signOut() async {
        let gateway = FakeGateway(stored: OverlearnUser(id: "u-1", email: "p@example.test"))
        let session = AccountSession(gateway: gateway)
        await session.restore()
        await session.signOut()
        #expect(session.state == .signedOut)
    }

    @Test("aucune règle métier dans le client : le mot de passe part tel quel")
    func noClientSideValidation() async {
        // La longueur minimale du mot de passe est réglée dans Supabase
        // (`config.toml`), et c'est la base qui refuse. Un contrôle local
        // donnerait une deuxième règle à tenir, et deux règles finissent par
        // diverger.
        let gateway = FakeGateway()
        let session = AccountSession(gateway: gateway)
        await session.signIn(email: "p@example.test", password: "court")
        #expect(gateway.signInCalls == 1)
    }

    // ------------------------------------------ inscription, mot de passe oublié

    @Test("des inscriptions fermées se disent avec leur propre phrase")
    func signUpClosed() async {
        let gateway = FakeGateway()
        gateway.failure = OverlearnAuthFailure(code: "signup_disabled")
        let session = AccountSession(gateway: gateway)
        #expect(await session.signUp(email: "a@b.test", password: "x") == false)
        #expect(session.errorKey == "auth.error.signUpClosed")
        session.clearError()
        #expect(session.errorKey == nil)
    }

    @Test("un compte à confirmer mène à « vérifiez votre boîte », sans ouvrir de session")
    func signUpWaitsForConfirmation() async {
        let session = AccountSession(gateway: FakeGateway())
        #expect(await session.signUp(email: "a@b.test", password: "x"))
        #expect(session.user == nil)
        #expect(session.errorKey == nil)
    }

    @Test("la demande de mot de passe ne se plaint que si elle n'est pas partie")
    func passwordReset() async {
        let gateway = FakeGateway()
        let session = AccountSession(gateway: gateway)
        #expect(await session.requestPasswordReset(email: "a@b.test"))
        #expect(gateway.resetAddresses == ["a@b.test"])
        gateway.transportFailure = URLError(.notConnectedToInternet)
        #expect(await session.requestPasswordReset(email: "a@b.test") == false)
        #expect(session.errorKey == "error.offline")
    }
}
