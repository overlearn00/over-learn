import Foundation
import Testing
import os

@testable import OverlearnKit

/**
 LE MODÈLE DU MODE ENFANT, SANS RÉSEAU.

 Même intention que `ParentStoreTests` : la question n'est pas « est-ce que ça
 marche » mais « est-ce que le client s'abstient de décider ». Ce qu'un écran
 d'exercices pourrait être tenté de reprendre à la base est précisément ce qui
 est vérifié ici — la justesse d'une réponse, le compte des essais, le moment où
 l'explication se montre, le score de fin, le droit d'ouvrir une série.

 La passerelle factice ENREGISTRE ce qu'on lui envoie : plusieurs tests ne
 regardent pas le résultat affiché mais l'appel émis, parce que c'est là que se
 voit une règle reprise en douce.
 */
private final class FakeChildGateway: ChildGateway, @unchecked Sendable {
    // ------------------------------------------------------- ce que la base rend
    var accessValue = AccessState(hasAccess: true, status: "trialing")
    var subjectsValue: [Subject] = [
        Subject(code: "francais", label: ["fr": "Français"], shortLabel: ["fr": "Français"])
    ]
    var dailyValue = DailyExercise(
        available: true, doneToday: false, subjectCode: "francais", itemCount: 3, minutes: 5)
    var exercisesValue: [Exercise] = [
        Exercise(
            id: "ex-1", type: .reformulation, subjectCode: "francais", prompt: "Consigne 1",
            explanation: "Explication 1",
            choices: [ExerciseChoice(id: "a", label: "A"), ExerciseChoice(id: "b", label: "B")]),
        Exercise(
            id: "ex-2", type: .comprehension, subjectCode: "francais", prompt: "Consigne 2",
            explanation: "Explication 2",
            choices: [ExerciseChoice(id: "a", label: "A"), ExerciseChoice(id: "b", label: "B")]),
    ]
    var sessionValue: AttemptSession? = AttemptSession(
        id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
        levelCode: "cm1")
    var stateValue = FakeSeriesState()
    var settledAnswerValue: String?
    var metricsValue = ChildMetrics(
        bySubject: [:], exercisesAttempted: 2, solved: 2)
    var outcomeValue = AttemptOutcome(
        isCorrect: true, triesLeft: 1, outcome: "answered", autoSkipped: false)
    var startedSessionId = "serie-1"
    /// Pour forcer la question que la BASE désigne, même si ce n'est pas la
    /// première non réglée : c'est elle qui décide, pas l'app.
    var currentOverride: String?
    var lastSeriesLocale: OverlearnLocale?

    // ----------------------------------------------------- de quoi faire échouer
    var failure: OverlearnRequestFailure?
    var startFailure: OverlearnRequestFailure?
    var metricsFailure: OverlearnRequestFailure?
    var endFailure: OverlearnRequestFailure?

