import Foundation
import Observation

/**
 L'ESPACE PARENT, OBSERVABLE — le troisième objet de longue vie (ADR 0049).

 Il tient ce que les écrans affichent, et rien de plus : l'état du compte, les
 profils, les référentiels, l'état du code, l'abonnement. Aucune de ces valeurs
 n'est CALCULÉE ici, et aucune n'est mise en cache sur le disque : la règle de
 l'ADR 0049 est qu'aucune donnée métier ne se garde entre deux lancements, parce
 qu'un parent qui supprime un profil doit le voir disparaître, pas le retrouver.
 C'est aussi la règle `force-dynamic` de toutes les pages famille du web, portée
 telle quelle.

 CE QU'IL NE FAIT PAS, et c'est l'essentiel du fichier :
   - il ne compte pas les enfants (`can_add_child` vient de la base, OL002) ;
   - il ne compte pas les essais de code (`verify_parent_pin` le fait) ;
   - il ne compare pas le mot de confirmation (`delete_account` le fait, OL068) ;
   - il ne décide d'aucun droit d'accès ni d'aucun prix (phase I8) ;
   - il n'appelle jamais `Date()` pour décider : la seule horloge locale du
     portage est celle des trente minutes du verrou, et elle vit dans
     `DeviceFlags`, pour la raison écrite dans l'ADR 0050.

 LES REFUS SONT DES CLÉS. `errorKey` et `noticeKey` portent des clés
 `ui_strings` ; aucun message n'est construit ici.
 */
@Observable
@MainActor
public final class ParentStore {
    // ------------------------------------------------------------------ état
    public private(set) var route: ParentRoute = .loading
    public private(set) var account: AccountState?
    public private(set) var children: [ChildProfile] = []
    /// La liste a été lue au moins une fois : « aucun enfant » affiché avant la
    /// réponse serait faux.
    public private(set) var childrenAreLoaded = false
    public private(set) var levels: [SchoolLevel] = []
    public private(set) var languages: [AppLanguage] = []
    public private(set) var legalDocuments: [LegalDocument] = []
    public private(set) var pin: PinState?
    public private(set) var access: AccessState?
    /// Les matières publiées, dans l'ordre d'Aïda : c'est cet ordre qui donne
    /// sa teinte à chaque anneau, et il n'y a pas de table « matière ->
    /// couleur » (même raison que sur le web, `lib/subject-tone.ts`).
    public private(set) var subjects: [Subject] = []
    /// Combien de badges le produit publie : le dénominateur de « 3 badges
    /// gagnés sur 12 », partagé par toutes les cartes.
    public private(set) var badgesTotal: Int?
    /// Les chiffres d'une carte, par identifiant d'enfant. Absent = pas encore
    /// demandé ; présent avec des champs à `nil` = réponses en vol.
    public private(set) var overviews: [String: ChildOverview] = [:]

    /// La progression détaillée de l'enfant ouvert, et de lui seul. `nil` tant
    /// que la lecture n'a pas abouti.
    public private(set) var progress: ChildProgressDetail?

    /// Les messages, ou `nil` tant qu'on ne sait pas : « aucun message »
    /// affiché pendant la lecture serait faux.
    public private(set) var notifications: [ParentNotification]?
    public private(set) var receivesNotifications = true
    public private(set) var notificationRules: NotificationRules?

    /// La clé du dernier refus, jamais son message.
    public var errorKey: String? {
        get { storedErrorKey }
        set {
            storedErrorKey = newValue
            if newValue != nil { messageTick += 1 }
        }
    }

    /**
     LE DERNIER ÉCHEC ÉTAIT UNE PANNE DE RÉSEAU (I9).

     Côté parent, il porte le message — `error.offline` au lieu d'un générique
     qui invite à refaire — et rien de plus : les écrans parents n'offrent pas
     encore de bouton « Réessayer ». C'est une décision de périmètre, pas un
     oubli : I9 s'adresse à l'enfant, et un geste parent (enregistrer un profil,
     changer un code) ne se rejoue pas d'un bouton sans savoir ce qui était
     saisi.
     */
    public private(set) var isOffline = false

    /// La clé du dernier succès (« Profil enregistré. »).
    public var noticeKey: String? {
        get { storedNoticeKey }
        set {
            storedNoticeKey = newValue
            if newValue != nil { messageTick += 1 }
        }
    }

    /**
     LA CLÉ DU DERNIER REFUS DE LA SUPPRESSION DE COMPTE, à part des autres.

     Elle existe pour une raison d'écran et non d'architecture. Le refus
     général (`errorKey`) fait monter `messageTick`, et les écrans s'en
     servent pour REMONTER jusqu'à la bannière, en haut de la page. Pour la
     zone sensible, qui est tout en bas de Réglages après plusieurs écrans de
     défilement, remonter est exactement le mauvais geste : la recette du
     2026-12-09 l'a relevé (défaut D5), le parent se retrouvait en haut de
     l'écran, loin du formulaire, sans comprendre ce qui venait d'être refusé.

     Celle-ci ne touche donc pas à `messageTick` : la carte l'affiche sur
     place, au-dessus du bouton qui vient de refuser.
     */
    public var deletionErrorKey: String?

    private var storedErrorKey: String?
    private var storedNoticeKey: String?

