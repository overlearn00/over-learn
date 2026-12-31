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
    /// Un jeton NEUF, quand le site vient de refuser celui d'avant. `nil` si la session ne
    /// se renouvelle pas : elle reste en place, et personne n'est déconnecté.
    func renewedAccessToken() async -> String?
    /// L'identifiant du compte connecté, pour les écritures qui le portent
    /// (`children.parent_id`, `delete_account(p_parent_id)`).
    func currentUserId() async -> String?
    /// Le mot de passe du compte, changé par GoTrue. Jamais comparé ici : c'est
    /// le serveur d'authentification qui tient cette règle.
    func changePassword(_ newPassword: String) async throws

    /// Créer un compte. `nil` quand le serveur attend la confirmation par
    /// courriel, ce qui est le réglage du projet.
    func signUp(email: String, password: String) async throws -> OverlearnUser?
    /// Demander le courriel de réinitialisation. Ne lève que si la demande n'est
    /// pas arrivée : une réponse du serveur ne se répète pas à l'écran, elle
    /// dirait quelles adresses ont un compte.
    func requestPasswordReset(email: String) async throws

    // ------------------------------------- le second facteur (ADR 0029, 0092)

    /// Les clés du compte, CONFIRMÉES OU NON, relues au serveur. Une clé non
    /// confirmée est une inscription abandonnée : elle se remplace.
    func secondFactors() async throws -> [SecondFactor]
    /// La session en cours a-t-elle présenté un second facteur (`aal2`) ? Sert à
    /// choisir l'écran, jamais à accorder un droit : la base relit le jeton.
    func sessionHasSecondFactor() async -> Bool
    /// Inscrire une clé. Le secret rendu n'est lisible qu'ICI et qu'UNE FOIS.
    func enrollSecondFactor(name: String) async throws -> PendingSecondFactor
    /// Confirmer une inscription, ou vérifier une clé déjà inscrite : c'est le
    /// même appel. La session `aal2` remplace la précédente dans le Trousseau.
    func verifySecondFactor(id: String, code: String) async throws
    /// Retirer une clé, puis rafraîchir la session : si c'est elle qui avait
    /// ouvert l'administration, l'accès tombe tout de suite.
    func removeSecondFactor(id: String) async throws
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
    public func renewedAccessToken() async -> String? { nil }
    public func currentUserId() async -> String? { nil }
    public func changePassword(_ newPassword: String) async throws {
        throw OverlearnAuthFailure(code: nil)
    }
    public func signUp(email: String, password: String) async throws -> OverlearnUser? {
        throw OverlearnAuthFailure(code: nil)
    }
    public func requestPasswordReset(email: String) async throws {
        throw OverlearnAuthFailure(code: nil)
    }
    public func secondFactors() async throws -> [SecondFactor] {
        throw OverlearnAuthFailure(code: nil)
    }
    public func sessionHasSecondFactor() async -> Bool { false }
    public func enrollSecondFactor(name: String) async throws -> PendingSecondFactor {
        throw OverlearnAuthFailure(code: nil)
    }
    public func verifySecondFactor(id: String, code: String) async throws {
        throw OverlearnAuthFailure(code: nil)
    }
    public func removeSecondFactor(id: String) async throws {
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
    /**
     LE CLIENT DES COURRIELS, SANS MÉMOIRE.

     Le lien d'un courriel s'ouvre dans le navigateur, pas ici. Le flux PKCE du
     client principal garderait dans le Trousseau un secret que Safari n'a pas,
     donc un lien impossible à échanger. Celui-ci n'en crée aucun et n'écrit
     rien.
     */
    private let mailClient: AuthClient
    /// La page du site qui reçoit les liens, ou `nil` si l'adresse n'est pas
    /// configurée : le serveur prend alors la sienne (`SiteURL`).
    private let callback: URL?

    /**
     LE STOCKAGE DE LA SESSION, OBSERVÉ EN DEBUG — ET LE MÊME EN RELEASE.

     En Release, c'est exactement `defaultLocalStorage`, sans un octet de
     différence : l'enveloppe n'existe pas dans le binaire signé.

     En DEBUG, chaque geste du trousseau laisse une ligne. C'est le seul
     endroit d'où l'application peut VOIR ce que la nuit du 8 décembre a
     montré de l'extérieur : une session écrite, puis effacée trois minutes
     plus tard sans que personne n'ait demandé de déconnexion.
     */
    private static var localStorage: any AuthLocalStorage {
        #if DEBUG
            ObservedAuthStorage(inner: AuthClient.Configuration.defaultLocalStorage)
        #else
            AuthClient.Configuration.defaultLocalStorage
        #endif
    }

    public init(config: OverlearnConfig) {
        self.client = AuthClient(
            url: config.supabaseURL.appendingPathComponent("auth/v1"),
            headers: ["apikey": config.publishableKey],
            localStorage: Self.localStorage,
            // Aucun journal : un client qui écrit les jetons dans la console
            // d'un appareil n'est pas ce qu'on embarque dans une app pour
            // enfants.
            logger: nil,
            // Dix secondes, et non les soixante d'URLSession.shared : voir
            // OverlearnHTTP.
            fetch: OverlearnHTTP.fetch
        )
        self.mailClient = AuthClient(
            url: config.supabaseURL.appendingPathComponent("auth/v1"),
            headers: ["apikey": config.publishableKey],
            flowType: .implicit,
            localStorage: NoAuthStorage(),
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            autoRefreshToken: false
        )
        self.callback = config.siteURL?.appendingPathComponent("auth/callback")
    }

    /// Pour les tests : la vraie bibliothèque, avec un réseau et un rangement
    /// fournis par eux.
    init(client: AuthClient) {
        self.client = client
        self.mailClient = client
        self.callback = nil
    }

    private func callback(next: String) -> URL? {
        callback?.appending(queryItems: [URLQueryItem(name: "next", value: next)])
    }

    public func signUp(email: String, password: String) async throws -> OverlearnUser? {
        do {
            let response = try await mailClient.signUp(
                email: email, password: password,
                redirectTo: callback(next: "/apres-connexion"))
            guard response.session != nil else { return nil }
        } catch let error as AuthError {
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        }
        // Un projet qui ne confirme pas les adresses ouvre la session tout de
        // suite : on la prend par le client qui sait la garder.
        return try await signIn(email: email, password: password)
    }

    public func requestPasswordReset(email: String) async throws {
        do {
            try await mailClient.resetPasswordForEmail(
                email, redirectTo: callback(next: "/nouveau-mot-de-passe"))
        } catch let error as AuthError {
            // LE SERVEUR A RÉPONDU, et l'écran ne le répète pas. Le journal de
            // développement, lui, dit pourquoi.
            #if DEBUG
                OverlearnLog.session(
                    geste: "mot de passe oublie", issue: "refuse",
                    detail: error.errorCode.rawValue)
            #endif
        }
    }

    public func restore() async -> OverlearnUser? {
        // `session` rafraîchit le jeton si nécessaire ; `currentSession`
        // rendrait une session périmée. L'absence de session n'est pas une
        // panne : c'est quelqu'un qui n'est pas connecté.
        do {
            let session = try await client.session
            #if DEBUG
                OverlearnLog.session(geste: "relecture", issue: "session presente")
            #endif
            return Self.user(from: session)
        } catch {
            // UNE SESSION ABSENTE ET UNE SESSION ILLISIBLE SE RESSEMBLENT ICI,
            // et c'est le trou que la panne du 8 décembre a laissé ouvert : le
            // `try?` d'avant rendait `nil` dans les deux cas, donc l'écran de
            // connexion sans un mot. Le journal les sépare.
            #if DEBUG
                OverlearnLog.session(
                    geste: "relecture", issue: "aucune session",
                    detail: (error as? AuthError)?.errorCode.rawValue
                        ?? String(describing: type(of: error)))
            #endif
            return nil
        }
    }

    public func signIn(email: String, password: String) async throws -> OverlearnUser {
        do {
            let session = try await client.signIn(email: email, password: password)
            #if DEBUG
                OverlearnLog.session(geste: "connexion", issue: "acceptee")
            #endif
            return Self.user(from: session)
        } catch let error as AuthError {
            #if DEBUG
                OverlearnLog.session(
                    geste: "connexion", issue: "refusee", detail: error.errorCode.rawValue)
            #endif
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            #if DEBUG
                OverlearnLog.session(
                    geste: "connexion", issue: "echec",
                    detail: String(describing: type(of: error)))
            #endif
            throw OverlearnAuthFailure(code: nil)
        }
    }

    /**
     SE DÉCONNECTER : CE QUI COMPTE EST CE QUI RESTE SUR L'APPAREIL.

     `supabase-swift` 2.55 efface la session du Trousseau AVANT de prévenir le
     serveur. Sans réseau, la session est donc déjà partie quand l'erreur
     arrive. La transmettre laisserait l'écran dans l'espace parent d'un compte
     que l'appareil ne connaît plus. On regarde donc le Trousseau : vide, la
     déconnexion est faite ; encore plein, elle a échoué, et cela se dit.

     Le cas `session_not_found` (session déjà expirée côté serveur) suit la même
     règle, sans être nommé.
     */
    public func signOut() async throws {
        do {
            try await client.signOut()
            #if DEBUG
                OverlearnLog.session(geste: "deconnexion", issue: "faite")
            #endif
        } catch {
            guard client.currentSession != nil else {
                #if DEBUG
                    OverlearnLog.session(
                        geste: "deconnexion", issue: "faite",
                        detail: "sur l'appareil, sans reponse du serveur")
                #endif
                return
            }
            let code = (error as? AuthError)?.errorCode.rawValue
            #if DEBUG
                OverlearnLog.session(
                    geste: "deconnexion", issue: "refusee",
                    detail: code ?? String(describing: type(of: error)))
            #endif
            throw OverlearnAuthFailure(code: code)
        }
    }

    public func accessToken() async -> String? {
        // `session` rafraîchit le jeton si nécessaire ; `currentSession`
        // rendrait un jeton périmé, et PostgREST répondrait « JWT expired » au
        // milieu d'un geste du parent.
        do {
            return try await client.session.accessToken
        } catch {
            // CE REFUS EST CELUI DE 05:22:11. `ParentGateway.authorised()` le
            // journalise déjà, mais depuis l'autre bout : là-bas on sait
            // seulement qu'il n'y avait pas de jeton, ici on sait POURQUOI.
            #if DEBUG
                OverlearnLog.session(
                    geste: "jeton", issue: "absent",
                    detail: (error as? AuthError)?.errorCode.rawValue
                        ?? String(describing: type(of: error)))
            #endif
            return nil
        }
    }

    public func renewedAccessToken() async -> String? {
        try? await client.refreshSession().accessToken
    }

    public func currentUserId() async -> String? {
        do {
            return try await client.session.user.id.uuidString
        } catch {
            #if DEBUG
                OverlearnLog.session(
                    geste: "identifiant du compte", issue: "absent",
                    detail: (error as? AuthError)?.errorCode.rawValue
                        ?? String(describing: type(of: error)))
            #endif
            return nil
        }
    }

    public func changePassword(_ newPassword: String) async throws {
        do {
            _ = try await client.update(user: UserAttributes(password: newPassword))
            #if DEBUG
                OverlearnLog.session(geste: "mot de passe", issue: "change")
            #endif
        } catch let error as AuthError {
            #if DEBUG
                OverlearnLog.session(
                    geste: "mot de passe", issue: "refuse", detail: error.errorCode.rawValue)
            #endif
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            #if DEBUG
                OverlearnLog.session(
                    geste: "mot de passe", issue: "echec",
                    detail: String(describing: type(of: error)))
            #endif
            throw OverlearnAuthFailure(code: nil)
        }
    }

    // ------------------------------------------------------- second facteur

    /**
     LES CLÉS, RELUES AU SERVEUR.

     `client.mfa.listFactors()` existe et NE CONVIENT PAS : il lit l'utilisateur
     gardé dans la session, donc l'état d'avant la dernière inscription. Une clé
     confirmée à l'instant n'y serait pas, et l'écran proposerait de la refaire.
     `user()` interroge GoTrue.
     */
    public func secondFactors() async throws -> [SecondFactor] {
        try await mfa("second facteur, lecture") {
            try await client.user().factors ?? []
        }
        .filter { $0.factorType == "totp" }
        .sorted { $0.createdAt < $1.createdAt }
        .map { SecondFactor(id: $0.id, isVerified: $0.status == .verified) }
    }

    public func sessionHasSecondFactor() async -> Bool {
        let level = try? await client.mfa.getAuthenticatorAssuranceLevel()
        return level?.currentLevel == "aal2"
    }

    public func enrollSecondFactor(name: String) async throws -> PendingSecondFactor {
        let response = try await mfa("second facteur, inscription") {
            try await client.mfa.enroll(params: MFATotpEnrollParams(friendlyName: name))
        }
        guard let secret = response.totp?.secret else { throw OverlearnAuthFailure(code: nil) }
        return PendingSecondFactor(id: response.id, secret: secret)
    }

    public func verifySecondFactor(id: String, code: String) async throws {
        // `challengeAndVerify` enregistre la session rendue par GoTrue avec le
        // même gestionnaire que la connexion : le jeton `aal2` remplace le
        // précédent dans le Trousseau, et survit donc à une relance.
        try await mfa("second facteur, verification") {
            _ = try await client.mfa.challengeAndVerify(
                params: MFAChallengeAndVerifyParams(factorId: id, code: code))
        }
    }

    public func removeSecondFactor(id: String) async throws {
        try await mfa("second facteur, retrait") {
            _ = try await client.mfa.unenroll(params: MFAUnenrollParams(factorId: id))
        }
        // GoTrue ramène à `aal1` les sessions ouvertes par cette clé, mais le
        // jeton déjà émis ne l'apprend qu'au rafraîchissement suivant. On le
        // demande tout de suite. S'il échoue (réseau coupé), le jeton expire de
        // lui-même dans l'heure : ce n'est pas un échec du retrait, qui a eu lieu.
        _ = try? await client.refreshSession()
    }

    /// Un appel MFA, ses refus réduits à leur code. Le journal de développement
    /// reçoit le geste et le code : jamais le secret, ni le code à six chiffres.
    private func mfa<T>(_ geste: String, _ call: () async throws -> T) async throws -> T {
        do {
            let value = try await call()
            #if DEBUG
                OverlearnLog.session(geste: geste, issue: "faite")
            #endif
            return value
        } catch let error as AuthError {
            #if DEBUG
                OverlearnLog.session(
                    geste: geste, issue: "refusee", detail: error.errorCode.rawValue)
            #endif
            throw OverlearnAuthFailure(code: error.errorCode.rawValue)
        } catch {
            #if DEBUG
                OverlearnLog.session(
                    geste: geste, issue: "echec", detail: String(describing: type(of: error)))
            #endif
            // La panne de réseau garde son type : elle a sa propre phrase.
            if OverlearnErrorKeys.isOffline(error) { throw error }
            throw OverlearnAuthFailure(code: nil)
        }
    }

    private static func user(from session: Session) -> OverlearnUser {
        OverlearnUser(id: session.user.id.uuidString, email: session.user.email)
    }
}

