import Foundation
import Testing

@testable import OverlearnKit

/**
 LES TROIS DRAPEAUX D'APPAREIL (ADR 0050).

 Ce que cette suite vérifie est exactement ce que l'ADR promet, et rien de plus :
 un drapeau vaut pour SON compte, il expire, et un doute sur l'heure FERME la
 porte. Elle ne prétend pas vérifier une garantie de sécurité contre un appareil
 débridé — l'ADR dit franchement qu'il n'y en a pas.

 Le Trousseau est remplacé par de la mémoire, et l'horloge est injectée : faire
 reculer l'une sans toucher l'autre est précisément la fraude que la parade doit
 arrêter, et on ne peut pas la jouer avec `Date()`.
 */
@Suite("Drapeaux d'appareil")
struct DeviceFlagsTests {
    private let account = "compte-1"

    /// Une horloge pilotée : le temps et l'uptime avancent ensemble, sauf quand
    /// le test les sépare.
    private final class Clock: @unchecked Sendable {
        var instant = Date(timeIntervalSince1970: 1_000_000)
        var uptime: TimeInterval = 5_000

        var device: DeviceClock {
            DeviceClock(now: { self.instant }, uptime: { self.uptime })
        }
    }

    private func makeFlags(_ clock: Clock) -> DeviceFlags {
        DeviceFlags(storage: InMemoryDeviceFlagStorage(), clock: clock.device)
    }

    @Test("un drapeau posé se relit")
    func writeThenRead() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN DRAPEAU D'UN AUTRE COMPTE NE VAUT RIEN")
    func accountScoped() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        // Même appareil, autre compte : la porte est fermée. C'est la raison
        // d'être de l'identifiant dans la charge (ADR 0012), et sans lui le
        // parent suivant entrerait sans code.
        #expect(!flags.parentIsUnlocked(accountId: "compte-2"))
    }

    @Test("le verrou parental dure trente minutes, et pas une de plus")
    func parentUnlockExpires() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.instant = clock.instant.addingTimeInterval(29 * 60)
        clock.uptime += 29 * 60
        #expect(flags.parentIsUnlocked(accountId: account))

        clock.instant = clock.instant.addingTimeInterval(2 * 60)
        clock.uptime += 2 * 60
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("le profil choisi, lui, tient trente jours")
    func activeChildLasts() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        clock.instant = clock.instant.addingTimeInterval(29 * 24 * 60 * 60)
        clock.uptime += 29 * 24 * 60 * 60
        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        // Deux durées différentes, donc deux entrées : les fusionner aurait
        // fait disparaître cette décision de produit.
    }

    @Test("UNE HORLOGE RECULÉE REFERME LA PORTE")
    func clockRewindCloses() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        #expect(flags.parentIsUnlocked(accountId: account))

        // L'enfant va dans les Réglages et recule l'horloge de deux heures pour
        // prolonger les trente minutes. L'uptime, lui, ne recule pas.
        clock.instant = clock.instant.addingTimeInterval(-2 * 60 * 60)
        clock.uptime += 10
        #expect(!flags.parentIsUnlocked(accountId: account))
        // Un doute sur l'heure ferme la porte, il ne l'ouvre pas.
    }

    @Test("UN REDÉMARRAGE REFERME LA PORTE")
    func rebootCloses() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        // L'appareil redémarre : l'uptime repart de presque zéro, et l'horloge
        // avance normalement. La référence de démarrage ne correspond plus.
        clock.uptime = 12
        clock.instant = clock.instant.addingTimeInterval(60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("quelques millisecondes d'écart ne sont pas une fraude")
    func toleranceIsNotAHole() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        // `Date()` et `systemUptime` ne sont pas lus au même instant : sans
        // tolérance, la porte se refermerait d'elle-même au premier appel.
        clock.instant = clock.instant.addingTimeInterval(-0.2)
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("ENTRER EN MODE ENFANT REFERME L'ESPACE PARENT")
    func enteringChildModeLocksParent() {
        let clock = Clock()
        let flags = makeFlags(clock)
        // Le parent vient de se connecter : sa fenêtre de trente minutes est
        // ouverte.
        flags.unlockParentArea(accountId: account)

        flags.enterChildMode(childId: "enfant-1", accountId: account)

        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        #expect(!flags.parentIsUnlocked(accountId: account))
        #expect(flags.childLockIsEngaged(accountId: account))
        // Sans cette règle, l'enfant revient à « qui joue ? », touche « espace
        // parent » et entre sans code dans la fenêtre du parent. C'est la règle
        // de produit la plus importante de l'ADR 0050.
    }

    @Test("le code validé rouvre l'espace parent et relâche le marqueur")
    func unlockingReleasesChildLock() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.enterChildMode(childId: "enfant-1", accountId: account)

        flags.unlockParentArea(accountId: account)
        flags.releaseChildLock()

        #expect(flags.parentIsUnlocked(accountId: account))
        #expect(!flags.childLockIsEngaged(accountId: account))
        // Le marqueur tombe DURABLEMENT, et non pour trente minutes : un adulte
        // est revenu devant l'écran (audit de la PR 18, point 4).
    }

    @Test("la déconnexion efface les trois entrées")
    func signOutClearsEverything() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.enterChildMode(childId: "enfant-1", accountId: account)
        flags.unlockParentArea(accountId: account)

        flags.clearAll()

        #expect(flags.activeChildId(accountId: account) == nil)
        #expect(!flags.parentIsUnlocked(accountId: account))
        #expect(!flags.childLockIsEngaged(accountId: account))
        // Un oubli ici laisserait le verrou ouvert pour le compte suivant sur
        // le même appareil : c'est une faille, pas un détail.
    }

    @Test("le prénom de l'enfant n'est jamais écrit sur l'appareil")
    func noChildNameOnDevice() throws {
        let storage = InMemoryDeviceFlagStorage()
        let clock = Clock()
        let flags = DeviceFlags(storage: storage, clock: clock.device)
        flags.setActiveChild("enfant-1", accountId: account)

        let data = try #require(storage.read(.activeChild))
        let written = try #require(String(data: data, encoding: .utf8))
        #expect(written.contains("enfant-1"))
        // Seulement l'identifiant. Le prénom et le niveau sont les deux seules
        // données que nous collectons sur un enfant ; les poser sur l'appareil
        // les exposerait à quiconque l'ouvre (ADR 0012).
        #expect(!written.lowercased().contains("lina"))
    }
}

