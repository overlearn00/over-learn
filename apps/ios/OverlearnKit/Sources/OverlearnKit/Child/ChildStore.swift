import Foundation
import Observation

/**
 LE MODE ENFANT, OBSERVABLE — et il ne décide rien.

 Un objet par ENTRÉE en mode enfant, et non un par lancement : il est fabriqué
 quand un profil est choisi, et jeté quand on sort. C'est volontaire, et ce
 n'est pas de l'économie de mémoire — c'est la règle `force-dynamic` de toutes
 les pages famille du web, portée telle quelle : aucune donnée métier ne
 survit, donc un exercice dépublié pendant la journée ne réapparaît pas, et
 l'exercice du jour d'hier ne traîne pas sur l'accueil de ce matin.

 CE QU'IL NE FAIT PAS, et c'est l'essentiel :
   - il ne compare aucune réponse (`record_attempt` le fait, et la bonne réponse
     n'est lisible par aucun client) ;
   - il ne compte aucun essai ni aucun score (`attempt_session_state` et
     `child_metrics` le font) ;
   - il ne choisit pas la matière du jour (`daily_exercise` le fait, dans le
     fuseau de la famille) ;
   - il ne rattrape pas une question dépubliée : il LIT `outcome` et obéit ;
   - il ne décide d'aucun droit d'accès (`access_state` le fait) et ne montre
     jamais de prix à un enfant ;
   - il n'appelle jamais `Date()` pour décider. La seule horloge qu'il lit est
     celle du CHRONOMÈTRE d'une question, et ce qu'elle produit part en base
     comme un indice de confort pour le parent, borné là-bas.

 CE QUI A ÉTÉ DÉPLACÉ : la dérivation de la série — quelles questions, laquelle
 est réglée, laquelle est en cours — vivait dans `PracticeSeries` et dans le
 rendu du web. Elle est en SQL depuis la migration `20261209120000`
 (`practice_session_view`), et `PracticeSeries` n'est plus qu'un décodeur.

 LES REFUS SONT DES CLÉS. `errorKey` et `infoKey` portent des clés
 `ui_strings` ; aucun message n'est construit ici.
 */
@Observable
@MainActor
public final class ChildStore {
    /// Le profil qui joue. Il vient de `child_for_device()`, donc d'une lecture
    /// soumise à la base : l'appareil ne fait que dire QUI, la base dit si elle
    /// le rend.
    public let child: ChildProfile

    // ------------------------------------------------------------- l'accueil
    public private(set) var daily: DailyExercise?
    public private(set) var subjects: [Subject] = []
    public private(set) var access: AccessState?
    /// Les lectures commencées qu'on propose de reprendre. Vide veut dire
    /// « rien en cours » : l'écran le DIT (`child.home.resume.empty`), il ne
    /// cache pas la section — le web ne la cache pas non plus.
    public private(set) var resume: [LibraryEntry] = []

    // ------------------------------------------------------- le choix de matière
    /// L'écran de choix est-il demandé ? Il est posé AVANT la lecture, pour que
    /// l'écran s'affiche en attente plutôt que de rester sur l'accueil pendant
    /// qu'on compte les exercices.
    public private(set) var showsChooser = false
    /// Ce que la base propose : les matières avec leur compte, et le test de
    /// positionnement s'il existe pour ce niveau.
    public private(set) var chooser: PracticeChooser?

    // ------------------------------------------------------------- la série
    /// La série ouverte, et l'état de l'écran. `nil` tant qu'aucune série n'est
    /// ouverte : l'accueil n'en a pas besoin.
    public private(set) var stage: PracticeStage?
    public private(set) var series: PracticeSeries?

    /// La clé du dernier refus, jamais son message.
    public private(set) var errorKey: String?
    /**
     LE DERNIER ÉCHEC ÉTAIT UNE PANNE DE RÉSEAU — pas un refus du serveur.

     Séparé d'`errorKey` parce que les deux ne servent pas à la même chose : la
     clé dit ce qu'on affiche, ce drapeau dit s'il est sensé de proposer de
     refaire. Un bouton « Réessayer » sous un refus inviterait à retaper le même
     mur ; sous une panne de réseau, il est la seule chose utile à offrir.
     */
    public private(set) var isOffline = false
    /// Un message NEUTRE et passé : « cette question vient d'être retirée ». Ce
    /// n'est ni une panne ni une faute de l'enfant, et il ne porte donc pas le
    /// ton d'erreur.
    public private(set) var infoKey: String?
    public private(set) var isWorking = false
    /// Combien de messages ont été posés. Les écrans s'en servent pour remonter
    /// jusqu'à la bannière, comme dans l'espace parent (constats C6 et C7).
    public private(set) var messageTick = 0

