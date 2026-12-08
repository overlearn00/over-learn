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

/**
 UNE ENTRÉE DU TROUSSEAU — les trois drapeaux, PLUS la marque haute de
 l'horloge.

 Deux types et non un seul, et c'est le point : `clearAll()` parcourt
 `DeviceFlagKind.allCases`, qui ne contient QUE les trois drapeaux. La marque
 haute survit donc à une déconnexion par construction, et non par vigilance.
 Elle est par APPAREIL et non par compte : la remettre à zéro en changeant de
 compte rouvrirait exactement la porte qu'elle ferme (mesure du 2026-12-08).
 */
public enum DeviceSlot: String, Sendable, CaseIterable {
    case activeChild = "fr.overlearn.child"
    case parentUnlocked = "fr.overlearn.unlocked"
    case childLock = "fr.overlearn.childLock"
    case clockHighWater = "fr.overlearn.clockHighWater"
}

/// Un drapeau, et ce qu'il garde.
public enum DeviceFlagKind: String, CaseIterable, Sendable {
    /// Qui joue sur CET appareil.
    case activeChild = "fr.overlearn.child"
    /// L'espace parent est ouvert (trente minutes).
    case parentUnlocked = "fr.overlearn.unlocked"
    /// Un enfant a eu la main sur cet appareil.
    case childLock = "fr.overlearn.childLock"

    var slot: DeviceSlot {
        switch self {
        case .activeChild: return .activeChild
        case .parentUnlocked: return .parentUnlocked
        case .childLock: return .childLock
        }
    }

    /// Sa durée de vie, en secondes.
    public var lifetime: TimeInterval {
        switch self {
        case .parentUnlocked: return 30 * 60
        case .activeChild, .childLock: return 30 * 24 * 60 * 60
        }
    }

    /**
     UN REDÉMARRAGE REFERME-T-IL CE DRAPEAU ? C'est la SEULE différence entre
     les deux familles, et c'est une décision de produit, pas un détail
     d'horlogerie.

     `parentUnlocked` : oui. Le téléphone qui s'éteint et se rallume ne doit
     pas rendre l'espace parent ouvert — éteindre un iPhone ne demande aucun
     code.

     `activeChild` et `childLock` : non, et c'est voulu. Ils durent trente
     jours et doivent traverser un redémarrage ; refermer `childLock` au
     redémarrage le rendrait effaçable par un simple redémarrage, c'est-à-dire
     l'inverse de ce qu'il garde.

     Tout le reste — échéance murale, marque haute de l'horloge, borne du
     compteur continu — s'applique aux trois de la même façon. La version
     d'avant le 2026-12-08 faisait porter l'échéance elle-même par des horloges
     différentes selon la famille ; c'est ce qui laissait des trous que
     personne ne voyait.
     */
    var closesOnReboot: Bool {
        switch self {
        case .parentUnlocked: return true
        case .activeChild, .childLock: return false
        }
    }
}

