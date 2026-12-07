import Foundation
import Security

/**
 LES TROIS ÉTATS D'APPAREIL, DANS LE TROUSSEAU (ADR 0050).

 Le web les porte dans trois cookies signés ; l'application les porte dans trois
 entrées de Trousseau, et SANS SIGNATURE. La raison est écrite au long dans
 l'ADR : sur le web, la signature empêche le CLIENT de fabriquer un état parce
 que c'est le SERVEUR qui vérifie et qui seul détient le secret. Dans une
 application, il n'y a qu'un acteur — signer reviendrait à cacher la clé sous le
 tapis de la porte qu'elle ferme, et donnerait l'apparence d'une garantie sans
 la garantie.

 Ce qui protège vraiment, et l'ADR le dit franchement : la RLS côté Postgres
 (forcer un drapeau ici ne donne accès à AUCUNE donnée de plus), le comptage des
 échecs du code parental qui vit dans la base, et le mot de passe du compte.
 Ces trois drapeaux protègent l'USAGE — l'enfant qui tient le téléphone de son
 parent et qui n'a ni le code, ni le mot de passe.

 TROIS ENTRÉES ET NON UN SEUL OBJET : les durées diffèrent, et cette différence
 est une décision de produit. Trente minutes pour l'espace parent, trente jours
 pour le profil choisi et pour le marqueur « mode enfant engagé ».

 L'IDENTIFIANT DU COMPTE EST DANS LA CHARGE, comme dans les cookies : un
 drapeau laissé par un compte ne vaut rien pour le compte suivant sur le même
 appareil (ADR 0012).

 LE PRÉNOM DE L'ENFANT N'EST JAMAIS ÉCRIT ICI, seulement son identifiant. Le
 prénom et le niveau scolaire sont les deux seules données que nous collectons
 sur un enfant ; les poser sur l'appareil les exposerait à quiconque l'ouvre.
 */

/// Une entrée, et ce qu'elle garde.
public enum DeviceFlagKind: String, CaseIterable, Sendable {
    /// Qui joue sur CET appareil.
    case activeChild = "fr.overlearn.child"
    /// L'espace parent est ouvert (trente minutes).
    case parentUnlocked = "fr.overlearn.unlocked"
    /// Un enfant a eu la main sur cet appareil.
    case childLock = "fr.overlearn.childLock"

    /// Sa durée de vie, en secondes.
    public var lifetime: TimeInterval {
        switch self {
        case .parentUnlocked: return 30 * 60
        case .activeChild, .childLock: return 30 * 24 * 60 * 60
        }
    }

    /**
     SUR QUELLE HORLOGE SON ÉCHÉANCE SE MESURE — et les deux familles ne se
     vérifient PAS pareil. Fusionner les deux chemins rouvrirait un trou ; ce
     qui suit dit lequel.

     `parentUnlocked` répond à DEUX bornes, et la plus courte gagne : le temps
     depuis le démarrage **et** l'échéance sur l'horloge murale.

     L'uptime est là parce que l'horloge murale se règle à la main dans les
     Réglages, et qu'un recul DANS la fenêtre suffisait à la prolonger —
     10 h 00 le code est tapé, 10 h 25 l'horloge revient à 10 h 05, et le verrou
     repartait pour vingt-cinq minutes, autant de fois qu'on veut. L'uptime, lui,
     ne se règle pas.

     L'échéance murale est là parce que l'uptime seul ne borne RIEN après un
     redémarrage : il repart de zéro, donc il repasse par la valeur enregistrée,
     et l'entrée redevenait valide pour trente minutes de plus. Un enfant qui
     éteint puis rallume le téléphone — ce qui ne demande aucun code — rouvrait
     l'espace parent (audit du 2026-12-07).

     ATTENTION, LES TRENTE MINUTES D'UPTIME SONT DU TEMPS ÉVEILLÉ : un téléphone
     posé sur la table en veille ne les consomme pas. C'est l'échéance murale
     qui ferme ce cas-là, et c'est pourquoi il faut les deux.

     `activeChild` et `childLock` durent TRENTE JOURS : ils doivent survivre à
     un redémarrage, donc l'uptime seul ne peut pas porter leur échéance (il
     repart de zéro). Ils gardent l'horloge murale, PLUS un recoupement que
     l'uptime permet : si le temps mural écoulé est nettement inférieur au temps
     d'uptime écoulé, l'horloge a reculé, et le drapeau se referme. Après un
     redémarrage ce recoupement n'est plus calculable, et on retombe sur
     l'horloge murale seule — acceptable, parce que ces deux drapeaux gardent un
     USAGE (qui joue, un enfant a eu l'appareil) et non une donnée : les forger
     ne fait approcher aucune donnée de plus (ADR 0050, « la garantie de
     sécurité, dite franchement »).
     */
    var expiry: DeviceFlagExpiry {
        switch self {
        case .parentUnlocked: return .sinceBoot
        case .activeChild, .childLock: return .wallClock
        }
    }
}

