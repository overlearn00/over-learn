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
    }

    public func signIn(email: String, password: String) async {
        guard !isWorking else { return }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }

        do {
            let user = try await gateway.signIn(email: email, password: password)
            state = .signedIn(user)
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
        } catch {
            errorKey = OverlearnErrorKeys.generic
        }
    }

    public func signOut() async {
        guard !isWorking else { return }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }

        do {
            try await gateway.signOut()
            state = .signedOut
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
        } catch {
            errorKey = OverlearnErrorKeys.generic
        }
    }
}
