import Foundation

/**
 L'APERÇU : LE VRAI ÉCRAN DE L'ENFANT, SUR CE QUI EST EN TRAIN D'ÊTRE ÉCRIT.

 Le site simule un téléphone à côté du formulaire. Ici le téléphone est là :
 l'aperçu monte le lecteur et la série de l'application, et ne change que ce qui
 leur répond.

 RIEN N'EST ENREGISTRÉ. `PreviewGateway` ne connaît aucune adresse : ni réponse, ni
 avancement, ni réglage de confort ne peut sortir d'ici. Et il lit ce qui est
 saisi, donc un brouillon se voit avant d'être enregistré.
 */
public struct ContentPreview: Sendable, Identifiable {
    public let id = UUID()
    public let child: ChildProfile
    public let gateway: PreviewGateway
    /// La ressource à ouvrir, ou `nil` pour un exercice.
    public let entry: LibraryEntry?
    public let locale: OverlearnLocale

    /// Le profil fictif d'un aperçu : aucun prénom, aucun identifiant réel.
    static func child(level: String) -> ChildProfile {
        ChildProfile(id: "apercu", firstName: "", levelCode: level)
    }

    /// L'exercice tel que l'application de l'enfant le décode : même décodeur,
    /// même repli entier sur le français, même typographie.
    static func exercise(
        type: String, subject: String, content: [String: ExerciseBody], textSlug: String?,
        locale: OverlearnLocale
    ) -> Exercise? {
        var row: [String: StaffJSON] = [
            "id": .text("apercu"), "type": .text(type), "subject_code": .text(subject),
            "content": .object(content.mapValues(\.json)),
        ]
        if let textSlug { row["texts"] = .object(["slug": .text(textSlug)]) }
        guard let data = try? JSONEncoder().encode(StaffJSON.object(row)),
            let decoded = try? JSONDecoder().decode(ExerciseRow.self, from: data)
        else { return nil }
        return decoded.localised(locale)
    }

    static func entry(
        _ type: ResourceType, slug: String, title: LocalisedText, subject: String, level: String,
        pages: Int, locale: OverlearnLocale
    ) -> LibraryEntry {
        LibraryEntry(
            resourceId: slug, resourceType: type, slug: slug,
            title: applyTypography(localised(title, locale), locale), summary: "",
            subjectCode: subject, levelCode: level, pagesTotal: pages, pagesRead: 0, lastPage: 1,
            completed: false)
    }
}

/// Une ressource prête à lire dans l'aperçu.
struct PreviewReading: Sendable {
    let entry: LibraryEntry
    let detail: ResourceDetail
}

/**
 LA PASSERELLE DE L'APERÇU : elle rejoue la base, en mémoire, et n'écrit rien.

 Le décompte des essais imite `record_attempt` pour que l'équipe voie les deux
 écrans, l'essai raté et l'explication. Il disparaît avec l'aperçu.
 */
public actor PreviewGateway: ChildGateway {
    private let exercise: Exercise?
    private let correctId: String?
    private let maxTries: Int
    private let reading: PreviewReading?
    private let illustration: @Sendable (String) async throws -> Data
    private var tries = 0
    private var solved = false
    private var ended = false

    init(
        exercise: Exercise? = nil, correctId: String? = nil, maxTries: Int = 2,
        reading: PreviewReading? = nil,
        illustration: @escaping @Sendable (String) async throws -> Data
    ) {
        self.exercise = exercise
        self.correctId = correctId
        self.maxTries = maxTries
        self.reading = reading
        self.illustration = illustration
    }

    private var isSettled: Bool { solved || tries >= maxTries }

    // ------------------------------------------------------------- l'exercice

    public func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
    ) async throws -> String { "apercu" }

    public func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries {
        guard let exercise else { throw OverlearnRequestFailure(errorKey: "error.notFound") }
        return PracticeSeries(
            session: AttemptSession(
                id: id, childId: "apercu",
                kind: exercise.type == .positioning ? .placement : .practice,
                subjectCode: exercise.subjectCode, endedAt: ended ? .distantPast : nil),
            maxTries: maxTries,
            items: [
                PracticeItem(
                    exercise: exercise, tries: tries, correct: solved, skipped: false,
                    settled: isSettled)
            ],
            settledCount: isSettled ? 1 : 0,
            currentExerciseId: isSettled ? nil : exercise.id)
    }

    public func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome {
        tries += 1
        solved = choiceId == correctId
        return AttemptOutcome(isCorrect: solved, triesLeft: max(maxTries - tries, 0))
    }

    public func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
        isSettled ? correctId : nil
    }

    public func endSession(id: String) async throws { ended = true }

    public func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
        ChildMetrics(
            bySubject: [:], exercisesAttempted: tries > 0 ? 1 : 0, solved: solved ? 1 : 0,
            solvedWithoutHints: solved && tries == 1 ? 1 : 0)
    }

    // --------------------------------------------------------------- la lecture

    public func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail? { reading?.detail }

    /// « Relire le texte » cherche dans la bibliothèque : elle n'a que lui.
    public func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] { reading.map { [$0.entry] } ?? [] }

    public func illustrationBytes(path: String) async throws -> Data {
        try await illustration(path)
    }

    // ---------------------------------------------- ce qu'un aperçu n'écrit pas

    public func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws {}
    public func saveReadingPreferences(
        childId: String, preferences: ReadingPreferences
    ) async throws {}
    public func saveAvatar(childId: String, choice: AvatarChoice) async throws {}

    // ------------------------------------------------- ce qu'il n'a pas à dire

    public func accessState() async throws -> AccessState { AccessState(hasAccess: true) }
    public func subjects() async throws -> [Subject] { [] }
    public func dailyExercise(childId: String) async throws -> DailyExercise { DailyExercise() }
    public func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise] { [] }
    public func session(id: String) async throws -> AttemptSession? { nil }
    public func streak(childId: String) async throws -> Int { 0 }
    public func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] { [] }
    public func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge] { [] }
    public func toReview(childId: String, limit: Int) async throws -> [ReviewItem] { [] }
    public func avatarShapes() async throws -> [String: String] { [:] }
    public func avatarItems(
        childId: String, locale: OverlearnLocale
    ) async throws -> [AvatarItem] { [] }
    public func avatarChoice(childId: String) async throws -> AvatarChoice { AvatarChoice() }
    public func avatarMessage(childId: String) async throws -> AvatarMessage {
        AvatarMessage(key: AvatarMessage.neutralKey)
    }
    public func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] { [] }
    public func readingPreferences(childId: String) async throws -> ReadingPreferences {
        .fallback
    }
}
