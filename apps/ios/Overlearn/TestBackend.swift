#if DEBUG
    import Foundation
    import OverlearnKit

    /**
     LE MONTAGE DE LA SUITE DE PARCOURS — DEBUG SEULEMENT (ADR 0061).

     POURQUOI IL EXISTE. XCUITest lance l'application pour de vrai, et
     l'application parle à Supabase. Or aucune suite ne peut dépendre d'un projet
     Supabase joignable : un test qui échoue parce qu'un réseau est coupé apprend
     à ignorer les échecs, et I1 l'a déjà écrit noir sur blanc. Conséquence, en
     I1 : les parcours s'arrêtaient à l'écran de connexion.

     Ce qui n'allait plus en I2, parce que les deux écrans les plus coûteux à
     rater sont précisément derrière la connexion : la PORTE DU CODE PARENTAL et
     la CONFIRMATION DE SUPPRESSION. Les laisser sans parcours aurait voulu dire
     les vérifier à la main, à chaque PR, pour toujours.

     CE QU'IL N'EST PAS. Ce n'est pas une base de remplacement, et il ne décide
     d'aucune règle : il REJOUE les réponses que la base donnerait, y compris ses
     statuts (`ok`, `wrong`, `locked`). Le code « juste » est une constante de ce
     fichier, pas une règle du produit — et il n'existe que dans une compilation
     DEBUG.

     POURQUOI LA PORTE RESTE FERMÉE EN RELEASE. `#if DEBUG` enveloppe le fichier
     entier, et `SWIFT_ACTIVE_COMPILATION_CONDITIONS` est vide en Release
     (`project.yml` le pose explicitement, pour ne pas dépendre d'un défaut de
     XcodeGen). Il n'y a donc, dans le binaire signé, ni ce code, ni le drapeau
     qui l'allume. C'est le même raisonnement, et la même garantie, que le
     remplacement d'environnement de `OverlearnConfig`.

     CE QUI VÉRIFIE QUE LE DRAPEAU N'EST PAS ÉCOUTÉ TOUT SEUL : les quatre
     XCUITests de I1 et `testSansLeDrapeauAucuneFausseBaseNeMonte` lancent
     l'application SANS l'argument, et trouvent l'écran de connexion — donc le
     vrai câblage. Un montage qui s'allumerait de lui-même les ferait échouer.
     */
    enum TestBackend {
        /// Le drapeau, posé par un argument de lancement (`-OLFakeBackend 1`).
        static var isRequested: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeBackend")
        }

        /// Le code que la fausse base accepte. Quatre chiffres, comme la vraie.
        static let correctPin = "1234"

        /// Un compte qui n'a RIEN fait : ni consentement, ni code, ni profil.
        ///
        /// Posé par `-OLFakeOnboarding 1`, il sert aux captures d'écran de la
        /// mise en route, qu'aucun autre chemin n'atteint : une fois le
        /// consentement donné, `account_state()` ne renvoie plus jamais le
        /// parent sur cet écran, et c'est le comportement voulu.
        static var startsEmpty: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeOnboarding")
        }

        /**
         UNE HORLOGE ACCÉLÉRÉE, pour que la suite puisse VOIR la fenêtre de
         trente minutes se refermer.

         Posée par `-OLClockFactor 120` : le temps virtuel avance cent vingt
         fois plus vite, donc les trente minutes passent en quinze secondes de
         montre. Sans elle, le seul test possible du retour au premier plan
         serait un test qui ne peut pas échouer.

         CE QU'ELLE NE FAIT PAS, et c'est le point : elle ne raccourcit AUCUNE
         durée et ne touche à aucun garde. `DeviceFlagKind.lifetime` vaut
         toujours trente minutes, et les quatre contrôles de `DeviceFlags`
         s'exécutent tels quels — on accélère la montre, on ne desserre pas le
         verrou. Un interrupteur qui raccourcirait la fenêtre serait une porte
         dérobée dans le type qui garde la porte.

         Les trois repères restent COHÉRENTS entre eux, comme sur un vrai
         appareil : l'heure murale et le compteur avancent du même pas, donc
         `heure − compteur` ne bouge pas, donc l'instant de démarrage est
         constant et aucun faux redémarrage n'est détecté.

         Sans l'argument, l'horloge réelle — donc la suite ordinaire ne change
         pas de comportement.
         */
        static var clock: DeviceClock {
            let factor = UserDefaults.standard.double(forKey: "OLClockFactor")
            guard factor > 1 else { return DeviceClock() }

            let departMural = Date()
            let departCompteur = systemContinuousSeconds()
            let demarrage = departMural.addingTimeInterval(-departCompteur)
            let ecoule: @Sendable () -> TimeInterval = {
                Date().timeIntervalSince(departMural) * factor
            }
            return DeviceClock(
                now: { departMural.addingTimeInterval(ecoule()) },
                continuous: { departCompteur + ecoule() },
                bootInstant: { demarrage }
            )
        }

        static let auth = FakeAuthGateway()
        static let parent = FakeParentGateway()
        /// Les textes : aucun réseau, donc le repli embarqué prend la main —
        /// exactement ce qui se passe au premier lancement d'un parent.
        static let strings = EmptyUIStringsGateway()
    }

    /// Une porte d'authentification déjà ouverte : la suite n'a pas à taper un
    /// mot de passe que personne ne vérifierait.
    final class FakeAuthGateway: AuthGateway, @unchecked Sendable {
        private let lock = NSLock()
        private var user: OverlearnUser? = OverlearnUser(
            id: "00000000-0000-0000-0000-000000000001", email: "parent@exemple.test")

        // `withLock` et non `lock()` / `unlock()` : les deux sont interdits
        // dans un contexte asynchrone depuis Swift 6, et pour une bonne raison
        // — une tâche suspendue en tenant un verrou le tient sur un fil qu'elle
        // ne possède plus.
        func restore() async -> OverlearnUser? {
            lock.withLock { user }
        }

        func signIn(email: String, password: String) async throws -> OverlearnUser {
            let signedIn = OverlearnUser(id: "00000000-0000-0000-0000-000000000001", email: email)
            lock.withLock { user = signedIn }
            return signedIn
        }

        func signOut() async throws {
            lock.withLock { user = nil }
        }

        func accessToken() async -> String? { "jeton-de-test" }

        func currentUserId() async -> String? { await restore()?.id }

        func changePassword(_ newPassword: String) async throws {}
    }

    /// Les textes, sans réseau : l'application retombe sur `fallback.fr.json`.
    final class EmptyUIStringsGateway: UIStringsGateway {
        func fetch(locale: OverlearnLocale) async throws -> UIStrings {
            throw OverlearnRequestFailure(errorKey: "error.generic")
        }
    }

    /**
     Les réponses que la base donnerait, et SES STATUTS.

     Le comptage des essais est rejoué parce que c'est lui que la porte du code
     doit afficher : cinq erreurs, puis `locked`. Ce n'est pas une règle écrite
     ici — c'est une imitation, et la vraie vit dans `verify_parent_pin`.
     */
    final class FakeParentGateway: ParentGateway, @unchecked Sendable {
        private let lock = NSLock()
        private var failedAttempts = 0
        private var consentRecorded = false
        private var pinChanged = false
        private var profiles: [ChildProfile] =
            TestBackend.startsEmpty
            ? []
            : [
                ChildProfile(
                    id: "11111111-1111-1111-1111-111111111111", firstName: "Lina",
                    levelCode: "cm1", levelLabel: ["fr": "CM1", "en": "Year 5"]),
                ChildProfile(
                    id: "22222222-2222-2222-2222-222222222222", firstName: "Noé",
                    levelCode: "6e", levelLabel: ["fr": "Sixième", "en": "Year 7"]),
            ]

        func accountState() async throws -> AccountState {
            let count = lock.withLock { profiles.count }
            // L'ORDRE D'AIGUILLAGE EST CELUI DE LA BASE, et le montage le
            // rejoue : consentement, puis code, puis premier profil. Les trois
            // drapeaux retombent dès que le geste est fait, comme
            // `account_state()` le ferait.
            let empty = TestBackend.startsEmpty
            let consented = lock.withLock { consentRecorded }
            let pinSet = lock.withLock { pinChanged }
            return AccountState(
                displayName: "Parent d'essai", locale: "fr",
                needsConsent: empty && !consented,
                termsVersion: "cgu-2026-01", privacyVersion: "confidentialite-2026-01",
                needsPin: empty && !pinSet, childrenCount: count, maxChildren: 2,
                canAddChild: count < 2)
        }

        func children() async throws -> [ChildProfile] {
            lock.withLock { profiles }
        }

        func child(id: String) async throws -> ChildProfile? {
            lock.withLock { profiles.first { $0.id == id } }
        }

        /**
         LES CHIFFRES DES CARTES, EN FICTION ASSUMÉE.

         Ils servent à deux choses, et à rien d'autre : montrer la mise en page
         sur une capture, et donner à la suite XCUITest de quoi vérifier qu'une
         carte paraît AVANT ses nombres. Les valeurs sont donc stables et
         inventées, comme le reste de ce montage, et le premier enfant a des
         matières commencées quand le second n'en a aucune — les deux états de
         l'anneau se voient alors sur la même capture.
         */
        func subjects() async throws -> [Subject] {
            [
                Subject(
                    code: "francais", label: ["fr": "Français", "en": "French"],
                    shortLabel: ["fr": "Français", "en": "French"]),
                Subject(
                    code: "maths", label: ["fr": "Mathématiques", "en": "Maths"],
                    shortLabel: ["fr": "Maths", "en": "Maths"]),
                Subject(
                    code: "anglais", label: ["fr": "Anglais", "en": "English"],
                    shortLabel: ["fr": "Anglais", "en": "English"]),
            ]
        }

        func childMetrics(id: String) async throws -> ChildMetrics {
            guard id.hasPrefix("1") else { return ChildMetrics(bySubject: [:]) }
            return ChildMetrics(bySubject: [
                "francais": SubjectProgress(attempted: 12, solved: 9),
                "maths": SubjectProgress(attempted: 5, solved: 3),
            ])
        }

        func childStreak(id: String) async throws -> Int {
            id.hasPrefix("1") ? 4 : 0
        }

        func lastActivity(childId: String) async throws -> Date? {
            guard childId.hasPrefix("1") else { return nil }
            // Une date FIXE, et c'est important : une date relative à
            // maintenant ferait changer la capture à chaque passage, donc un
            // diff de capture à chaque exécution de la suite.
            return OverlearnTimestamp.date(from: "2026-12-05T09:30:00+00:00")
        }

        func publishedBadgeCount() async throws -> Int { 12 }

        func earnedBadgeCount(childId: String) async throws -> Int {
            childId.hasPrefix("1") ? 3 : 0
        }

        func schoolLevels() async throws -> [SchoolLevel] {
            [
                SchoolLevel(code: "cm1", label: ["fr": "CM1"]),
                SchoolLevel(code: "cm2", label: ["fr": "CM2"]),
                SchoolLevel(code: "6e", label: ["fr": "Sixième"]),
            ]
        }

        func languages() async throws -> [AppLanguage] {
            [
                AppLanguage(code: "fr", label: ["fr": "Français"]),
                AppLanguage(code: "en", label: ["fr": "Anglais"]),
            ]
        }

        func legalDocuments(versions: [String]) async throws -> [LegalDocument] {
            [
                LegalDocument(
                    docType: "terms", version: "cgu-2026-01",
                    title: ["fr": "Conditions générales d'utilisation"]),
                LegalDocument(
                    docType: "privacy", version: "confidentialite-2026-01",
                    title: ["fr": "Politique de confidentialité"]),
            ]
        }

        func pinState() async throws -> PinState {
            lock.withLock {
                PinState(hasPin: true, failedCount: failedAttempts, loginAgeSeconds: 30)
            }
        }

        func accessState() async throws -> AccessState {
            AccessState(
                hasAccess: true, status: "trialing",
                trialEndsAt: Date(timeIntervalSince1970: 1_800_000_000), maxChildren: 2)
        }

        func recordConsent(termsVersion: String, privacyVersion: String) async throws {
            lock.withLock { consentRecorded = true }
        }

        /// Le même comptage que la base, pour que l'écran puisse l'afficher.
        private func judge(_ pin: String) -> PinOutcome {
            lock.withLock {
                if failedAttempts >= 5 { return .locked }
                if pin == TestBackend.correctPin {
                    failedAttempts = 0
                    return .ok
                }
                failedAttempts += 1
                return failedAttempts >= 5 ? .locked : .wrong
            }
        }

        func setPin(newPin: String, currentPin: String?) async throws -> PinOutcome {
            guard let currentPin else {
                lock.withLock { pinChanged = true }
                return .ok
            }
            return judge(currentPin)
        }

        func verifyPin(_ pin: String) async throws -> PinOutcome { judge(pin) }

        func resetPin(newPin: String) async throws {}

        func createChild(firstName: String, levelCode: String) async throws -> String {
            let id = UUID().uuidString
            lock.withLock {
                profiles.append(
                    ChildProfile(
                        id: id, firstName: firstName, levelCode: levelCode,
                        levelLabel: ["fr": levelCode.uppercased()]))
            }
            return id
        }

        func updateChild(id: String, firstName: String, levelCode: String) async throws {
            lock.withLock {
                if let index = profiles.firstIndex(where: { $0.id == id }) {
                    profiles[index] = ChildProfile(
                        id: id, firstName: firstName, levelCode: levelCode,
                        levelLabel: profiles[index].levelLabel)
                }
            }
        }

        func deleteChild(id: String, pin: String) async throws -> PinOutcome {
            let outcome = judge(pin)
            guard outcome == .ok else { return outcome }
            lock.withLock { profiles.removeAll { $0.id == id } }
            return .ok
        }

        func updateProfile(displayName: String?, locale: String) async throws {}

        func deleteAccount(parentId: String, confirmation: String, pin: String) async throws
            -> PinOutcome
        {
            judge(pin)
        }
    }
#endif