/// L'horloge sur laquelle l'échéance d'un drapeau se mesure.
enum DeviceFlagExpiry {
    /// Le temps depuis le démarrage de l'appareil : inréglable à la main.
    case sinceBoot
    /// L'horloge murale, recoupée avec l'uptime quand c'est possible.
    case wallClock
}

/// La charge d'une entrée. `value` porte l'identifiant du profil pour
/// `activeChild`, et une marque pour les deux autres — comme les cookies `ok` et
/// `engaged` du web.
struct DeviceFlagPayload: Codable, Sendable, Equatable {
    let accountId: String
    let value: String
    /// L'échéance sur l'horloge murale. Écrite pour les trois drapeaux, LUE
    /// pour les deux qui durent trente jours seulement : celle du verrou
    /// parental se mesure sur l'uptime (`DeviceFlagKind.expiry`).
    let expiresAt: Date
    /**
     Le temps écoulé depuis le DÉMARRAGE de l'appareil, au moment de l'écriture.

     LA SEULE RÉGRESSION FRANCHE DU PORTAGE, ET SA PARADE (ADR 0050). Sur le
     web, l'expiration est vérifiée par le serveur, sur son horloge. Ici, c'est
     l'horloge de l'appareil — qu'un enfant peut reculer dans les Réglages pour
     prolonger les trente minutes.

     Pour le verrou parental, cette référence ne sert pas de garde-fou : elle
     porte l'échéance ELLE-MÊME, et l'horloge murale n'a aucune prise. Pour les
     deux drapeaux de trente jours, qui doivent survivre à un redémarrage, elle
     sert de recoupement. Le détail, et pourquoi les deux ne peuvent pas se
     vérifier pareil, est sur `DeviceFlagKind.expiry`.

     Un doute sur l'heure ferme la porte, il ne l'ouvre pas.
     */
    let bootReference: TimeInterval
    /**
     L'instant où le système avait démarré, au moment de l'écriture.

     C'EST LUI QUI DÉTECTE UN REDÉMARRAGE, et non l'uptime. L'uptime seul ne
     pouvait pas : il repart de zéro, donc il finit par repasser par la valeur
     enregistrée, et le drapeau redevenait alors valide — un téléphone éteint
     puis rallumé rouvrait l'espace parent sans code (audit du 2026-12-07).
     Cet instant, lui, change à chaque démarrage et ne revient jamais.
     */
    let bootInstant: Date
    /// L'instant de l'écriture, pour recouper l'horloge murale avec l'uptime.
    let writtenAt: Date
}

/// Le stockage réel ou de test. Un protocole pour une seule raison : la suite
/// s'exécute sans Trousseau, donc sans entitlement ni appareil.
public protocol DeviceFlagStorage: Sendable {
    func read(_ kind: DeviceFlagKind) -> Data?
    func write(_ kind: DeviceFlagKind, _ data: Data)
    func remove(_ kind: DeviceFlagKind)
}

/**
 Le Trousseau, avec les attributs qui répondent chacun à une menace :

 - `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` : illisible appareil
   verrouillé, et JAMAIS dans une sauvegarde ni dans iCloud. Un drapeau
   « espace parent ouvert » restauré sur un autre appareil serait absurde ;
 - aucun `kSecAttrAccessGroup` : aucune autre application ne lit ces entrées ;
 - `kSecClassGenericPassword` avec notre service : pas de collision avec la
   session que `supabase-swift` y garde de son côté.
 */
public struct KeychainDeviceFlagStorage: DeviceFlagStorage {
    private let service: String