    /**
     COMBIEN DE MESSAGES ONT ÉTÉ POSÉS, refus et succès confondus.

     Les écrans s'en servent pour REMONTER jusqu'au message. Le besoin vient
     des constats C6 et C7 de la recette du 2026-12-08 : la bannière est en
     haut de la page, les boutons qui la provoquent sont tout en bas, et la
     base avait bel et bien refusé avec OL004 — le message existait, il était
     deux écrans plus haut. Le parent ne voyait rien et concluait que son geste
     n'avait rien fait.

     POURQUOI UN COMPTEUR ET NON LA CLÉ. Deux refus IDENTIQUES à la suite — le
     même OL004 sur deux essais — ne changent pas la clé, donc ne
     déclencheraient aucun `onChange` : l'écran remonterait la première fois et
     plus jamais. Or c'est exactement la situation d'un parent qui réessaie
     après avoir redescendu la page.

     Il ne redescend jamais : un entier qui ne fait que croître n'a pas de
     valeur « rien à signaler » à confondre avec un message effacé.
     */
    public private(set) var messageTick = 0

    /**
     Vrai quand le message de succès courant s'adresse à l'écran d'ARRIVÉE.

     Les deux cas existent et ne se devinent pas : « Profil supprimé. » se lit
     sur la liste où le formulaire renvoie, « Réglages enregistrés. » se lit
     sur l'écran qui ne bouge pas. Sans cette distinction, l'un des deux est
     toujours faux — soit la bannière meurt avant d'être lue, soit elle
     traverse quatre écrans et douze minutes, ce qui est le constat C5.

     Un seul changement d'écran est pardonné, celui que le geste provoque
     lui-même ; le suivant efface.
     */
    private var noticeCrossesOneMove = false

    public private(set) var isWorking = false

    private let gateway: any ParentGateway
    private let auth: any AuthGateway
    public let flags: DeviceFlags
    /// L'identifiant du compte, pour la charge des drapeaux d'appareil.
    public private(set) var accountId: String
    private let deviceTimezone: @Sendable () -> String
    /// L'appel en cours, pour que les tests sachent quand il est fini.
    private(set) var timezoneUpdate: Task<Void, Never>?

    public init(
        gateway: any ParentGateway,
        auth: any AuthGateway,
        accountId: String,
        flags: DeviceFlags = DeviceFlags(),
        deviceTimezone: @escaping @Sendable () -> String = {
            TimeZone.autoupdatingCurrent.identifier
        }
    ) {
        self.deviceTimezone = deviceTimezone
        self.gateway = gateway
        self.auth = auth
        self.accountId = accountId
        self.flags = flags
    }

    // ------------------------------------------------------- verrou parental

    /// L'espace parent est-il ouvert sur CET appareil ? Un `false` veut dire
    /// « le code est à retaper », jamais « interdit ».
    public var parentIsUnlocked: Bool { flags.parentIsUnlocked(accountId: accountId) }

    /// Pourquoi le code est redemandé : parce qu'un enfant a eu la main sur
    /// l'appareil, ou simplement parce que la fenêtre s'est refermée. L'écran
    /// le dit — un écran muet qui redemande un code passe pour un défaut.
    public var pinGateReasonKey: String {
        flags.childLockIsEngaged(accountId: accountId)
            ? "pin.gate.why.childMode" : "pin.gate.why.time"
    }

    public var activeChildId: String? { flags.activeChildId(accountId: accountId) }

    /// Un enfant a la main sur cet appareil, et aucun code valide n'est venu
    /// depuis. Tant que c'est vrai, « Qui joue ? » est derrière le code.
    public var childHasTheDevice: Bool { flags.childLockIsEngaged(accountId: accountId) }

    // ------------------------------------------- l'équipe et sa propre famille

    /**
     CE MEMBRE D'ÉQUIPE A DEMANDÉ SON ESPACE PARENT.

     En mémoire seulement : à la prochaine ouverture, il retrouve
     l'administration, comme après une connexion sur le site. Le drapeau n'ouvre
     rien, il ÉCARTE de l'administration ; le perdre est donc sans danger, parce
     que le verrou enfant, lui, est dans le Trousseau.
     */
    private var prefersFamily = false

    /// Ce compte peut-il revenir à l'administration depuis l'espace parent ?
    public var canOpenAdministration: Bool {
        account?.staff != nil && !childHasTheDevice
    }

    /// Aller à l'espace parent. Permis aussi sans second facteur : la page de
    /// sécurité du site porte le même « Retour ».
    public func openFamily() {
        guard let account else { return }
        prefersFamily = true
        route = ParentRoute(
            account, childHasTheDevice: childHasTheDevice, prefersFamily: true)
    }

    /// Revenir à l'administration. L'état du compte est RELU : un rôle retiré ou
    /// une session retombée en `aal1` pendant ce temps doivent se voir ici.
    public func openAdministration() async {
        guard canOpenAdministration else { return }
        prefersFamily = false
        await loadRoute()
    }

    /**
     LE PROFIL QUI JOUE, tel que la base vient de le rendre.

     Posé par `selectChild(id:)`, et par lui seul : c'est la lecture
     `child_for_device(id)` qui prouve l'appartenance du profil au compte, et
     c'est donc elle qui a le droit de nommer l'enfant à l'écran. Effacé quand
     le profil disparaît ou quand le compte change — sans cela, le mode enfant
     d'un compte servirait le prénom d'un autre sur le même appareil.
     */
    public private(set) var activeChild: ChildProfile?

    // --------------------------------------------------------------- lectures

