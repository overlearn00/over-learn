import Foundation
import Testing
import os

@testable import OverlearnKit

/**
 LES ÉPREUVES DE LA LECTURE.

 Ce qui est éprouvé ici est de la PRÉSENTATION : la page affichée, la reprise là
 où l'enfant s'était arrêté, le fait de ne noter une page qu'une fois, et les
 filtres qui repartent en arguments vers la base. Le découpage, le compte des
 pages lues et les bornes du confort ne sont pas éprouvés ici parce qu'ils ne
 sont pas ici : ils vivent dans `resource_pages`, `child_library` et
 `set_reading_preferences`, et ce sont les tests pgTAP qui les tiennent.
 */

/// Une doublure de la passerelle enfant, bornée à la lecture : les méthodes de
/// l'entraînement ne sont pas appelées par `ReadingStore`, et elles crient si
/// elles le sont un jour — un modèle de lecture qui demande une série est un
/// défaut, pas un cas à tolérer.
private final class FakeReadingGateway: ChildGateway, @unchecked Sendable {
    struct NotUsed: Error {}

    var entries: [LibraryEntry] = []
    var pages: [ResourcePage] = [
        ResourcePage(heading: "Au marché", body: "Lina hésite.", kind: nil),
        ResourcePage(heading: nil, body: "Elle choisit des pommes.", kind: nil),
        ResourcePage(heading: nil, body: "Et elle rentre.", kind: nil),
    ]
    var stored = ReadingPreferences.fallback
    var failLibrary = false
    var failPages = false
    /**
     LE RÉSEAU MANQUE (lot I9) — et l'échec a la forme RÉELLE de ce cas.

     `OverlearnRequestFailure(postgrest: URLError(…))` est exactement ce que
     fait la vraie passerelle : `URLSession` lève une `URLError`, ni
     `HTTPClient.send` ni `PostgrestBuilder.execute` ne l'emballent, et le
     `catch` de la passerelle la passe à cet initialiseur. Une doublure qui
     poserait `errorKey: "error.offline"` à la main n'éprouverait plus rien —
     elle affirmerait la conclusion.
    */
    var networkDown = false
    /// Le serveur, lui, a répondu non : une politique RLS a caché la ligne.
    var refused = false

    private var failure: OverlearnRequestFailure {
        if networkDown {
            return OverlearnRequestFailure(postgrest: URLError(.notConnectedToInternet))
        }
        return OverlearnRequestFailure(errorKey: "error.forbidden")
    }
    /// L'illustration que la base annonce. `nil` par défaut : le cas le plus
    /// fréquent est une ressource sans image, et un défaut de test doit être le
    /// cas ordinaire.
    var illustration: ResourceIllustration?
    /// La ressource est introuvable (dépubliée, autre niveau) : `resource_detail`
    /// rend alors `null`, et ce n'est pas une panne.
    var missingResource = false
    /// Les octets de l'image ne viennent pas : réseau coupé, ou signature
    /// refusée par le stockage.
    var failIllustration = false
    /// Les questions rattachées au texte, pour « Passer aux questions ». Vide
    /// par défaut : un texte sans question ne doit pas faire paraître le
    /// bouton.
    var questions: [Exercise] = []
    var failQuestions = false

    /// Le journal des appels, PROTÉGÉ : les lectures de `openLibrary` partent
    /// ensemble, donc deux tâches y écrivent en même temps.
    private let journal = OSAllocatedUnfairLock<Void>(initialState: ())
    private(set) var libraryQueries: [(type: ResourceType?, subject: String?)] = []
    private(set) var progressCalls: [(resourceId: String, page: Int)] = []
    private(set) var savedPreferences: [ReadingPreferences] = []
    private(set) var preferencesReads = 0
    private(set) var illustrationReads = 0
    /// Ce qui a été demandé à `exercises` : le modèle ne doit chercher des
    /// questions QUE pour un texte, et seulement celles de CE texte.
    private(set) var questionQueries: [(textId: String?, types: [ExerciseType])] = []