    public init(service: String = "fr.overlearn.device") {
        self.service = service
    }

    private func query(_ kind: DeviceFlagKind) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: kind.rawValue,
        ]
    }

    public func read(_ kind: DeviceFlagKind) -> Data? {
        var request = query(kind)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess else {
            return nil
        }
        return item as? Data
    }

    public func write(_ kind: DeviceFlagKind, _ data: Data) {
        // Remplacer plutôt que mettre à jour : une entrée écrite avec d'autres
        // attributs (une version antérieure de l'application, par exemple)
        // garderait sa classe d'accessibilité si on se contentait d'un update.
        remove(kind)
        var request = query(kind)
        request[kSecValueData as String] = data
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        // UNE ÉCRITURE RATÉE EST SANS DANGER : le drapeau manque, donc le code
        // est redemandé. On crie quand même en DEBUG, parce qu'un Trousseau
        // qui refuse d'écrire ferait retaper le code toutes les minutes et que
        // personne ne saurait pourquoi.
        report(SecItemAdd(request as CFDictionary, nil), "écriture", kind)
    }

    public func remove(_ kind: DeviceFlagKind) {
        // UNE SUPPRESSION RATÉE, ELLE, EST OUVERTE PAR DÉFAUT. `enterChildMode`
        // referme l'espace parent EN SUPPRIMANT l'entrée : si la suppression
        // échoue en silence, la fenêtre de trente minutes survit au passage en
        // mode enfant, et l'enfant entre sans code. C'est le seul statut dont
        // l'échec compte vraiment.
        report(SecItemDelete(query(kind) as CFDictionary), "suppression", kind)
    }

    /// `errSecItemNotFound` sur une suppression n'est pas un échec : l'entrée
    /// n'était pas là, ce qui est l'état voulu.
    private func report(_ status: OSStatus, _ what: String, _ kind: DeviceFlagKind) {
        guard status != errSecSuccess, status != errSecItemNotFound else { return }
        assertionFailure(
            "Trousseau : \(what) de \(kind.rawValue) refusée, OSStatus \(status)")
    }
}

/// Le stockage de la suite : en mémoire, sans Trousseau.
public final class InMemoryDeviceFlagStorage: DeviceFlagStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [DeviceFlagKind: Data] = [:]

    public init() {}

    public func read(_ kind: DeviceFlagKind) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return items[kind]
    }

    public func write(_ kind: DeviceFlagKind, _ data: Data) {
        lock.lock()
        items[kind] = data
        lock.unlock()
    }

    public func remove(_ kind: DeviceFlagKind) {
        lock.lock()
        items.removeValue(forKey: kind)
        lock.unlock()
    }
}

/// L'horloge de l'appareil et sa référence de démarrage. Injectable pour que la
/// suite puisse faire reculer l'une sans toucher l'autre — c'est exactement la
/// fraude que la parade de l'ADR 0050 doit arrêter.
public struct DeviceClock: Sendable {
    public let now: @Sendable () -> Date
    public let uptime: @Sendable () -> TimeInterval
    /// L'instant où le système a démarré, tel que le noyau le dit.
    public let bootInstant: @Sendable () -> Date

    public init(
        now: @escaping @Sendable () -> Date = { Date() },
        uptime: @escaping @Sendable () -> TimeInterval = {
            ProcessInfo.processInfo.systemUptime
        },
        bootInstant: @escaping @Sendable () -> Date = { systemBootInstant() }
    ) {
        self.now = now
        self.uptime = uptime
        self.bootInstant = bootInstant
    }
}

/**
 L'INSTANT DE DÉMARRAGE DU SYSTÈME, lu au noyau (`kern.boottime`).

 POURQUOI PAS `Date() - systemUptime`, qui aurait l'air équivalent :
 `ProcessInfo.systemUptime` compte le temps **éveillé**, et non le temps écoulé.
 Chaque mise en veille creuse l'écart entre les deux, donc cette différence
 dérive de plusieurs minutes par nuit — un verrou qui s'y fierait se refermerait
 chaque fois que l'écran s'éteint, et le parent retaperait son code toute la
 journée. `kern.boottime`, lui, ne bouge pas tant que la machine ne redémarre
 pas.

 Déclaré au manifeste de confidentialité :
 `NSPrivacyAccessedAPICategorySystemBootTime`, raison **35F9.1** (mesurer un
 temps écoulé). La valeur ne quitte pas le Trousseau de l'appareil et n'est
 croisée avec rien : elle ne sert à aucune empreinte, ce que 35F9.1 interdit.

 Si l'appel échoue — il ne devrait jamais —, on rend l'époque, qui ne
 correspondra à aucune écriture : un doute referme la porte, il ne l'ouvre pas.
 */