    /**
     La lecture d'aiguillage : `account_state()`, puis la destination.

     Appelée au lancement et après chaque geste qui peut la changer (un
     consentement, un code créé, un premier profil). Elle ne garde rien : c'est
     la base qui dit où l'on va.
     */
    public func loadRoute() async {
        do {
            let state = try await gateway.accountState()
            account = state
            // Sortir du mode enfant mène à « Qui joue ? », pas à
            // l'administration : sans cette ligne, la relecture suivante (un
            // enfant ajouté, un consentement) y emmènerait sans prévenir.
            if childHasTheDevice { prefersFamily = true }
            route = ParentRoute(
                state, childHasTheDevice: childHasTheDevice, prefersFamily: prefersFamily)
            lastDiagnostic = nil
            tellTimezone(known: state.timezone)
        } catch let failure as OverlearnRequestFailure {
            route = .failed(failure.errorKey)
            isOffline = failure.isOffline
            lastDiagnostic = failure.diagnostic
        } catch {
            // LE TROU NOIR : une erreur qui n'est pas des nôtres donne
            // `error.generic` ET `lastDiagnostic` nul, donc un écran qui ne
            // dit rien, pas même en DEBUG. C'est le second candidat de la
            // panne du 7 décembre, et sans cette trace il reste indiscernable
            // du premier (la session absente).
            #if DEBUG
                OverlearnLog.failure(
                    call: "loadRoute", code: nil,
                    message: "erreur non enveloppée : \(String(describing: type(of: error)))")
            #endif
            route = .failed(OverlearnErrorKeys.generic)
            lastDiagnostic = nil
        }
    }

    /**
     LE FUSEAU DE L'APPAREIL, DIT À LA BASE S'IL DIFFÈRE (ADR 0100).

     Série, exercice du jour et heures calmes se comptent dans le fuseau de la
     famille, et seul l'appareil le connaît. L'écran est DÉJÀ ouvert quand
     l'appel part : un échec se tait, et la prochaine ouverture réessaie. La
     base peut refuser la valeur : on garde celle qu'elle rend.
     */
    private func tellTimezone(known: String?) {
        let device = deviceTimezone()
        guard device != known else { return }
        timezoneUpdate = Task {
            guard let kept = try? await gateway.rememberTimezone(device) else { return }
            account?.timezone = kept
        }
    }

    /**
     CE QUI A ÉCHOUÉ EN DERNIER — EN DEBUG SEULEMENT, et jamais à l'écran d'un
     parent.

     `OverlearnRequestFailure.diagnostic` vaut `nil` en Release : cette
     propriété y est donc toujours nulle, et l'écran d'échec n'affiche rien de
     plus. Elle existe pour qu'un développeur devant la Recette lise QUEL appel
     a échoué et AVEC QUEL CODE, au lieu de le déduire par élimination.
     */
    public private(set) var lastDiagnostic: String?

    /// Les profils, lus par `children_for_device()` — une seule requête, et le
    /// filtre `parent_id` est dans la fonction (ADR 0055).
    public func loadChildren() async {
        await run {
            self.children = try await self.gateway.children()
            self.childrenAreLoaded = true
        }
    }

    /**
     LES CHIFFRES DES CARTES, EN QUATRE APPELS PAR ENFANT.

     Pourquoi pas `run` : `run` lève le drapeau de travail et pose `errorKey`.
     Ici, ni l'un ni l'autre n'a de sens. Les cartes sont DÉJÀ à l'écran avec
     le prénom et le niveau, l'écran ne doit donc pas se griser ; et une
     statistique qui manque n'est pas un refus à montrer à un parent — la carte
     vaut sans elle.

     Les quatre lectures d'un même enfant partent ensemble et s'appliquent
     chacune à son arrivée, et les enfants sont servis en parallèle. Sur une
     famille de trois enfants, cela fait QUATORZE requêtes au total : deux
     partagées (les matières, le nombre de badges publiés) et douze pour les
     cartes. C'est le coût du tableau de bord tant que la vue de synthèse du
     lot S3 n'est pas fusionnée, et c'est ce chiffre qu'il faut regarder le
     jour où l'on décide de la rouvrir. Le web en fait cinq par enfant.
     */
    public func loadOverviews(locale: OverlearnLocale = .default) async {
        guard !children.isEmpty else { return }

        if subjects.isEmpty {
            subjects = (try? await gateway.subjects()) ?? []
        }
        if badgesTotal == nil {
            badgesTotal = try? await gateway.publishedBadgeCount()
        }

        for child in children where overviews[child.id] == nil {
            overviews[child.id] = ChildOverview(isLoading: true)
        }

        await withTaskGroup(of: Void.self) { group in
            for child in children {
                group.addTask { await self.loadOverview(for: child.id, locale: locale) }
            }
        }
    }

    /// Un enfant, trois réponses, appliquées dès qu'elles arrivent.
    private func loadOverview(for id: String, locale: OverlearnLocale) async {
        let gateway = self.gateway
        let metrics = Task { try? await gateway.childMetrics(id: id) }
        let streak = Task { try? await gateway.childStreak(id: id) }
        let activity = Task { try? await gateway.lastActivity(childId: id) }
        let badges = Task { try? await gateway.earnedBadgeCount(childId: id) }
        let recent = Task {
            try? await gateway.recentBadges(childId: id, limit: 3, locale: locale)
        }

        if let value = await metrics.value { overviews[id]?.metrics = value }
        if let value = await streak.value { overviews[id]?.streak = value }
        if let value = await activity.value { overviews[id]?.lastActivity = value }
        if let value = await badges.value { overviews[id]?.badgesEarned = value }
        if let value = await recent.value { overviews[id]?.recentBadges = value }
        overviews[id]?.isLoading = false
    }

    // ---------------------------------------------- la progression détaillée

    /**
     LA PROGRESSION D'UN ENFANT, vue par son parent.

     Les chiffres sont ceux de l'écran de l'enfant (`child_metrics`,
     `child_to_review`) : deux arithmétiques feraient lire deux nombres
     différents au parent et à l'enfant pour la même série.
     */
    public func loadProgress(childId: String) async {
        if progress?.childId != childId { progress = nil }
        await read {
            async let metrics = self.gateway.childMetrics(id: childId)
            async let review = self.gateway.toReview(childId: childId, limit: 10)
            async let placement = self.gateway.lastPlacement(childId: childId)
            async let subjects = self.gateway.subjects()
            async let levels = self.gateway.schoolLevels()
            let (m, r, p, matieres, niveaux) = try await (
                metrics, review, placement, subjects, levels)
            self.subjects = matieres
            self.levels = niveaux
            self.progress = ChildProgressDetail(
                childId: childId, metrics: m, toReview: r, placement: p)
        }
    }