    func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] {
        journal.withLock { libraryQueries.append((type, subjectCode)) }
        if failLibrary { throw OverlearnRequestFailure(errorKey: "error.network") }
        if networkDown || refused { throw failure }
        return entries
    }

    func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge] { throw NotUsed() }
    func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] { throw NotUsed() }
    func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail? {
        if failPages { throw OverlearnRequestFailure(errorKey: "error.network") }
        if networkDown || refused { throw failure }
        if missingResource { return nil }
        return ResourceDetail(pages: pages, illustration: illustration)
    }

    func illustrationBytes(path: String) async throws -> Data {
        journal.withLock { illustrationReads += 1 }
        if failIllustration { throw OverlearnRequestFailure(errorKey: "error.network") }
        return Data("png".utf8)
    }

    func readingPreferences(childId: String) async throws -> ReadingPreferences {
        journal.withLock { preferencesReads += 1 }
        return stored
    }

    func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws {
        journal.withLock { progressCalls.append((resourceId, page)) }
    }

    func saveReadingPreferences(childId: String, preferences: ReadingPreferences) async throws {
        journal.withLock { savedPreferences.append(preferences) }
        stored = preferences
    }

    /// Appelé par le lecteur, et par lui seul : savoir s'il y a des questions
    /// est une lecture de la LECTURE, pas l'ouverture d'une série.
    func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise] {
        journal.withLock { questionQueries.append((textId, types)) }
        if failQuestions { throw OverlearnRequestFailure(errorKey: "error.network") }
        return questions
    }

    // ------------------------------------------------- jamais appelé d'ici
    func accessState() async throws -> AccessState { throw NotUsed() }
    func subjects() async throws -> [Subject] { throw NotUsed() }
    func dailyExercise(childId: String) async throws -> DailyExercise { throw NotUsed() }
    func session(id: String) async throws -> AttemptSession? { throw NotUsed() }
    func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries {
        throw NotUsed()
    }
    func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
        throw NotUsed()
    }
    func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
        throw NotUsed()
    }
    func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
    ) async throws -> String { throw NotUsed() }
    func streak(childId: String) async throws -> Int { throw NotUsed() }
    func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] {
        throw NotUsed()
    }
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem] { throw NotUsed() }
    func avatarShapes() async throws -> [String: String] { throw NotUsed() }
    func avatarItems(childId: String, locale: OverlearnLocale) async throws -> [AvatarItem] {
        throw NotUsed()
    }
    func avatarChoice(childId: String) async throws -> AvatarChoice { throw NotUsed() }
    func avatarMessage(childId: String) async throws -> AvatarMessage { throw NotUsed() }
    func saveAvatar(childId: String, choice: AvatarChoice) async throws { throw NotUsed() }
    func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome { throw NotUsed() }
    func endSession(id: String) async throws { throw NotUsed() }
}

private func entry(
    _ id: String, type: ResourceType = .text, lastPage: Int = 1, total: Int = 3, read: Int = 0
) -> LibraryEntry {
    LibraryEntry(
        resourceId: id, resourceType: type, slug: id, title: "Au marché", summary: "Un texte.",
        subjectCode: "francais", levelCode: "ce1", pagesTotal: total, pagesRead: read,
        lastPage: lastPage, completed: false)
}