    #if DEBUG
        /// Ce qui a échoué, en DEBUG seulement : voir `OverlearnRequestFailure`.
        public private(set) var lastDiagnostic: String?
    #endif

    private let gateway: any ChildGateway
    private let locale: OverlearnLocale
    /// L'instant où la question en cours a été posée, pour le temps annoncé à
    /// la base. Une horloge d'affichage, jamais une horloge de décision.
    private var questionShownAt: Date?
    private let clock: @Sendable () -> Date

    public init(
        gateway: any ChildGateway,
        child: ChildProfile,
        locale: OverlearnLocale = .default,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.gateway = gateway
        self.child = child
        self.locale = locale
        self.clock = clock
    }

    /// Le droit d'accès est-il fermé ? `nil` veut dire « pas encore lu » : on
    /// n'affiche alors NI le contenu NI le mur, on attend.
    public var accessIsClosed: Bool { access?.hasAccess == false }

    // ------------------------------------------------------------- l'accueil

    /**
     L'ACCUEIL : le droit d'accès, les matières, l'exercice du jour.

     Les trois lectures partent ENSEMBLE : elles ne dépendent pas l'une de
     l'autre, et les enchaîner tripleraient l'attente sur un réseau lent.

     C'EST TOUT OU RIEN, comme le `Promise.all` de `apps/web/app/enfant/page.tsx`
     — et c'est la parité, pas une facilité. Aucune des trois n'est une
     décoration : sans l'exercice du jour il n'y a pas de carte, sans les
     matières la carte ne sait pas nommer la matière, et sans le droit d'accès
     l'écran suivant ne sait pas s'il doit montrer le mur. Un échec pose donc sa
     clé et laisse l'écran dans l'état précédent, au lieu d'en afficher une
     moitié. (La différence avec les cartes de l'espace parent, où une
     statistique perdue n'emporte pas la carte, est voulue : là-bas le chiffre
     est secondaire, ici il EST l'écran.)
     */
    /**
     L'ACCUEIL EST TOUT OU RIEN, donc il est ce qu'on propose de refaire.

     Quatre appels en parallèle, un seul `run` : si le réseau manque, l'écran
     n'a ni exercice du jour, ni matières, ni reprise de lecture. C'est le seul
     geste à offrir — et c'est un geste, pas une boucle.
     */
    public private(set) var homeFailedOffline = false

    public func loadHome() async {
        let chargé = await run {
            async let access = self.gateway.accessState()
            async let subjects = self.gateway.subjects()
            async let daily = self.gateway.dailyExercise(childId: self.child.id)
            async let resume = self.gateway.resumeReading(
                childId: self.child.id, levelCode: self.child.levelCode, locale: self.locale)
            let (a, s, d, r) = try await (access, subjects, daily, resume)
            self.access = a
            self.subjects = s
            self.daily = d
            self.resume = r
        }
        homeFailedOffline = !chargé && isOffline
    }

    /// Le libellé d'une matière, par son code. Vide si la matière n'est pas (ou
    /// pas encore) connue : l'écran écrit alors « Questions de  » plutôt que le
    /// code brut d'une table.
    public func subjectName(_ code: String?) -> String {
        guard let code, let subject = subjects.first(where: { $0.code == code }) else {
            return ""
        }
        return subject.name(locale)
    }

    // ------------------------------------------------------- le choix de matière