/// La charge d'une entrée. `value` porte l'identifiant du profil pour
/// `activeChild`, et une marque pour les deux autres — comme les cookies `ok` et
/// `engaged` du web.
struct DeviceFlagPayload: Codable, Sendable, Equatable {
    let accountId: String
    let value: String
    /// L'échéance sur l'horloge murale. C'est la CEINTURE : elle borne les
    /// trois drapeaux en temps réel, y compris pendant le sommeil. Elle ne
    /// porte à elle seule aucune garantie, parce qu'elle se règle à la main —
    /// c'est la marque haute qui s'en occupe.
    let expiresAt: Date
    /**
     LE COMPTEUR CONTINU DU NOYAU au moment de l'écriture
     (`mach_continuous_time`, en secondes).

     POURQUOI LUI ET NON `ProcessInfo.systemUptime` : `systemUptime` ne compte
     que le temps ÉVEILLÉ. Un téléphone posé sur la table toute la nuit n'en
     consomme pas une seconde, donc une fenêtre de trente minutes mesurée
     dessus survivait à la nuit. Le compteur continu, lui, avance pendant le
     sommeil, ne se règle pas, et repart de zéro au redémarrage.

     CE QU'IL SERT ICI, ET RIEN DE PLUS : un écart NÉGATIF ne peut vouloir dire
     qu'une chose — le compteur est reparti, donc la machine a redémarré. C'est
     un détecteur de redémarrage que les Réglages n'atteignent pas, là où
     `kern.boottime` se laisse ramener à sa valeur d'avant.

     Il ne porte PAS la durée de vie : la raison, mesurée, est écrite dans
     `DeviceFlags.value`.
     */
    let continuousReference: TimeInterval
    /**
     L'instant où le système avait démarré, au moment de l'écriture.

     IL RESTE, ET IL FAUT DIRE POURQUOI, parce qu'on a failli le retirer. Le
     compteur continu détecte un redémarrage par son écart négatif — mais
     seulement tant qu'il n'a pas rattrapé la valeur enregistrée. Un enfant qui
     redémarre puis attend que le compteur repasse par cette valeur présente un
     écart POSITIF : son redémarrage devient invisible pour le compteur seul.
     `kern.boottime`, lui, change à chaque démarrage.

     ET IL NE SUFFIT PAS NON PLUS, c'est la mesure du 2026-12-08 :
     `kern.boottime` n'est pas une mesure du démarrage, c'est « l'heure
     actuelle moins le temps écoulé », RECALCULÉE à chaque réglage d'horloge.
     Reculer l'horloge d'exactement ce qu'il faut le ramène à sa valeur
     d'avant. Ce qui ferme cette fraude-là n'est donc pas lui, mais la marque
     haute : l'horloge a dû reculer pour l'y ramener, et un recul se voit.

     Les deux ensemble, et aucun des deux seul.
     */
    let bootInstant: Date
}

/// La plus grande heure murale jamais vue sur cet appareil.
private struct ClockHighWater: Codable, Sendable {
    let seenAt: Date
}

/// Le stockage réel ou de test. Un protocole pour une seule raison : la suite
/// s'exécute sans Trousseau, donc sans entitlement ni appareil.
public protocol DeviceFlagStorage: Sendable {
    func read(_ slot: DeviceSlot) -> Data?
    func write(_ slot: DeviceSlot, _ data: Data)
    func remove(_ slot: DeviceSlot)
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

    private func query(_ slot: DeviceSlot) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: slot.rawValue,
        ]
    }

    public func read(_ slot: DeviceSlot) -> Data? {
        var request = query(slot)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess else {
            return nil
        }
        return item as? Data
    }

    public func write(_ slot: DeviceSlot, _ data: Data) {
        // Remplacer plutôt que mettre à jour : une entrée écrite avec d'autres
        // attributs (une version antérieure de l'application, par exemple)
        // garderait sa classe d'accessibilité si on se contentait d'un update.
        remove(slot)
        var request = query(slot)
        request[kSecValueData as String] = data
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        // UNE ÉCRITURE RATÉE EST SANS DANGER : le drapeau manque, donc le code
        // est redemandé. On crie quand même en DEBUG, parce qu'un Trousseau
        // qui refuse d'écrire ferait retaper le code toutes les minutes et que
        // personne ne saurait pourquoi.
        report(SecItemAdd(request as CFDictionary, nil), "écriture", slot)
    }

    public func remove(_ slot: DeviceSlot) {
        // UNE SUPPRESSION RATÉE, ELLE, EST OUVERTE PAR DÉFAUT. `enterChildMode`
        // referme l'espace parent EN SUPPRIMANT l'entrée : si la suppression
        // échoue en silence, la fenêtre de trente minutes survit au passage en
        // mode enfant, et l'enfant entre sans code. C'est le seul statut dont
        // l'échec compte vraiment.
        report(SecItemDelete(query(slot) as CFDictionary), "suppression", slot)
    }

    /// `errSecItemNotFound` sur une suppression n'est pas un échec : l'entrée
    /// n'était pas là, ce qui est l'état voulu.
    private func report(_ status: OSStatus, _ what: String, _ slot: DeviceSlot) {
        guard status != errSecSuccess, status != errSecItemNotFound else { return }
        assertionFailure(
            "Trousseau : \(what) de \(slot.rawValue) refusée, OSStatus \(status)")
    }
}

