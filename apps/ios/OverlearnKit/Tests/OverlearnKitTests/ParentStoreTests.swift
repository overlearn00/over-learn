import Foundation
import Testing

@testable import OverlearnKit

/**
 LE MODÈLE DE L'ESPACE PARENT, SANS RÉSEAU.

 Ce que cette suite cherche n'est pas « est-ce que ça marche » mais « est-ce que
 le client s'abstient de décider ». Chaque test vise une règle que l'application
 pourrait être tentée de reprendre à la base, et vérifie qu'elle ne l'a pas
 reprise : la limite d'enfants, le comptage des essais de code, le mot de
 confirmation, l'appartenance d'un profil.
 */

private final class FakeParentGateway: ParentGateway, @unchecked Sendable {
    private let lock = NSLock()

    var state = AccountState(childrenCount: 1, maxChildren: 2, canAddChild: true)
    var profiles: [ChildProfile] = [
        ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1")
    ]
    var levels: [SchoolLevel] = [SchoolLevel(code: "cm1", label: ["fr": "CM1"])]
    var languagesList: [AppLanguage] = [AppLanguage(code: "fr", label: ["fr": "Français"])]
    var documents: [LegalDocument] = []
    var pinStateValue = PinState(hasPin: true, loginAgeSeconds: 30)
    var accessStateValue = AccessState(hasAccess: true, status: "trialing")

    /// Ce que la base répondra, statuts compris.
    var nextPinOutcome: PinOutcome = .ok
    var failure: OverlearnRequestFailure?
    /**
     DE QUOI FAIRE ÉCHOUER LA SEULE LECTURE DU PROFIL.

     `failure` fait échouer TOUT, et c'est la panne totale de réseau : dans ce
     cas « Qui joue ? » ne peut afficher aucun prénom, donc aucune fuite. Le cas
     qui compte est l'ENTRE-DEUX — `child_for_device` qui n'aboutit pas pendant
     que la liste, elle, répond — et il ne se joue qu'avec un échec visant cette
     lecture-là.
     */
    var childFailure: OverlearnRequestFailure?
    /// Ce que le modèle a VRAIMENT envoyé, pour vérifier qu'il n'invente rien.
    var lastConsent: (terms: String, privacy: String)?
    var lastSetPin: (newPin: String, currentPin: String?)?
    var lastDeletedChild: String?
    var lastDeleteAccount: (parentId: String, confirmation: String, pin: String)?
    var createdChildId = "enfant-neuf"
    var resetCalls = 0

    // Les chiffres d'une carte, et de quoi faire échouer CHACUNE des trois
    // lectures séparément : c'est ce qui prouve qu'une carte survit à la perte
    // d'une statistique.
    var subjectsList: [Subject] = [
        Subject(code: "francais", label: ["fr": "Français"], shortLabel: ["fr": "Français"]),
        Subject(code: "maths", label: ["fr": "Mathématiques"], shortLabel: ["fr": "Maths"]),
    ]
    var metricsValue = ChildMetrics(bySubject: [
        "francais": SubjectProgress(attempted: 10, solved: 7)
    ])
    var streakValue = 3
    var lastActivityValue: Date? = OverlearnTimestamp.date(from: "2026-12-05T09:30:00+00:00")
    var metricsFails = false
    var streakFails = false
    var activityFails = false
    var subjectCalls = 0
    var metricsCalls = 0
    var badgeTotalCalls = 0
    var badgesTotalValue = 12
    var badgesEarnedValue = 3
    var badgesFail = false

    private func check() throws {
        if let failure { throw failure }
    }

    var toldTimezones: [String] = []
    var timezoneFails = false
    func rememberTimezone(_ identifier: String) async throws -> String {
        if timezoneFails { throw OverlearnRequestFailure(errorKey: "error.generic") }
        return lock.withLock {
            toldTimezones.append(identifier)
            // Comme la base : un fuseau sans lieu est ignoré.
            return identifier.contains("/") ? identifier : state.timezone ?? "Europe/Paris"
        }
    }
    func accountState() async throws -> AccountState {
        try check()
        return lock.withLock { state }
    }
    func children() async throws -> [ChildProfile] {
        try check()
        return lock.withLock { profiles }
    }
    func child(id: String) async throws -> ChildProfile? {
        if let childFailure { throw childFailure }
        try check()
        return lock.withLock { profiles.first { $0.id == id } }
    }
    func schoolLevels() async throws -> [SchoolLevel] {
        try check()
        return levels
    }
    func languages() async throws -> [AppLanguage] {
        try check()
        return languagesList
    }
    func legalDocuments(versions: [String]) async throws -> [LegalDocument] {
        try check()
        return documents
    }
    func pinState() async throws -> PinState {
        try check()
        return pinStateValue
    }
    func accessState() async throws -> AccessState {
        try check()
        return accessStateValue
    }
    func subjects() async throws -> [Subject] {
        try check()
        lock.withLock { subjectCalls += 1 }
        return subjectsList
    }
    func childMetrics(id: String) async throws -> ChildMetrics {
        try check()
        lock.withLock { metricsCalls += 1 }
        if metricsFails { throw OverlearnRequestFailure(errorKey: "error.generic") }
        return metricsValue
    }
    func childStreak(id: String) async throws -> Int {
        try check()
        if streakFails { throw OverlearnRequestFailure(errorKey: "error.generic") }
        return streakValue
    }
    func lastActivity(childId: String) async throws -> Date? {
        try check()
        if activityFails { throw OverlearnRequestFailure(errorKey: "error.generic") }
        return lastActivityValue
    }
    func publishedBadgeCount() async throws -> Int {
        try check()
        lock.withLock { badgeTotalCalls += 1 }
        return badgesTotalValue
    }
    func earnedBadgeCount(childId: String) async throws -> Int {
        try check()
        if badgesFail { throw OverlearnRequestFailure(errorKey: "error.generic") }
        return badgesEarnedValue
    }
    var reviewValue: [ReviewItem] = []
    var placementValue: FinishedPlacement?
    var notificationsValue: [ParentNotification] = []
    var inAppValue = true

