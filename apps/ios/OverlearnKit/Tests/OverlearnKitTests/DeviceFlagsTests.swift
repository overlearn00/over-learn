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
        /// L'instant de démarrage du système, tel que `kern.boottime` le rend.
        /// C'est LUI qui dit qu'il y a eu redémarrage, et non l'uptime : voir
        /// `reboot()`.
        var bootInstant = Date(timeIntervalSince1970: 900_000)

        var device: DeviceClock {
            DeviceClock(
                now: { self.instant }, uptime: { self.uptime },
                bootInstant: { self.bootInstant })
        }

        /// Un redémarrage, tel qu'il se passe vraiment : l'uptime repart de
        /// presque zéro, l'instant de démarrage change, et l'horloge murale,
        /// elle, continue d'avancer.
        func reboot(after seconds: TimeInterval) {
            instant = instant.addingTimeInterval(seconds)
            bootInstant = instant.addingTimeInterval(-3)
            uptime = 3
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

    @Test("UNE HORLOGE RECULÉE NE PROLONGE RIEN")
    func clockRewindGainsNothing() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        #expect(flags.parentIsUnlocked(accountId: account))

        // L'enfant va dans les Réglages et recule l'horloge de deux heures pour
        // prolonger les trente minutes. L'uptime, lui, ne recule pas.
        clock.instant = clock.instant.addingTimeInterval(-2 * 60 * 60)
        clock.uptime += 10
        #expect(flags.parentIsUnlocked(accountId: account))

        // ET C'EST LÀ QUE ÇA SE JOUE : la porte se referme à l'heure dite,
        // mesurée sur l'uptime, pendant que l'horloge prétend qu'il reste une
        // heure et demie. Le recul n'a rien rapporté.
        clock.uptime += 31 * 60
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN RECUL D'HORLOGE QUI RESTE DANS LA FENÊTRE REFERME AUSSI")
    func partialRewindCloses() {
        // LE DÉFAUT RELEVÉ À L'AUDIT DU 2026-12-03, ET CELUI QUI COMPTE. Un
        // recul qui franchit l'instant de l'écriture se voyait ; un recul qui
        // reste APRÈS lui ne se voyait pas, et il suffisait :
        //
        //   10 h 00, le code est tapé  → échéance 10 h 30
        //   10 h 25, l'horloge revient à 10 h 05
        //   10 h 05 > 10 h 00, donc l'ancien contrôle se taisait, et le verrou
        //   repartait pour vingt-cinq minutes — autant de fois qu'on veut.
        //
        // L'échéance du verrou parental ne se mesure donc plus du tout sur
        // l'horloge murale.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.instant = clock.instant.addingTimeInterval(25 * 60)
        clock.uptime += 25 * 60
        #expect(flags.parentIsUnlocked(accountId: account))

        // L'enfant recule l'horloge de vingt minutes : elle reste APRÈS
        // l'écriture, et l'uptime continue d'avancer. L'horloge prétend qu'il
        // ne s'est écoulé que cinq minutes.
        clock.instant = clock.instant.addingTimeInterval(-20 * 60)
        clock.uptime += 1
        #expect(flags.parentIsUnlocked(accountId: account))

        // Six minutes d'uptime plus tard, les trente sont passées et la porte
        // se referme — alors que l'horloge en est encore à onze minutes.
        // AVANT LA CORRECTION, elle serait restée ouverte, et le tour pouvait
        // se répéter indéfiniment.
        clock.uptime += 6 * 60
        clock.instant = clock.instant.addingTimeInterval(6 * 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN RECUL D'HORLOGE REFERME AUSSI UN DRAPEAU DE TRENTE JOURS")
    func partialRewindClosesLongFlag() {
        // Eux gardent l'horloge murale, parce qu'ils doivent survivre à un
        // redémarrage. Le recoupement avec l'uptime est ce qui les protège.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        clock.instant = clock.instant.addingTimeInterval(10 * 24 * 60 * 60)
        clock.uptime += 10 * 24 * 60 * 60
        #expect(flags.activeChildId(accountId: account) == "enfant-1")

        // L'horloge revient de cinq jours ; l'appareil, lui, a bien vécu dix
        // jours. Le mural est nettement inférieur à l'uptime : c'est la main.
        clock.instant = clock.instant.addingTimeInterval(-5 * 24 * 60 * 60)
        clock.uptime += 1
        #expect(flags.activeChildId(accountId: account) == nil)
    }

    @Test("UN REDÉMARRAGE REFERME LA PORTE")
    func rebootCloses() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.reboot(after: 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("ÉTEINDRE PUIS RALLUMER NE ROUVRE PAS L'ESPACE PARENT")
    func rebootDoesNotReopenLater() {
        // LE DÉFAUT RELEVÉ À L'AUDIT DU 2026-12-07, et il était plus large que
        // celui qu'il remplaçait. La détection de redémarrage reposait sur
        // l'uptime : « fermé tant que l'uptime est INFÉRIEUR à celui de
        // l'écriture ». Or l'uptime repart de zéro et finit par repasser par
        // cette valeur — et là, l'écart redevenait nul, donc « pas de
        // redémarrage », donc ouvert pour trente minutes de plus. Comme ce
        // chemin ne regardait pas l'horloge, rien ne le plafonnait.
        //
        //   le parent tape le code 600 s après un démarrage ;
        //   l'enfant éteint le téléphone (aucun code demandé) et le rallume ;
        //   il attend 600 s, ouvre l'application : c'était ouvert. Sans code.
        let clock = Clock()
        clock.uptime = 600
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.reboot(after: 120)
        #expect(!flags.parentIsUnlocked(accountId: account))

        // Le moment exact où le trou s'ouvrait : même uptime qu'à l'écriture.
        clock.uptime = 600
        clock.instant = clock.instant.addingTimeInterval(600)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN TÉLÉPHONE ÉTEINT QUINZE JOURS NE ROUVRE RIEN NON PLUS")
    func longShutdownDoesNotReopen() {
        // Le même enchaînement arrive tout seul, sans personne pour le
        // chercher : il suffit de ranger le téléphone dans un tiroir.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.reboot(after: 15 * 24 * 60 * 60)
        clock.uptime = 10_000
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("une veille prolongée ne referme PAS la porte avant l'heure")
    func sleepDoesNotCloseEarly() {
        // `systemUptime` compte le temps ÉVEILLÉ. Si le redémarrage se
        // détectait par `now - uptime`, chaque mise en veille creuserait
        // l'écart et le verrou se refermerait dès que l'écran s'éteint — le
        // parent retaperait son code toute la journée. `kern.boottime`, lui,
        // ne bouge pas : l'instant de démarrage est le même, donc la porte
        // tient, et c'est l'échéance murale qui la fermera.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        // Dix minutes passent, dont huit en veille : l'horloge avance de dix
        // minutes, l'uptime de deux.
        clock.instant = clock.instant.addingTimeInterval(10 * 60)
        clock.uptime += 2 * 60
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("un redémarrage NE referme PAS un drapeau de trente jours")
    func rebootKeepsLongFlag() {
        // Et c'est voulu : « qui joue » et « un enfant a eu cet appareil »
        // doivent traverser un redémarrage. Les refermer là rendrait le second
        // effaçable par un simple redémarrage — l'inverse de ce qu'il garde.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.enterChildMode(childId: "enfant-1", accountId: account)

        clock.reboot(after: 3 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        #expect(flags.childLockIsEngaged(accountId: account))
    }

    @Test("L'UPTIME SEUL FERME, horloge immobile")
    func uptimeAloneExpires() {
        // Le nom d'avant — « une horloge avancée ne prolonge rien » — ne
        // décrivait pas ce que le test fait : l'horloge n'y bouge pas. Il
        // vérifie la borne d'ÉVEIL, et c'est utile, mais il faut le dire.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.uptime += 31 * 60
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("LE SOMMEIL FERME AUSSI, et c'est la borne murale qui le fait")
    func sleepClosesThroughTheWallBound() {
        // LE TROU DE COUVERTURE RELEVÉ LE 8 DÉCEMBRE. Les deux tests de
        // redémarrage s'arrêtent tous les deux sur `rebooted`, et celui
        // ci-dessus ne fait bouger que l'uptime : AUCUN ne traversait
        // `guard payload.expiresAt > now` dans la branche `.sinceBoot`.
        // Preuve : supprimer cette ligne laissait les 154 tests verts.
        //
        // Le cas réel qu'elle couvre est le plus banal de tous : le téléphone
        // DORT. L'uptime ne compte que le temps éveillé, donc il ne consomme
        // pas la nuit ; sans la borne murale, l'espace parent ouvert hier soir
        // serait encore ouvert ce matin, sans code.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        // Trente et une minutes passent au mur, dont une seule éveillée. Pas
        // de redémarrage : `bootInstant` ne bouge pas.
        clock.instant = clock.instant.addingTimeInterval(31 * 60)
        clock.uptime += 60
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

        // ON DÉCODE LA CHARGE, ON NE CHERCHE PAS UN PRÉNOM DEDANS. La version
        // d'avant écrivait « enfant-1 » puis vérifiait que la chaîne ne
        // contenait pas « lina » : elle prouvait que « enfant-1 » ne contient
        // pas « lina », ce qui est vrai de toute éternité et qu'AUCUNE
        // modification de `DeviceFlags` ne pouvait faire rougir. Un test qui
        // ne peut pas échouer ne garde rien.
        //
        // La vraie garantie est la liste EXACTE des champs écrits : un champ
        // ajouté demain — le prénom « pour éviter un appel », le niveau « pour
        // l'affichage » — fait échouer ce test le jour même. Le prénom et le
        // niveau sont les deux seules données que nous collectons sur un
        // enfant ; les poser sur l'appareil les exposerait à quiconque
        // l'ouvre (ADR 0012).
        let objet = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(
            Set(objet.keys) == [
                "accountId", "value", "expiresAt", "bootReference", "bootInstant", "writtenAt",
            ])
        #expect(objet["value"] as? String == "enfant-1")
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
