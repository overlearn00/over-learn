import Foundation
import Observation

/**
 LA SESSION ET L'ÉTAT DU COMPTE — le premier des trois objets observables de
 longue vie de l'ADR 0049.

 `@Observable` et `async`/`await`, aucun cadre tiers, aucun `Combine`.

 CE QU'IL NE FAIT PAS, et c'est le vrai contenu de ce fichier : aucune règle
 métier. Il ne décide pas si un mot de passe est assez long (la base le dit), ni
 si un compte a le droit d'entrer (la RLS le dit), ni ce qu'un abonnement
 autorise. Il appelle, et Postgres décide. Une erreur n'est jamais un message :
 c'est une CLÉ `ui_strings`, que l'écran traduit.
 */
@Observable
@MainActor
public final class AccountSession {
    public enum State: Equatable, Sendable {
        /// Avant la première lecture du Trousseau : on ne sait pas encore.
        case unknown
        case signedOut
        case signedIn(OverlearnUser)
    }

    public private(set) var state: State = .unknown
    /// La clé `ui_strings` du dernier refus, jamais son message.
    public private(set) var errorKey: String?
    public private(set) var isWorking = false

    private let gateway: any AuthGateway

    public init(gateway: any AuthGateway) {
        self.gateway = gateway
    }

    public var user: OverlearnUser? {
        if case .signedIn(let user) = state { return user }
        return nil
    }

    /// À appeler au lancement : relit la session du Trousseau.
    public func restore() async {
        let user = await gateway.restore()
        state = user.map(State.signedIn) ?? .signedOut
        #if DEBUG
            OverlearnLog.session(
                geste: "etat-relecture", issue: user == nil ? "deconnecte" : "connecte")
        #endif
    }

    public func signIn(email: String, password: String) async {
        guard !isWorking else {
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-connexion", issue: "ignoree", detail: "appel deja en vol")
            #endif
            return
        }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }

        do {
            let user = try await gateway.signIn(email: email, password: password)
            state = .signedIn(user)
            #if DEBUG
                OverlearnLog.session(geste: "etat-connexion", issue: "connecte")
            #endif
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-connexion", issue: "refusee", detail: failure.errorKey)
            #endif
        } catch {
            errorKey = OverlearnErrorKeys.generic
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-connexion", issue: "echec",
                    detail: String(describing: type(of: error)))
            #endif
        }
    }

    /// L'écran a changé : un refus appartient à celui où il est né.
    public func clearError() { errorKey = nil }

    /**
     L'INSCRIPTION. `true` : le courriel de confirmation est parti, et l'écran
     suivant dit de l'ouvrir. `false` : refus (la clé est posée), ou compte déjà
     utilisable — l'état devient alors `.signedIn` et l'application avance seule.
     */
    public func signUp(email: String, password: String) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }
        do {
            guard let user = try await gateway.signUp(email: email, password: password) else {
                return true
            }
            state = .signedIn(user)
            return false
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            return false
        } catch {
            errorKey =
                OverlearnErrorKeys.isOffline(error)
                ? OverlearnErrorKeys.offline : OverlearnErrorKeys.generic
            return false
        }
    }

    /// Demander le courriel de réinitialisation. `false` seulement si la demande
    /// n'est pas partie : le serveur, lui, ne dit jamais si le compte existe.
    public func requestPasswordReset(email: String) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }
        do {
            try await gateway.requestPasswordReset(email: email)
            return true
        } catch {
            errorKey =
                OverlearnErrorKeys.isOffline(error)
                ? OverlearnErrorKeys.offline : OverlearnErrorKeys.generic
            return false
        }
    }

    /**
     LA DÉCONNEXION, ET L'ÉTAT QUI VA AVEC.

     C'est ICI que `state` devient `.signedOut`, et c'est cet état que
     l'application observe pour revenir à l'écran de connexion. Un appel fait
     DIRECTEMENT à `AuthGateway.signOut()`, sans passer par cette méthode,
     ferme la session côté serveur et laisse l'écran exactement où il était :
     c'est le constat C0 de la recette du 2026-12-08 — « Me reconnecter
     maintenant » déconnectait sans que rien ne bouge, et le `try?` du site
     d'appel avalait en plus l'échec. Plus rien, dans le paquet, ne se
     déconnecte sans passer par ici.
     */
    public func signOut() async {
        guard !isWorking else {
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-deconnexion", issue: "ignoree", detail: "appel deja en vol")
            #endif
            return
        }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }

        do {
            try await gateway.signOut()
            state = .signedOut
            #if DEBUG
                OverlearnLog.session(geste: "etat-deconnexion", issue: "deconnecte")
            #endif
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-deconnexion", issue: "refusee", detail: failure.errorKey)
            #endif
        } catch {
            errorKey = OverlearnErrorKeys.generic
            #if DEBUG
                OverlearnLog.session(
                    geste: "etat-deconnexion", issue: "echec",
                    detail: String(describing: type(of: error)))
            #endif
        }
    }
}