    // ----------------------------------------------------------- les messages

    public func loadNotifications() async {
        await read {
            async let messages = self.gateway.notifications()
            async let inApp = self.gateway.receivesNotifications()
            async let rules = self.gateway.notificationRules()
            let (m, i, r) = try await (messages, inApp, rules)
            self.notifications = m
            self.receivesNotifications = i
            self.notificationRules = r
        }
    }

    public func markNotificationsRead() async {
        beginGesture()
        await run {
            try await self.gateway.markNotificationsRead()
            self.notifications = try await self.gateway.notifications()
        }
    }

    public func setReceivesNotifications(_ inApp: Bool) async {
        beginGesture()
        let done = await run { try await self.gateway.setReceivesNotifications(inApp) }
        guard done else { return }
        receivesNotifications = inApp
        succeed("settings.saved")
    }

    /// Relus à chaque ouverture d'une fiche : un niveau fermé par Aïda pendant
    /// que l'application tourne doit l'être aussi dans le formulaire.
    public func loadLevels() async {
        await read { self.levels = try await self.gateway.schoolLevels() }
    }

    public func loadLanguages() async {
        guard languages.isEmpty else { return }
        await run { self.languages = try await self.gateway.languages() }
    }

    /// Les deux textes légaux dont `account_state()` donne les versions.
    public func loadLegalDocuments() async {
        guard let state = account else { return }
        let versions = [state.termsVersion, state.privacyVersion].compactMap { $0 }
        guard !versions.isEmpty else { return }
        await run { self.legalDocuments = try await self.gateway.legalDocuments(versions: versions) }
    }

    public func loadPinState() async {
        await run { self.pin = try await self.gateway.pinState() }
    }

    public func loadAccess() async {
        await run { self.access = try await self.gateway.accessState() }
    }

    public func legalTitle(_ docType: String, _ locale: OverlearnLocale) -> String {
        legalDocuments.first { $0.docType == docType }?.name(locale) ?? ""
    }

    // -------------------------------------------------------------- onboarding

    /**
     Le consentement. Les deux cases ne sont PAS une formalité d'écran : les CGU
     et le traitement des données de l'enfant ne sont pas le même accord, et un
     consentement groupé ne vaut rien devant la CNIL. La vérification des cases
     est donc de la saisie, et elle reste ici ; la version acceptée, elle, est
     re-vérifiée par la base (OL005).
     */
    public func recordConsent(acceptsTerms: Bool, acceptsPrivacy: Bool) async -> Bool {
        beginGesture()
        guard acceptsTerms, acceptsPrivacy else {
            errorKey = "consent.error.notAccepted"
            return false
        }
        guard let state = account else {
            errorKey = OverlearnErrorKeys.generic
            return false
        }
        let done = await run {
            try await self.gateway.recordConsent(
                termsVersion: state.termsVersion ?? "",
                privacyVersion: state.privacyVersion ?? "")
        }
        if done { await loadRoute() }
        return done
    }

    /**
     Le code parental choisi à la mise en route.

     Aucun code actuel : le compte n'en a pas encore. Et le succès OUVRE
     l'espace parent — le code vient d'être choisi par la personne qui tient le
     compte, il n'y a pas à le redemander dans la seconde (le web fait de même).
     */
    public func createPin(_ pin: String, confirmation: String) async -> Bool {
        guard await changePin(newPin: pin, confirmation: confirmation, currentPin: nil) else {
            return false
        }
        await loadRoute()
        return true
    }

    /**
     Le changement de code, qui exige le code ACTUEL.

     Sans cela, un enfant qui a la session de son parent remplacerait simplement
     le code par le sien. La fonction rend un STATUT : se tromper cinq fois de
     code actuel verrouille aussi, et le dit aussi.
     */
    public func changePin(newPin: String, confirmation: String, currentPin: String?) async -> Bool {
        beginGesture()
        if let key = ParentPin.formatErrorKey(newPin) {
            errorKey = key
            return false
        }
        if let key = ParentPin.mismatchErrorKey(newPin, confirmation) {
            errorKey = key
            return false
        }
        if let currentPin, let key = ParentPin.formatErrorKey(currentPin) {
            errorKey = key
            return false
        }

        var outcome: PinOutcome = .wrong
        let called = await run {
            outcome = try await self.gateway.setPin(newPin: newPin, currentPin: currentPin)
        }
        guard called else { return false }

        // LA VALEUR DE RETOUR, ET NON L'ABSENCE D'ERREUR. Un appel qui réussit
        // peut vouloir dire « code actuel refusé » (ADR 0055).
        guard outcome == .ok else {
            errorKey = outcome.errorKey
            return false
        }

        // Un adulte vient de prouver qu'il tient le compte : la fenêtre
        // s'ouvre, et le marqueur « mode enfant » tombe durablement.
        flags.unlockParentArea(accountId: accountId)
        flags.releaseChildLock()
        // À la mise en route, aucun message : la route change, et c'est
        // l'écran suivant qui dit où l'on en est. Sur l'écran de changement,
        // le message est pour l'écran d'arrivée — `ChangePinView` referme et
        // renvoie au sommaire.
        if currentPin != nil { succeed("pin.change.done", surLEcranSuivant: true) }
        return true
    }

    // ------------------------------------------------------- porte du code

