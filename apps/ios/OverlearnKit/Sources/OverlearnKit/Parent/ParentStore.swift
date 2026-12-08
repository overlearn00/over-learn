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

    /// La clé du dernier refus, jamais son message.
    public var errorKey: String?
    /// La clé du dernier succès (« Profil enregistré. »).
    public var noticeKey: String?
    public private(set) var isWorking = false

    private let gateway: any ParentGateway
    private let auth: any AuthGateway
    public let flags: DeviceFlags
    /// L'identifiant du compte, pour la charge des drapeaux d'appareil.
    public private(set) var accountId: String

    public init(
        gateway: any ParentGateway,
        auth: any AuthGateway,
        accountId: String,
        flags: DeviceFlags = DeviceFlags()
    ) {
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
            route = ParentRoute(state)
            lastDiagnostic = nil
        } catch let failure as OverlearnRequestFailure {
            route = .failed(failure.errorKey)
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
        await run { self.children = try await self.gateway.children() }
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
    public func loadOverviews() async {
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
                group.addTask { await self.loadOverview(for: child.id) }
            }
        }
    }

    /// Un enfant, trois réponses, appliquées dès qu'elles arrivent.
    private func loadOverview(for id: String) async {
        let gateway = self.gateway
        let metrics = Task { try? await gateway.childMetrics(id: id) }
        let streak = Task { try? await gateway.childStreak(id: id) }
        let activity = Task { try? await gateway.lastActivity(childId: id) }
        let badges = Task { try? await gateway.earnedBadgeCount(childId: id) }

        if let value = await metrics.value { overviews[id]?.metrics = value }
        if let value = await streak.value { overviews[id]?.streak = value }
        if let value = await activity.value { overviews[id]?.lastActivity = value }
        if let value = await badges.value { overviews[id]?.badgesEarned = value }
        overviews[id]?.isLoading = false
    }

    public func loadLevels() async {
        guard levels.isEmpty else { return }
        await run { self.levels = try await self.gateway.schoolLevels() }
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
        noticeKey = currentPin == nil ? nil : "pin.change.done"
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
        noticeKey = "pin.reset.done"
        return true
    }

    // ------------------------------------------------------------- les enfants

    public func createChild(firstName: String, levelCode: String) async -> Bool {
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
        noticeKey = "children.saved"
        await loadChildren()
        await loadRoute()
        return true
    }

    public func updateChild(id: String, firstName: String, levelCode: String) async -> Bool {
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
        noticeKey = "children.saved"
        await loadChildren()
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
        if activeChildId == id { flags.clearActiveChild() }
        noticeKey = "children.deleted"
        await loadChildren()
        await loadRoute()
        return true
    }

    /**
     « Qui joue ? » : le profil choisi, puis l'entrée en mode enfant.

     L'appartenance du profil est vérifiée PAR LA BASE (`child_for_device` rend
     `null` pour un profil d'une autre famille) et non par un filtre recopié
     ici : c'est la leçon de l'audit de la PR 18, point 3.
     */
    public func selectChild(id: String) async -> Bool {
        var profile: ChildProfile?
        let called = await run { profile = try await self.gateway.child(id: id) }
        guard called else { return false }
        guard profile != nil else {
            errorKey = "error.forbidden"
            return false
        }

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
        let done = await run {
            try await self.gateway.updateProfile(
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                locale: locale)
        }
        guard done else { return false }
        noticeKey = "settings.saved"
        await loadRoute()
        return true
    }

    /// Le mot de passe, changé par GoTrue. La longueur minimale est une règle
    /// de Supabase (`config.toml`), pas de cet écran : on envoie, et le serveur
    /// refuse ou accepte.
    public func changePassword(_ password: String, confirmation: String) async -> Bool {
        guard password == confirmation else {
            errorKey = "onboarding.pin.mismatch"
            return false
        }
        do {
            isWorking = true
            defer { isWorking = false }
            try await auth.changePassword(password)
            noticeKey = "settings.password.done"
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
        understood: Bool, typedWord: String, expectedWord: String, pin: String
    ) async -> Bool {
        guard understood else {
            errorKey = "settings.delete.step1"
            return false
        }
        let typed = typedWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed == expectedWord.trimmingCharacters(in: .whitespacesAndNewlines) else {
            errorKey = "settings.delete.keywordMismatch"
            return false
        }
        if let key = ParentPin.formatErrorKey(pin) {
            errorKey = key
            return false
        }

        var outcome: PinOutcome = .wrong
        let called = await run {
            outcome = try await self.gateway.deleteAccount(
                parentId: self.accountId, confirmation: typed, pin: pin)
        }
        guard called else { return false }

        guard outcome == .ok else {
            errorKey = outcome.errorKey
            return false
        }

        // Le compte n'existe plus : la session qui le désigne non plus, et les
        // trois drapeaux de l'appareil non plus.
        try? await auth.signOut()
        flags.clearAll()
        return true
    }

    /// Se reconnecter volontairement : on ferme la session, le parent ressaisit
    /// son mot de passe, et la base voit alors une connexion fraîche. Plus
    /// honnête qu'un formulaire qui redemanderait le mot de passe pour le
    /// comparer nous-mêmes.
    public func signOutForFreshLogin() async {
        try? await auth.signOut()
        flags.clearAll()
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
        errorKey = nil
        defer { isWorking = false }
        do {
            try await body()
            return true
        } catch let failure as OverlearnRequestFailure {
            errorKey = failure.errorKey
            lastDiagnostic = failure.diagnostic
            return false
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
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