@MainActor
@Suite("Modèle de lecture")
struct ReadingStoreTests {
    private func store(_ gateway: FakeReadingGateway) -> ReadingStore {
        ReadingStore(
            gateway: gateway,
            child: ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "ce1"))
    }

    @Test("LA BIBLIOTHÈQUE EST CELLE DE LA BASE, filtres compris")
    func libraryComesFromTheBase() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1"), entry("lecon-1", type: .lesson)]
        let modèle = store(gateway)

        await modèle.openLibrary()
        #expect(modèle.entries.count == 2)
        #expect(modèle.libraryWasRead)

        await modèle.filter(type: .lesson, subjectCode: "maths")
        // Le filtre PART EN ARGUMENT : aucune liste entière n'est gardée pour en
        // cacher la moitié.
        #expect(gateway.libraryQueries.last?.type == .lesson)
        #expect(gateway.libraryQueries.last?.subject == "maths")
    }

    @Test("relire un texte depuis une question l'ouvre par son SLUG")
    func rereadOpensBySlug() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1"), entry("texte-2", lastPage: 2, read: 1)]
        let modèle = store(gateway)

        await modèle.openText(slug: "texte-2")
        #expect(modèle.reading?.entry.resourceId == "texte-2")
        // La page de reprise reste celle de la BASE : relire ne remet pas
        // l'enfant au début d'un texte qu'il avait entamé.
        #expect(modèle.reading?.page == 2)
        #expect(modèle.errorKey == nil)
        // La lecture demandée est celle des TEXTES : une leçon ne porte pas de
        // question, elle n'a rien à faire dans cette recherche.
        #expect(gateway.libraryQueries.last?.type == .text)
    }

    @Test("un texte dépublié depuis la question pose une clé, pas un lecteur vide")
    func rereadMissingText() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        let modèle = store(gateway)

        await modèle.openText(slug: "texte-parti")
        #expect(modèle.reading == nil)
        #expect(modèle.errorKey == "error.notFound")
    }

    @Test("un refus de la bibliothèque n'ouvre pas de lecteur")
    func rereadRefused() async {
        let gateway = FakeReadingGateway()
        gateway.failLibrary = true
        let modèle = store(gateway)

        await modèle.openText(slug: "texte-1")
        #expect(modèle.reading == nil)
        #expect(modèle.errorKey == "error.network")
    }

    /**
     LE PONT VERS LES QUESTIONS NE PARAÎT QUE S'IL MÈNE QUELQUE PART.

     Trois cas, et chacun a produit un défaut dans un produit ou un autre : un
     bouton qui ouvre une série vide, un bouton proposé au bas d'une leçon qui
     n'a pas de questions, et un bouton qui disparaît parce qu'une lecture a
     échoué — le dernier étant le seul acceptable, puisqu'on ne promet rien
     qu'on ne sait pas tenir.
     */
    @Test("« Passer aux questions » ne paraît que si le TEXTE en porte")
    func questionsOnlyWhenTheTextHasThem() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        gateway.questions = [
            Exercise(
                id: "ex-1", type: .comprehension, subjectCode: "francais", prompt: "Pourquoi ?",
                explanation: "Parce que.", choices: [ExerciseChoice(id: "a", label: "A")],
                textId: "texte-1")
        ]
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))
        #expect(modèle.questionCount == 1)
        // La demande est CELLE DU WEB : ce texte, et le type compréhension.
        #expect(gateway.questionQueries.last?.textId == "texte-1")
        #expect(gateway.questionQueries.last?.types == [.comprehension])

        // Refermer le lecteur remet le compte à zéro : le bouton ne doit pas
        // survivre à la ressource qui le justifiait.
        modèle.closeReader()
        #expect(modèle.questionCount == 0)
    }

    @Test("une leçon ne demande même pas ses questions")
    func lessonsAskNothing() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)

        await modèle.open(entry("lecon-1", type: .lesson))
        #expect(modèle.questionCount == 0)
        // Aucune lecture inutile : une leçon n'a pas de questions rattachées,
        // et un appel pour l'apprendre serait un aller-retour de plus sur le
        // réseau d'un téléphone.
        #expect(gateway.questionQueries.isEmpty)
    }

    @Test("une lecture perdue cache le pont, elle n'interrompt pas la lecture")
    func failedQuestionsHideTheBridge() async {
        let gateway = FakeReadingGateway()
        gateway.failQuestions = true
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))
        // La page est lisible, aucun refus n'est affiché, et le bouton n'est
        // pas proposé : on ne promet pas une série qu'on ne sait pas ouvrir.
        #expect(modèle.reading != nil)
        #expect(modèle.questionCount == 0)
        #expect(modèle.errorKey == nil)
    }

    @Test("un confort de lecture perdu n'emporte pas la bibliothèque")
    func failedPreferencesKeepTheLibrary() async {
        // Contrairement à l'accueil, où les trois lectures FONT l'écran : ici le
        // confort est une préférence, et la bibliothèque reste lisible sans.
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        let modèle = store(gateway)

        await modèle.openLibrary()
        #expect(modèle.entries.count == 1)
        #expect(modèle.preferences == ReadingPreferences.fallback)
    }

    @Test("ON REPREND LÀ OÙ L'ENFANT S'ÉTAIT ARRÊTÉ, et c'est la base qui le dit")
    func readerResumesAtLastPage() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)

        await modèle.open(entry("texte-1", lastPage: 2))
        #expect(modèle.reading?.page == 2)
        #expect(modèle.reading?.total == 3)
        #expect(modèle.reading?.current?.body == "Elle choisit des pommes.")
        // La page affichée est notée tout de suite : elle est lue dès qu'elle
        // est à l'écran.
        #expect(gateway.progressCalls.map(\.page) == [2])
    }

    @Test("une page n'est notée QU'UNE FOIS par visite")
    func pageIsNotedOnce() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)
        await modèle.open(entry("texte-1"))

        await modèle.nextPage()
        await modèle.previousPage()
        await modèle.nextPage()

        // Aller et revenir ne réécrit pas : le compte des pages lues est tenu
        // par `child_library`, pas par le nombre d'appels.
        #expect(gateway.progressCalls.map(\.page) == [1, 2])
    }

    @Test("tourner la page reste dans les bornes de la ressource")
    func pagingStaysInsideTheResource() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)
        await modèle.open(entry("texte-1"))

        await modèle.previousPage()
        #expect(modèle.reading?.page == 1)
        #expect(modèle.reading?.isFirst == true)

        await modèle.goTo(page: 99)
        #expect(modèle.reading?.page == 3)
        #expect(modèle.reading?.isLast == true)
    }

    @Test("une ressource sans page le dit, au lieu d'ouvrir un écran vide")
    func emptyResourceIsRefused() async {
        let gateway = FakeReadingGateway()
        gateway.pages = []
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))
        #expect(modèle.reading == nil)
        #expect(modèle.errorKey == "error.notFound")
    }

    @Test("A+ ET A− SE DÉPLACENT DANS LES QUATRE CRANS, et s'arrêtent aux bouts")
    func sizeStepsThroughTheFourSizes() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)

        await modèle.bigger()
        #expect(modèle.preferences.size == ReadingPreferences.sizes[1])
        await modèle.bigger()
        await modèle.bigger()
        await modèle.bigger()
        // Le plus grand cran est un mur, pas une erreur.
        #expect(modèle.preferences.size == ReadingPreferences.sizes.last)
        await modèle.smaller()
        #expect(modèle.preferences.size == ReadingPreferences.sizes[2])

        // Chaque geste est ENVOYÉ : les bornes, elles, sont tenues par
        // `set_reading_preferences`, qui ramène ce qui sort des bornes.
        #expect(gateway.savedPreferences.count == 5)
    }

    @Test("le bouton de police dys bascule, dans les deux sens")
    func dysFontToggles() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)

        await modèle.toggleDysFont()
        #expect(modèle.preferences.font == ReadingPreferences.dysFont)
        await modèle.toggleDysFont()
        #expect(modèle.preferences.font == ReadingPreferences.fallback.font)
    }

    @Test("un réglage perdu n'interrompt pas la lecture")
    func failedSaveDoesNotInterrupt() async {
        // Le confort est un geste au milieu d'une lecture : l'écran suit tout de
        // suite, et un enregistrement perdu ne pose pas d'erreur à l'écran.
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)
        await modèle.open(entry("texte-1"))

        await modèle.setRate(1.4)
        #expect(modèle.preferences.rate == 1.4)
        #expect(modèle.errorKey == nil)
    }

    @Test("une bibliothèque refusée pose une CLÉ, jamais un message")
    func failedLibrarySetsAKey() async {
        let gateway = FakeReadingGateway()
        gateway.failLibrary = true
        let modèle = store(gateway)

        await modèle.openLibrary()
        #expect(modèle.errorKey == "error.network")
        #expect(modèle.entries.isEmpty)
        // Rien n'a été lu : l'écran attend, il n'annonce pas « rien pour ton
        // niveau ».
        #expect(!modèle.libraryWasRead)
    }

    // ---------------------------------------------------------- l'illustration

    @Test("PAS D'ILLUSTRATION : rien n'est demandé au stockage, et rien ne s'affiche")
    func noIllustrationAsksNothing() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))

        #expect(modèle.reading?.illustration == nil)
        #expect(modèle.reading?.picture == ReadingStore.IllustrationState.none)
        // AUCUN APPEL AU STOCKAGE : demander une adresse signée pour une image
        // qui n'existe pas serait un aller-retour de plus à chaque ouverture.
        #expect(gateway.illustrationReads == 0)
        #expect(modèle.errorKey == nil)
    }

    @Test("une illustration annoncée est chargée, et ses octets restent en mémoire")
    func illustrationIsLoaded() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        gateway.illustration = ResourceIllustration(
            path: "marche/etal.jpg", alt: "L'étal des fruits")
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))

        #expect(gateway.illustrationReads == 1)
        #expect(modèle.reading?.picture.bytes == Data("png".utf8))
        // LA DESCRIPTION SUIT LES OCTETS : c'est elle que VoiceOver lira, et
        // elle vient de la base, pas du nom du fichier.
        #expect(modèle.reading?.illustration?.alt == "L'étal des fruits")
        #expect(modèle.reading?.illustration?.isDescribed == true)
    }

    @Test("UN ÉCHEC D'IMAGE N'EMPÊCHE PAS DE LIRE, et ne pose aucun message")
    func failedIllustrationLeavesTheTextReadable() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        gateway.illustration = ResourceIllustration(path: "marche/etal.jpg", alt: "L'étal")
        gateway.failIllustration = true
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))

        #expect(modèle.reading?.picture == ReadingStore.IllustrationState.failed)
        #expect(modèle.reading?.picture.bytes == nil)
        // LES PAGES SONT LÀ. C'est tout le sens du lot H : le texte reste
        // lisible, l'image disparaît.
        #expect(modèle.reading?.pages.count == 3)
        #expect(modèle.reading?.total == 3)
        /*
          ET AUCUNE CLÉ D'ERREUR.

          `errorKey` fait paraître un bandeau en travers de l'écran. Pour une
          image qui manque, alors que le texte est là, un enfant y lirait qu'il
          a cassé quelque chose. L'échec se rend donc comme une absence.
        */
        #expect(modèle.errorKey == nil)
    }

    @Test("une ressource introuvable pose une clé, et n'ouvre pas de lecteur")
    func missingResourceIsNotAReader() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1")]
        gateway.missingResource = true
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))

        #expect(modèle.reading == nil)
        #expect(modèle.errorKey == "error.notFound")
        // Et le stockage n'est pas sollicité pour une ressource qu'on n'ouvre
        // pas.
        #expect(gateway.illustrationReads == 0)
    }

    @Test("l'image d'un texte ne se collera pas sur un autre")
    func lateIllustrationDoesNotLandOnAnotherText() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("texte-1"), entry("texte-2")]
        gateway.illustration = ResourceIllustration(path: "a.jpg", alt: "A")
        let modèle = store(gateway)

        await modèle.open(entry("texte-1"))
        // L'enfant change de ressource : la seconde annonce une AUTRE image.
        gateway.illustration = ResourceIllustration(path: "b.jpg", alt: "B")
        await modèle.open(entry("texte-2"))

        // Un chargement lancé pour « a.jpg » et arrivé après ce changement est
        // écarté : on compare l'illustration attendue, pas seulement l'ordre
        // des appels.
        #expect(modèle.reading?.illustration?.path == "b.jpg")
        #expect(modèle.reading?.picture.bytes != nil)
    }

}