    /**
     OUVRIR LE CHOIX D'UNE MATIÈRE — et compter ce qui est réellement jouable.

     Une lecture par matière, plus une pour le positionnement, toutes ENSEMBLE.
     C'est ce que fait le web (`Promise.all` sur trois matières), et c'est la
     seule façon de savoir ce qui existe AU NIVEAU DE L'ENFANT : la base filtre
     par niveau, par statut de publication et par fenêtre de publication, et
     aucun de ces trois filtres n'est refait ici.

     `subjectCode` vient des pastilles « Mes matières » de l'accueil : l'enfant
     qui vient de toucher « Français » ne doit pas rechoisir sa matière. Le test
     de positionnement reste proposé dans les deux cas — il ne dépend d'aucune
     matière, et un enfant qui arrive doit pouvoir le trouver.

     LE DROIT D'ACCÈS N'EST PAS DÉCIDÉ ICI : `access_state` a déjà répondu à
     l'accueil, et c'est `start_attempt_session` qui refuserait de toute façon.
     L'écran s'en sert pour ne pas promettre une série qu'il ne peut pas tenir.
     */
    public func openChooser(subjectCode: String? = nil) async {
        showsChooser = true
        chooser = nil
        infoKey = nil

        let gateway = self.gateway
        let level = child.levelCode
        let locale = self.locale
        var wanted = subjects
        if let subjectCode {
            wanted = wanted.filter { $0.code == subjectCode }
        }

        await run {
            // Les matières n'ont pas encore été lues (entrée directe sur cet
            // écran) : on les lit d'abord, sinon il n'y aurait rien à compter.
            if wanted.isEmpty {
                let all = try await gateway.subjects()
                self.subjects = all
                wanted = subjectCode.map { code in all.filter { $0.code == code } } ?? all
            }

            async let placement = gateway.exercises(
                levelCode: level, subjectCode: nil, textId: nil, types: [.positioning],
                locale: locale)

            let counts = try await withThrowingTaskGroup(of: (String, Int).self) { group in
                for subject in wanted {
                    let code = subject.code
                    group.addTask {
                        let list = try await gateway.exercises(
                            levelCode: level, subjectCode: code, textId: nil,
                            types: [.reformulation, .comprehension], locale: locale)
                        return (code, list.count)
                    }
                }
                var found: [String: Int] = [:]
                for try await (code, count) in group { found[code] = count }
                return found
            }

            let positioning = try await placement
            self.chooser = PracticeChooser(
                offers: wanted.map { SubjectOffer(subject: $0, count: counts[$0.code] ?? 0) },
                placementAvailable: !positioning.isEmpty,
                filteredTo: subjectCode)
        }
    }

    /// Refermer le choix : on revient à l'accueil, sans rien relire — l'accueil
    /// n'a pas bougé pendant qu'on regardait la liste.
    public func closeChooser() {
        showsChooser = false
        chooser = nil
    }

    // ------------------------------------------------------------- la série

    /**
     OUVRIR UNE SÉRIE : un appel, et la base décide de tout.

     `start_attempt_session` vérifie que l'enfant appartient au compte, vérifie
     le droit d'accès, lit le niveau dans `children.level_code` et pose la date
     sur l'heure applicative. Rien de cela n'est refait ici.

     OL010 — « profil inconnu ou hors de ce compte » — n'est pas un message
     d'erreur à afficher sur un écran d'exercices : c'est que le profil a
     disparu depuis que cet appareil l'a choisi (supprimé sur un autre
     appareil). La bonne suite est de retourner à « qui joue ? », et c'est
     l'appelant qui le fait — ce n'est pas une règle, c'est une navigation.
     */
    public func startSeries(
        kind: AttemptSessionKind, subjectCode: String?, textId: String? = nil
    ) async -> Bool {
        var opened: String?
        let called = await run {
            opened = try await self.gateway.startSession(
                childId: self.child.id, kind: kind, subjectCode: subjectCode, textId: textId)
        }
        guard called, let opened else { return false }
        await openSeries(id: opened)
        return true
    }

    /// Le profil a disparu depuis que cet appareil l'a choisi : l'appelant doit
    /// ramener à « qui joue ? ».
    public var childIsGone: Bool { errorKey == "error.OL010" }

