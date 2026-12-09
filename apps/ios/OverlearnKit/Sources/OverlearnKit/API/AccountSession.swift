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