public func systemBootInstant() -> Date {
    var boot = timeval()
    var size = MemoryLayout<timeval>.stride
    guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 else {
        return Date(timeIntervalSince1970: 0)
    }
    return Date(
        timeIntervalSince1970: TimeInterval(boot.tv_sec)
            + TimeInterval(boot.tv_usec) / 1_000_000)
}

/**
 LES TROIS DRAPEAUX, ET LES TRANSITIONS QUI LES CHANGENT.

 Le tableau des transitions est écrit une seule fois, dans
 `docs/ios/etats-d-appareil.md`, et les méthodes de ce type en sont la seule
 mise en œuvre. C'est la décision de l'ADR 0050 : sur le web, ces transitions
 sont décidées en dix endroits et écrites nulle part.

 AUCUNE DÉCISION MÉTIER ICI. Ce type ne dit pas qui a le droit d'entrer — la RLS
 et `verify_parent_pin` le disent. Il se souvient d'un code tapé il y a moins de
 trente minutes, et c'est tout ce qu'il prétend faire.
 */
public struct DeviceFlags: Sendable {
    private let storage: any DeviceFlagStorage
    private let clock: DeviceClock

    public init(
        storage: any DeviceFlagStorage = KeychainDeviceFlagStorage(),
        clock: DeviceClock = DeviceClock()
    ) {
        self.storage = storage
        self.clock = clock
    }

    // ---------------------------------------------------------------- lecture

    /**
     La valeur d'un drapeau, ou `nil` s'il ne vaut rien.

     Les raisons de rendre `nil`, et chacune ferme la porte :
       1. l'entrée n'existe pas ;
       2. elle appartient à un AUTRE compte (ADR 0012) ;
       3. son échéance est passée — mesurée sur l'horloge que
          `DeviceFlagKind.expiry` désigne, et les deux familles de drapeaux n'y
          répondent pas pareil (la raison est écrite là-bas) ;
       4. l'heure n'est plus celle qu'elle était : redémarrage pour le verrou
          parental, horloge reculée pour les deux autres.

     Une tolérance d'une seconde partout, et pas davantage : `Date()` et
     `systemUptime` ne sont pas lus au même instant, et un écart de quelques
     millisecondes n'est pas une fraude.
     */
    public func value(_ kind: DeviceFlagKind, accountId: String) -> String? {
        guard let data = storage.read(kind),
            let payload = try? JSONDecoder().decode(DeviceFlagPayload.self, from: data)
        else { return nil }

        guard payload.accountId == accountId else { return nil }

        let tolerance: TimeInterval = 1
        let uptimeElapsed = clock.uptime() - payload.bootReference
        let now = clock.now()

        /*
          LA MACHINE A-T-ELLE REDÉMARRÉ ? C'est l'instant de démarrage qui le
          dit, et lui seul. Une tolérance de cinq secondes parce que
          `kern.boottime` est ajusté de quelques microsecondes quand l'horloge
          se recale sur le réseau ; cinq secondes absorbent cela sans laisser
          passer un redémarrage, qui déplace la valeur de plusieurs minutes au
          minimum.
        */
        let bootTolerance: TimeInterval = 5
        let rebooted =
            abs(clock.bootInstant().timeIntervalSince(payload.bootInstant)) > bootTolerance

        switch kind.expiry {
        case .sinceBoot:
            // DEUX BORNES, ET LA PLUS COURTE GAGNE.
            //
            // L'uptime empêche de PROLONGER la fenêtre : reculer l'horloge dans
            // les Réglages n'a aucune prise sur lui.
            //
            // L'horloge murale la BORNE : sans elle, un redémarrage remettait
            // l'uptime à zéro, et l'entrée redevenait valide pour trente
            // minutes de plus dès que l'appareil avait retrouvé le même uptime
            // qu'à l'écriture. Un téléphone éteint puis rallumé rouvrait
            // l'espace parent sans code (audit du 2026-12-07).
            //
            // Et le redémarrage referme, ce qui est la lettre de l'ADR 0050.
            if rebooted { return nil }
            guard payload.expiresAt > now else { return nil }
            if uptimeElapsed > kind.lifetime { return nil }

        case .wallClock:
            guard payload.expiresAt > now else { return nil }

            let wallElapsed = now.timeIntervalSince(payload.writtenAt)
            if rebooted {
                // Le recoupement n'est plus calculable ; reste le contrôle
                // grossier : une horloge placée AVANT l'écriture ferme.
                if wallElapsed + tolerance < 0 { return nil }
            } else if wallElapsed + tolerance < uptimeElapsed {
                // L'appareil a vécu plus longtemps que l'horloge ne le dit :
                // elle a été reculée à la main.
                return nil
            }
        }

        return payload.value
    }