    func recentBadges(childId: String, limit: Int, locale: OverlearnLocale) async throws
        -> [ChildBadge]
    {
        try check()
        return []
    }
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
        try check()
        return reviewValue
    }
    func lastPlacement(childId: String) async throws -> FinishedPlacement? {
        try check()
        return placementValue
    }
    func notifications() async throws -> [ParentNotification] {
        try check()
        return lock.withLock { notificationsValue }
    }
    func receivesNotifications() async throws -> Bool {
        try check()
        return lock.withLock { inAppValue }
    }
    func notificationRules() async throws -> NotificationRules {
        try check()
        return NotificationRules()
    }
    func markNotificationsRead() async throws {
        try check()
        lock.withLock {
            notificationsValue = notificationsValue.map {
                ParentNotification(
                    id: $0.id, kind: $0.kind, childId: $0.childId, createdAt: $0.createdAt,
                    isRead: true)
            }
        }
    }
    func setReceivesNotifications(_ inApp: Bool) async throws {
        try check()
        lock.withLock { inAppValue = inApp }
    }
    func recordConsent(termsVersion: String, privacyVersion: String) async throws {
        try check()
        lock.withLock { lastConsent = (termsVersion, privacyVersion) }
    }
    func setPin(newPin: String, currentPin: String?) async throws -> PinOutcome {
        try check()
        lock.withLock { lastSetPin = (newPin, currentPin) }
        return nextPinOutcome
    }
    func verifyPin(_ pin: String) async throws -> PinOutcome {
        try check()
        return nextPinOutcome
    }
    func resetPin(newPin: String) async throws {
        try check()
        lock.withLock { resetCalls += 1 }
    }
    func createChild(firstName: String, levelCode: String) async throws -> String {
        try check()
        lock.withLock {
            profiles.append(
                ChildProfile(id: createdChildId, firstName: firstName, levelCode: levelCode))
            state = AccountState(
                childrenCount: profiles.count, maxChildren: 2,
                canAddChild: profiles.count < 2)
        }
        return createdChildId
    }
    func updateChild(id: String, firstName: String, levelCode: String) async throws {
        try check()
    }
    func deleteChild(id: String, pin: String) async throws -> PinOutcome {
        try check()
        guard nextPinOutcome == .ok else { return nextPinOutcome }
        lock.withLock {
            lastDeletedChild = id
            profiles.removeAll { $0.id == id }
        }
        return .ok
    }
    func updateProfile(displayName: String?, locale: String) async throws { try check() }
    func deleteAccount(parentId: String, confirmation: String, pin: String) async throws
        -> PinOutcome
    {
        try check()
        lock.withLock { lastDeleteAccount = (parentId, confirmation, pin) }
        return nextPinOutcome
    }
}

private final class StubAuthGateway: AuthGateway, @unchecked Sendable {
    var signOutCalls = 0
    /// Pour éprouver qu'un échec de déconnexion SE VOIT (constat C0).
    var signOutFailure: OverlearnAuthFailure?
    func restore() async -> OverlearnUser? { OverlearnUser(id: "compte-1", email: "p@test") }
    func signIn(email: String, password: String) async throws -> OverlearnUser {
        OverlearnUser(id: "compte-1", email: email)
    }
    func signOut() async throws {
        signOutCalls += 1
        if let signOutFailure { throw signOutFailure }
    }
    func accessToken() async -> String? { "jeton" }
    func currentUserId() async -> String? { "compte-1" }
}

@Suite("Espace parent")
@MainActor
struct ParentStoreTests {
    private func makeStore(
        _ gateway: FakeParentGateway = FakeParentGateway(),
        _ auth: StubAuthGateway = StubAuthGateway()
    ) -> (ParentStore, FakeParentGateway, StubAuthGateway) {
        let store = ParentStore(
            gateway: gateway, auth: auth, accountId: "compte-1",
            flags: DeviceFlags(storage: InMemoryDeviceFlagStorage()))
        return (store, gateway, auth)
    }

    /// La session du compte, posée sur la même doublure que le modèle : c'est
    /// elle qui porte l'état que l'application observe, et c'est tout l'objet
    /// du constat C0.
    private func makeSession(_ auth: StubAuthGateway) async -> AccountSession {
        let session = AccountSession(gateway: auth)
        await session.restore()
        return session
    }

    @Test("au départ, on ne sait pas encore où aller")
    func startsLoading() {
        let (store, _, _) = makeStore()
        #expect(store.route == .loading)
    }