    /**
     La porte du code parental.

     Le comptage des échecs et le verrou de quinze minutes sont EN BASE : ici,
     rien n'est compté. Recharger l'écran, tuer l'application ou la réinstaller
     ne remet aucun compteur à zéro — il est sur le compte, pas sur l'appareil.
     C'est précisément le raisonnement qui a mis ce comptage en base.
     */
    public func verifyPin(_ pin: String) async -> Bool {
        beginGesture()
        if let key = ParentPin.formatErrorKey(pin) {
            errorKey = key
            return false
        }

        var outcome: PinOutcome = .wrong
        let called = await run { outcome = try await self.gateway.verifyPin(pin) }
        guard called else { return false }

        guard outcome == .ok else {
            errorKey = outcome.errorKey
            return false
        }

        flags.unlockParentArea(accountId: accountId)
        flags.releaseChildLock()
        return true
    }

    /**
     Le code oublié : remplacé sans connaître l'ancien, à condition que la
     connexion par mot de passe ait moins de cinq minutes.

     C'est la base qui regarde l'âge de la connexion dans le jeton signé et lève
     OL004 — aucun mot de passe n'est comparé ici, jamais.
     */
    public func resetPin(_ newPin: String, confirmation: String) async -> Bool {
        beginGesture()
        if let key = ParentPin.formatErrorKey(newPin) {
            errorKey = key
            return false
        }
        if let key = ParentPin.mismatchErrorKey(newPin, confirmation) {
            errorKey = key
            return false
        }
        let done = await run { try await self.gateway.resetPin(newPin: newPin) }
        guard done else { return false }

        flags.unlockParentArea(accountId: accountId)
        flags.releaseChildLock()
        succeed("pin.reset.done", surLEcranSuivant: true)
        return true
    }

    // ------------------------------------------------------------- les enfants

    public func createChild(firstName: String, levelCode: String) async -> Bool {
        beginGesture()
        let name = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorKey = "common.required"
            return false
        }

        var created: String?
        let called = await run {
            created = try await self.gateway.createChild(firstName: name, levelCode: levelCode)
        }
        guard called, let created else { return false }