/// Un stockage qui ne garde rien, pour le client des courriels.
private struct NoAuthStorage: AuthLocalStorage {
    func store(key: String, value: Data) throws {}
    func retrieve(key: String) throws -> Data? { nil }
    func remove(key: String) throws {}
}

#if DEBUG

    /**
     LE TROUSSEAU, OBSERVÉ — DEBUG SEULEMENT.

     Une enveloppe qui ne décide de rien : elle passe les trois gestes
     d'`AuthLocalStorage` au stockage réel, dans le même ordre, avec les mêmes
     erreurs, et écrit une ligne de journal au passage. Retirer `#if DEBUG`
     laisserait le comportement identique — c'est le test qu'une enveloppe
     d'observation doit passer.

     POURQUOI ELLE EXISTE. La trace du 8 décembre (session écrite à 05:18:50,
     quatre `SecItemDelete` à 05:21:43, aucun `SecItemAdd`) a été lue DEPUIS
     L'EXTÉRIEUR, dans le journal du système. On y voit des appels Security,
     pas qui les a demandés : `supabase-swift` efface aussi la session quand un
     rafraîchissement de jeton échoue, et rien ne distinguait cela d'une
     déconnexion voulue. Ces lignes-ci sont écrites PAR l'application, donc
     elles arrivent entrelacées avec `connexion`, `deconnexion` et `jeton` dans
     la même catégorie : l'ordre devient lisible.

     CE QUI N'EST JAMAIS ÉCRIT : la valeur. Un jeton de session fait quelques
     centaines d'octets et contient l'identifiant du compte ; on n'en garde que
     la LONGUEUR, qui suffit à séparer « écrit » de « écrit vide » et ne
     reconstitue rien. La clé, elle, est écrite : c'est un nom de rangement
     (`sb-…-auth-token`), pas une donnée du parent, et sans elle on ne saurait
     pas lequel des quatre effacements porte la session.
     */
    private struct ObservedAuthStorage: AuthLocalStorage {
        let inner: any AuthLocalStorage

        func store(key: String, value: Data) throws {
            do {
                try inner.store(key: key, value: value)
                OverlearnLog.session(
                    geste: "trousseau-ecriture", issue: "faite",
                    detail: "cle=\(key) octets=\(value.count)")
            } catch {
                OverlearnLog.session(
                    geste: "trousseau-ecriture", issue: "echec",
                    detail: "cle=\(key) erreur=\(error)")
                throw error
            }
        }

        func retrieve(key: String) throws -> Data? {
            do {
                let value = try inner.retrieve(key: key)
                OverlearnLog.session(
                    geste: "trousseau-lecture",
                    issue: value == nil ? "rien" : "trouvee",
                    detail: "cle=\(key) octets=\(value?.count ?? 0)")
                return value
            } catch {
                OverlearnLog.session(
                    geste: "trousseau-lecture", issue: "echec",
                    detail: "cle=\(key) erreur=\(error)")
                throw error
            }
        }

        func remove(key: String) throws {
            do {
                try inner.remove(key: key)
                OverlearnLog.session(
                    geste: "trousseau-effacement", issue: "fait", detail: "cle=\(key)")
            } catch {
                OverlearnLog.session(
                    geste: "trousseau-effacement", issue: "echec",
                    detail: "cle=\(key) erreur=\(error)")
                throw error
            }
        }
    }

#endif
