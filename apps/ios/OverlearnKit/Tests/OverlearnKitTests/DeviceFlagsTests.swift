import Foundation
import Testing

@testable import OverlearnKit

/**
 LES TROIS DRAPEAUX D'APPAREIL (ADR 0050).

 Ce que cette suite vérifie est exactement ce que l'ADR promet, et rien de plus :
 un drapeau vaut pour SON compte, il expire, et un doute sur l'heure FERME la
 porte. Elle ne prétend pas vérifier une garantie de sécurité contre un appareil
 débridé — l'ADR dit franchement qu'il n'y en a pas.

 LES GESTES DE L'HORLOGE SONT CEUX D'UN VRAI TÉLÉPHONE, et c'est la correction
 du 2026-12-08. La version d'avant faisait bouger l'heure murale sans bouger
 `kern.boottime` : aucun appareil ne peut produire cet état, puisque le noyau
 recalcule `kern.boottime` à chaque réglage de l'horloge (mesuré sur le Mac
 d'Ibrahima, −647 s pour un recul de 10 min). Un test qui décrit un état
 impossible ne garde rien. D'où trois gestes, et trois seulement : le temps qui
 passe, un redémarrage, un réglage d'horloge.
 */
@Suite("Drapeaux d'appareil")
struct DeviceFlagsTests {
    private let account = "compte-1"

    /// Une horloge pilotée, avec les trois repères que l'appareil porte
    /// vraiment, et les seuls gestes qu'il permet.
    private final class Clock: @unchecked Sendable {
        /// L'horloge murale : elle se règle dans les Réglages.
        ///
        /// `private(set)` ET PAS AUTREMENT. Déplacer `instant` sans déplacer
        /// `bootInstant` décrit un état qu'aucun téléphone ne produit, et ce
        /// piège s'est refermé DEUX fois sur cette suite — la seconde en
        /// voulant corriger la première. Les trois gestes plus bas sont la
        /// seule façon de faire bouger quoi que ce soit ici.
        private(set) var instant = Date(timeIntervalSince1970: 1_000_000)
        /// Le compteur continu du noyau (`mach_continuous_time`) : il avance
        /// pendant le sommeil, ne se règle pas, repart de zéro au démarrage.
        private(set) var continuous: TimeInterval
        /// `kern.boottime`, c'est-à-dire « heure actuelle moins temps écoulé ».
        private(set) var bootInstant: Date

        /**
         NEUTRALISE `kern.boottime` : réglé à `true`, régler l'horloge ne le
         déplace plus.

         CE N'EST PAS UNE CHRONOLOGIE POSSIBLE, et c'est écrit ici pour qu'on
         ne s'y trompe pas : un vrai téléphone déplace toujours les deux
         ensemble. C'est une neutralisation DÉLIBÉRÉE, du même ordre que
         supprimer un garde pour voir qui rougit — elle sert à prouver qu'un
         autre garde tient SEUL, et à rien d'autre. Un seul test l'emploie, et
         il le dit dans son nom.
         */
        private let boottimeNeutralise: Bool

        init(continuousAtStart: TimeInterval = 5_000, boottimeNeutralise: Bool = false) {
            continuous = continuousAtStart
            bootInstant = instant.addingTimeInterval(-continuousAtStart)
            self.boottimeNeutralise = boottimeNeutralise
        }

        var device: DeviceClock {
            DeviceClock(
                now: { self.instant }, continuous: { self.continuous },
                bootInstant: { self.bootInstant })
        }

        /// LE TEMPS PASSE — veille comprise. L'heure murale et le compteur
        /// avancent ensemble ; l'instant de démarrage ne bouge pas.
        func advance(_ seconds: TimeInterval) {
            instant = instant.addingTimeInterval(seconds)
            continuous += seconds
        }

        /// UN REDÉMARRAGE : le compteur repart de presque zéro, l'heure murale
        /// continue d'avancer, et l'instant de démarrage devient l'heure
        /// courante moins ce qu'il reste au compteur.
        func reboot(after seconds: TimeInterval) {
            instant = instant.addingTimeInterval(seconds)
            continuous = 3
            bootInstant = instant.addingTimeInterval(-continuous)
        }

