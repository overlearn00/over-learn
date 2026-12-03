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
}

/// La charge d'une entrée. `value` porte l'identifiant du profil pour
/// `activeChild`, et une marque pour les deux autres — comme les cookies `ok` et
/// `engaged` du web.
struct DeviceFlagPayload: Codable, Sendable, Equatable {
    let accountId: String
    let value: String
    let expiresAt: Date
    /**
     Le temps écoulé depuis le DÉMARRAGE de l'appareil, au moment de l'écriture.

     LA SEULE RÉGRESSION FRANCHE DU PORTAGE, ET SA PARADE (ADR 0050). Sur le
     web, l'expiration est vérifiée par le serveur, sur son horloge. Ici, c'est
     l'horloge de l'appareil — qu'un enfant peut reculer dans les Réglages pour
     prolonger les trente minutes. On garde donc aussi cette référence : si
     l'appareil a redémarré (l'uptime a reculé), ou si l'horloge a reculé par
     rapport à ce qu'elle disait, le verrou est considéré FERMÉ.

     Un doute sur l'heure ferme la porte, il ne l'ouvre pas.
     */
    let bootReference: TimeInterval
    /// L'instant de l'écriture, pour détecter une horloge qui recule.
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
        SecItemAdd(request as CFDictionary, nil)
    }

    public func remove(_ kind: DeviceFlagKind) {
        SecItemDelete(query(kind) as CFDictionary)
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

    public init(
        now: @escaping @Sendable () -> Date = { Date() },
        uptime: @escaping @Sendable () -> TimeInterval = {
            ProcessInfo.processInfo.systemUptime
        }
    ) {
        self.now = now
        self.uptime = uptime
    }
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

     Quatre raisons de rendre `nil`, et chacune ferme la porte :
       1. l'entrée n'existe pas ;
       2. elle appartient à un AUTRE compte (ADR 0012) ;
       3. son échéance est passée ;
       4. l'heure n'est plus celle qu'elle était — redémarrage, ou horloge
          reculée (la parade de l'ADR 0050).
     */
    public func value(_ kind: DeviceFlagKind, accountId: String) -> String? {
        guard let data = storage.read(kind),
            let payload = try? JSONDecoder().decode(DeviceFlagPayload.self, from: data)
        else { return nil }

        guard payload.accountId == accountId else { return nil }

        let now = clock.now()
        guard payload.expiresAt > now else { return nil }

        /*
          L'HEURE EST-ELLE ENCORE CRÉDIBLE ?

          Deux signes, et un seul suffit à refermer :
            - l'uptime a RECULÉ : l'appareil a redémarré depuis l'écriture, donc
              la référence ne vaut plus rien ;
            - l'horloge a reculé par rapport à l'instant de l'écriture : on
              l'a déplacée à la main.

          Une tolérance d'une seconde, et pas davantage : `Date()` et
          `systemUptime` ne sont pas lus au même instant, et un écart de
          quelques millisecondes n'est pas une fraude.
        */
        let tolerance: TimeInterval = 1
        if clock.uptime() + tolerance < payload.bootReference { return nil }
        if now + tolerance < payload.writtenAt { return nil }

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