@Suite("Aiguillage de l'espace parent")
struct ParentRouteTests {
    @Test("l'ordre du web, à la ligne")
    func order() {
        // 1. Équipe sans second facteur — même si tout le reste manque.
        #expect(
            ParentRoute(
                AccountState(needsConsent: true, needsPin: true, staffNeedsMfa: true))
                == .staffNeedsMfa)
        // 2. Consentement avant le code.
        #expect(
            ParentRoute(AccountState(needsConsent: true, needsPin: true)) == .consent)
        // 3. Code avant le premier profil.
        #expect(
            ParentRoute(AccountState(needsPin: true, childrenCount: 0)) == .createPin)
        // 4. Premier profil.
        #expect(ParentRoute(AccountState(childrenCount: 0)) == .firstChild)
        // 5. Le cas ordinaire.
        #expect(ParentRoute(AccountState(childrenCount: 2)) == .childPicker)
    }

    @Test("un compte à jour va directement au choix du profil")
    func happyPath() {
        let state = AccountState(
            displayName: "Camille", needsConsent: false, needsPin: false, childrenCount: 1)
        #expect(ParentRoute(state) == .childPicker)
    }
}

@Suite("Forme du code parental")
struct ParentPinTests {
    @Test("quatre à six chiffres, et rien d'autre")
    func wellFormed() {
        #expect(ParentPin.isWellFormed("1234"))
        #expect(ParentPin.isWellFormed("123456"))
        #expect(!ParentPin.isWellFormed("123"))
        #expect(!ParentPin.isWellFormed("1234567"))
        #expect(!ParentPin.isWellFormed(""))
        #expect(!ParentPin.isWellFormed("12a4"))
        #expect(!ParentPin.isWellFormed("12 4"))
    }

    @Test("des chiffres qui n'en sont pas pour la base")
    func nonAsciiDigits() {
        // « ١٢٣٤ » sont des chiffres arabo-indiens : `isNumber` les accepte, et
        // l'expression régulière `^[0-9]{4,6}$` de la base les refuse. Sans le
        // contrôle `isASCII`, l'application aurait laissé partir une saisie
        // dont elle savait qu'elle serait refusée — et fait compter un essai.
        #expect(!ParentPin.isWellFormed("١٢٣٤"))
    }

    @Test("le refus de forme porte la clé du message, pas le message")
    func formatKey() {
        #expect(ParentPin.formatErrorKey("1234") == nil)
        #expect(ParentPin.formatErrorKey("12") == "onboarding.pin.format")
    }

    @Test("deux saisies différentes sont refusées avant l'appel")
    func mismatch() {
        #expect(ParentPin.mismatchErrorKey("1234", "1234") == nil)
        #expect(ParentPin.mismatchErrorKey("1234", "4321") == "onboarding.pin.mismatch")
        // La base ne peut pas le savoir : elle ne reçoit qu'un code.
    }
}