        /// ON RÈGLE L'HORLOGE. Les DEUX repères muraux bougent ensemble, parce
        /// que le noyau recalcule `kern.boottime` à partir de l'heure réglée.
        /// Le compteur continu, lui, est hors d'atteinte : c'est tout l'intérêt
        /// de l'avoir pris.
        func setWallClock(by seconds: TimeInterval) {
            instant = instant.addingTimeInterval(seconds)
            guard !boottimeNeutralise else { return }
            bootInstant = bootInstant.addingTimeInterval(seconds)
        }
    }

    private func makeFlags(_ clock: Clock) -> DeviceFlags {
        DeviceFlags(storage: InMemoryDeviceFlagStorage(), clock: clock.device)
    }

    // ------------------------------------------------------------- l'ordinaire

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
        // C'EST CE TEST QUI TIENT L'ÉCHÉANCE MURALE, et il est le seul : tous
        // les autres chemins de fermeture — redémarrage, recul d'horloge —
        // passent par un autre contrôle. Supprimer `payload.expiresAt > now`
        // ne fait rougir que celui-ci et son jumeau de trente jours.
        //
        // LE TEMPS QUI PASSE COMPREND LE SOMMEIL : `advance` fait avancer le
        // compteur continu comme l'horloge, parce que c'est ce que fait un
        // téléphone posé sur la table. La version d'avant mesurait sur le temps
        // ÉVEILLÉ, qu'une nuit ne consomme pas.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(29 * 60)
        #expect(flags.parentIsUnlocked(accountId: account))