    public func isSet(_ kind: DeviceFlagKind, accountId: String) -> Bool {
        value(kind, accountId: accountId) != nil
    }

    /// Le profil qui joue sur cet appareil, ou `nil`.
    public func activeChildId(accountId: String) -> String? {
        value(.activeChild, accountId: accountId)
    }

    /// L'espace parent est-il ouvert ? Un `false` ne veut pas dire « interdit » :
    /// il veut dire « le code est à retaper ».
    public func parentIsUnlocked(accountId: String) -> Bool {
        isSet(.parentUnlocked, accountId: accountId)
    }

    public func childLockIsEngaged(accountId: String) -> Bool {
        isSet(.childLock, accountId: accountId)
    }

    // ---------------------------------------------------------------- écriture

    private func set(_ kind: DeviceFlagKind, _ value: String, accountId: String) {
        let now = clock.now()
        let payload = DeviceFlagPayload(
            accountId: accountId,
            value: value,
            expiresAt: now.addingTimeInterval(kind.lifetime),
            bootReference: clock.uptime(),
            bootInstant: clock.bootInstant(),
            writtenAt: now
        )
        guard let data = try? JSONEncoder().encode(payload) else { return }
        storage.write(kind, data)
    }

    public func setActiveChild(_ childId: String, accountId: String) {
        set(.activeChild, childId, accountId: accountId)
    }

    public func clearActiveChild() {
        storage.remove(.activeChild)
    }

    /// Un adulte vient de prouver qu'il tient le compte : le code ou le mot de
    /// passe. La fenêtre de trente minutes s'ouvre.
    public func unlockParentArea(accountId: String) {
        set(.parentUnlocked, "ok", accountId: accountId)
    }

    public func lockParentArea() {
        storage.remove(.parentUnlocked)
    }

    public func engageChildLock(accountId: String) {
        set(.childLock, "engaged", accountId: accountId)
    }

    /// Un adulte est revenu devant l'écran : le marqueur tombe DURABLEMENT, et
    /// non pour trente minutes (audit de la PR 18, point 4).
    public func releaseChildLock() {
        storage.remove(.childLock)
    }

    /**
     Entrer en mode enfant : le profil est choisi, l'espace parent SE REFERME.

     C'est la règle de produit la plus importante de l'ADR 0050, et elle doit
     être portée littéralement. Sans elle, l'enfant revient à « qui joue ? »,
     touche « espace parent » et entre sans code, dans la fenêtre de trente
     minutes que la connexion du parent vient d'ouvrir.

     Le détour `/enfant/entrer` du web, lui, ne se porte PAS : il n'existe que
     parce qu'une page rendue côté serveur ne peut pas écrire de cookie.
     */
    public func enterChildMode(childId: String, accountId: String) {
        setActiveChild(childId, accountId: accountId)
        lockParentArea()
        engageChildLock(accountId: accountId)
    }

    /// La déconnexion, le changement de compte et la suppression du compte
    /// effacent TOUT. Un oubli ici laisserait le verrou ouvert pour le compte
    /// suivant sur le même appareil — c'est une faille, pas un détail.
    public func clearAll() {
        for kind in DeviceFlagKind.allCases { storage.remove(kind) }
    }
}