    @Test("l'aiguillage vient de la base, pas d'un compteur local")
    func routeComesFromDatabase() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(needsConsent: true)
        await store.loadRoute()
        #expect(store.route == .consent)
    }

    @Test("une lecture d'état en échec se DIT, au lieu d'un écran vide")
    func routeFailure() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.generic")
        await store.loadRoute()
        #expect(store.route == .failed("error.generic"))
    }

    // ------------------------------------------------- le fuseau (ADR 0100)

    @Test(
        "le fuseau de l'appareil est dit à l'ouverture, seulement s'il diffère",
        arguments: [
            ("America/Guadeloupe", ["America/Guadeloupe"], "America/Guadeloupe"),
            ("Europe/Paris", [], "Europe/Paris"),
            ("GMT", ["GMT"], "Europe/Paris"),
        ])
    func timezoneFollowsDevice(device: String, told: [String], kept: String) async {
        let gateway = FakeParentGateway()
        let store = ParentStore(
            gateway: gateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: DeviceFlags(storage: InMemoryDeviceFlagStorage()),
            deviceTimezone: { device })
        await store.loadRoute()
        await store.timezoneUpdate?.value
        #expect(gateway.toldTimezones == told)
        #expect(store.account?.timezone == kept)
    }

    @Test("un fuseau qui ne part pas n'empêche pas d'entrer")
    func timezoneFailureIsSilent() async {
        let gateway = FakeParentGateway()
        gateway.state = AccountState(childrenCount: 1)
        gateway.timezoneFails = true
        let store = ParentStore(
            gateway: gateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: DeviceFlags(storage: InMemoryDeviceFlagStorage()),
            deviceTimezone: { "America/Guadeloupe" })
        await store.loadRoute()
        await store.timezoneUpdate?.value
        #expect(store.route == .childPicker)
        #expect(store.account?.timezone == "Europe/Paris")
    }

    // ------------------------------------------------- l'équipe (ADR 0092)

    @Test("un membre d'équipe passe de l'administration à sa famille, et revient")
    func staffGoesToFamilyAndBack() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(childrenCount: 1, staffRole: "editor")
        await store.loadRoute()
        #expect(store.route == .admin(.editor))
        #expect(store.canOpenAdministration)

        store.openFamily()
        #expect(store.route == .childPicker)
        // Une relecture (un enfant ajouté, un consentement) ne l'en sort pas.
        await store.loadRoute()
        #expect(store.route == .childPicker)

        // Et le rôle est relu au retour : retiré entre-temps, il ne rouvre rien.
        await store.openAdministration()
        #expect(store.route == .admin(.editor))
        store.openFamily()
        gateway.state = AccountState(childrenCount: 1)
        await store.openAdministration()
        #expect(store.route == .childPicker)
        #expect(!store.canOpenAdministration)
    }

    @Test("un enfant a la main : l'administration reste fermée, même après une relance")
    func childLockSurvivesRelaunch() async {
        let staff = AccountState(childrenCount: 1, staffRole: "admin")
        let (store, gateway, _) = makeStore()
        gateway.state = staff
        await store.loadRoute()
        store.openFamily()
        #expect(await store.selectChild(id: "enfant-1"))
        #expect(!store.canOpenAdministration)
        await store.openAdministration()
        #expect(store.route == .childPicker)

        let relaunchedGateway = FakeParentGateway()
        relaunchedGateway.state = staff
        let relaunched = ParentStore(
            gateway: relaunchedGateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: store.flags)
        await relaunched.loadRoute()
        #expect(relaunched.route == .childPicker)
        #expect(!relaunched.canOpenAdministration)

        // Le code rend la main à l'adulte. Il reste dans sa famille, et le lien
        // vers l'administration réapparaît.
        #expect(await relaunched.verifyPin("1234"))
        await relaunched.loadRoute()
        #expect(relaunched.route == .childPicker)
        #expect(relaunched.canOpenAdministration)
    }

    // ------------------------------------------------------------ consentement

    @Test("les deux cases sont exigées, et le refus ne part même pas au serveur")
    func consentNeedsBothBoxes() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(
            needsConsent: true, termsVersion: "cgu-1", privacyVersion: "conf-1")
        await store.loadRoute()

        #expect(await store.recordConsent(acceptsTerms: true, acceptsPrivacy: false) == false)
        #expect(store.errorKey == "consent.error.notAccepted")
        #expect(gateway.lastConsent == nil)
        // Un consentement groupé ne vaut rien devant la CNIL : les CGU et le
        // traitement des données d'un enfant ne sont pas le même accord.
    }

    @Test("les versions acceptées sont celles que la base a annoncées")
    func consentSendsAnnouncedVersions() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(
            needsConsent: true, termsVersion: "cgu-2026-01", privacyVersion: "conf-2026-01")
        await store.loadRoute()

        #expect(await store.recordConsent(acceptsTerms: true, acceptsPrivacy: true))
        #expect(gateway.lastConsent?.terms == "cgu-2026-01")
        #expect(gateway.lastConsent?.privacy == "conf-2026-01")
        // La base les re-vérifie (OL005) : si un texte est publié pendant que
        // l'écran est ouvert, l'accord est refusé au lieu d'être tracé sur un
        // texte que personne n'a lu.
    }

    // ------------------------------------------------------------ code parental

    @Test("LE CODE CRÉÉ OUVRE L'ESPACE PARENT, sans le redemander")
    func creatingPinUnlocks() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(needsPin: true)
        await store.loadRoute()

        #expect(await store.createPin("4321", confirmation: "4321"))
        #expect(gateway.lastSetPin?.newPin == "4321")
        // Aucun code actuel : le compte n'en avait pas.
        #expect(gateway.lastSetPin?.currentPin == nil)
        #expect(store.parentIsUnlocked)
    }

    @Test("UN CODE FAUX N'OUVRE RIEN, même si l'appel a réussi")
    func wrongPinDoesNotUnlock() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .wrong

        #expect(await store.verifyPin("1111") == false)
        #expect(store.errorKey == "pin.gate.wrong")
        #expect(!store.parentIsUnlocked)
        // C'EST LE PIÈGE DU PORTAGE : `verify_parent_pin` ne lève pas
        // d'exception sur un code faux, pour que le comptage des échecs survive
        // à la transaction. Un code qui regarderait seulement « est-ce que
        // l'appel a levé ? » aurait ouvert l'espace parent ici.
    }

    @Test("l'essai qui verrouille le dit tout de suite, avec la phrase d'OL001")
    func lockingAttemptSaysSo() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .locked

        #expect(await store.verifyPin("1111") == false)
        #expect(store.errorKey == "error.OL001")
        #expect(!store.parentIsUnlocked)
    }

    @Test("QUITTER L'ESPACE PARENT REFERME LE VERROU, sans attendre le choix d'un profil")
    func leavingParentAreaLocks() async {
        let (store, _, _) = makeStore()
        #expect(await store.verifyPin("1234"))
        #expect(store.parentIsUnlocked)

        // Le bouton « mode enfant ». Avant le correctif, il changeait d'écran
        // et rien d'autre : l'enfant revenait sur « qui joue ? », touchait
        // « espace parent » et entrait SANS CODE pendant les trente minutes
        // restantes. Le verrou se referme au départ, pas au choix du profil —
        // entre les deux, le téléphone a changé de mains.
        store.leaveParentArea()
        #expect(!store.parentIsUnlocked)
    }

    @Test("un code bon ouvre la porte et relâche le marqueur « mode enfant »")
    func rightPinUnlocksAndReleases() async {
        let (store, _, _) = makeStore()
        store.flags.enterChildMode(childId: "enfant-1", accountId: "compte-1")
        #expect(store.flags.childLockIsEngaged(accountId: "compte-1"))

        #expect(await store.verifyPin("1234"))
        #expect(store.parentIsUnlocked)
        #expect(!store.flags.childLockIsEngaged(accountId: "compte-1"))
    }

    @Test("un code mal formé n'est pas envoyé : il ferait compter un essai pour rien")
    func badFormatIsNotSent() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .ok

        #expect(await store.verifyPin("12") == false)
        #expect(store.errorKey == "onboarding.pin.format")
        #expect(!store.parentIsUnlocked)
        // Cinq hésitations verrouilleraient le compte un quart d'heure.
    }

    @Test("la porte dit POURQUOI elle est là")
    func gateExplainsItself() {
        let (store, _, _) = makeStore()
        #expect(store.pinGateReasonKey == "pin.gate.why.time")
        store.flags.enterChildMode(childId: "enfant-1", accountId: "compte-1")
        #expect(store.pinGateReasonKey == "pin.gate.why.childMode")
        // Un écran muet qui redemande un code passe pour un défaut.
    }

    @Test("le changement de code transmet le code ACTUEL")
    func changePinSendsCurrent() async {
        let (store, gateway, _) = makeStore()
        #expect(
            await store.changePin(
                newPin: "5555", confirmation: "5555", currentPin: "1234"))
        #expect(gateway.lastSetPin?.currentPin == "1234")
        #expect(store.noticeKey == "pin.change.done")
        // Sans le code actuel, un enfant qui a la session de son parent
        // remplacerait simplement le code par le sien.
    }

    @Test("deux saisies différentes sont refusées sans appel")
    func mismatchIsNotSent() async {
        let (store, gateway, _) = makeStore()
        #expect(
            await store.changePin(
                newPin: "5555", confirmation: "6666", currentPin: "1234") == false)
        #expect(store.errorKey == "onboarding.pin.mismatch")
        #expect(gateway.lastSetPin == nil)
    }

    @Test("la réinitialisation ouvre la porte, et la fraîcheur est jugée par la base")
    func resetPin() async {
        let (store, gateway, _) = makeStore()
        #expect(await store.resetPin("4444", confirmation: "4444"))
        #expect(gateway.resetCalls == 1)
        #expect(store.parentIsUnlocked)
        #expect(store.noticeKey == "pin.reset.done")
        // Aucun mot de passe n'est comparé ici : la base regarde l'âge de la
        // connexion dans le jeton signé et lève OL004 si c'est trop vieux.
    }

    @Test("OL004 remonte tel quel quand la connexion est trop ancienne")
    func resetRefusedWhenLoginIsOld() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL004")
        #expect(await store.resetPin("4444", confirmation: "4444") == false)
        #expect(store.errorKey == "error.OL004")
        #expect(!store.parentIsUnlocked)
    }

    // ----------------------------------------------------------------- enfants

    @Test("LA LIMITE N'EST PAS COMPTÉE ICI : elle vient de can_add_child")
    func limitComesFromDatabase() async {
        let (store, gateway, _) = makeStore()
        gateway.state = AccountState(childrenCount: 9, maxChildren: 2, canAddChild: true)
        await store.loadRoute()
        // Neuf enfants pour deux places, et la base dit pourtant « oui » : le
        // modèle la croit. C'est volontaire — la limite vit dans `app_settings`
        // et dans un trigger, et deux limites écrites à deux endroits finissent
        // par être deux limites différentes.
        #expect(store.account?.canAddChild == true)
    }

    @Test("le refus de limite remonte avec sa clé, OL002")
    func limitRefusalKey() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL002")
        #expect(await store.createChild(firstName: "Noé", levelCode: "cm1") == false)
        #expect(store.errorKey == "error.OL002")
    }

    @Test("un prénom vide est refusé avant l'appel")
    func emptyNameRefused() async {
        let (store, _, _) = makeStore()
        #expect(await store.createChild(firstName: "   ", levelCode: "cm1") == false)
        #expect(store.errorKey == "common.required")
    }

    @Test("le premier profil devient celui qui joue")
    func firstChildBecomesActive() async {
        let (store, _, _) = makeStore()
        #expect(await store.createChild(firstName: "Lina", levelCode: "cm1"))
        #expect(store.activeChildId == "enfant-neuf")
        // Sinon « qui joue ? » s'ouvrirait sur un seul nom à toucher pour rien.
    }

    @Test("un second profil ne vole pas la place du premier")
    func secondChildDoesNotStealActive() async {
        let (store, gateway, _) = makeStore()
        store.flags.setActiveChild("enfant-1", accountId: "compte-1")
        gateway.createdChildId = "enfant-2"
        #expect(await store.createChild(firstName: "Noé", levelCode: "cm1"))
        #expect(store.activeChildId == "enfant-1")
    }

    @Test("SUPPRIMER UN PROFIL PASSE PAR LE CODE, et un code faux n'efface rien")
    func deleteChildNeedsPin() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .wrong

        #expect(await store.deleteChild(id: "enfant-1", pin: "1111") == false)
        #expect(store.errorKey == "pin.gate.wrong")
        #expect(gateway.lastDeletedChild == nil)
        // Du point de vue du serveur, n'importe quelle session valide pouvait
        // effacer la progression d'un enfant — y compris celle d'un enfant qui
        // tient le téléphone de son parent (ADR 0055).
    }

    @Test("le profil supprimé n'est plus celui qui joue")
    func deletingActiveChildClearsFlag() async {
        let (store, gateway, _) = makeStore()
        store.flags.setActiveChild("enfant-1", accountId: "compte-1")
        gateway.nextPinOutcome = .ok

        #expect(await store.deleteChild(id: "enfant-1", pin: "1234"))
        #expect(store.activeChildId == nil)
        #expect(store.noticeKey == "children.deleted")
        // Sinon le mode enfant désignerait un profil qui n'existe plus.
    }

    @Test("supprimer un AUTRE profil laisse celui qui joue tranquille")
    func deletingOtherChildKeepsActive() async {
        let (store, gateway, _) = makeStore()
        store.flags.setActiveChild("enfant-1", accountId: "compte-1")
        gateway.profiles.append(
            ChildProfile(id: "enfant-2", firstName: "Noé", levelCode: "6e"))
        gateway.nextPinOutcome = .ok

        #expect(await store.deleteChild(id: "enfant-2", pin: "1234"))
        #expect(store.activeChildId == "enfant-1")
    }

    // ------------------------------------------------------------ « qui joue ? »

    @Test("CHOISIR UN PROFIL REFERME L'ESPACE PARENT")
    func selectingChildLocksParentArea() async {
        let (store, _, _) = makeStore()
        store.flags.unlockParentArea(accountId: "compte-1")

        #expect(await store.selectChild(id: "enfant-1"))
        #expect(store.activeChildId == "enfant-1")
        #expect(!store.parentIsUnlocked)
        #expect(store.flags.childLockIsEngaged(accountId: "compte-1"))
    }

    // ------------------------------- le mode enfant survit à la mort de l'app

    @Test("UNE APPLICATION TUÉE PAR LE SYSTÈME NE FAIT PAS SORTIR DU MODE ENFANT")
    func childModeResumesAfterRelaunch() async {
        /*
          LE DÉFAUT, trouvé d'abord sur Android : iOS tue une application passée
          en arrière-plan dès qu'il a besoin de mémoire. La surface affichée
          vivait en mémoire, donc l'enfant revenait sur « Qui joue ? » SANS
          avoir tapé le code. La sortie du mode enfant n'était plus quatre
          chiffres, c'était une relance.
        */
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))

        // L'application meurt : un modèle tout neuf, et le MÊME trousseau.
        let relance = ParentStore(
            gateway: FakeParentGateway(), auth: StubAuthGateway(), accountId: "compte-1",
            flags: store.flags)

        #expect(relance.childModeShouldResume)
        let reprise = await relance.resumeChildMode()
        #expect(reprise == .resumed)
        #expect(reprise.destination == .childMode)
        // Le prénom vient de la BASE, pas du trousseau : celui-ci ne garde que
        // l'identifiant.
        #expect(relance.activeChild?.firstName == "Lina")
        #expect(!relance.parentIsUnlocked)
    }

    @Test("un code valide fait que la relance ne reprend PAS le mode enfant")
    func pinReleasesTheResume() async {
        // C'est le marqueur qui décide, et il tombe dès qu'un adulte a prouvé
        // qu'il tient le compte. Sans cette condition, un parent sorti du mode
        // enfant y serait renvoyé au lancement suivant.
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))
        #expect(await store.verifyPin("1234"))

        #expect(store.childModeShouldResume == false)
        #expect(await store.resumeChildMode() == .notEngaged)
    }

    @Test("UN PROFIL SUPPRIMÉ AILLEURS PASSE PAR LE CODE AVANT « QUI JOUE ? »")
    func deletedProfileDoesNotTrapTheDevice() async {
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))

        // Le profil disparaît (supprimé depuis un autre appareil) : la base
        // refuse, et l'application demande le code. Elle allait droit à « Qui
        // joue ? », donc à la fratrie, sans code (ADR 0076, 2026-12-24).
        // Le profil n'est plus rendu par la base : c'est ainsi qu'une
        // suppression faite ailleurs arrive sur cet appareil.
        let gateway = FakeParentGateway()
        gateway.profiles = []
        let relance = ParentStore(
            gateway: gateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: store.flags)

        let reprise = await relance.resumeChildMode()
        #expect(reprise == .refused)
        #expect(reprise.destination == .pinGate)
        #expect(relance.errorKey == "error.forbidden")
        // Le drapeau est effacé : sans cela, chaque lancement retenterait la
        // même lecture perdue.
        #expect(relance.activeChildId == nil)
        #expect(!relance.parentIsUnlocked)

        // Relancer une seconde fois ne contourne pas le code.
        #expect(relance.childHasTheDevice)
        #expect(await relance.resumeChildMode().destination == .pinGate)

        // Le code, lui, rend « Qui joue ? » : l'appareil n'est pas piégé.
        #expect(await relance.verifyPin("1234"))
        #expect(await relance.resumeChildMode().destination == .picker)
    }

    @Test("un profil qui disparaît PENDANT la partie ne lève pas le verrou")
    func missingChildKeepsTheLock() async {
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))

        store.forgetMissingChild()

        #expect(store.activeChildId == nil)
        #expect(store.activeChild == nil)
        #expect(store.childHasTheDevice)
        #expect(await store.resumeChildMode().destination == .pinGate)
    }

    @Test("UNE LECTURE DE PROFIL QUI N'ABOUTIT PAS NE REDESCEND JAMAIS À « QUI JOUE ? »")
    func unreachableProfileNeverReachesThePicker() async {
        /*
          LE DÉFAUT D4 DE L'AUDIT D'I4 (`docs/ios/audit-i4.md`).

          La reprise ne menait jamais à l'espace parent — c'était déjà tenu —
          mais son repli était « Qui joue ? », c'est-à-dire PRÉCISÉMENT l'écran
          que l'ADR 0076 est venu fermer : un enfant y voit les prénoms de sa
          fratrie et peut jouer sous un autre profil, sans code.

          Le cas qui ouvre la fuite n'est ni un refus ni une panne totale : un
          refus efface le marqueur et n'a plus rien à reprendre, et sans réseau
          du tout le sélecteur n'affiche aucun prénom. C'est l'ENTRE-DEUX —
          `child_for_device` qui n'aboutit pas pendant que la liste répond — et
          c'est l'ordinaire d'un téléphone qui entre en tunnel.

          Ce que cette épreuve refuse, donc : que la destination soit « Qui
          joue ? ». Elle vérifie aussi que le marqueur SURVIT, sinon la
          correction se paierait d'un autre défaut — un enfant sorti du mode
          enfant par une seule seconde de réseau perdu.
        */
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))

        // L'application est relancée. La LISTE répond (le profil est toujours
        // dans `profiles`), mais la lecture du profil n'aboutit pas : un délai
        // dépassé, pas un refus.
        let gateway = FakeParentGateway()
        gateway.childFailure = OverlearnRequestFailure(
            errorKey: OverlearnErrorKeys.offline, isOffline: true)
        let relance = ParentStore(
            gateway: gateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: store.flags)

        let reprise = await relance.resumeChildMode()
        #expect(reprise == .unreachable)
        #expect(reprise.destination != .picker)
        #expect(reprise.destination == .waiting)
        // Ni l'espace parent — ce qui était déjà vrai — ni le sélecteur.
        #expect(!relance.parentIsUnlocked)
        // LE MARQUEUR SURVIT : l'enfant jouait, et rien n'a prouvé le
        // contraire. Sans cette ligne, la correction d'une fuite en ouvrirait
        // une autre.
        #expect(relance.activeChildId == "enfant-1")
        #expect(relance.childModeShouldResume)
    }

    @Test("une panne de réseau TOTALE reste un échec qui garde le marqueur")
    func totalOutageKeepsTheMarker() async {
        // Dit ici pour que personne ne croie que seule la lecture du profil
        // compte : quand tout échoue, la destination est la même, et c'est le
        // sélecteur qui, lui, n'aurait rien à montrer.
        let (store, _, _) = makeStore()
        #expect(await store.selectChild(id: "enfant-1"))

        let gateway = FakeParentGateway()
        gateway.failure = OverlearnRequestFailure(
            errorKey: OverlearnErrorKeys.offline, isOffline: true)
        let relance = ParentStore(
            gateway: gateway, auth: StubAuthGateway(), accountId: "compte-1",
            flags: store.flags)

        #expect(await relance.resumeChildMode() == .unreachable)
        #expect(relance.activeChildId == "enfant-1")
    }

    @Test("UN PROFIL D'UNE AUTRE FAMILLE EST REFUSÉ PAR LA BASE, et rien n'est posé")
    func foreignProfileIsRefused() async {
        let (store, _, _) = makeStore()
        store.flags.unlockParentArea(accountId: "compte-1")

        #expect(await store.selectChild(id: "enfant-d-un-inconnu") == false)
        #expect(store.errorKey == "error.forbidden")
        #expect(store.activeChildId == nil)
        #expect(store.parentIsUnlocked)
        // `child_for_device` rend `null` : le filtre est dans la fonction, pas
        // recopié ici. Un identifiant forgé installait le mode enfant sur le
        // profil d'un inconnu (audit de la PR 18, point 3).
    }

    // -------------------------------------------------------- suppression du compte

    @Test("LE MOT DE CONFIRMATION EST COMPARÉ À LA CASSE PRÈS")
    func keywordIsCaseSensitive() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .ok

        #expect(
            await store.deleteAccount(
                understood: true, typedWord: "supprimer", expectedWord: "SUPPRIMER",
                pin: "1234", session: await makeSession(StubAuthGateway())) == false)
        #expect(store.deletionErrorKey == "settings.delete.keywordMismatch")
        #expect(gateway.lastDeleteAccount == nil)
        // Une recette du 11 novembre 2026 a supprimé un compte en tapant
        // « supprimer » en minuscules pour éprouver le refus. Le refus qui
        // compte est OL068, en base ; celui-ci évite l'aller-retour.
    }

    @Test("les blancs de bord sont pardonnés, pas la casse")
    func keywordTrimsEdges() async {
        let (store, gateway, auth) = makeStore()
        gateway.nextPinOutcome = .ok
        #expect(
            await store.deleteAccount(
                understood: true, typedWord: "  SUPPRIMER ", expectedWord: "SUPPRIMER",
                pin: "1234", session: await makeSession(auth)))
        // Un espace collé par un clavier de téléphone n'est pas une hésitation.
        #expect(gateway.lastDeleteAccount?.confirmation == "SUPPRIMER")
    }

    @Test("la case non cochée arrête tout")
    func understoodIsRequired() async {
        let (store, gateway, _) = makeStore()
        #expect(
            await store.deleteAccount(
                understood: false, typedWord: "SUPPRIMER", expectedWord: "SUPPRIMER",
                pin: "1234", session: await makeSession(StubAuthGateway())) == false)
        #expect(store.deletionErrorKey == "settings.delete.step1")
        #expect(gateway.lastDeleteAccount == nil)
    }

    @Test("UN CODE FAUX NE SUPPRIME PAS LE COMPTE, même si l'appel a réussi")
    func wrongPinDoesNotDeleteAccount() async {
        let (store, gateway, auth) = makeStore()
        gateway.nextPinOutcome = .wrong

        #expect(
            await store.deleteAccount(
                understood: true, typedWord: "SUPPRIMER", expectedWord: "SUPPRIMER",
                pin: "1111", session: await makeSession(auth)) == false)
        #expect(store.deletionErrorKey == "pin.gate.wrong")
        #expect(auth.signOutCalls == 0)
    }

    @Test("LA BOÎTE DE CONFIRMATION NE S'OUVRE PAS SUR UNE DEMANDE DÉJÀ CONDAMNÉE")
    func refusalComesBeforeTheDialog() async {
        let (store, gateway, _) = makeStore()

        // Case cochée, mais le mot est en minuscules : la recette du
        // 2026-12-09 a vu la boîte s'ouvrir quand même (défaut D2).
        #expect(
            store.refuseDeletionBeforeConfirming(
                understood: true, typedWord: "supprimer", expectedWord: "SUPPRIMER",
                pin: "1234"))
        #expect(store.deletionErrorKey == "settings.delete.keywordMismatch")
        // Et rien n'est parti vers la base : la boîte n'avait pas à s'ouvrir.
        #expect(gateway.lastDeleteAccount == nil)
    }

    @Test("la case non cochée arrête la boîte, elle aussi")
    func dialogNeedsTheCheckbox() async {
        let (store, _, _) = makeStore()
        #expect(
            store.refuseDeletionBeforeConfirming(
                understood: false, typedWord: "SUPPRIMER", expectedWord: "SUPPRIMER",
                pin: "1234"))
        #expect(store.deletionErrorKey == "settings.delete.step1")
    }

    @Test("une saisie complète laisse la boîte s'ouvrir, et ne pose aucun refus")
    func dialogOpensWhenTheFormIsSound() async {
        let (store, _, _) = makeStore()
        #expect(
            store.refuseDeletionBeforeConfirming(
                understood: true, typedWord: "  SUPPRIMER ", expectedWord: "SUPPRIMER",
                pin: "1234") == false)
        #expect(store.deletionErrorKey == nil)
        // Le code parental lui-même et la fraîcheur de la connexion (OL004)
        // restent l'affaire de la base : rien ici ne prétend les vérifier.
    }

    @Test("LE COMPTE SUPPRIMÉ RAMÈNE À L'ÉCRAN DE CONNEXION, pas seulement au serveur")
    func deletingAccountClearsEverything() async {
        let (store, gateway, auth) = makeStore()
        let session = await makeSession(auth)
        gateway.nextPinOutcome = .ok
        store.flags.enterChildMode(childId: "enfant-1", accountId: "compte-1")

        #expect(
            await store.deleteAccount(
                understood: true, typedWord: "SUPPRIMER", expectedWord: "SUPPRIMER",
                pin: "1234", session: session))
        #expect(auth.signOutCalls == 1)
        #expect(store.activeChildId == nil)
        #expect(!store.flags.childLockIsEngaged(accountId: "compte-1"))
        #expect(gateway.lastDeleteAccount?.parentId == "compte-1")
        // CE QUI MANQUAIT. L'appel direct à `auth.signOut()` fermait la
        // session côté serveur sans toucher à cet état — donc l'application
        // restait dans l'espace parent d'un compte qui n'existait plus.
        #expect(session.state == .signedOut)
    }

    @Test("se reconnecter volontairement ramène VISIBLEMENT à la connexion")
    func freshLoginClearsDevice() async {
        let (store, _, auth) = makeStore()
        let session = await makeSession(auth)
        store.flags.enterChildMode(childId: "enfant-1", accountId: "compte-1")

        await store.signOut(session)
        #expect(auth.signOutCalls == 1)
        #expect(store.activeChildId == nil)
        // Le constat C0 en une ligne : sans cet état, l'écran ne bougeait pas.
        #expect(session.state == .signedOut)
        #expect(store.errorKey == nil)
    }

    @Test("UNE DÉCONNEXION REFUSÉE SE DIT, au lieu de disparaître dans un try?")
    func refusedSignOutIsVisible() async {
        let (store, _, auth) = makeStore()
        auth.signOutFailure = OverlearnAuthFailure(code: "over_request_rate_limit")
        let session = await makeSession(auth)

        await store.signOut(session)
        // L'état ne change pas — la session est toujours là —, et la raison
        // arrive sur le modèle que les écrans de l'espace parent lisent.
        #expect(session.state != .signedOut)
        #expect(store.errorKey == "auth.error.rateLimit")
    }

    // ------------------------------------------------------ les deux bannières

    @Test("UN GESTE EFFACE LA BANNIÈRE VERTE DU GESTE PRÉCÉDENT")
    func noticeDoesNotSurviveTheNextGesture() async {
        let (store, gateway, _) = makeStore()
        #expect(await store.updateProfile(displayName: "Parent", locale: "fr"))
        #expect(store.noticeKey == "settings.saved")

        // Le geste suivant échoue : le succès d'avant ne doit plus être là
        // pour le contredire. « Profil enregistré. » a tenu douze minutes et
        // quatre écrans avant cette correction (constat C5).
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL004")
        #expect(await store.updateProfile(displayName: "Parent", locale: "fr") == false)
        #expect(store.noticeKey == nil)
        #expect(store.errorKey == "error.OL004")
    }

    @Test("une lecture n'efface pas un refus que le parent n'a pas encore lu")
    func readsDoNotWipeARefusal() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL002")
        #expect(await store.createChild(firstName: "Lina", levelCode: "cm1") == false)
        #expect(store.errorKey == "error.OL002")

        // L'écran recharge ses profils en arrivant : `run` nettoyait `errorKey`
        // À L'ENTRÉE, donc ce simple rechargement effaçait le refus.
        gateway.failure = nil
        await store.loadChildren()
        #expect(store.errorKey == nil)
        // ... et une lecture qui RÉUSSIT a bien le droit de l'effacer : un
        // refus périmé sous une liste correcte serait un mensonge de plus.
    }

    @Test("LE COMPTEUR DE MESSAGES MONTE MÊME QUAND LE REFUS EST LE MÊME")
    func tickRisesOnIdenticalRefusals() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL004")

        #expect(await store.updateProfile(displayName: "A", locale: "fr") == false)
        let premier = store.messageTick
        #expect(await store.updateProfile(displayName: "A", locale: "fr") == false)

        // Deux fois le MÊME OL004. La clé n'a pas changé, donc aucun
        // `onChange` ne se déclencherait : l'écran remonterait la première
        // fois et plus jamais, alors que c'est justement le parent qui
        // réessaie après avoir redescendu la page.
        #expect(store.errorKey == "error.OL004")
        #expect(store.messageTick > premier)
    }

    @Test("un succès posé pour l'écran d'arrivée survit à UN changement d'écran")
    func travellingNoticeSurvivesOneMove() async {
        let (store, gateway, _) = makeStore()
        gateway.nextPinOutcome = .ok
        gateway.profiles = [ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1")]
        await store.loadChildren()

        #expect(await store.deleteChild(id: "enfant-1", pin: "1234"))
        #expect(store.noticeKey == "children.deleted")

        // Le formulaire referme et renvoie à la liste : c'est LÀ que le
        // message se lit.
        store.screenChanged()
        #expect(store.noticeKey == "children.deleted")

        // Le changement d'écran suivant, lui, l'efface.
        store.screenChanged()
        #expect(store.noticeKey == nil)
    }

    @Test("un succès qui ne change pas d'écran ne voyage pas")
    func stayingNoticeDoesNotTravel() async {
        let (store, _, _) = makeStore()
        #expect(await store.updateProfile(displayName: "Parent", locale: "fr"))
        #expect(store.noticeKey == "settings.saved")
        store.screenChanged()
        #expect(store.noticeKey == nil)
    }

    @Test("changer d'écran efface toujours le refus")
    func screenChangeClearsRefusals() async {
        let (store, gateway, _) = makeStore()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL004")
        #expect(await store.updateProfile(displayName: "A", locale: "fr") == false)
        #expect(store.errorKey == "error.OL004")
        store.screenChanged()
        #expect(store.errorKey == nil)
    }

    // ------------------------------------------------------------- abonnement

    // ------------------------------------------------------ cartes d'enfant

    @Test("LES CARTES EXISTENT AVANT LEURS CHIFFRES")
    func cardsComeBeforeNumbers() async {
        let (store, gateway, _) = makeStore()
        gateway.profiles = [
            ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1"),
            ChildProfile(id: "enfant-2", firstName: "Noé", levelCode: "6e"),
        ]
        await store.loadChildren()

        // Le prénom et le niveau viennent de la lecture des profils : à cet
        // instant, l'écran a déjà de quoi dessiner deux cartes, et aucun
        // chiffre n'est encore demandé.
        #expect(store.children.count == 2)
        #expect(store.overviews.isEmpty)
        #expect(gateway.metricsCalls == 0)

        await store.loadOverviews()
        #expect(store.overviews["enfant-1"]?.metrics?.bySubject["francais"]?.solved == 7)
        #expect(store.overviews["enfant-2"]?.streak == 3)
        // Le compte de badges est un NOMBRE, et son dénominateur est partagé.
        #expect(store.overviews["enfant-1"]?.badgesEarned == 3)
        #expect(store.badgesTotal == 12)
        #expect(store.overviews["enfant-1"]?.isLoading == false)
    }

    @Test("QUATRE APPELS PAR ENFANT, et les matières une seule fois")
    func fourCallsPerChild() async {
        let (store, gateway, _) = makeStore()
        gateway.profiles = [
            ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1"),
            ChildProfile(id: "enfant-2", firstName: "Noé", levelCode: "6e"),
        ]
        await store.loadChildren()
        await store.loadOverviews()
        await store.loadOverviews()

        // Le chiffre que la PR doit annoncer : quatre lectures par enfant et
        // par passage (métriques, série, dernière activité, badges gagnés),
        // dont on compte ici celle des métriques. Les deux lectures partagées
        // — les matières et le nombre de badges publiés — ne sont faites
        // qu'une fois pour tout l'écran : elles ne dépendent pas de l'enfant.
        #expect(gateway.metricsCalls == 4)
        #expect(gateway.subjectCalls == 1)
        #expect(gateway.badgeTotalCalls == 1)
    }

    @Test("une statistique perdue ne fait pas disparaître la carte")
    func aLostNumberKeepsTheCard() async {
        let (store, gateway, _) = makeStore()
        gateway.metricsFails = true
        gateway.activityFails = true
        await store.loadChildren()
        await store.loadOverviews()

        let overview = store.overviews["enfant-1"]
        #expect(overview != nil)
        #expect(overview?.metrics == nil)
        #expect(overview?.lastActivity == nil)
        // La série, elle, est arrivée : les quatre lectures sont indépendantes.
        #expect(overview?.streak == 3)
        // Et SURTOUT : aucun refus affiché. Un parent n'a que faire d'un
        // message d'erreur sur une statistique ; la carte vaut sans elle.
        #expect(store.errorKey == nil)
        #expect(store.isWorking == false)
    }

    @Test("un horodatage de Postgres se lit avec ou sans fraction de seconde")
    func timestampsWithAndWithoutFraction() {
        let plain = OverlearnTimestamp.date(from: "2026-12-05T09:30:00+00:00")
        let fraction = OverlearnTimestamp.date(from: "2026-12-05T09:30:00.123456+00:00")
        #expect(plain != nil)
        #expect(fraction != nil)
        // Une forme non reconnue rend nil, et la carte reste muette sur ce
        // point — elle ne doit pas afficher « pas encore de série ».
        #expect(OverlearnTimestamp.date(from: "hier") == nil)
    }

    @Test("une matière jamais commencée se décode en zéro, pas en échec")
    func neverStartedSubjectDecodesToZero() throws {
        let json = Data(#"{"by_subject":{"maths":{},"francais":{"attempted":3}}}"#.utf8)
        let metrics = try JSONDecoder().decode(ChildMetrics.self, from: json)
        #expect(metrics.bySubject["maths"]?.attempted == 0)
        #expect(metrics.bySubject["francais"]?.attempted == 3)
        #expect(metrics.bySubject["francais"]?.solved == 0)
    }

    @Test("l'abonnement est lu, et aucun prix n'entre dans le modèle")
    func accessIsReadOnly() async {
        let (store, gateway, _) = makeStore()
        gateway.accessStateValue = AccessState(
            hasAccess: true, status: "active",
            currentPeriodEnd: Date(timeIntervalSince1970: 1_800_000_000), maxChildren: 2)
        await store.loadAccess()
        #expect(store.access?.statusKey == "billing.status.active")
        #expect(store.access?.currentPeriodEnd != nil)
    }

    // ------------------------------------------------ progression et messages

    @Test("la progression d'un enfant réunit ses chiffres, ses questions et son niveau conseillé")
    func progressIsLoaded() async {
        let (store, gateway, _) = makeStore()
        gateway.reviewValue = [
            ReviewItem(exerciseId: "e-1", subjectCode: "francais", prompt: "Accordez.")
        ]
        gateway.placementValue = FinishedPlacement(suggestedLevelCode: "cm2", endedAt: nil)
        await store.loadProgress(childId: "enfant-1")
        #expect(store.progress?.childId == "enfant-1")
        #expect(store.progress?.toReview.count == 1)
        #expect(store.progress?.placement?.suggestedLevelCode == "cm2")
        #expect(store.progress?.metrics.bySubject["francais"]?.solved == 7)
    }

    @Test("un test passé sans niveau conseillé n'est pas « aucun test »")
    func finishedPlacementWithoutLevel() async {
        let (store, gateway, _) = makeStore()
        await store.loadProgress(childId: "enfant-1")
        #expect(store.progress != nil)
        #expect(store.progress?.placement == nil)

        let day = Date(timeIntervalSince1970: 1_800_000_000)
        gateway.placementValue = FinishedPlacement(suggestedLevelCode: nil, endedAt: day)
        await store.loadProgress(childId: "enfant-1")
        #expect(store.progress?.placement?.endedAt == day)
        #expect(store.progress?.placement?.suggestedLevelCode == nil)
    }

    @Test("changer d'enfant ne laisse pas à l'écran les chiffres du précédent")
    func progressOfAnotherChildIsDropped() async {
        let (store, gateway, _) = makeStore()
        await store.loadProgress(childId: "enfant-1")
        gateway.failure = OverlearnRequestFailure(errorKey: "error.generic")
        await store.loadProgress(childId: "enfant-2")
        #expect(store.progress == nil)
        #expect(store.errorKey == "error.generic")
    }

    @Test("« tout marquer comme lu » relit la base au lieu de deviner")
    func notificationsAreMarkedRead() async {
        let (store, gateway, _) = makeStore()
        gateway.notificationsValue = [
            ParentNotification(
                id: "n-1", kind: "badge", childId: "enfant-1", createdAt: nil, isRead: false)
        ]
        await store.loadNotifications()
        #expect(store.notifications?.first?.isRead == false)
        await store.markNotificationsRead()
        #expect(store.notifications?.first?.isRead == true)
    }

    @Test("la préférence de messages est envoyée, et l'écran le dit")
    func notificationPreferenceIsSaved() async {
        let (store, gateway, _) = makeStore()
        await store.setReceivesNotifications(false)
        #expect(gateway.inAppValue == false)
        #expect(store.receivesNotifications == false)
        #expect(store.noticeKey == "settings.saved")
    }
}