    /**
     LIRE LA SÉRIE, ET LA RELIRE APRÈS CHAQUE RÉPONSE.

     UNE SEULE LECTURE depuis le lot « la série se lit par une fonction » :
     `practice_session_view` rend la ligne de la série, ses questions publiées,
     leur état et celle qui est en cours. C'étaient trois lectures et trois
     conclusions tirées ici ; les conclusions sont parties en SQL.

     L'état n'est JAMAIS gardé entre deux réponses — c'est la règle de
     `docs/ios/parite.md`, et la tentation inverse est nommée là-bas : « sur
     iOS, la tentation sera de garder la série en mémoire : c'est exactement ce
     qu'il ne faut pas faire ».
     */
    public func openSeries(id: String) async {
        stage = .loading
        series = nil
        let read = await run {
            self.series = try await self.gateway.practiceSeries(id: id, locale: self.locale)
        }
        guard read, let series else {
            /*
              UNE SÉRIE REFUSÉE EST UNE SÉRIE INTROUVABLE, PAS UN PROFIL PERDU.

              La fonction refuse par `OL010` la série d'une autre famille comme
              une série inexistante — c'est voulu, on ne distingue pas les deux.
              Mais `childIsGone` lit ce même code pour renvoyer à « qui joue ? » :
              sans cette traduction, une série devinée aurait fait sortir
              l'enfant de son profil. L'écran dit donc « introuvable », comme le
              `notFound()` du web.
            */
            let key = errorKey == "error.OL010" ? "error.notFound" : errorKey
            stage = .failed(key ?? OverlearnErrorKeys.generic)
            return
        }
        await showNext(in: series)
    }

    /**
     RÉPONDRE — et c'est la base qui dit ce qui s'est passé.

     Le client envoie le CHOIX COCHÉ, jamais « j'ai bon ». Trois réponses
     possibles, et elles ne se devinent pas :

       - `skipped` : la question a été retirée pendant la série. Message neutre,
         et on passe à la suivante. Une question sautée n'entre dans aucun
         chiffre ;
       - réglée (trouvée, ou essais épuisés) : on montre le retour sur la
         réponse — verdict, bonne réponse, explication ;
       - encore ouverte : on reste sur la question, on annonce l'erreur et le
         nombre d'essais restants, et SURTOUT PAS l'explication — la donner ici
         rendrait le second essai sans objet.

     Le choix vide est refusé AVANT l'appel, et ce n'est pas une règle : c'est de
     la saisie. L'envoyer ferait compter un essai pour rien.
     */
    public func answer(exerciseId: String, choiceId: String) async {
        guard let series else { return }
        guard !choiceId.isEmpty else {
            post(error: "practice.choose.answer")
            return
        }

        var outcome: AttemptOutcome?
        let called = await run {
            outcome = try await self.gateway.recordAttempt(
                sessionId: series.session.id, exerciseId: exerciseId, choiceId: choiceId,
                elapsedMs: self.elapsedSinceQuestionShown())
        }
        guard called, let outcome else { return }

        // LA SÉRIE EST RELUE : c'est la base qui dit si la question est réglée,
        // et non l'arithmétique du retour.
        guard let refreshed = await reloadSeries(for: series) else { return }
        self.series = refreshed

        if outcome.wasSkipped {
            post(info: "practice.skipped")
            await showNext(in: refreshed)
            return
        }

        guard let answered = refreshed.item(id: exerciseId) else {
            await showNext(in: refreshed)
            return
        }

        if answered.settled {
            // LA BONNE RÉPONSE EST DITE, et au même moment que l'explication.
            // Elle vient de `settled_exercise_answer`, qui ne répond que sur une
            // question déjà réglée : un essai restant, et la base rend `null`.
            var correctChoiceId: String?
            _ = await run {
                correctChoiceId = try await self.gateway.settledAnswer(
                    sessionId: refreshed.session.id, exerciseId: exerciseId)
            }
            let label = answered.exercise.choices.first { $0.id == correctChoiceId }?.label
            stage = .feedback(
                PracticeFeedback(
                    exercise: answered.exercise,
                    wasCorrect: outcome.isCorrect,
                    correctLabel: label,
                    hasNext: refreshed.current != nil))
        } else {
            stage = .question(answered.exercise, triesLeft: outcome.triesLeft)
            questionShownAt = clock()
        }
    }