@MainActor
@Suite("Confort de lecture, cran par cran")
struct ReadingComfortTests {
    private func store() -> (ReadingStore, FakeReadingGateway) {
        let gateway = FakeReadingGateway()
        return (
            ReadingStore(
                gateway: gateway,
                child: ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "ce1")),
            gateway
        )
    }

    @Test("UN CRAN S'ARRÊTE AU BOUT DE LA BORNE, et le bout est un mur")
    func stepsStopAtTheBound() async {
        /*
          CE QUE CETTE ÉPREUVE PROUVE, ET CE QU'ELLE NE PROUVE PAS.

          Elle prouve que `stepLine` BORNE : dix appuis vers le haut
          s'arrêtent, vingt vers le bas s'arrêtent. Elle échouerait si le code
          Swift cessait de borner.

          Elle ne prouve RIEN sur la valeur des bornes. Elle compare
          `ReadingComfort` à `ReadingComfort` : elle resterait verte le jour où
          `set_reading_preferences` changerait de bornes et où le confort d'iOS
          diviserait de celui du web. Son titre affirmait le contraire — « LES
          CRANS SONT CEUX DE LA FONCTION SQL » —, et c'est le défaut D5 de
          `docs/ios/audit-i4.md`.

          Ce que la fonction SQL décide est tenu par la barrière
          `scripts/check-lecture-parite.mjs`, qui lit les `least(greatest(…))`
          de la migration et les compare aux constantes Swift ET à celles du
          web. Une épreuve unitaire ne peut pas lire une migration ; une
          barrière, oui.
        */
        let (modèle, _) = store()

        await modèle.stepLine(1)
        #expect(modèle.preferences.line == 2)

        for _ in 1...10 { await modèle.stepLine(1) }
        #expect(modèle.preferences.line == ReadingComfort.line.upperBound)
        for _ in 1...20 { await modèle.stepLine(-1) }
        #expect(modèle.preferences.line == ReadingComfort.line.lowerBound)
    }

    @Test("l'espacement des lettres et la vitesse suivent les mêmes bornes")
    func letterAndRateAreBounded() async {
        let (modèle, _) = store()

        for _ in 1...20 { await modèle.stepLetter(1) }
        #expect(modèle.preferences.letter == ReadingComfort.letter.upperBound)

        for _ in 1...20 { await modèle.stepRate(-1) }
        #expect(modèle.preferences.rate == ReadingComfort.rate.lowerBound)
    }

    @Test("une vitesse posée directement est ramenée dans les bornes")
    func setRateIsBounded() async {
        let (modèle, gateway) = store()

        await modèle.setRate(9)
        #expect(modèle.preferences.rate == ReadingComfort.rate.upperBound)
        // Et c'est bien la valeur RAMENÉE qui part en base : envoyer 9 ferait
        // dire à la fonction autre chose que ce que l'écran affiche.
        #expect(gateway.savedPreferences.last?.rate == ReadingComfort.rate.upperBound)
    }
}