/// Le stockage de la suite : en mémoire, sans Trousseau.
public final class InMemoryDeviceFlagStorage: DeviceFlagStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [DeviceSlot: Data] = [:]

    public init() {}

    public func read(_ slot: DeviceSlot) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return items[slot]
    }

    public func write(_ slot: DeviceSlot, _ data: Data) {
        lock.lock()
        items[slot] = data
        lock.unlock()
    }

    public func remove(_ slot: DeviceSlot) {
        lock.lock()
        items.removeValue(forKey: slot)
        lock.unlock()
    }
}

/**
 LES TROIS HORLOGES DE L'APPAREIL, injectables pour que la suite puisse les
 séparer — mais seulement comme un vrai téléphone les sépare.

 - `now` : l'horloge murale. Elle se règle à la main, dans les Réglages.
 - `continuous` : le compteur du noyau. Il avance pendant le sommeil, ne se
   règle pas, et repart de zéro au démarrage.
 - `bootInstant` : `kern.boottime`, c'est-à-dire « l'heure actuelle moins le
   temps écoulé ». IL SUIT DONC L'HORLOGE MURALE : régler l'horloge le déplace
   d'autant (mesuré le 2026-12-08). Un test qui bouge `now` sans bouger
   `bootInstant` décrit un état qu'aucun téléphone ne peut produire.
 */
public struct DeviceClock: Sendable {
    public let now: @Sendable () -> Date
    /// Le compteur continu du noyau, en secondes.
    public let continuous: @Sendable () -> TimeInterval
    /// L'instant où le système a démarré, tel que le noyau le dit.
    public let bootInstant: @Sendable () -> Date

    public init(
        now: @escaping @Sendable () -> Date = { Date() },
        continuous: @escaping @Sendable () -> TimeInterval = {
            systemContinuousSeconds()
        },
        bootInstant: @escaping @Sendable () -> Date = { systemBootInstant() }
    ) {
        self.now = now
        self.continuous = continuous
        self.bootInstant = bootInstant
    }
}

/**
 LE COMPTEUR CONTINU DU NOYAU, en secondes (`mach_continuous_time`).

 Trois propriétés, et c'est le seul compteur de la plateforme qui les ait
 toutes :
   - il AVANCE PENDANT LE SOMMEIL, contrairement à `ProcessInfo.systemUptime`
     et à `mach_absolute_time`. Une fenêtre de trente minutes mesurée sur
     l'éveil survivait à une nuit entière ;
   - il NE SE RÈGLE PAS : les Réglages n'ont aucune prise dessus, à la
     différence de l'horloge murale et de `kern.boottime` ;
   - il REPART DE ZÉRO au démarrage, donc un écart négatif est une preuve de
     redémarrage, sans rien demander à personne.

 Déclaré au manifeste de confidentialité comme `kern.boottime` :
 `NSPrivacyAccessedAPICategorySystemBootTime`, raison **35F9.1** (mesurer un
 temps écoulé). La valeur ne quitte pas le Trousseau de l'appareil et n'est
 croisée avec rien : elle ne sert à aucune empreinte, ce que 35F9.1 interdit.

 Si la base de temps du noyau est illisible — elle ne devrait jamais l'être —,
 on rend zéro : l'écart devient fortement négatif, donc « redémarrage », donc
 la porte se ferme. Un doute referme la porte, il ne l'ouvre pas.
 */
