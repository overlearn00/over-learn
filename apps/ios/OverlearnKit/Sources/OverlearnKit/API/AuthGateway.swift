import Auth
import Foundation
import PostgREST

/// Le compte connecté, réduit à ce dont l'application a besoin. Rien de plus :
/// les données du parent et de ses enfants se lisent en base, à l'affichage.
public struct OverlearnUser: Sendable, Equatable {
    public let id: String
    public let email: String?

    public init(id: String, email: String?) {
        self.id = id
        self.email = email
    }
}

/// Une erreur d'authentification, réduite à son CODE — c'est tout ce qui sert à
/// choisir la clé du message (`OverlearnErrorKeys.auth`). Le message du serveur
/// ne doit jamais atteindre l'écran.
public struct OverlearnAuthFailure: Error, Sendable, Equatable {
    public let code: String?

    public init(code: String?) { self.code = code }

    public var errorKey: String { OverlearnErrorKeys.auth(code: code) }
}

/**
 LA FRONTIÈRE DE L'AUTHENTIFICATION.

 Un protocole, et non `AuthClient` directement, pour une raison qui n'est pas
 de la décoration : les modèles d'écran se testent alors sans réseau, et le
 paquet garde la décision de chargement (ADR 0049). Ce n'est PAS une couche
 d'abstraction « au cas où » — il n'y aura jamais qu'une implémentation réelle,
 et elle est juste en dessous.
 */
public protocol AuthGateway: Sendable {
    /// La session déjà en Trousseau, rafraîchie si besoin. `nil` si personne
    /// n'est connecté.
    func restore() async -> OverlearnUser?
    func signIn(email: String, password: String) async throws -> OverlearnUser
    func signOut() async throws
}

/**
 L'implémentation réelle : `supabase-swift`, module `Auth` (ADR 0048).

 La session est stockée dans le TROUSSEAU — c'est le stockage par défaut du
 client sur les plateformes Apple. Jamais `UserDefaults`, jamais un fichier.

 Le rafraîchissement du jeton est le piège que ce client nous évite : il est
 concurrent, il doit être unique, et une file d'attente mal faite déconnecte un
 enfant au milieu d'une série.
 */
public final class SupabaseAuthGateway: AuthGateway {
    private let client: AuthClient

    public init(config: OverlearnConfig) {
        self.client = AuthClient(
            url: config.supabaseURL.appendingPathComponent("auth/v1"),
            headers: ["apikey": config.publishableKey],
            localStorage: AuthClient.Configuration.defaultLocalStorage,
            // Aucun journal : un client qui écrit les jetons dans la console
            // d'un appareil n'est pas ce qu'on embarque dans une app pour
            // enfants.
            logger: nil,
            // Dix secondes, et non les soixante d'URLSession.shared : voir
            // OverlearnHTTP.
            fetch: OverlearnHTTP.fetch
        )
    }

    public func restore() async -> OverlearnUser? {
        // `session` rafraîchit le jeton si nécessaire ; `currentSession`
        // rendrait une session périmée. L'absence de session n'est pas une
        // panne : c'est quelqu'un qui n'est pas connecté.
        guard let session = try? await client.session else { return nil }
        return Self.user(from: session)
    }

    public func signIn(email: String, password: String) async throws -> OverlearnUser {
        do {
            let session = try await client.signIn(email: email, password: password)
            return Self.user(from: session)
        } catch let error as AuthError {
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            throw OverlearnAuthFailure(code: nil)
        }
    }

    public func signOut() async throws {
        do {
            try await client.signOut()
        } catch let error as AuthError {
            // `session_not_found` : la session avait déjà expiré côté serveur.
            // Localement, l'utilisateur est bien déconnecté — le dire comme une
            // panne serait faux.
            if error.errorCode.rawValue == "session_not_found" { return }
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            throw OverlearnAuthFailure(code: nil)
        }
    }

    private static func user(from session: Session) -> OverlearnUser {
        OverlearnUser(id: session.user.id.uuidString, email: session.user.email)
    }
}