        clock.advance(2 * 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("le profil choisi, lui, tient trente jours")
    func activeChildLasts() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        clock.advance(29 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        // Deux durées différentes, donc deux entrées : les fusionner aurait
        // fait disparaître cette décision de produit.

        // ET IL FINIT PAR EXPIRER, par la seule échéance murale : le
        // redémarrage ne le referme pas, et aucun autre contrôle ne l'atteint.
        clock.advance(2 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == nil)
    }

    @Test("une veille courte ne referme PAS la porte avant l'heure")
    func sleepDoesNotCloseEarly() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(10 * 60)
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("RÉGLER L'HORLOGE REFERME L'ESPACE PARENT, dans les deux sens")
    func settingTheClockClosesTheParentWindow() {
        // UNE CONSÉQUENCE DE LA MESURE DU 2026-12-08, et il vaut mieux
        // l'écrire que la découvrir : `kern.boottime` suit l'horloge murale,
        // donc TOUT réglage de plus de cinq secondes se lit comme un
        // redémarrage, et referme la fenêtre de trente minutes.
        //
        // Le prix est connu et accepté : un parent qui change l'heure pendant
        // qu'il est dans l'espace parent retape son code. Le gain est qu'aucun
        // réglage d'horloge, dans aucun sens, ne prolonge quoi que ce soit.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(60)
        clock.setWallClock(by: 31 * 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("quelques millisecondes d'écart ne sont pas une fraude")
    func toleranceIsNotAHole() {
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        // `Date()` et le compteur ne sont pas lus au même instant : sans
        // tolérance, la porte se refermerait d'elle-même au premier appel.
        clock.setWallClock(by: -0.2)
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    // ------------------------------------------- les réglages d'horloge

    @Test("UN RECUL D'HORLOGE REFERME TOUT DE SUITE")
    func clockRewindClosesAtOnce() {
        // LA MARQUE HAUTE, mise en place après la mesure du 2026-12-08. Avant
        // elle, un recul d'horloge était rattrapé plus tard, par la borne
        // d'éveil ; maintenant il se voit À L'INSTANT, parce qu'on ne compare
        // plus deux horodatages entre eux — on compare l'heure lue à la plus
        // grande heure déjà vue sur cet appareil.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        clock.advance(5 * 60)
        #expect(flags.parentIsUnlocked(accountId: account))

        // L'enfant va dans les Réglages et recule l'horloge de deux heures
        // pour prolonger les trente minutes.
        clock.setWallClock(by: -2 * 60 * 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN RECUL QUI RESTE DANS LA FENÊTRE REFERME AUSSI")
    func partialRewindCloses() {
        // LE DÉFAUT RELEVÉ À L'AUDIT DU 2026-12-03. Un recul qui franchit
        // l'instant de l'écriture se voyait ; un recul qui reste APRÈS lui ne
        // se voyait pas, et il suffisait :
        //
        //   10 h 00, le code est tapé  → échéance 10 h 30
        //   10 h 25, l'horloge revient à 10 h 05
        //   10 h 05 > 10 h 00, donc l'ancien contrôle se taisait, et le verrou
        //   repartait pour vingt-cinq minutes — autant de fois qu'on veut.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(25 * 60)
        #expect(flags.parentIsUnlocked(accountId: account))

        clock.setWallClock(by: -20 * 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN RECUL D'HORLOGE REFERME AUSSI UN DRAPEAU DE TRENTE JOURS")
    func longFlagRewindClosesByTheMark() {
        // LE TROISIÈME CAS DEMANDÉ APRÈS LA MESURE DU 2026-12-08. Eux gardent
        // l'horloge murale, parce qu'ils doivent survivre à un redémarrage ; ce
        // qui les protège d'un recul n'est donc pas le compteur, mais la marque
        // haute. Le recoupement d'avant — temps mural contre temps d'éveil —
        // n'était plus calculable après un redémarrage, et ce test passait par
        // ce trou-là.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        // Dix jours d'usage ordinaire, redémarrage compris : chaque lecture
        // retient la marque.
        clock.advance(5 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        clock.reboot(after: 5 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == "enfant-1")

        // L'horloge recule de cinq jours. Elle reste APRÈS l'écriture, donc
        // aucun contrôle d'avant ne la voyait.
        clock.setWallClock(by: -5 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == nil)
    }

    @Test("LE BOOTTIME RAMENÉ À SA VALEUR NE ROUVRE RIEN")
    func forgedBootInstantIsCaughtByTheMark() {
        // LE SCÉNARIO MESURÉ LE 2026-12-08, et le plus retors des trois.
        // `kern.boottime` suit l'horloge murale : l'enfant redémarre, attend
        // que le compteur porte la bonne valeur, puis règle l'horloge jusqu'à
        // ce que « heure réglée − temps écoulé » retombe sur l'instant de
        // démarrage enregistré. Les deux repères que le code comparait étaient
        // alors d'accord, et la porte s'ouvrait sans code.
        //
        // Ce qui le ferme n'est ni l'un ni l'autre : c'est qu'il a fallu
        // RECULER l'horloge pour y arriver, et un recul se voit à la marque.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        let bootInstantALEcriture = clock.bootInstant

        clock.reboot(after: 10)
        #expect(!flags.parentIsUnlocked(accountId: account))

        // L'enfant remet `kern.boottime` exactement où il était.
        clock.setWallClock(by: bootInstantALEcriture.timeIntervalSince(clock.bootInstant))
        #expect(clock.bootInstant == bootInstantALEcriture)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UNE SEMAINE EN ARRIÈRE PUIS DIX HEURES DE SOMMEIL")
    func weekRewindThenSleep() {
        // LE DEUXIÈME CAS DEMANDÉ. Avant la marque haute, le recul d'une
        // semaine ne touchait pas la borne d'éveil, et dix heures de sommeil ne
        // la consommaient pas non plus : la fenêtre de trente minutes tenait
        // une semaine.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.setWallClock(by: -7 * 24 * 60 * 60)
        clock.advance(10 * 60 * 60 + 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("LE COMPTEUR VOIT LE REDÉMARRAGE QUAND LA MARQUE MANQUE")
    func counterSeesTheRebootWhenTheMarkIsMissing() {
        // CE QUE LE COMPTEUR CONTINU AJOUTE, et c'est le seul test qui le
        // montre : partout ailleurs la marque haute ferme avant lui.
        //
        // Il compte le jour où la marque ne peut PAS être écrite. Ce cas est
        // admis franchement dans le code : une écriture de Trousseau refusée
        // n'est pas traitée comme une panne (voir
        // `KeychainDeviceFlagStorage.write`). L'appareil n'a plus alors que des
        // repères MURAUX — et la mesure du 2026-12-08 dit qu'ils se règlent
        // tous les deux. Le compteur, lui, ne se règle pas.
        let clock = Clock()
        let flags = DeviceFlags(storage: TrousseauSansMarque(), clock: clock.device)
        flags.unlockParentArea(accountId: account)
        let bootInstantALEcriture = clock.bootInstant
        let compteurALEcriture = clock.continuous

        // L'enfant redémarre, puis règle AUSSITÔT l'horloge pour remettre
        // `kern.boottime` où il était. Les deux repères muraux sont alors
        // d'accord, et sans marque haute plus rien de mural ne proteste.
        clock.reboot(after: 10)
        clock.setWallClock(by: bootInstantALEcriture.timeIntervalSince(clock.bootInstant))
        #expect(clock.bootInstant == bootInstantALEcriture)

        // LE COMPTEUR FERME SEUL : il est reparti de zéro, son écart est
        // négatif, et aucun réglage d'horloge ne l'atteint.
        #expect(!flags.parentIsUnlocked(accountId: account))

        // LA LIMITE, ÉCRITE PLUTÔT QUE DÉCOUVERTE : s'il attend que le compteur
        // repasse par sa valeur d'écriture, l'écart redevient nul et le
        // compteur ne voit plus rien. C'est `kern.boottime` qui prend le
        // relais — forgé ici —, donc dans cet appareil sans marque la fraude
        // passe. C'est exactement ce que la marque haute achète, et le test
        // « LE BOOTTIME RAMENÉ À SA VALEUR » montre la même fraude refermée.
        clock.advance(compteurALEcriture - clock.continuous)
        clock.setWallClock(by: bootInstantALEcriture.timeIntervalSince(clock.bootInstant))
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("TROIS HEURES DE SOMMEIL, PUIS L'HORLOGE REPLACÉE JUSTE AU-DESSUS")
    func sleepThenClockPlacedJustAboveTheMark() {
        // LA CHRONOLOGIE QUE NI LA MARQUE NI L'ÉCHÉANCE NE VOIENT. La marque
        // ne monte que quand l'application OBSERVE l'heure : pendant que le
        // téléphone dort, personne ne regarde, et elle reste à T.
        //
        //   T       le code est tapé — marque = T, échéance = T+30 min
        //   T+3 h   l'enfant règle l'horloge sur T+1 min : au-dessus de la
        //           marque, en dessous de l'échéance
        //
        // Ici, la porte se ferme deux fois : `kern.boottime` a bougé avec le
        // réglage, ET l'écart du compteur vaut trois heures. Le test suivant
        // retire le premier pour montrer que le second tient seul.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(3 * 60 * 60)
        clock.setWallClock(by: -(3 * 60 * 60) + 60)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("LA MÊME, AVEC kern.boottime NEUTRALISÉ : le compteur tient seul")
    func sameTimelineWithBoottimeNeutralised() {
        // NEUTRALISATION DÉLIBÉRÉE, et il faut le dire : aucun téléphone ne
        // règle l'horloge sans déplacer `kern.boottime`. Ce test ne décrit pas
        // une attaque possible — il retire un garde pour prouver que l'autre
        // tient, exactement comme on supprime une ligne pour voir qui rougit.
        //
        // Pourquoi ça vaut la peine : la détection de redémarrage a été refaite
        // deux fois en une semaine. Le jour où quelqu'un la touche encore, la
        // borne du compteur est ce qui reste debout.
        let clock = Clock(boottimeNeutralise: true)
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.advance(3 * 60 * 60)
        clock.setWallClock(by: -(3 * 60 * 60) + 60)
        #expect(clock.bootInstant == clock.instant.addingTimeInterval(-5_000 - 60))
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("UN DRAPEAU DE TRENTE JOURS EXPIRE SUR L'ÉCHÉANCE MURALE")
    func longFlagExpiresOnTheWallBelt() {
        // C'EST LUI QUI TIENT `payload.expiresAt > now`, et lui seul : partout
        // ailleurs le compteur ou le redémarrage ferment d'abord. Ici l'heure
        // est poussée EN AVANT — un retour de voyage, un téléphone mal réglé —
        // donc l'échéance tombe alors que le compteur n'a vu qu'un jour.
        //
        // Un redémarrage ne referme pas ce drapeau, donc le `kern.boottime`
        // déplacé par le réglage ne ferme rien non plus. Il ne reste que
        // l'échéance murale.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        clock.advance(24 * 60 * 60)
        clock.setWallClock(by: 31 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == nil)
    }

    // ------------------------------------------------------- les redémarrages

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
        // LE DÉFAUT RELEVÉ À L'AUDIT DU 2026-12-07, et la raison pour laquelle
        // `kern.boottime` RESTE dans la charge après la mesure du 8. Le
        // compteur continu détecte un redémarrage par son écart négatif — mais
        // seulement tant qu'il n'a pas rattrapé la valeur d'écriture. Ici
        // l'enfant attend exactement ce qu'il faut :
        //
        //   le parent tape le code 5 000 s après un démarrage ;
        //   l'enfant éteint le téléphone (aucun code demandé) et le rallume ;
        //   il attend 5 000 s, ouvre l'application : l'écart est nul.
        //
        // C'est l'instant de démarrage qui le voit alors, et le forger
        // demanderait de reculer l'horloge — que la marque haute surveille.
        //
        // C'EST LE SEUL TEST QUI TIENT `bootMoved` : partout ailleurs l'écart
        // négatif du compteur ferme avant lui. D'où les 600 secondes — avec
        // les 5 000 par défaut, l'attente ferait passer l'échéance murale, et
        // ce serait elle qui fermerait, pas l'instant de démarrage.
        let clock = Clock(continuousAtStart: 600)
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)

        clock.reboot(after: 120)
        #expect(!flags.parentIsUnlocked(accountId: account))

        // Le moment exact où le trou s'ouvrait : même compteur qu'à l'écriture,
        // et l'échéance murale encore loin (717 s sur 1 800).
        clock.advance(600 - clock.continuous)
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
        clock.advance(10_000)
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    @Test("un redémarrage NE referme PAS un drapeau de trente jours")
    func rebootKeepsLongFlag() {
        // LE QUATRIÈME CAS DEMANDÉ, et le seul des quatre qui était déjà vert :
        // c'est un garde de non-régression, pas un trou. Il est là parce que
        // les trois correctifs ci-dessus auraient pu l'emporter — fermer au
        // redémarrage rendrait `childLock` effaçable par un simple
        // redémarrage, c'est-à-dire l'inverse de ce qu'il garde.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.enterChildMode(childId: "enfant-1", accountId: account)

        clock.reboot(after: 3 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == "enfant-1")
        #expect(flags.childLockIsEngaged(accountId: account))
        #expect(!flags.parentIsUnlocked(accountId: account))
    }

    // ----------------------------------------------------------- les transitions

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

    @Test("UN ADULTE PEUT RATTRAPER UNE HORLOGE FAUSSE")
    func unlockingResetsTheMark() {
        // LE PRIX DE LA MARQUE HAUTE, ET SA SORTIE DE SECOURS. Une horloge
        // franchement fausse — téléphone neuf, pile vide, retour de voyage —
        // place l'heure sous la marque et referme TOUT, indéfiniment : le
        // parent retaperait son code en boucle sans jamais entrer.
        //
        // Seul `unlockParentArea` peut rabaisser la marque, et seulement parce
        // que la BASE vient de vérifier le code ou le mot de passe. Un enfant
        // ne passe pas par là ; s'il a le code, la question ne se pose plus.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.setActiveChild("enfant-1", accountId: account)

        clock.setWallClock(by: -30 * 24 * 60 * 60)
        #expect(flags.activeChildId(accountId: account) == nil)

        flags.unlockParentArea(accountId: account)
        #expect(flags.parentIsUnlocked(accountId: account))
    }

    @Test("CHOISIR UN PROFIL NE RABAISSE PAS LA MARQUE")
    func choosingAProfileDoesNotResetTheMark() {
        // Le pendant du test précédent, et c'est lui qui tient la règle : un
        // enfant déclenche `setActiveChild` en touchant un prénom à « qui
        // joue ? ». Si ce chemin rabaissait la marque, il suffirait de reculer
        // l'horloge puis de choisir un profil pour tout rouvrir.
        let clock = Clock()
        let flags = makeFlags(clock)
        flags.unlockParentArea(accountId: account)
        clock.advance(60)

        clock.setWallClock(by: -60 * 60)
        flags.setActiveChild("enfant-1", accountId: account)

        #expect(!flags.parentIsUnlocked(accountId: account))
        #expect(flags.activeChildId(accountId: account) == nil)
    }

    @Test("la déconnexion efface les trois entrées, et GARDE la marque")
    func signOutClearsEverything() {
        let storage = InMemoryDeviceFlagStorage()
        let clock = Clock()
        let flags = DeviceFlags(storage: storage, clock: clock.device)
        flags.enterChildMode(childId: "enfant-1", accountId: account)
        flags.unlockParentArea(accountId: account)

        flags.clearAll()

        #expect(flags.activeChildId(accountId: account) == nil)
        #expect(!flags.parentIsUnlocked(accountId: account))
        #expect(!flags.childLockIsEngaged(accountId: account))
        // Un oubli ici laisserait le verrou ouvert pour le compte suivant sur
        // le même appareil : c'est une faille, pas un détail.

        // LA MARQUE HAUTE, ELLE, RESTE. Elle décrit l'APPAREIL et non le
        // compte : l'effacer à la déconnexion donnerait à n'importe qui le
        // moyen de la remettre à zéro, et le recul d'horloge redeviendrait
        // invisible.
        #expect(storage.read(.clockHighWater) != nil)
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
                "accountId", "value", "expiresAt", "continuousReference", "bootInstant",
            ])
        #expect(objet["value"] as? String == "enfant-1")
    }
}

/// Un Trousseau qui accepte les drapeaux et REFUSE la marque haute, pour
/// montrer ce qui garde encore la porte dans ce cas. Le vrai code tolère une
/// écriture refusée sans crier ailleurs qu'en DEBUG.
private final class TrousseauSansMarque: DeviceFlagStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [DeviceSlot: Data] = [:]

    func read(_ slot: DeviceSlot) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return items[slot]
    }

    func write(_ slot: DeviceSlot, _ data: Data) {
        guard slot != .clockHighWater else { return }
        lock.lock()
        items[slot] = data
        lock.unlock()
    }

    func remove(_ slot: DeviceSlot) {
        lock.lock()
        items.removeValue(forKey: slot)
        lock.unlock()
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

    // ------------------------------------------------- l'équipe (ADR 0092)

    @Test("un membre d'équipe vérifié arrive dans l'administration", arguments: StaffRole.allCases)
    func verifiedStaff(role: StaffRole) {
        // Même avec une famille à mettre en route : elle attend l'espace parent.
        let state = AccountState(needsConsent: true, needsPin: true, staffRole: role.rawValue)
        #expect(ParentRoute(state) == .admin(role))
        #expect(ParentRoute(state).verifiedRole == role)
    }

    @Test("un enfant a la main : ni l'administration, ni le second facteur")
    func childLockClosesTheStaffSide() {
        let verified = AccountState(childrenCount: 1, staffRole: "admin")
        let unverified = AccountState(childrenCount: 1, staffRole: "admin", staffNeedsMfa: true)
        #expect(ParentRoute(verified, childHasTheDevice: true) == .childPicker)
        #expect(ParentRoute(unverified, childHasTheDevice: true) == .childPicker)
    }

    @Test("l'espace parent demandé suit l'ordre ordinaire")
    func staffChoosesFamily() {
        let state = AccountState(needsPin: true, staffRole: "editor")
        #expect(ParentRoute(state, prefersFamily: true) == .createPin)
        let unverified = AccountState(childrenCount: 1, staffRole: "editor", staffNeedsMfa: true)
        #expect(ParentRoute(unverified, prefersFamily: true) == .childPicker)
    }

    @Test("un parent, ou un rôle inconnu, ne voit jamais l'administration")
    func noAdministrationForParents() {
        #expect(ParentRoute(AccountState(childrenCount: 1)).verifiedRole == nil)
        #expect(
            ParentRoute(AccountState(childrenCount: 1, staffRole: "owner")) == .childPicker)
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