    /// Après le retour sur la réponse : la suite, ou la fin. L'état est relu —
    /// il a pu changer ailleurs pendant la lecture de l'explication.
    public func continueAfterFeedback() async {
        guard let series else { return }
        guard let refreshed = await reloadSeries(for: series) else { return }
        self.series = refreshed
        await showNext(in: refreshed)
    }

    /**
     TERMINER — et arrêter en cours de route mène AU MÊME ÉCRAN DE FIN.

     La recette du 11 novembre 2026 avait relevé l'inverse sur le web :
     « Terminer » au milieu d'une série renvoyait sur « Mes progrès », sans
     récapitulatif ni félicitations. L'enfant qui s'arrête à la troisième
     question sur cinq a quand même travaillé trois questions, et il ne
     l'apprenait nulle part.

     La date de fin est posée PAR LA BASE, sur l'heure applicative.
     */
    public func endSeries() async {
        guard let series else { return }
        let closed = await run { try await self.gateway.endSession(id: series.session.id) }
        guard closed else { return }
        // La ligne est relue pour que `sessionEnded` dise la vérité de la base,
        // et non ce que l'appel croit avoir fait.
        await loadSummary(for: series, forceEnded: true)
    }

    /**
     REVENIR À L'ACCUEIL — et refermer la série si elle est encore ouverte.

     Quitter l'écran de fin sans clore la série laisserait `ended_at` nul, donc
     une série qui compte encore le temps passé et que `close_abandoned_sessions`
     devrait balayer plus tard. On ferme ici, et la base pose la date sur
     l'heure applicative.

     Un échec de la fermeture ne retient PAS l'enfant sur cet écran : la clé est
     posée, l'accueil se recharge, et la série abandonnée sera close en base par
     l'entretien. Le garder prisonnier d'un écran de fin à cause d'un réseau
     serait pire.
     */
    public func returnHome() async {
        if let series, !series.session.hasEnded {
            _ = await run { try await self.gateway.endSession(id: series.session.id) }
        }
        stage = nil
        self.series = nil
        questionShownAt = nil
        infoKey = nil
        // On rentre à l'ACCUEIL, et pas sur l'écran de choix d'où la série est
        // peut-être partie : c'est ce que dit le bouton, et c'est ce que fait
        // « Retour à l'accueil » sur le web.
        closeChooser()
        await loadHome()
    }

    /// Quitter une série par un onglet : l'écran change tout de suite, et la
    /// base apprend la fin sans faire attendre l'enfant. Un envoi qui
    /// échoue ne se dit pas : les réponses, elles, sont déjà enregistrées.
    public func leaveSeries() {
        if let series, !series.session.hasEnded {
            let gateway = self.gateway
            let id = series.session.id
            Task { _ = try? await gateway.endSession(id: id) }
        }
        stage = nil
        series = nil
        questionShownAt = nil
        infoKey = nil
        closeChooser()
    }

    // ---------------------------------------------------------------- outils

    /// La suite : une question, ou la fin de série avec ses chiffres.
    private func showNext(in series: PracticeSeries) async {
        if let next = series.current, !series.session.hasEnded {
            stage = .question(next.exercise, triesLeft: nil)
            questionShownAt = clock()
            return
        }
        await loadSummary(for: series, forceEnded: series.session.hasEnded)
    }