    // --------------------------------------------- ce que le modèle a vraiment fait
    var lastAttempt: (sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?)?
    /// Ce que `start_attempt_session` a reçu, texte compris : « Passer aux
    /// questions » doit rattacher la série au texte lu, et une série ouverte
    /// sans texte n'est pas la même série.
    var lastStartTextId: String??
    var lastStart: (childId: String, kind: AttemptSessionKind, subjectCode: String?)?
    var lastExercisesQuery: (levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType])?
    var lastSettledQuery: (sessionId: String, exerciseId: String)?
    var stateCalls = 0
    var settledCalls = 0
    var endCalls = 0
    var metricsCalls = 0

    private func check() throws {
        if let failure { throw failure }
    }

    func accessState() async throws -> AccessState {
        try check()
        return accessValue
    }
    func subjects() async throws -> [Subject] {
        try check()
        return subjectsValue
    }
    func dailyExercise(childId: String) async throws -> DailyExercise {
        try check()
        return dailyValue
    }
    /// Ce que la base rend par MATIÈRE, quand le test le précise. Sans entrée,
    /// c'est `exercisesValue` : le cas ordinaire d'une série.
    var exercisesBySubject: [String: [Exercise]] = [:]
    /// Les exercices de positionnement publiés pour ce niveau.
    var positioningValue: [Exercise] = []
    var exercisesQueries: [(subjectCode: String?, types: [ExerciseType])] = []
    /**
     LE JOURNAL DES APPELS EST PROTÉGÉ, parce que les appels sont CONCURRENTS.

     `openChooser` interroge les matières dans un `withThrowingTaskGroup`, et le
     test de positionnement à part : plusieurs tâches écrivaient donc dans ce
     tableau en même temps, sans verrou. Les épreuves passaient par chance —
     jusqu'à ce que trois tests ajoutés ailleurs changent l'ordonnancement et
     fassent perdre un appel en chemin. Une doublure `@unchecked Sendable` qui
     ment sur ce point fait échouer des épreuves qui n'ont rien à se reprocher,
     et ferait hurler le détecteur de courses.
     */
    private let journal = OSAllocatedUnfairLock<Void>(initialState: ())

    func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise] {
        try check()
        journal.withLock {
            lastExercisesQuery = (levelCode, subjectCode, textId, types)
            exercisesQueries.append((subjectCode, types))
        }
        if types == [.positioning] { return positioningValue }
        if let subjectCode, let listed = exercisesBySubject[subjectCode] { return listed }
        return exercisesValue
    }
    func session(id: String) async throws -> AttemptSession? {
        try check()
        return sessionValue
    }
    /**
     LA SÉRIE, COMME `practice_session_view` LA REND.

     L'imitation conclut — réglée, en cours — parce que c'est la BASE qui
     conclut depuis la migration `20261209120000`. Si cette fausse passerelle
     se contentait de rendre des faits, les épreuves du modèle vérifieraient une
     dérivation que le modèle ne fait plus.
     */
    func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries {
        try check()
        stateCalls += 1
        let maxTries = stateValue.maxTries
        let items = exercisesValue.map { exercise -> PracticeItem in
            let etat = stateValue.items.first { $0.exerciseId == exercise.id }
            let tries = etat?.tries ?? 0
            let correct = etat?.correct ?? false
            let skipped = etat?.skipped ?? false
            return PracticeItem(
                exercise: exercise, tries: tries, correct: correct, skipped: skipped,
                settled: correct || skipped || tries >= maxTries)
        }
        let session =
            sessionValue
            ?? AttemptSession(
                id: id, childId: "enfant-1", kind: .practice, subjectCode: "francais",
                levelCode: "cm1")
        lastSeriesLocale = locale
        let current =
            currentOverride ?? (session.hasEnded ? nil : items.first { !$0.settled }?.exercise.id)
        return PracticeSeries(
            session: session, maxTries: maxTries, items: items,
            settledCount: items.filter(\.settled).count, currentExerciseId: current)
    }
    func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
        try check()
        settledCalls += 1
        lastSettledQuery = (sessionId, exerciseId)
        return settledAnswerValue
    }
    func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
        metricsCalls += 1
        if let metricsFailure { throw metricsFailure }
        return metricsValue
    }
    func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
    ) async throws -> String {
        lastStart = (childId, kind, subjectCode)
        lastStartTextId = .some(textId)
        if let startFailure { throw startFailure }
        try check()
        return startedSessionId
    }

    // ---------------------------------------------- les récompenses (phase I5)
    // `ChildStore` ne les lit pas : c'est `RewardsStore` qui le fait, et il a
    // sa propre doublure. Elles existent ici parce que la passerelle est UNE.
    func streak(childId: String) async throws -> Int {
        try check()
        return 0
    }
    func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] {
        try check()
        return []
    }
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
        try check()
        return []
    }
    func avatarShapes() async throws -> [String: String] {
        try check()
        return [:]
    }
    func avatarItems(childId: String, locale: OverlearnLocale) async throws -> [AvatarItem] {
        try check()
        return []
    }
    func avatarChoice(childId: String) async throws -> AvatarChoice {
        try check()
        return AvatarChoice()
    }
    func avatarMessage(childId: String) async throws -> AvatarMessage {
        try check()
        return .neutral
    }
    func saveAvatar(childId: String, choice: AvatarChoice) async throws {
        try check()
    }
    func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome {
        lastAttempt = (sessionId, exerciseId, choiceId, elapsedMs)
        try check()
        return outcomeValue
    }
    /// Les badges tombés pendant la série, et la date demandée.
    var earnedValue: [ChildBadge] = []
    var earnedSince: [Date] = []
    var failEarned = false

    func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge] {
        earnedSince.append(since)
        if failEarned { throw OverlearnRequestFailure(errorKey: "error.network") }
        return earnedValue
    }
    // ------------------------------------------------- la lecture (phase I4)
    // `ChildStore` ne lit pas de ressource : c'est `ReadingStore` qui le fait,
    // et il a sa propre doublure. Ces méthodes existent ici parce que la
    // passerelle est UNE, et elles crient si l'entraînement les appelle.
    var libraryValue: [LibraryEntry] = []
    var pagesValue: [ResourcePage] = []
    /// Ce que `resume_reading` rend, et le niveau avec lequel on l'a appelée —
    /// l'accueil doit passer celui de l'enfant, pas un autre.
    var resumeValue: [LibraryEntry] = []
    var resumeLevels: [String] = []

    func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] {
        try check()
        return libraryValue
    }
    func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] {
        try check()
        resumeLevels.append(levelCode)
        return resumeValue
    }
    func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail? {
        try check()
        return ResourceDetail(pages: pagesValue, illustration: nil)
    }
    func illustrationBytes(path: String) async throws -> Data {
        try check()
        return Data()
    }
    func readingPreferences(childId: String) async throws -> ReadingPreferences {
        try check()
        return .fallback
    }
    func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws {
        try check()
    }
    func saveReadingPreferences(childId: String, preferences: ReadingPreferences) async throws {
        try check()
    }

    func endSession(id: String) async throws {
        endCalls += 1
        if let endFailure { throw endFailure }
    }
}