        // Premier profil : il devient celui qui joue, sinon « qui joue ? »
        // s'ouvrirait sur un seul nom à toucher pour rien.
        if activeChildId == nil {
            flags.setActiveChild(created, accountId: accountId)
        }
        await loadChildren()
        await loadRoute()
        succeed("children.saved", surLEcranSuivant: true)
        return true
    }

    public func updateChild(id: String, firstName: String, levelCode: String) async -> Bool {
        beginGesture()
        let name = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorKey = "common.required"
            return false
        }
        let done = await run {
            try await self.gateway.updateChild(
                id: id, firstName: name, levelCode: levelCode)
        }
        guard done else { return false }
        await loadChildren()
        succeed("children.saved", surLEcranSuivant: true)
        return true
    }

    /**
     LA SUPPRESSION D'UN PROFIL : définitive, en cascade, et derrière le code.

     Le code parental est redemandé bien que l'espace parent soit ouvert : le
     verrou d'écran est un état d'APPAREIL (ADR 0012, ADR 0050), que la base ne
     connaît pas et ne doit pas connaître. La garde qui compte est dans
     `delete_child`, et elle est la même pour le web, iOS et Android (ADR 0055).
     */
    public func deleteChild(id: String, pin: String) async -> Bool {
        beginGesture()
        if let key = ParentPin.formatErrorKey(pin) {
            errorKey = key
            return false
        }

        var outcome: PinOutcome = .wrong
        let called = await run { outcome = try await self.gateway.deleteChild(id: id, pin: pin) }
        guard called else { return false }

        guard outcome == .ok else {
            errorKey = outcome.errorKey
            return false
        }

        // Le profil supprimé était peut-être celui qui jouait : le drapeau doit
        // suivre, sinon le mode enfant désignerait un profil qui n'existe plus.
        if activeChildId == id {
            flags.clearActiveChild()
            activeChild = nil
        }
        await loadChildren()
        await loadRoute()
        succeed("children.deleted", surLEcranSuivant: true)
        return true
    }

    /**
     LE MODE ENFANT DOIT-IL REPRENDRE AU LANCEMENT ?

     LE DÉFAUT QUE CECI FERME, trouvé d'abord sur Android (amendement du
     2026-12-09 à l'ADR 0072) et vérifié identique ici : la SURFACE affichée
     vivait en mémoire. Une application tuée par le système pour récupérer de la
     mémoire — ce qu'iOS fait sans prévenir dès qu'elle passe en arrière-plan —
     redémarrait sur « Qui joue ? ». L'enfant était donc sorti du mode enfant
     SANS AVOIR TAPÉ LE CODE : le geste de sortie n'était plus quatre chiffres,
     c'était « bouton d'accueil, puis un peu de patience ».

     Ce qui était déjà juste, et qu'il ne faut pas défaire : les trois drapeaux
     vivent dans le TROUSSEAU, donc ils survivent. Entrer en mode enfant referme
     l'espace parent et pose le marqueur (`enterChildMode`), et seul un code
     valide le retire (`verifyPin`). L'enfant ne pouvait donc pas atteindre les
     données du parent — mais il voyait la liste des profils, et pouvait jouer
     sous le prénom de son frère ou de sa sœur.

     La condition est le MARQUEUR, pas le profil actif : le profil actif survit
     à une sortie par le code (c'est lui qui permet de revenir en arrière depuis
     la porte), alors que le marqueur, lui, tombe dès qu'un adulte a prouvé
     qu'il tient le compte. Les deux ensemble disent « un enfant jouait, et
     personne n'a prouvé le contraire depuis ».
     */
    public var childModeShouldResume: Bool {
        childHasTheDevice && activeChildId != nil
    }

    /**
     Reprendre le mode enfant après une relance, en RELISANT le profil.

     Le trousseau ne garde que l'IDENTIFIANT du profil — ni prénom, ni niveau,
     comme le cookie du web (`lib/session.ts`, « Le cookie ne contient QUE
     l'identifiant »). Le prénom affiché à l'enfant vient donc de
     `child_for_device(id)`, c'est-à-dire de la lecture qui prouve
     l'appartenance. Un prénom gardé sur l'appareil serait une donnée
     personnelle déposée là, lisible par qui ouvre le téléphone.

     UN ÉCHEC NE MÈNE JAMAIS À L'ESPACE PARENT, et il ne mène pas non plus
     tout seul à « Qui joue ? » : le défaut D4 de l'audit d'I4 est exactement
     là. Ce que répond cette fonction n'est donc pas « ça a marché ou non »
     mais LEQUEL DES QUATRE CAS s'est produit — c'est la vue qui en tire un
     écran, et `ChildModeResume.destination` nomme lequel.
     */
    public func resumeChildMode() async -> ChildModeResume {
        guard childHasTheDevice else { return .notEngaged }
        // Le profil avait déjà disparu avant cette relance : relancer
        // l'application ne remplace pas le code.
        guard let id = activeChildId else { return .refused }
        if await selectChild(id: id) { return .resumed }
        // Un profil que la base REFUSE ne reviendra pas : le profil actif est
        // effacé, sinon chaque lancement retenterait la même lecture perdue.
        // Le verrou, lui, reste.
        // Un réseau absent, lui, laisse le drapeau — l'enfant reprendra sa
        // partie quand la connexion reviendra.
        if errorKey == "error.forbidden" {
            forgetMissingChild()
            return .refused
        }
        return .unreachable
    }

    /// Le profil qui jouait n'existe plus. On l'oublie SANS lever le verrou :
    /// un profil disparu n'est pas un adulte revenu devant l'écran.
    public func forgetMissingChild() {
        flags.clearActiveChild()
        activeChild = nil
    }

    /**
     « Qui joue ? » : le profil choisi, puis l'entrée en mode enfant.

     L'appartenance du profil est vérifiée PAR LA BASE (`child_for_device` rend
     `null` pour un profil d'une autre famille) et non par un filtre recopié
     ici : c'est la leçon de l'audit de la PR 18, point 3.
     */
    public func selectChild(id: String) async -> Bool {
        beginGesture()
        var profile: ChildProfile?
        let called = await run { profile = try await self.gateway.child(id: id) }
        guard called else { return false }
        guard let profile else {
            errorKey = "error.forbidden"
            return false
        }

        /*
          LE PROFIL LU EST GARDÉ, et c'est le même objet que le mode enfant
          emploiera (phase I3).

          Pourquoi ne pas le retrouver dans `children` : cette liste est celle
          de « qui joue ? », et elle n'est pas forcément chargée au moment où un
          écran entre en mode enfant. Surtout, celui-ci vient d'être RELU par
          `child_for_device(id)` — c'est la lecture qui prouve l'appartenance,
          et c'est donc elle qui doit fournir le prénom et le niveau affichés à
          l'enfant. Un prénom repris d'une liste plus ancienne serait un prénom
          que la base n'a pas confirmé à l'instant.
        */
        activeChild = profile

        // Entrer en mode enfant REFERME l'espace parent (ADR 0050).
        flags.enterChildMode(childId: id, accountId: accountId)
        return true
    }

    /**
     QUITTER L'ESPACE PARENT REFERME LE VERROU, TOUT DE SUITE.

     Le bouton « mode enfant » rendait la main à l'enfant en changeant d'écran
     et rien d'autre : `parentUnlocked` vivait ses trente minutes restantes.
     L'enfant arrivait sur « qui joue ? », touchait « espace parent » et
     entrait SANS CODE — adresse du compte, prénoms, niveaux, métriques,
     abonnement, et de quoi écrire le nom affiché.

     `enterChildMode` referme bien le verrou, mais il n'est appelé que quand
     l'enfant CHOISIT un profil. Entre le bouton et ce choix, la fenêtre restait
     ouverte — et c'est exactement là que le téléphone change de mains.

     Le verrou se referme donc au départ, sans attendre le choix : fermer tôt ne
     coûte qu'un code à retaper au parent qui se ravise, là où fermer tard
     coûte l'espace parent en entier.
     */
    public func leaveParentArea() {
        flags.lockParentArea()
    }

    // ----------------------------------------------------------- les réglages

    public func updateProfile(displayName: String, locale: String) async -> Bool {
        beginGesture()
        let done = await run {
            try await self.gateway.updateProfile(
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                locale: locale)
        }
        guard done else { return false }
        await loadRoute()
        // L'écran ne bouge pas : le message est pour celui-ci.
        succeed("settings.saved")
        return true
    }

    /// Le mot de passe, changé par GoTrue. La longueur minimale est une règle
    /// de Supabase (`config.toml`), pas de cet écran : on envoie, et le serveur
    /// refuse ou accepte.
    public func changePassword(_ password: String, confirmation: String) async -> Bool {
        beginGesture()
        guard password == confirmation else {
            errorKey = "onboarding.pin.mismatch"
            return false
        }
        do {
            isWorking = true
            defer { isWorking = false }
            try await auth.changePassword(password)
            succeed("settings.password.done")
            return true
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            return false
        } catch {
            errorKey = OverlearnErrorKeys.generic
            return false
        }
    }

    /**
     LA SUPPRESSION DU COMPTE DANS L'APPLICATION (règle App Store 5.1.1(v)).

     Quatre gardes, et une seule est ici :
       1. la case « je comprends que c'est définitif » — de la saisie ;
       2. le mot à recopier, comparé PAR LA BASE, à la casse près (OL068) ;
       3. le code parental, vérifié par `verify_parent_pin` dans la fonction ;
       4. une connexion de moins de cinq minutes (OL004).

     LE MOT ATTENDU EST CELUI DE LA LANGUE DU COMPTE, pas de l'affichage : la
     base le lit dans `parents.locale`. Un parent dont l'affichage diffère de son
     compte lit « saisissez SUPPRIMER » quand la base attend « DELETE », reçoit
     OL068 à chaque essai, et ne peut plus supprimer son compte (ADR 0055).
     C'est arrivé : en I2, rien n'appliquait `account_state().accountLocale` à
     l'affichage, et l'audit du 2026-12-07 l'a relevé. La parade n'est donc PAS
     dans ce fichier — elle est dans `ParentFlowView`, qui fait suivre la langue
     d'affichage à celle du compte, de sorte qu'il n'y en ait qu'une.

     La comparaison locale reste, en confort : elle affiche le refus sans
     aller-retour. Le refus qui compte est OL068.
     */
    public func deleteAccount(
        understood: Bool, typedWord: String, expectedWord: String, pin: String,
        session: AccountSession
    ) async -> Bool {
        beginGesture()
        return await performDeletion(
            understood: understood, typedWord: typedWord, expectedWord: expectedWord,
            pin: pin, session: session)
    }

    /**
     LES REFUS QUE LE CLIENT PRONONCE SANS DEMANDER À LA BASE.

     Il y en a exactement trois, et ce sont les seuls que le client CONNAÎT :
     la case non cochée, le mot qui ne correspond pas — le mot attendu vient
     de `ui_strings`, donc il est déjà là — et un code parental mal formé.

     Le code parental lui-même et la fraîcheur de la connexion (OL004) ne
     sont pas vérifiables ici et ne doivent pas l'être : seule la base les
     connaît. Ceci n'est donc pas une règle métier déplacée en Swift — la
     fonction `delete_account` revérifie tout, à la casse près, et c'est son
     refus qui compte. C'est de la validation de saisie.
     */
    public static func localDeletionRefusal(
        understood: Bool, typedWord: String, expectedWord: String, pin: String
    ) -> String? {
        guard understood else { return "settings.delete.step1" }
        let typed = typedWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed == expectedWord.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return "settings.delete.keywordMismatch"
        }
        return ParentPin.formatErrorKey(pin)
    }

    /**
     AVANT D'OUVRIR LA BOÎTE DE CONFIRMATION — rend vrai si c'est déjà refusé.

     La recette du 2026-12-09 l'a relevé (défaut D2) : l'écran ouvrait la
     boîte iOS sans rien vérifier. Le parent lisait « c'est définitif », se
     décidait, touchait le bouton rouge — et la base refusait pour un mot mal
     recopié. Faire confirmer une action déjà condamnée apprend au parent que
     la confirmation ne veut rien dire, et c'est l'écran qu'un relecteur de
     l'App Store regarde (règle 5.1.1(v)).

     Les gardes de la base ne bougent pas : celles d'ici ne font qu'éviter une
     boîte inutile.
     */
    @discardableResult
    public func refuseDeletionBeforeConfirming(
        understood: Bool, typedWord: String, expectedWord: String, pin: String
    ) -> Bool {
        beginGesture()
        guard
            let key = Self.localDeletionRefusal(
                understood: understood, typedWord: typedWord, expectedWord: expectedWord,
                pin: pin)
        else { return false }
        deletionErrorKey = key
        return true
    }

    private func performDeletion(
        understood: Bool, typedWord: String, expectedWord: String, pin: String,
        session: AccountSession
    ) async -> Bool {
        if let key = Self.localDeletionRefusal(
            understood: understood, typedWord: typedWord, expectedWord: expectedWord, pin: pin)
        {
            deletionErrorKey = key
            return false
        }
        let typed = typedWord.trimmingCharacters(in: .whitespacesAndNewlines)

        var outcome: PinOutcome = .wrong
        let called = await run {
            outcome = try await self.gateway.deleteAccount(
                parentId: self.accountId, confirmation: typed, pin: pin)
        }
        guard called else {
            // Un refus de transport se lit au même endroit que les autres
            // refus de la suppression : dans la carte. Le compteur de
            // messages a déjà bougé quand `run` a posé la clé, donc l'écran
            // remontera une fois de plus — c'est le seul cas qui reste, et il
            // vaut mieux qu'une panne de réseau soit voyante.
            deletionErrorKey = errorKey
            errorKey = nil
            return false
        }

        guard outcome == .ok else {
            deletionErrorKey = outcome.errorKey
            return false
        }

        // Le compte n'existe plus : la session qui le désigne non plus, et les
        // trois drapeaux de l'appareil non plus.
        //
        // PAR LA SESSION, ET NON PAR LA PASSERELLE. Ce chemin appelait
        // `auth.signOut()` en direct, avec un `try?` : la session était bien
        // fermée côté serveur, mais `AccountSession.state` restait
        // `.signedIn`, donc l'application restait dans l'espace parent d'un
        // compte qui n'existait plus — et l'échec éventuel disparaissait. Même
        // défaut que C0, au pire endroit possible.
        await signOut(session)
        return true
    }

    /**
     SE DÉCONNECTER : LA SEULE SORTIE, ET ELLE SE VOIT.

     Quatre endroits fermaient la session, et de trois façons différentes :
     `ParentAreaView` et l'écran d'équipe faisaient `flags.clearAll()` puis
     `session.signOut()` — le bon geste ; `signOutForFreshLogin` et
     `deleteAccount` appelaient `auth.signOut()` en direct, donc sans toucher
     à `AccountSession.state`, donc sans que l'écran bouge (constat C0).

     Un seul chemin désormais, et il fait les trois choses qu'une déconnexion
     demande : fermer les drapeaux de l'appareil, fermer la session POUR DE
     BON — c'est-à-dire en changeant l'état que l'application observe — et
     REPORTER un éventuel refus là où les écrans de l'espace parent le lisent.

     L'ORDRE N'EST PAS INDIFFÉRENT. Les drapeaux tombent d'abord : si la
     déconnexion échoue, le verrou parental est refermé plutôt que laissé
     ouvert. Fermer tôt coûte un code à retaper, fermer tard coûte l'espace
     parent en entier (ADR 0050).
     */
    public func signOut(_ session: AccountSession) async {
        beginGesture()
        flags.clearAll()
        activeChild = nil
        await session.signOut()
        // Le refus de GoTrue vit sur la session ; les écrans de l'espace
        // parent lisent `store.errorKey`. Sans ce report, une déconnexion
        // refusée ne dirait rien du tout : ni l'écran ne change, ni le message
        // ne paraît — soit exactement C0.
        errorKey = session.errorKey
    }

    // -------------------------------------------------------------- messages

    /**
     UN GESTE COMMENCE : les deux bannières s'effacent.

     `errorKey` était nettoyé dans `run`, donc à chaque LECTURE aussi ;
     `noticeKey` ne l'était nulle part. Les deux étaient faux.

     Nettoyer sur les lectures effaçait un refus que le parent n'avait pas
     encore lu — il suffisait qu'un écran recharge ses profils en arrivant. Ne
     jamais nettoyer le succès laissait « Profil enregistré. » traverser quatre
     écrans et douze minutes (constat C5, capture 11 de la recette du
     2026-12-08).

     Le bon moment est donc celui-ci, et il est unique : le début d'un GESTE du
     parent. Un futur message hérite du nettoyage sans qu'on y pense, à la
     seule condition d'appeler cette méthode — et toutes les mutations publiques
     de ce fichier commencent par elle.
     */
    private func beginGesture() {
        errorKey = nil
        noticeKey = nil
        deletionErrorKey = nil
        noticeCrossesOneMove = false
    }

    /// Poser le message de succès, et dire s'il s'adresse à l'écran d'arrivée.
    private func succeed(_ key: String, surLEcranSuivant: Bool = false) {
        noticeKey = key
        noticeCrossesOneMove = surLEcranSuivant
    }

    /**
     LE PARENT A CHANGÉ D'ÉCRAN — à appeler par les vues qui tiennent une
     navigation (`ParentAreaView.path`, `ParentFlowView.surface`).

     Un refus appartient à l'écran où le geste a eu lieu : changer d'écran
     l'efface, sans condition. Un succès peut avoir été posé POUR l'écran
     d'arrivée, et celui-là voyage une fois.
     */
    public func screenChanged() {
        errorKey = nil
        if noticeCrossesOneMove {
            noticeCrossesOneMove = false
        } else {
            noticeKey = nil
        }
    }

    // ---------------------------------------------------------------- outil

    /// Un appel, son drapeau de travail, et la traduction de son refus en clé.
    @discardableResult
    private func run(_ body: () async throws -> Void) async -> Bool {
        /*
          UN SECOND APPUI PENDANT QU'UN APPEL EST EN VOL REND `false` SANS
          POSER DE CLÉ, ET C'EST VOULU. L'audit du 2026-12-08 demandait d'y
          poser une clé de refus ; vérification faite, ce serait un défaut.

            - TOUS les boutons qui mènent ici sont déjà `.disabled(isWorking)`
              — quinze endroits, de `PinGateView` à `SettingsViews`. Le chemin
              n'est atteignable que par deux appuis séparés de moins d'un
              rendu, et dans cette course le PREMIER appel est en vol : il
              posera son propre message, succès ou refus.
            - « Attendez une seconde » par-dessus ce message serait du bruit,
              et il faudrait l'inventer : aucune clé de ce genre n'existe dans
              `ui_strings`. La règle du projet est de ne pas inventer un texte,
              et la barrière des clés refuserait la construction.

          Le silence ici n'est donc pas un oubli : c'est la seule réponse qui
          ne recouvre pas celle de l'appel en cours.
        */
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        return await read(body)
    }

    /**
     UNE LECTURE D'ÉCRAN, qui n'attend personne.

     `run` jette un appel quand un autre est en vol : c'est juste pour deux
     appuis sur un bouton, faux pour un écran qui s'ouvre. Le parent qui touche
     « Voir la progression » pendant que l'accueil charge encore resterait devant
     « Chargement » sans que rien ne soit parti.
     */
    @discardableResult
    private func read(_ body: () async throws -> Void) async -> Bool {
        do {
            try await body()
            // CE QUI A RÉUSSI EFFACE LE REFUS PRÉCÉDENT, et c'est tout ce que
            // `run` a le droit d'effacer. Nettoyer à l'ENTRÉE effaçait aussi
            // les refus qu'une simple lecture d'écran venait recouvrir ; ne
            // jamais nettoyer laisserait un refus périmé sous une liste qui
            // s'est rechargée correctement. Le succès, lui, n'appartient pas à
            // `run` : il est posé par le geste, et effacé par `beginGesture`.
            errorKey = nil
            isOffline = false
            return true
        } catch let failure as OverlearnRequestFailure {
            errorKey = failure.errorKey
            isOffline = failure.isOffline
            lastDiagnostic = failure.diagnostic
            return false
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            isOffline = false
            return false
        } catch {
            // Même trou noir que dans `loadRoute`, sur les gestes cette fois.
            #if DEBUG
                OverlearnLog.failure(
                    call: "run", code: nil,
                    message: "erreur non enveloppée : \(String(describing: type(of: error)))")
            #endif
            errorKey = OverlearnErrorKeys.generic
            return false
        }
    }
}
