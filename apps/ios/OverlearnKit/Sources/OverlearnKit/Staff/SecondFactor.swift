import Foundation
import Observation

/// Une clé du compte. Ni son nom ni sa date ne sortent d'ici : l'écran dit
/// « Clé 1 », « Clé 2 », comme le site.
public struct SecondFactor: Sendable, Equatable, Identifiable {
    public let id: String
    public let isVerified: Bool

    public init(id: String, isVerified: Bool) {
        self.id = id
        self.isVerified = isVerified
    }
}

/**
 UNE INSCRIPTION EN COURS, ET SON SECRET.

 Le secret est montré UNE FOIS et n'est gardé nulle part. Ce type l'aide à ne pas
 s'échapper : il n'est pas `Codable`, donc il ne s'enregistre pas par mégarde,
 et sa description dans un journal ou un message d'erreur ne le contient pas.
 */
public struct PendingSecondFactor: Sendable, Equatable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public let id: String
    public let secret: String

    public init(id: String, secret: String) {
        self.id = id
        self.secret = secret
    }

    public var description: String { "PendingSecondFactor(secret masqué)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// La forme du code, vérifiée avant l'appel. C'est de la saisie, pas une règle :
/// GoTrue juge le code, et un code à cinq chiffres ne peut pas être le bon.
public enum SecondFactorCode {
    /// Les six chiffres, espaces retirés, ou `nil`. Les applications
    /// d'authentification affichent souvent « 123 456 ».
    public static func normalised(_ input: String) -> String? {
        let code = input.filter { !$0.isWhitespace }
        guard code.count == 6, code.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return code
    }
}

/**
 LE SECOND FACTEUR — port de `app/admin/securite/page.tsx` et `actions.ts`
 (ADR 0029, ADR 0035, ADR 0092).

 Trois gestes : présenter une clé, en inscrire une, en retirer une. GoTrue
 décide de chacun ; ce modèle choisit l'écran et traduit les refus.
 */
@Observable
@MainActor
public final class SecondFactorStore {
    /// Deux clés : une principale, une de secours (ADR 0035). GoTrue en
    /// accepterait dix ; la borne est une décision de produit, que le site
    /// n'écrit lui aussi que dans son écran.
    public static let maximum = 2

    public enum Screen: Equatable, Sendable {
        case loading
        /// La liste n'a pas pu être lue. On ne propose alors PAS d'inscrire une
        /// clé : le compte en a peut-être une.
        case failed
        case noKey
        /// Des clés inscrites, mais la session ne les a pas présentées.
        case challenge([SecondFactor])
        case active([SecondFactor])
        case enrolling(PendingSecondFactor)
    }

    public private(set) var screen: Screen = .loading
    public private(set) var isWorking = false
    /// La clé du dernier refus. Le succès, lui, s'annonce sur l'écran d'ARRIVÉE,
    /// qui est souvent un autre : c'est `StaffStore.noticeKey`.
    public private(set) var errorKey: String?
    /// Change à chaque refus ou succès : l'écran remonte jusqu'au message.
    public private(set) var messageTick = 0

    private let gateway: any AuthGateway
    private let clock: @Sendable () -> Date

    public init(
        gateway: any AuthGateway, clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.gateway = gateway
        self.clock = clock
    }

    public func load() async {
        await run { try await self.refresh() }
    }

    /// Présenter une clé. `true` : la session est en `aal2`, et l'aiguillage
    /// doit être relu.
    public func verify(factorId: String, code: String) async -> Bool {
        await present(factorId: factorId, code: code)
    }

    /**
     COMMENCER UNE INSCRIPTION.

     Les inscriptions abandonnées sont retirées d'abord : GoTrue les compte, et
     leur secret n'est plus lisible par personne.
     */
    public func startEnrolling() async {
        await run {
            for abandoned in try await self.gateway.secondFactors() where !abandoned.isVerified {
                try await self.gateway.removeSecondFactor(id: abandoned.id)
            }
            // Le nom doit être unique par compte. Un horodatage suffit, et ne dit
            // rien de l'appareil ni de la personne.
            let stamp = Int(self.clock().timeIntervalSince1970 * 1000)
            self.screen = .enrolling(
                try await self.gateway.enrollSecondFactor(name: "overlearn-\(stamp)"))
        }
    }

    public func confirmEnrolment(code: String) async -> Bool {
        guard case .enrolling(let pending) = screen else { return false }
        return await present(factorId: pending.id, code: code)
    }

    /// Quitter l'inscription, ou l'écran. Le secret est oublié : la reprendre en
    /// demandera un autre.
    public func forgetSecret() {
        guard case .enrolling = screen else { return }
        screen = .loading
    }

    /**
     RETIRER UNE CLÉ — seulement après en avoir présenté une.

     GoTrue l'exige aussi. Le contrôle est ici pour la phrase : « entrez d'abord
     votre code » dit quoi faire, un refus du serveur non.
     */
    public func remove(factorId: String) async -> Bool {
        guard await gateway.sessionHasSecondFactor() else {
            fail("admin.mfa.needsVerification")
            return false
        }
        var removed = false
        await run {
            try await self.gateway.removeSecondFactor(id: factorId)
            removed = true
            self.messageTick += 1
            try await self.refresh()
        }
        return removed
    }

    // ----------------------------------------------------------------- outils

    private func present(factorId: String, code: String) async -> Bool {
        guard let code = SecondFactorCode.normalised(code) else {
            fail("admin.mfa.badCode")
            return false
        }
        guard !factorId.isEmpty else {
            fail(OverlearnErrorKeys.generic)
            return false
        }
        var accepted = false
        // Tout refus devient « code refusé », comme sur le site : un code faux et
        // un défi expiré demandent le même geste. La panne de réseau, elle,
        // garde sa phrase.
        await run(refusalKey: "admin.mfa.badCode") {
            try await self.gateway.verifySecondFactor(id: factorId, code: code)
            accepted = true
            self.screen = .loading
        }
        return accepted
    }

    private func refresh() async throws {
        let verified: [SecondFactor]
        do {
            verified = try await gateway.secondFactors().filter(\.isVerified)
        } catch {
            screen = .failed
            throw error
        }
        if verified.isEmpty {
            screen = .noKey
        } else if await gateway.sessionHasSecondFactor() {
            screen = .active(verified)
        } else {
            screen = .challenge(verified)
        }
    }

    private func run(refusalKey: String? = nil, _ work: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }
        do {
            try await work()
        } catch let failure as OverlearnAuthFailure {
            if failure.code == "insufficient_aal" {
                fail("admin.mfa.needsVerification")
            } else {
                fail(refusalKey ?? failure.errorKey)
            }
        } catch {
            fail(
                OverlearnErrorKeys.isOffline(error)
                    ? OverlearnErrorKeys.offline : refusalKey ?? OverlearnErrorKeys.generic)
        }
    }

    private func fail(_ key: String) {
        errorKey = key
        messageTick += 1
    }
}