/// Ce qu'une question porte en base, tel que l'imitation le décrit. Ce n'est
/// PAS un modèle de l'app : plus aucun écran ne lit l'état brut d'une série.
struct FakeItem: Sendable {
    let exerciseId: String
    var tries = 0
    var correct = false
    var skipped = false
}

/// L'état d'une série du point de vue du serveur imité : le plafond d'essais
/// d'`app_settings`, et ce qui a été répondu.
struct FakeSeriesState: Sendable {
    var maxTries = 2
    var items: [FakeItem] = []
}

@MainActor
@Suite("Modèle du mode enfant")
struct ChildStoreTests {
    private let child = ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1")

    private func store(
        _ gateway: FakeChildGateway, clock: @escaping @Sendable () -> Date = { Date() }
    ) -> ChildStore {
        ChildStore(gateway: gateway, child: child, locale: .fr, clock: clock)
    }

    /// Ce que la base aurait à conclure : des essais sur une question, et le
    /// plafond en vigueur.
    private func state(_ maxTries: Int = 2, _ items: [FakeItem] = []) -> FakeSeriesState {
        FakeSeriesState(maxTries: maxTries, items: items)
    }

    // --------------------------------------------------------------- l'accueil

    @Test("l'accueil lit l'exercice du jour, il ne le choisit pas")
    func homeReadsDaily() async {
        let gateway = FakeChildGateway()
        gateway.dailyValue = DailyExercise(
            available: true, doneToday: true, subjectCode: "francais", itemCount: 4, minutes: 7)
        let store = store(gateway)
        await store.loadHome()
        // « déjà fait aujourd'hui » vient du jour de la FAMILLE, dans son
        // fuseau et sur l'heure applicative : rien qu'un client puisse calculer.
        #expect(store.daily?.doneToday == true)
        #expect(store.daily?.itemCount == 4)
        #expect(store.errorKey == nil)
    }

    @Test("une matière inconnue ne fait pas écrire le code d'une table à l'écran")
    func unknownSubjectName() async {
        let gateway = FakeChildGateway()
        gateway.subjectsValue = []
        let store = store(gateway)
        await store.loadHome()
        #expect(store.subjectName("francais").isEmpty)
        #expect(store.subjectName(nil).isEmpty)
    }

    @Test("un refus de lecture pose une CLÉ, jamais une phrase")
    func homeFailureIsAKey() async {
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL002")
        let store = store(gateway)
        await store.loadHome()
        #expect(store.errorKey == "error.OL002")
        #expect(store.daily == nil)
    }

    @Test("« Reprendre » vient de la base, avec le niveau de l'enfant")
    func homeReadsResume() async {
        let gateway = FakeChildGateway()
        gateway.resumeValue = [
            LibraryEntry(
                resourceId: "res-1", resourceType: .text, slug: "la-foret",
                title: "La forêt", summary: "", subjectCode: "francais", levelCode: "cm1",
                pagesTotal: 4, pagesRead: 2, lastPage: 2, completed: false)
        ]
        let store = store(gateway)
        await store.loadHome()
        #expect(store.resume.count == 1)
        #expect(store.resume.first?.lastPage == 2)
        // LE NIVEAU PASSÉ EST CELUI DE L'ENFANT, et pas un niveau deviné :
        // c'est lui qui servira à compter les questions du texte.
        #expect(gateway.resumeLevels == ["cm1"])
    }

    @Test("aucune lecture en cours n'est un ÉTAT, pas une erreur")
    func homeResumeEmpty() async {
        let gateway = FakeChildGateway()
        gateway.resumeValue = []
        let store = store(gateway)
        await store.loadHome()
        #expect(store.resume.isEmpty)
        // L'écran dira « Tu n'as pas de lecture en cours » : rien n'a échoué.
        #expect(store.errorKey == nil)
    }