    /**
     LES CHIFFRES DE LA FIN VIENNENT DE LA BASE, pas de cet écran.

     `child_metrics(p_child_id, p_session_id)` compte par QUESTION, et c'est la
     MÊME fonction que la progression du parent : deux arithmétiques pour une
     même réalité est précisément le défaut qu'elle a corrigé (revue de la phase
     D, point 15).

     Une lecture ratée ne fait pas disparaître l'écran de fin : l'enfant a
     travaillé, il voit sa page de fin, avec des chiffres à zéro et le refus
     affiché. Cacher la page serait lui retirer son travail à cause d'un réseau.
     */
    private func loadSummary(for series: PracticeSeries, forceEnded: Bool) async {
        var metrics = ChildMetrics(bySubject: [:])
        _ = await run {
            metrics = try await self.gateway.metrics(
                childId: self.child.id, sessionId: series.session.id)
        }
        /*
          LES BADGES DE LA SÉRIE, ET LE SILENCE S'ILS MANQUENT.

          La date de début vient de la base (`attempt_sessions.started_at`), et
          c'est elle qui borne la demande. Sans date — une série d'avant ce
          décodage, ou une lecture partielle — on ne demande rien plutôt que de
          montrer les badges de toute la semaine comme s'ils venaient d'être
          gagnés.

          Un échec ne pose AUCUNE clé : `try?` est délibéré. La page de fin
          appartient au travail de l'enfant ; un refus sur une pastille n'a pas
          à la couvrir d'un message rouge.
        */
        var badges: [ChildBadge] = []
        if let startedAt = series.session.startedAt {
            badges =
                (try? await gateway.badgesEarned(
                    childId: child.id, since: startedAt, locale: locale)) ?? []
        }
        stage = .finished(
            PracticeSummary(
                metrics: metrics,
                isPlacement: series.session.kind == .placement,
                sessionEnded: forceEnded || series.session.hasEnded,
                badges: badges))
        questionShownAt = nil
    }

    /**
     LA SÉRIE RELUE, EN ENTIER.

     Les questions aussi, et pas seulement l'état : une question dépubliée
     pendant la série sort de la liste rendue par la fonction, et l'écran doit
     la voir sortir. Avant, les questions étaient gardées de la première
     lecture et seul l'état était relu — l'enfant pouvait rester devant une
     question qu'Aïda venait de retirer, jusqu'à ce que `record_attempt` la
     saute pour lui.

     `nil` quand la lecture a échoué : la clé est déjà posée, et l'écran garde
     ce qu'il montrait.
     */
    private func reloadSeries(for series: PracticeSeries) async -> PracticeSeries? {
        var fresh: PracticeSeries?
        let read = await run {
            fresh = try await self.gateway.practiceSeries(
                id: series.session.id, locale: self.locale)
        }
        guard read else { return nil }
        return fresh
    }

    /**
     LE TEMPS PASSÉ SUR LA QUESTION, et ce qu'il n'est pas.

     Il part en base dans `p_client_elapsed_ms`, qui ne sert qu'au confort de
     lecture du parent et qui est BORNÉ LÀ-BAS. Il n'accorde rien, ne note rien,
     n'ouvre rien. C'est la seule raison pour laquelle une horloge locale a le
     droit d'être lue ici — et `nil` est une réponse acceptable : la base s'en
     passe.
     */
    private func elapsedSinceQuestionShown() -> Int? {
        guard let questionShownAt else { return nil }
        let seconds = clock().timeIntervalSince(questionShownAt)
        guard seconds > 0, seconds.isFinite else { return nil }
        return Int((seconds * 1000).rounded())
    }

    private func post(error key: String) {
        errorKey = key
        infoKey = nil
        messageTick += 1
    }

    private func post(info key: String) {
        infoKey = key
        errorKey = nil
        messageTick += 1
    }

    /// Un appel, son drapeau de travail, et la traduction de son refus en clé.
    ///
    /// Même forme que `ParentStore.run`, et pour les mêmes raisons : un second
    /// appui pendant qu'un appel est en vol rend `false` SANS poser de clé —
    /// tous les boutons qui mènent ici sont `.disabled(isWorking)`, et le
    /// premier appel posera son propre message.
    @discardableResult
    private func run(_ body: () async throws -> Void) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await body()
            // Ce qui a réussi efface le refus précédent, et rien d'autre.
            errorKey = nil
            // Le drapeau de panne appartient au DERNIER appel : le garder levé
            // ferait proposer de refaire ce qui vient de réussir.
            isOffline = false
            return true
        } catch let failure as OverlearnRequestFailure {
            errorKey = failure.errorKey
            isOffline = failure.isOffline
            messageTick += 1
            #if DEBUG
                lastDiagnostic = failure.diagnostic
            #endif
            return false
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            isOffline = false
            messageTick += 1
            return false
        } catch {
            #if DEBUG
                OverlearnLog.failure(
                    call: "ChildStore.run", code: nil,
                    message: "erreur non enveloppée : \(String(describing: type(of: error)))")
            #endif
            errorKey = OverlearnErrorKeys.generic
            messageTick += 1
            return false
        }
    }
}