public func systemContinuousSeconds() -> TimeInterval {
    var base = mach_timebase_info_data_t()
    guard mach_timebase_info(&base) == KERN_SUCCESS, base.denom != 0 else { return 0 }
    let nanosecondsPerTick = Double(base.numer) / Double(base.denom)
    return Double(mach_continuous_time()) * nanosecondsPerTick / 1_000_000_000
}

/**
 L'INSTANT DE DÉMARRAGE DU SYSTÈME, lu au noyau (`kern.boottime`).

 CE QU'IL EST VRAIMENT, mesuré le 2026-12-08 : « l'heure actuelle moins le
 temps écoulé », RECALCULÉE à chaque réglage de l'horloge. Reculer l'horloge du
 Mac de dix minutes a reculé `kern.boottime` d'autant, à la seconde près. Ce
 n'est donc PAS une mesure du démarrage, et il ne peut pas détecter un
 redémarrage à lui seul : le document qui disait le contraire a été corrigé.

 Ce qu'il apporte quand même, et pourquoi il reste : il change à chaque
 démarrage, là où le compteur continu repasse par ses anciennes valeurs.
 Le forger demande de régler l'horloge, et un réglage se voit à la marque
 haute. Voir `DeviceFlagPayload.bootInstant`.

 Déclaré au manifeste de confidentialité :
 `NSPrivacyAccessedAPICategorySystemBootTime`, raison **35F9.1**.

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

    /// `Date()` et le compteur ne sont pas lus au même instant : sans
    /// tolérance, la porte se refermerait d'elle-même au premier appel.
    private let tolerance: TimeInterval = 1

    /// `kern.boottime` est réajusté de quelques microsecondes quand l'horloge
    /// se recale sur le réseau. Cinq secondes absorbent cela sans laisser
    /// passer un redémarrage, qui déplace la valeur de plusieurs minutes.
    private let bootTolerance: TimeInterval = 5

    /// DE COMBIEN L'HEURE DOIT DÉPASSER LA MARQUE POUR QU'ON LA RÉÉCRIVE.
    /// Sans marge, chaque affichage écrirait dans le Trousseau. Le prix est
    /// écrit franchement : un recul de moins d'une minute reste invisible, et
    /// il ne rapporte qu'une minute.
    private let highWaterMargin: TimeInterval = 60

    public init(
        storage: any DeviceFlagStorage = KeychainDeviceFlagStorage(),
        clock: DeviceClock = DeviceClock()
    ) {
        self.storage = storage
        self.clock = clock
    }

    // ------------------------------------------------ la marque haute d'horloge

    /**
     LA PLUS GRANDE HEURE MURALE JAMAIS VUE SUR CET APPAREIL.

     C'est la parade au défaut mesuré le 2026-12-08 : `kern.boottime` suit
     l'horloge murale, donc les deux repères que le code comparait étaient tous
     les deux sous la main de l'enfant. La marque, elle, ne compare pas deux
     horodatages entre eux : elle compare l'heure lue à la plus grande heure
     déjà vue. Une horloge qui recule devient visible sans rien demander au
     démarrage.

     PAR APPAREIL, PAS PAR COMPTE : elle vit dans sa propre entrée, hors de
     `DeviceFlagKind.allCases`, donc `clearAll()` ne l'efface pas. Un enfant
     qui déconnecterait le compte pour remettre la marque à zéro ne gagne rien.

     DANS LE TROUSSEAU, comme les drapeaux : `UserDefaults` s'édite sans
     outillage particulier.
     */
    private func highWater() -> Date? {
        guard let data = storage.read(.clockHighWater),
            let mark = try? JSONDecoder().decode(ClockHighWater.self, from: data)
        else { return nil }
        return mark.seenAt
    }

    /// L'horloge est-elle AVANT la plus grande heure déjà vue ? Alors elle a
    /// reculé, et aucun drapeau ne vaut plus rien tant qu'elle n'a pas
    /// rattrapé — ou qu'un adulte n'a pas prouvé qu'il tient le compte.
    private func clockWentBackwards(_ now: Date) -> Bool {
        guard let mark = highWater() else { return false }
        return now < mark.addingTimeInterval(-tolerance)
    }

    /// L'heure avance : on retient la nouvelle marque, mais seulement si elle
    /// dépasse l'ancienne de la marge.
    private func noteClock(_ now: Date) {
        if let mark = highWater(), now <= mark.addingTimeInterval(highWaterMargin) {
            return
        }
        guard let data = try? JSONEncoder().encode(ClockHighWater(seenAt: now)) else {
            return
        }
        storage.write(.clockHighWater, data)
    }

    /**
     REMETTRE LA MARQUE À L'HEURE LUE. Appelé PAR `unlockParentArea`, et par
     elle seule.

     Pourquoi il en faut une, et pourquoi là : une horloge franchement fausse —
     un téléphone neuf mal réglé, un retour de voyage, une pile vide — placerait
     l'heure sous la marque et refermerait tous les drapeaux, indéfiniment. Le
     parent retaperait son code en boucle sans jamais entrer, et il ne pourrait
     rien y faire.

     Qui a le droit de la rabaisser : seulement quelqu'un qui vient de prouver
     qu'il tient le compte — le code parental ou le mot de passe, vérifiés par
     la BASE (`verify_parent_pin`), pas ici. Un enfant ne peut pas appeler ce
     chemin sans le code ; s'il l'a, la question ne se pose plus.

     Surtout PAS depuis `setActiveChild` ni `engageChildLock` : un enfant les
     déclenche en choisissant un prénom à « qui joue ? », et la marque
     retomberait à chaque partie.
     */
    private func resetHighWater(_ now: Date) {
        guard let data = try? JSONEncoder().encode(ClockHighWater(seenAt: now)) else {
            return
        }
        storage.write(.clockHighWater, data)
    }

    // ---------------------------------------------------------------- lecture

    /**
     La valeur d'un drapeau, ou `nil` s'il ne vaut rien.

     LES QUATRE CONTRÔLES, dans cet ordre, et chacun ferme la porte :

       1. l'entrée existe et appartient à CE compte (ADR 0012) ;
       2. l'horloge n'a pas reculé sous la marque haute — c'est le contrôle qui
          ferme les fraudes par réglage d'horloge, `kern.boottime` compris ;
       3. l'échéance murale n'est pas passée ;
       4. la machine n'a pas redémarré, vue par DEUX repères indépendants : un
          écart négatif du compteur continu, et un instant de démarrage
          différent ;
       5. la durée de vie n'est pas consommée sur le COMPTEUR, le seul repère
          que personne ne règle.

     Les contrôles 3 et 5 portent la même durée sur deux horloges différentes,
     et c'est voulu : l'une se règle, l'autre non ; l'une est à jour à chaque
     lecture, l'autre ne monte que quand on la regarde. Tous valent pour les
     trois drapeaux ; seul le quatrième distingue les deux familles, par
     `DeviceFlagKind.closesOnReboot`.
     */
    public func value(_ kind: DeviceFlagKind, accountId: String) -> String? {
        guard let data = storage.read(kind.slot),
            let payload = try? JSONDecoder().decode(DeviceFlagPayload.self, from: data)
        else { return nil }

        guard payload.accountId == accountId else { return nil }

        let now = clock.now()

        // 2. L'HORLOGE A-T-ELLE RECULÉ ? Avant toute chose, et avant de
        //    retenir la nouvelle marque.
        if clockWentBackwards(now) { return nil }
        noteClock(now)

        // 3. La ceinture murale.
        guard payload.expiresAt > now else { return nil }

        // 4. Le compteur continu, et le redémarrage.
        let elapsed = clock.continuous() - payload.continuousReference
        let counterRestarted = elapsed < -tolerance
        let bootMoved =
            abs(clock.bootInstant().timeIntervalSince(payload.bootInstant)) > bootTolerance

        if counterRestarted || bootMoved {
            // UN REDÉMARRAGE. Les deux repères sont utiles : le compteur le
            // voit tant qu'il n'a pas rattrapé sa valeur d'écriture, et
            // `kern.boottime` le voit ensuite. Forger le second demande de
            // régler l'horloge — et le contrôle 2 a déjà fermé ce chemin-là.
            if kind.closesOnReboot { return nil }
        }

        /*
          5. LA DURÉE DE VIE, MESURÉE SUR LE COMPTEUR — le seul repère que
             personne ne règle.

             ELLE AVAIT ÉTÉ RETIRÉE le 2026-12-08, au motif qu'aucune
             chronologie ne l'atteignait, « la preuve étant que la supprimer ne
             faisait rougir aucun test ». C'était le renversement exact de la
             leçon de la veille : un garde sans test rouge n'est pas un garde
             inutile, c'est un garde NON TESTÉ. Remise le même jour, avec le
             test qui manquait.

             LA CHRONOLOGIE QU'ELLE SEULE COUVRIRAIT. La marque haute ne monte
             que quand l'application OBSERVE l'heure : entre l'ouverture du
             verrou et la lecture suivante, le temps réel passe sans témoin.

               T        le code est tapé — marque = T, échéance = T+30 min
                        le téléphone dort trois heures, sans aucune lecture
               T+3 h    l'enfant règle l'horloge sur T+1 min : AU-DESSUS de la
                        marque, EN DESSOUS de l'échéance
               T+3 h    il ouvre l'application

             Ni la marque ni l'échéance ne protestent. Ce qui ferme la porte
             est `kern.boottime`, déplacé par le réglage — UN SEUL garde, pour
             une fenêtre prolongée de trois heures. Et la détection de
             redémarrage a déjà été refaite deux fois cette semaine.

             Elle est écrite en garde INDÉPENDANT, et non en `else` du
             redémarrage : après un vrai redémarrage l'écart est négatif, donc
             elle ne ferme rien à tort, et elle reste debout quand le reste
             tombe.
        */
        if elapsed > kind.lifetime { return nil }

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
        noteClock(now)
        let payload = DeviceFlagPayload(
            accountId: accountId,
            value: value,
            expiresAt: now.addingTimeInterval(kind.lifetime),
            continuousReference: clock.continuous(),
            bootInstant: clock.bootInstant()
        )
        guard let data = try? JSONEncoder().encode(payload) else { return }
        storage.write(kind.slot, data)
    }

    public func setActiveChild(_ childId: String, accountId: String) {
        set(.activeChild, childId, accountId: accountId)
    }

    public func clearActiveChild() {
        storage.remove(.activeChild)
    }

    /// Un adulte vient de prouver qu'il tient le compte : le code ou le mot de
    /// passe. La fenêtre de trente minutes s'ouvre — et c'est le seul moment où
    /// la marque haute de l'horloge peut redescendre (voir `resetHighWater`).
    public func unlockParentArea(accountId: String) {
        resetHighWater(clock.now())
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

    /**
     La déconnexion, le changement de compte et la suppression du compte
     effacent TOUT. Un oubli ici laisserait le verrou ouvert pour le compte
     suivant sur le même appareil — c'est une faille, pas un détail.

     LA MARQUE HAUTE DE L'HORLOGE N'EST PAS EFFACÉE, et c'est le but de la
     boucle sur `DeviceFlagKind.allCases` plutôt que sur `DeviceSlot`. Elle
     décrit l'APPAREIL, pas le compte : l'effacer à la déconnexion donnerait à
     n'importe qui le moyen de la remettre à zéro.
     */
    public func clearAll() {
        for kind in DeviceFlagKind.allCases { storage.remove(kind.slot) }
    }
}