    @Test("UN PROFIL SUPPRIMÉ EN PLEINE SÉANCE renvoie à « qui joue ? »")
    func homeChildGoneDuringSession() async {
        // Le cas que personne ne regarde : l'enfant lit tranquillement, le
        // parent supprime le profil depuis un autre appareil, et l'accueil se
        // recharge. `resume_reading` lève OL010 comme toutes les fonctions de
        // l'enfant, et l'écran ne doit PAS afficher « réessayez » sur un profil
        // qui n'existe plus — il doit rendre la main au choix du joueur.
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL010")
        let store = store(gateway)
        await store.loadHome()
        #expect(store.errorKey == "error.OL010")
        #expect(store.childIsGone)
    }

    @Test("une panne de réseau sur l'accueil se DIT, et ne vide pas l'écran en silence")
    func homeNetworkFailureSpeaks() async {
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.generic")
        let store = store(gateway)
        await store.loadHome()
        #expect(store.errorKey == "error.generic")
        // Et ce n'est PAS lu comme un profil perdu : une coupure de réseau ne
        // doit jamais faire sortir un enfant de son profil.
        #expect(store.childIsGone == false)
    }

    // ---------------------------------------------------------- ouvrir une série

    @Test("ouvrir une série n'annonce PAS le niveau : la base le lit chez l'enfant")
    func startDoesNotSendLevel() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        _ = await store.startSeries(kind: .practice, subjectCode: "francais")
        #expect(gateway.lastStart?.childId == "enfant-1")
        #expect(gateway.lastStart?.kind == .practice)
        #expect(gateway.lastStart?.subjectCode == "francais")
        // Le niveau n'est PAS un paramètre : ni de l'ouverture, ni de la
        // lecture. `start_attempt_session` le lit chez l'enfant (OL069 refuse
        // un désaccord), et `practice_session_view` le lit sur la série.
        #expect(gateway.lastExercisesQuery == nil)
    }

    @Test("ouvrir une série ne demande PAS la liste des questions : la vue la porte")
    func openSeriesAsksTheViewOnly() async {
        /*
          LE TEST QUI TIENT LE LOT « LA SÉRIE SE LIT PAR UNE FONCTION ».

          Avant, ouvrir une série faisait trois lectures et un filtre de type
          calculé ici : `kind == .placement` donnait `[.positioning]`. Ce filtre
          est dans la fonction SQL. Si une prochaine version revient interroger
          `exercises` pour construire la série, ce test tombe — c'est exactement
          ce qu'il garde.
        */
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .placement, subjectCode: nil,
            levelCode: "cm1")
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        #expect(gateway.stateCalls == 1)
        #expect(gateway.lastExercisesQuery == nil)
        #expect(store.series?.session.kind == .placement)
    }

    @Test("OL010 : le profil a disparu, et c'est une navigation, pas un message d'exercice")
    func childGoneIsSignalled() async {
        let gateway = FakeChildGateway()
        gateway.startFailure = OverlearnRequestFailure(errorKey: "error.OL010")
        let store = store(gateway)
        let opened = await store.startSeries(kind: .practice, subjectCode: "francais")
        #expect(opened == false)
        #expect(store.childIsGone)
        #expect(store.stage == nil)
    }

    @Test("une série devinée est « introuvable », et ne fait pas sortir du profil")
    func guessedSessionIsNotFound() async {
        /*
          La fonction refuse par OL010 la série d'une autre famille comme une
          série inexistante — on ne distingue pas les deux, et c'est voulu. Mais
          `childIsGone` lit ce même code pour renvoyer à « qui joue ? » : sans
          traduction, une série devinée aurait éjecté l'enfant de son profil.
        */
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.OL010")
        let store = store(gateway)
        await store.openSeries(id: "serie-devinee")
        #expect(store.stage == .failed("error.notFound"))
        #expect(store.series == nil)
    }

    @Test("la question posée est celle que la BASE désigne, pas la première non réglée")
    func questionFollowsTheServer() async {
        /*
          La base désigne la deuxième question alors que la première n'est pas
          réglée. L'app suit. Avant ce lot, elle aurait « corrigé » le serveur
          en reprenant la première — et le jour où la fonction SQL choisira
          autrement (une reprise, une révision, un ordre), aucun client n'aura
          à bouger.
        */
        let gateway = FakeChildGateway()
        gateway.currentOverride = "ex-2"
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        #expect(store.stage == .question(gateway.exercisesValue[1], triesLeft: nil))
    }

    @Test("la série est relue EN ENTIER après une réponse, les questions comprises")
    func reloadReadsQuestionsToo() async {
        /*
          Une question dépubliée pendant la série sort de la liste que la
          fonction rend. L'app doit la voir sortir : avant, les questions
          étaient gardées de la première lecture et seul l'état était relu, donc
          l'enfant pouvait rester devant une question qu'Aïda venait de retirer
          jusqu'à ce que `record_attempt` la saute pour lui.
        */
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        #expect(store.series?.total == 2)

        // Aïda dépublie la première question pendant la série.
        gateway.exercisesValue = [gateway.exercisesValue[1]]
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "a")

        #expect(store.series?.total == 1)
        #expect(store.series?.item(id: "ex-1") == nil)
    }

    @Test("la langue demandée est celle du modèle : la base traduit, l'app ne devine pas")
    func viewIsReadInTheStoreLocale() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        #expect(gateway.lastSeriesLocale == .fr)
    }

    @Test("la première question posée est celle que la base n'a pas réglée")
    func firstQuestionComesFromState() async {
        let gateway = FakeChildGateway()
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        guard case .question(let exercise, let triesLeft) = store.stage else {
            Issue.record("attendu une question, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(exercise.id == "ex-2")
        // Aucun essai ne vient d'échouer : rien à annoncer.
        #expect(triesLeft == nil)
    }

    // ------------------------------------------------------------------ répondre

    @Test("le client envoie le CHOIX COCHÉ, jamais un verdict")
    func answerSendsTheChoice() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "b")
        #expect(gateway.lastAttempt?.sessionId == "serie-1")
        #expect(gateway.lastAttempt?.exerciseId == "ex-1")
        #expect(gateway.lastAttempt?.choiceId == "b")
    }

    @Test("un choix vide est refusé AVANT l'appel : un essai ne se perd pas")
    func emptyChoiceIsRefusedLocally() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        await store.answer(exerciseId: "ex-1", choiceId: "")
        #expect(gateway.lastAttempt == nil)
        #expect(store.errorKey == "practice.choose.answer")
    }

    @Test("l'état est RELU après chaque réponse, il n'est jamais déduit")
    func stateIsReReadAfterEachAnswer() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        let apresOuverture = gateway.stateCalls
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "a")
        // Une lecture de plus, au minimum : c'est la base qui dit où on en est,
        // et non l'arithmétique du retour de `record_attempt`.
        #expect(gateway.stateCalls > apresOuverture)
    }

    @Test("question réglée : verdict, bonne réponse et explication arrivent ENSEMBLE")
    func settledShowsFeedback() async {
        let gateway = FakeChildGateway()
        gateway.settledAnswerValue = "b"
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        gateway.outcomeValue = AttemptOutcome(
            isCorrect: false, triesLeft: 0, outcome: "answered")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", tries: 2)])
        await store.answer(exerciseId: "ex-1", choiceId: "a")

        guard case .feedback(let feedback) = store.stage else {
            Issue.record("attendu un retour, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(feedback.exercise.id == "ex-1")
        #expect(feedback.wasCorrect == false)
        // Le libellé vient de `settled_exercise_answer`, interrogée sur CETTE
        // série et CETTE question : aucune colonne n'est lue.
        #expect(feedback.correctLabel == "B")
        #expect(gateway.lastSettledQuery?.sessionId == "serie-1")
        #expect(gateway.lastSettledQuery?.exerciseId == "ex-1")
        #expect(feedback.hasNext)
    }

    @Test("un essai reste : on garde la question, et SURTOUT PAS l'explication")
    func remainingTryKeepsTheQuestion() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        gateway.outcomeValue = AttemptOutcome(
            isCorrect: false, triesLeft: 1, outcome: "answered")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", tries: 1)])
        await store.answer(exerciseId: "ex-1", choiceId: "a")

        guard case .question(let exercise, let triesLeft) = store.stage else {
            Issue.record("attendu la question, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(exercise.id == "ex-1")
        #expect(triesLeft == 1)
        // L'explication donnée au premier essai raté rendrait le second sans
        // objet : la bonne réponse n'est donc même pas demandée.
        #expect(gateway.settledCalls == 0)
    }

    @Test("la bonne réponse refusée par la base n'est pas remplacée par une devinette")
    func noCorrectLabelWhenBaseRefuses() async {
        let gateway = FakeChildGateway()
        gateway.settledAnswerValue = nil
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        gateway.outcomeValue = AttemptOutcome(isCorrect: true, triesLeft: 1, outcome: "answered")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "b")

        guard case .feedback(let feedback) = store.stage else {
            Issue.record("attendu un retour, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(feedback.correctLabel == nil)
    }

    @Test("question retirée en cours de série : message NEUTRE, et on passe à la suivante")
    func skippedIsNeutral() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        gateway.outcomeValue = AttemptOutcome(
            isCorrect: false, triesLeft: 0, outcome: "skipped", autoSkipped: true)
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", skipped: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "a")

        // Ce n'est ni une panne ni une faute de l'enfant : une information, et
        // pas une erreur.
        #expect(store.infoKey == "practice.skipped")
        #expect(store.errorKey == nil)
        guard case .question(let exercise, _) = store.stage else {
            Issue.record("attendu la question suivante, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(exercise.id == "ex-2")
    }

    @Test("le temps envoyé est celui de l'horloge injectée, et il ne décide de rien")
    func elapsedComesFromTheClock() async {
        let gateway = FakeChildGateway()
        // Une horloge qui avance de 3 s entre la pose de la question et la
        // réponse. Ce nombre part en base comme un indice de confort pour le
        // parent, borné là-bas.
        let instants = [
            Date(timeIntervalSince1970: 100),
            Date(timeIntervalSince1970: 103),
            Date(timeIntervalSince1970: 103),
        ]
        let index = Counter()
        let store = store(gateway, clock: { instants[min(index.next(), instants.count - 1)] })
        await store.openSeries(id: "serie-1")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        await store.answer(exerciseId: "ex-1", choiceId: "b")
        #expect(gateway.lastAttempt?.elapsedMs == 3_000)
    }

    // --------------------------------------------------------------- la fin

    @Test("tout réglé : l'écran de fin, avec les chiffres de la BASE")
    func finishedUsesBaseMetrics() async {
        let gateway = FakeChildGateway()
        gateway.stateValue = state(
            2,
            [
                FakeItem(exerciseId: "ex-1", correct: true),
                FakeItem(exerciseId: "ex-2", correct: true),
            ])
        gateway.metricsValue = ChildMetrics(bySubject: [:], exercisesAttempted: 2, solved: 2)
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(summary.metrics.solved == 2)
        #expect(summary.metrics.isPerfect)
        #expect(summary.isPlacement == false)
        #expect(gateway.metricsCalls == 1)
    }

    @Test("les badges de la fin sont demandés DEPUIS le début de la série")
    func finishedAsksBadgesSinceStart() async {
        let début = Date(timeIntervalSince1970: 1_765_000_000)
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
            levelCode: "cm1", startedAt: début)
        gateway.stateValue = state(
            2,
            [
                FakeItem(exerciseId: "ex-1", correct: true),
                FakeItem(exerciseId: "ex-2", correct: true),
            ])
        gateway.earnedValue = [
            ChildBadge(
                code: "dix-sur-dix", label: "Dix sur dix", description: "",
                iconName: "target", isEarned: true, awardedAt: début.addingTimeInterval(60))
        ]
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(summary.badges.map(\.code) == ["dix-sur-dix"])
        // LA BORNE EST CELLE DE LA BASE : l'heure de l'appareil n'entre pas.
        #expect(gateway.earnedSince == [début])
    }

    @Test("une série sans date de début ne demande AUCUN badge")
    func finishedWithoutStartAsksNothing() async {
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
            levelCode: "cm1")
        gateway.stateValue = state(
            2,
            [
                FakeItem(exerciseId: "ex-1", correct: true),
                FakeItem(exerciseId: "ex-2", correct: true),
            ])
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin")
            return
        }
        // Sans borne, montrer les badges de la semaine comme s'ils venaient
        // d'être gagnés serait un mensonge : on ne demande rien.
        #expect(summary.badges.isEmpty)
        #expect(gateway.earnedSince.isEmpty)
    }

    @Test("un refus sur les badges ne couvre pas la page de fin")
    func finishedBadgesFailureIsSilent() async {
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
            levelCode: "cm1", startedAt: Date(timeIntervalSince1970: 1_765_000_000))
        gateway.stateValue = state(
            2,
            [
                FakeItem(exerciseId: "ex-1", correct: true),
                FakeItem(exerciseId: "ex-2", correct: true),
            ])
        gateway.failEarned = true
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin")
            return
        }
        #expect(summary.badges.isEmpty)
        // L'enfant a travaillé : ses chiffres restent, et aucun message rouge
        // ne vient pour une pastille manquante.
        #expect(summary.metrics.solved == 2)
        #expect(store.errorKey == nil)
    }

    @Test("« Terminer » au milieu d'une série mène AU MÊME écran de fin")
    func endInTheMiddleStillSummarises() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        await store.endSeries()

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin, obtenu \(String(describing: store.stage))")
            return
        }
        // L'enfant qui s'arrête à la première question a travaillé une
        // question, et il doit l'apprendre (recette du 11 novembre 2026).
        #expect(summary.sessionEnded)
        #expect(gateway.endCalls == 1)
    }

    @Test("des chiffres illisibles ne retirent pas à l'enfant sa page de fin")
    func summarySurvivesMetricsFailure() async {
        let gateway = FakeChildGateway()
        gateway.metricsFailure = OverlearnRequestFailure(errorKey: "error.generic")
        gateway.stateValue = state(2, [FakeItem(exerciseId: "ex-1", correct: true)])
        gateway.exercisesValue = [gateway.exercisesValue[0]]
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(summary.metrics.solved == 0)
        #expect(store.errorKey == "error.generic")
    }

    @Test("un test de positionnement se dit tel quel à la fin")
    func placementSummary() async {
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .placement, levelCode: "cm1")
        gateway.exercisesValue = []
        let store = store(gateway)
        await store.openSeries(id: "serie-1")

        guard case .finished(let summary) = store.stage else {
            Issue.record("attendu la fin, obtenu \(String(describing: store.stage))")
            return
        }
        #expect(summary.isPlacement)
    }

    @Test("revenir à l'accueil referme une série laissée ouverte")
    func returnHomeClosesTheSeries() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        await store.returnHome()
        // Sans cette fermeture, `ended_at` resterait nul : la série compterait
        // encore le temps passé jusqu'au balayage de l'entretien.
        #expect(gateway.endCalls == 1)
        #expect(store.stage == nil)
        #expect(store.series == nil)
        #expect(store.daily != nil)
    }

    @Test("une série DÉJÀ close n'est pas refermée une seconde fois")
    func returnHomeDoesNotCloseTwice() async {
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
            levelCode: "cm1", endedAt: Date(timeIntervalSince1970: 10))
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        await store.returnHome()
        #expect(gateway.endCalls == 0)
    }

    // ------------------------------------------------------ le choix de matière

    private func question(_ id: String, _ type: ExerciseType, _ subject: String) -> Exercise {
        Exercise(
            id: id, type: type, subjectCode: subject, prompt: "Consigne", explanation: "",
            choices: [ExerciseChoice(id: "a", label: "A")])
    }

    @Test("le choix compte ce que la BASE publie pour ce niveau, matière par matière")
    func chooserCountsWhatIsPublished() async {
        let gateway = FakeChildGateway()
        gateway.subjectsValue = [
            Subject(code: "francais", label: ["fr": "Français"], shortLabel: ["fr": "Français"]),
            Subject(code: "maths", label: ["fr": "Maths"], shortLabel: ["fr": "Maths"]),
        ]
        gateway.exercisesBySubject = [
            "francais": [question("ex-1", .reformulation, "francais")],
            "maths": [],
        ]
        let store = store(gateway)
        await store.loadHome()
        await store.openChooser()

        #expect(store.showsChooser)
        let offers = try? #require(store.chooser?.offers)
        #expect(offers?.count == 2)
        #expect(offers?.first(where: { $0.id == "francais" })?.isPlayable == true)
        // UNE MATIÈRE VIDE EST MONTRÉE, et elle n'est pas jouable : la cacher
        // laisserait croire qu'elle n'existe pas dans le produit.
        #expect(offers?.first(where: { $0.id == "maths" })?.isPlayable == false)
        #expect(offers?.first(where: { $0.id == "maths" })?.count == 0)
    }

    @Test("le niveau n'est pas choisi par l'écran : c'est celui de l'enfant")
    func chooserAsksForTheChildLevel() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.loadHome()
        await store.openChooser()
        #expect(gateway.lastExercisesQuery?.levelCode == "cm1")
    }

    @Test("le test de positionnement paraît quand la base en publie un, pas avant")
    func placementAppearsOnlyWhenPublished() async {
        let vide = FakeChildGateway()
        let sansTest = store(vide)
        await sansTest.loadHome()
        await sansTest.openChooser()
        #expect(sansTest.chooser?.placementAvailable == false)

        let publie = FakeChildGateway()
        publie.positioningValue = [question("pos-1", .positioning, "francais")]
        let avecTest = store(publie)
        await avecTest.loadHome()
        await avecTest.openChooser()
        #expect(avecTest.chooser?.placementAvailable == true)
        // Et il est demandé À PART, par son type : un exercice de positionnement
        // ne doit jamais tomber dans une série d'entraînement.
        #expect(publie.exercisesQueries.contains { $0.types == [.positioning] })
        #expect(
            publie.exercisesQueries.allSatisfy {
                $0.types == [.positioning] || !$0.types.contains(.positioning)
            })
    }

    @Test("une matière demandée depuis l'accueil n'est pas à rechoisir")
    func chooserKeepsTheRequestedSubject() async {
        let gateway = FakeChildGateway()
        gateway.subjectsValue = [
            Subject(code: "francais", label: ["fr": "Français"]),
            Subject(code: "maths", label: ["fr": "Maths"]),
        ]
        let store = store(gateway)
        await store.loadHome()
        await store.openChooser(subjectCode: "maths")
        #expect(store.chooser?.offers.map(\.id) == ["maths"])
        #expect(store.chooser?.filteredTo == "maths")
    }

    @Test("le test de positionnement ouvre une série de POSITIONNEMENT, sans matière")
    func placementStartsItsOwnKind() async {
        let gateway = FakeChildGateway()
        gateway.sessionValue = AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: .placement, levelCode: "cm1")
        gateway.exercisesValue = []
        let store = store(gateway)
        _ = await store.startSeries(kind: .placement, subjectCode: nil)
        #expect(gateway.lastStart?.kind == .placement)
        #expect(gateway.lastStart?.subjectCode == nil)
    }

    @Test("refermer le choix ne relit rien et ramène à l'accueil")
    func closingTheChooserKeepsTheHome() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.loadHome()
        await store.openChooser()
        store.closeChooser()
        #expect(store.showsChooser == false)
        #expect(store.chooser == nil)
        #expect(store.daily != nil)
    }

    @Test("l'accès fermé est LU, jamais déduit d'une liste vide")
    func accessComesFromTheBase() async {
        let gateway = FakeChildGateway()
        gateway.accessValue = AccessState(hasAccess: false, status: "canceled")
        let store = store(gateway)
        await store.loadHome()
        #expect(store.accessIsClosed)
        // Rien n'est caché pour autant : c'est l'écran qui montre le mur, et
        // `start_attempt_session` qui refuserait de toute façon.
        #expect(store.daily != nil)
    }

    @Test("revenir à l'accueil depuis une série partie du choix referme le choix")
    func returningHomeClosesTheChooser() async {
        let gateway = FakeChildGateway()
        let store = store(gateway)
        await store.loadHome()
        await store.openChooser()
        _ = await store.startSeries(kind: .practice, subjectCode: "francais")
        await store.returnHome()
        #expect(store.showsChooser == false)
        #expect(store.stage == nil)
    }

    @Test("une fermeture qui échoue ne retient pas l'enfant sur l'écran de fin")
    func failedCloseStillLeaves() async {
        let gateway = FakeChildGateway()
        gateway.endFailure = OverlearnRequestFailure(errorKey: "error.generic")
        let store = store(gateway)
        await store.openSeries(id: "serie-1")
        await store.returnHome()
        #expect(store.stage == nil)
    }
}

