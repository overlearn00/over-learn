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

    /**
     Le jeton d'accès de la session, RELU à chaque fois.

     Ajouté en I2, parce que l'espace parent lit des données du compte : avec la
     seule clé publiable, `auth.uid()` est nul et la RLS ne rend rien. Relu et
     non gardé : un jeton d'accès expire au bout d'une heure, et
     `supabase-swift` le rafraîchit tout seul — un en-tête figé au lancement
     déconnecterait le parent au pire moment.
     */
    func accessToken() async -> String?
    /// L'identifiant du compte connecté, pour les écritures qui le portent
    /// (`children.parent_id`, `delete_account(p_parent_id)`).
    func currentUserId() async -> String?
    /// Le mot de passe du compte, changé par GoTrue. Jamais comparé ici : c'est
    /// le serveur d'authentification qui tient cette règle.
    func changePassword(_ newPassword: String) async throws
}

/**
 Les trois ajouts de I2 ont un comportement par défaut : « pas de session, et
 rien n'a abouti ».

 Ce n'est pas de la complaisance envers les doublures de test — c'est le
 comportement JUSTE pour une porte qui n'en sait rien, et il ferme plutôt qu'il
 n'ouvre. Une doublure de la suite I1 qui ne les implémente pas continue donc de
 compiler, et une éventuelle seconde implémentation ne pourra pas, en les
 oubliant, laisser passer un appel sans jeton.
 */
extension AuthGateway {
    public func accessToken() async -> String? { nil }
    public func currentUserId() async -> String? { nil }
    public func changePassword(_ newPassword: String) async throws {
        throw OverlearnAuthFailure(code: nil)
    }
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

    public func accessToken() async -> String? {
        // `session` rafraîchit le jeton si nécessaire ; `currentSession`
        // rendrait un jeton périmé, et PostgREST répondrait « JWT expired » au
        // milieu d'un geste du parent.
        try? await client.session.accessToken
    }

    public func currentUserId() async -> String? {
        guard let session = try? await client.session else { return nil }
        return session.user.id.uuidString
    }

    public func changePassword(_ newPassword: String) async throws {
        do {
            _ = try await client.update(user: UserAttributes(password: newPassword))
        } catch let error as AuthError {
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            throw OverlearnAuthFailure(code: nil)
        }
    }

    private static func user(from session: Session) -> OverlearnUser {
        OverlearnUser(id: session.user.id.uuidString, email: session.user.email)
    }
}