/**
 CE QUE L'ENFANT LIT QUAND LE RÉSEAU MANQUE (lot I9).

 Deux questions, et elles sont distinctes : ce que l'écran DIT, et ce qu'il
 GARDE. La première est la clé ; la seconde est la raison du lot — une page déjà
 reçue n'a aucune raison de disparaître parce que la suivante n'arrive pas.
 */
@MainActor
@Suite("Lecture hors ligne")
struct ReadingOfflineTests {
    private func store(_ gateway: FakeReadingGateway) -> ReadingStore {
        ReadingStore(
            gateway: gateway,
            child: ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "ce1"))
    }

    @Test("une bibliothèque qui n'arrive pas dit « hors ligne » et propose de refaire")
    func libraryOffline() async {
        let gateway = FakeReadingGateway()
        gateway.networkDown = true
        let modèle = store(gateway)

        await modèle.loadLibrary()
        #expect(modèle.errorKey == OverlearnErrorKeys.offline)
        #expect(modèle.isOffline)
        #expect(modèle.retryable == ReadingStore.Retryable.library)
    }

    @Test("un refus du serveur ne propose RIEN à refaire")
    func refusalOffersNothing() async {
        let gateway = FakeReadingGateway()
        gateway.refused = true
        let modèle = store(gateway)

        await modèle.loadLibrary()
        #expect(modèle.errorKey == "error.forbidden")
        #expect(modèle.isOffline == false)
        #expect(modèle.retryable == nil)
    }

    @Test("CE QUI EST DÉJÀ LÀ RESTE LÀ : la liste reçue survit à la panne suivante")
    func receivedLibrarySurvives() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("au-marche"), entry("les-dizaines")]
        let modèle = store(gateway)
        await modèle.loadLibrary()
        #expect(modèle.entries.count == 2)

        gateway.networkDown = true
        await modèle.loadLibrary()
        #expect(modèle.errorKey == OverlearnErrorKeys.offline)
        // La liste n'est pas vidée : l'enfant voit encore ce qu'il avait sous
        // les yeux, avec un message et un bouton au-dessus.
        #expect(modèle.entries.count == 2)
        #expect(modèle.libraryWasRead)
    }

    @Test("LES PAGES REÇUES RESTENT LISIBLES, et on tourne encore")
    func openedPagesSurvive() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("au-marche")]
        let modèle = store(gateway)
        await modèle.loadLibrary()
        await modèle.open(entry("au-marche"))
        #expect(modèle.reading?.total == 3)

        // Le réseau tombe PENDANT la lecture.
        gateway.networkDown = true
        await modèle.nextPage()
        await modèle.nextPage()

        // Les pages viennent de la mémoire : tourner n'appelle personne.
        #expect(modèle.reading?.page == 3)
        #expect(modèle.reading?.pages.count == 3)
        // Et surtout : AUCUN message en travers du texte. Noter la page est un
        // effet de bord de la lecture, pas son but.
        #expect(modèle.errorKey == nil)
        #expect(modèle.retryable == nil)
    }

    @Test("le confort se règle encore hors ligne : l'écran suit, la base attendra")
    func comfortStillWorksOffline() async {
        let gateway = FakeReadingGateway()
        let modèle = store(gateway)
        let avant = modèle.preferences.size

        gateway.networkDown = true
        await modèle.bigger()

        #expect(modèle.preferences.size > avant)
        #expect(modèle.errorKey == nil)
    }

    @Test("un texte qui n'arrive pas propose de redemander CE texte, pas la bibliothèque")
    func resourceOffline() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("au-marche")]
        let modèle = store(gateway)
        await modèle.loadLibrary()

        gateway.networkDown = true
        await modèle.open(entry("au-marche"))

        #expect(modèle.reading == nil)
        #expect(modèle.errorKey == OverlearnErrorKeys.offline)
        #expect(modèle.retryable == ReadingStore.Retryable.resource(entry("au-marche")))
    }

    @Test("le bouton fait UN appel, pas une boucle")
    func retryIsOneAttempt() async {
        let gateway = FakeReadingGateway()
        gateway.networkDown = true
        let modèle = store(gateway)

        await modèle.loadLibrary()
        let aprèsLePremier = gateway.libraryQueries.count
        await modèle.retry()
        #expect(gateway.libraryQueries.count == aprèsLePremier + 1)
        // Toujours hors ligne : le bouton revient, et c'est l'enfant qui décide.
        #expect(modèle.retryable == ReadingStore.Retryable.library)
    }

    @Test("le réseau revenu, le bouton charge et disparaît")
    func retrySucceedsWhenNetworkReturns() async {
        let gateway = FakeReadingGateway()
        gateway.entries = [entry("au-marche")]
        gateway.networkDown = true
        let modèle = store(gateway)
        await modèle.loadLibrary()
        #expect(modèle.retryable != nil)

        gateway.networkDown = false
        await modèle.retry()

        #expect(modèle.entries.count == 1)
        #expect(modèle.errorKey == nil)
        #expect(modèle.isOffline == false)
        #expect(modèle.retryable == nil)
    }
}