/// Un compteur d'appels pour l'horloge injectée. `@unchecked Sendable` parce
/// qu'il n'est lu que depuis le test, sur le fil principal.
private final class Counter: @unchecked Sendable {
    private var value = -1
    func next() -> Int {
        value += 1
        return value
    }
}

/**
 L'ACCUEIL QUAND LE RÉSEAU MANQUE (lot I9).

 L'accueil est tout ou rien : quatre appels dans un seul `run`. Ces épreuves
 vérifient qu'il le DIT correctement, et qu'il ne propose de refaire que là où
 refaire a un sens.
 */
@MainActor
@Suite("Accueil hors ligne")
struct ChildHomeOfflineTests {
    private let child = ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1")

    @Test("un accueil qui n'arrive pas dit « hors ligne » et propose de refaire")
    func homeOffline() async {
        let gateway = FakeChildGateway()
        // La forme réelle du cas : une `URLError` passée à l'initialiseur de la
        // passerelle, comme le fait `URLSession`.
        gateway.failure = OverlearnRequestFailure(postgrest: URLError(.timedOut))
        let modèle = ChildStore(gateway: gateway, child: child, locale: .fr, clock: { Date() })

        await modèle.loadHome()
        #expect(modèle.errorKey == OverlearnErrorKeys.offline)
        #expect(modèle.isOffline)
        #expect(modèle.homeFailedOffline)
    }

    @Test("un refus du serveur ne propose pas de refaire")
    func homeRefused() async {
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(errorKey: "error.forbidden")
        let modèle = ChildStore(gateway: gateway, child: child, locale: .fr, clock: { Date() })

        await modèle.loadHome()
        #expect(modèle.errorKey == "error.forbidden")
        #expect(modèle.isOffline == false)
        #expect(modèle.homeFailedOffline == false)
    }

    @Test("le réseau revenu, le bouton charge et le message s'en va")
    func homeRecovers() async {
        let gateway = FakeChildGateway()
        gateway.failure = OverlearnRequestFailure(postgrest: URLError(.notConnectedToInternet))
        let modèle = ChildStore(gateway: gateway, child: child, locale: .fr, clock: { Date() })
        await modèle.loadHome()
        #expect(modèle.homeFailedOffline)

        gateway.failure = nil
        await modèle.loadHome()
        #expect(modèle.errorKey == nil)
        #expect(modèle.isOffline == false)
        #expect(modèle.homeFailedOffline == false)
    }
}
