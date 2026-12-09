import Foundation
import Testing

@testable import OverlearnKit

/**
 LES ÉPREUVES DE LA PROGRESSION, DES BADGES ET DE L'AVATAR.

 Ce qu'elles tiennent, et c'est le périmètre entier de ce que l'app a le droit
 de faire ici :

 - lire une clé de forme (`skin-3`, `hair-long-t2`) et refuser une clé hors
   bornes, pour qu'une pièce mal saisie laisse un trou au lieu d'un dessin
   faux ;
 - décoder ce que la base rend, fraction de seconde ou non ;
 - garder une lecture perdue SANS vider l'écran ;
 - demander des questions seulement pour un TEXTE, et seulement celles de ce
   texte.

 Ce qu'aucune épreuve ne vérifie ici, parce que l'app n'a pas à le faire : si un
 badge est gagné, si une pièce est débloquée, si une question est à revoir.
 Trois règles, trois fonctions SQL, et des épreuves pgTAP de leur côté.
 */

// ------------------------------------------------- le vocabulaire des formes

@Suite("Clés de forme de l'avatar")
struct AvatarShapeTests {
    @Test("un teint se lit entre 1 et 8, et pas au-delà")
    func teint() {
        #expect(AvatarShape.skinShade("skin-1") == 1)
        #expect(AvatarShape.skinShade("skin-8") == 8)
        // Hors bornes : rien. Une clé `skin-12` ne doit pas produire une
        // couleur inexistante, qui se verrait comme une tête transparente.
        #expect(AvatarShape.skinShade("skin-9") == nil)
        #expect(AvatarShape.skinShade("skin-0") == nil)
        #expect(AvatarShape.skinShade("skin-") == nil)
        #expect(AvatarShape.skinShade(nil) == nil)
    }

    @Test("une coiffure sans nuance vaut la première, comme sur le web")
    func coiffureSansNuance() {
        #expect(AvatarShape.hair("hair-long") == AvatarHair(form: .long, shade: 1))
        #expect(AvatarShape.hair("hair-long-t2") == AvatarHair(form: .long, shade: 2))
        #expect(AvatarShape.hair("hair-foulard-t4") == AvatarHair(form: .foulard, shade: 4))
    }

    @Test("une coiffure inconnue ou une nuance hors bornes ne dessine rien")
    func coiffureRefusee() {
        #expect(AvatarShape.hair("hair-afro") == nil)
        #expect(AvatarShape.hair("hair-long-t5") == nil)
        #expect(AvatarShape.hair("hair-long-2") == nil)
        #expect(AvatarShape.hair("hair") == nil)
    }

    @Test("tenues, accessoires et fonds sont des listes fermées")
    func listesFermees() {
        #expect(AvatarShape.outfit("outfit-boheme") == .boheme)
        #expect(AvatarShape.outfit("outfit-costume") == nil)
        #expect(AvatarShape.accessory("acc-medaille") == .medaille)
        #expect(AvatarShape.accessory("acc-parapluie") == nil)
        #expect(AvatarShape.background("bg-cercles") == .cercles)
        #expect(AvatarShape.background("bg-etoiles") == nil)
    }

    /**
     LES CLÉS PUBLIÉES EN BASE SONT TOUTES DESSINÉES.

     C'est la barrière que l'ADR 0051 demande, dans la seule forme qu'une
     épreuve hors base peut prendre : la liste de référence est celle des clés
     de la charte v2 (migration `20261108090400_avatar_charte_v2.sql`), et elle
     est recopiée ici. Une clé publiée demain sans dessin ne tombera pas dans
     cette épreuve — c'est `scripts/check-avatar-shapes.mjs` qui compare les
     deux plateformes, et c'est écrit dans le rapport du lot.
     */
    @Test("les clés de la charte v2 sont toutes dessinées")
    func cleesDeLaCharte() {
        let publiees = [
            "skin-1", "skin-2", "skin-3", "skin-4", "skin-5", "skin-6", "skin-7", "skin-8",
            "hair-court", "hair-court-t2", "hair-court-t3", "hair-court-t4",
            "hair-long", "hair-long-t2", "hair-long-t4",
            "hair-boucle", "hair-boucle-t2", "hair-boucle-t3",
            "hair-tresses", "hair-foulard", "hair-foulard-t4",
            "outfit-streetwear", "outfit-gothique", "outfit-classique", "outfit-boheme",
            "outfit-sportif",
            "acc-lunettes", "acc-casquette", "acc-etoile", "acc-medaille",
            "bg-uni", "bg-cercles",
        ]
        for cle in publiees {
            #expect(AvatarShape.isDrawn(cle), "la clé \(cle) n'est pas dessinée")
        }
    }
}

// ------------------------------------------------------------- les décodages

@Suite("Décodage des récompenses")
struct RewardDecodingTests {
    private func decode<T: Decodable>(_ json: String, as type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    @Test("un badge gagné se décode avec ou sans fraction de seconde")
    func dateDUnBadge() throws {
        let avec = try decode(
            #"{"badge_code":"premier-exercice","awarded_at":"2026-12-09T10:00:00.123456+00:00"}"#,
            as: EarnedBadgeRow.self)
        let sans = try decode(
            #"{"badge_code":"premier-exercice","awarded_at":"2026-12-09T10:00:00+00:00"}"#,
            as: EarnedBadgeRow.self)
        // Les deux formes existent dans la MÊME table : Postgres omet la
        // fraction quand elle est nulle. Perdre l'une rangerait mal les badges.
        #expect(avec.awardedAt != nil)
        #expect(sans.awardedAt != nil)
    }

    @Test("un badge sans date reste un badge")
    func badgeSansDate() throws {
        let ligne = try decode(
            #"{"badge_code":"premier-exercice","awarded_at":null}"#, as: EarnedBadgeRow.self)
        #expect(ligne.badgeCode == "premier-exercice")
        #expect(ligne.awardedAt == nil)
    }

    @Test("le message de la bulle n'est JAMAIS vide")
    func messageNeutre() throws {
        // La base rend toujours une clé ; si jamais elle n'en rend pas, le
        // repli est le message neutre — une bulle vide ne doit pas apparaître,
        // même en cas de panne.
        let vide = try decode(#"{}"#, as: AvatarMessage.self)
        #expect(vide.key == "avatar.message.neutral")
        let nomme = try decode(
            #"{"key":"avatar.badge.earned","params":{"badge":"Premier pas"}}"#,
            as: AvatarMessage.self)
        #expect(nomme.key == "avatar.badge.earned")
        #expect(nomme.params["badge"] == "Premier pas")
    }

    @Test("« à revoir » ignore une ligne sans consigne, au lieu d'afficher un vide")
    func aRevoirSansConsigne() throws {
        let sansConsigne = try decode(
            #"{"exercise_id":"ex-1","subject_code":"francais","prompt":null}"#,
            as: ReviewRow.self)
        #expect(sansConsigne.item() == nil)
        let complete = try decode(
            #"{"exercise_id":"ex-1","subject_code":"francais","prompt":"Pourquoi ?"}"#,
            as: ReviewRow.self)
        #expect(complete.item()?.prompt == "Pourquoi ?")
    }

    @Test("les chiffres manquants valent zéro, et `sans aide` est lu")
    func chiffres() throws {
        let complet = try decode(
            #"{"exercises_attempted":5,"solved":4,"solved_without_hints":3,"by_subject":{"francais":{"attempted":5,"solved":4}}}"#,
            as: ChildMetrics.self)
        #expect(complet.exercisesAttempted == 5)
        #expect(complet.solved == 4)
        #expect(complet.solvedWithoutHints == 3)
        #expect(complet.bySubject["francais"]?.solved == 4)

        // Un enfant qui n'a rien fait : la fonction rend `{}`, et l'écran doit
        // afficher sa phrase d'accueil, pas trois tirets.
        let vide = try decode(#"{}"#, as: ChildMetrics.self)
        #expect(vide.exercisesAttempted == 0)
        #expect(vide.solvedWithoutHints == 0)
    }

    @Test("le choix d'avatar s'écrit comme `children.avatar` l'attend")
    func choixEncode() throws {
        let choix = AvatarChoice(skin: "teint-3", hair: "cheveux-longs")
        let encode = try JSONEncoder().encode(choix)
        let relu = try JSONDecoder().decode(AvatarChoice.self, from: encode)
        #expect(relu == choix)
        // L'accès par catégorie évite un `switch` recopié dans chaque écran.
        #expect(choix[.skin] == "teint-3")
        #expect(choix[.accessory] == nil)
    }

    @Test("teint et fond portent toujours une valeur, les autres non")
    func categoriesObligatoires() {
        #expect(AvatarCategory.skin.isAlwaysSet)
        #expect(AvatarCategory.background.isAlwaysSet)
        #expect(!AvatarCategory.accessory.isAlwaysSet)
        #expect(!AvatarCategory.hair.isAlwaysSet)
    }
}

// --------------------------------------------------------- le modèle observable

/// Une doublure bornée aux récompenses. Les méthodes de l'entraînement et de la
/// lecture crient si elles sont appelées : un modèle de récompenses qui ouvre
/// une série est un défaut, pas un cas à tolérer.
private final class FakeRewardsGateway: ChildGateway, @unchecked Sendable {
    struct NotUsed: Error {}

    var streakValue = 3
    var badgesValue: [ChildBadge] = []
    var reviewValue: [ReviewItem] = []
    var itemsValue: [AvatarItem] = []
    var choiceValue = AvatarChoice()
    var messageValue = AvatarMessage.neutral
    var metricsValue = ChildMetrics(bySubject: [:], exercisesAttempted: 2, solved: 2)

    var badgesFailure: OverlearnRequestFailure?
    var saveFailure: OverlearnRequestFailure?
    private(set) var saved: [AvatarChoice] = []
    private(set) var choiceReads = 0
    /// Combien de fois les FORMES ont été lues : l'accueil ne doit pas croiser
    /// les badges pour dessiner.
    private(set) var shapesReads = 0
    private(set) var reviewLimits: [Int] = []

    func streak(childId: String) async throws -> Int { streakValue }
    func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] {
        if let badgesFailure { throw badgesFailure }
        return badgesValue
    }
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
        reviewLimits.append(limit)
        return reviewValue
    }
    func avatarShapes() async throws -> [String: String] {
        shapesReads += 1
        return Dictionary(
            itemsValue.map { ($0.itemKey, $0.shapeKey) }, uniquingKeysWith: { g, _ in g })
    }
    func avatarItems(childId: String, locale: OverlearnLocale) async throws -> [AvatarItem] {
        itemsValue
    }
    func avatarChoice(childId: String) async throws -> AvatarChoice {
        choiceReads += 1
        return choiceValue
    }
    func avatarMessage(childId: String) async throws -> AvatarMessage { messageValue }
    func saveAvatar(childId: String, choice: AvatarChoice) async throws {
        if let saveFailure { throw saveFailure }
        saved.append(choice)
        choiceValue = choice
    }
    func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
        metricsValue
    }

    // ------------------------------------------------- jamais appelé d'ici
    func accessState() async throws -> AccessState { throw NotUsed() }
    func subjects() async throws -> [Subject] { throw NotUsed() }
    func dailyExercise(childId: String) async throws -> DailyExercise { throw NotUsed() }
    func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise] { throw NotUsed() }
    func session(id: String) async throws -> AttemptSession? { throw NotUsed() }
    func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries {
        throw NotUsed()
    }
    func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
        throw NotUsed()
    }
    func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] { throw NotUsed() }
    func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge] { throw NotUsed() }
    func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] { throw NotUsed() }
    func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail? { throw NotUsed() }
    func illustrationBytes(path: String) async throws -> Data { throw NotUsed() }
    func readingPreferences(childId: String) async throws -> ReadingPreferences {
        throw NotUsed()
    }
    func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws { throw NotUsed() }
    func saveReadingPreferences(childId: String, preferences: ReadingPreferences) async throws {
        throw NotUsed()
    }
    func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
    ) async throws -> String { throw NotUsed() }
    func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome { throw NotUsed() }
    func endSession(id: String) async throws { throw NotUsed() }
}

@MainActor
@Suite("Modèle des récompenses")
struct RewardsStoreTests {
    private func store(_ gateway: FakeRewardsGateway) -> RewardsStore {
        RewardsStore(
            gateway: gateway,
            child: ChildProfile(id: "enfant-1", firstName: "Lina", levelCode: "cm1"),
            locale: .default)
    }

    private func badge(_ code: String, earned: Bool, at date: Date? = nil) -> ChildBadge {
        ChildBadge(
            code: code, label: code, description: "", iconName: "medal", isEarned: earned,
            awardedAt: date)
    }

    @Test("l'accueil lit l'avatar, sa bulle, la série et les badges")
    func accueil() async {
        let gateway = FakeRewardsGateway()
        gateway.choiceValue = AvatarChoice(skin: "teint-3")
        gateway.messageValue = AvatarMessage(key: "avatar.badge.earned")
        gateway.badgesValue = [badge("premier-exercice", earned: true, at: Date())]
        gateway.itemsValue = [
            AvatarItem(itemKey: "teint-3", category: .skin, label: "Teint 3", shapeKey: "skin-3")
        ]

        let model = store(gateway)
        await model.loadAvatarAndBadges()

        #expect(model.avatarChoice.skin == "teint-3")
        // L'ACCUEIL DESSINE SANS CROISER LES BADGES : il lit la table des
        // formes (deux colonnes), comme `getAvatarState` sur le web. Croiser
        // les badges ici ferait deux lectures de plus sur chaque affichage de
        // l'accueil, pour un verrou dont le dessin n'a pas besoin.
        #expect(gateway.shapesReads == 1)
        #expect(model.avatarShapes["teint-3"] == "skin-3")
        #expect(model.avatarItems.isEmpty)
        #expect(model.avatarMessage.key == "avatar.badge.earned")
        #expect(model.streak == 3)
        #expect(model.earnedBadges.count == 1)
        #expect(model.errorKey == nil)
    }

    @Test("« aucun badge publié » ne s'affiche pas PENDANT la lecture")
    func emptyIsNotTheSameAsUnread() async {
        let gateway = FakeRewardsGateway()
        gateway.badgesValue = []
        let model = store(gateway)

        // Avant la lecture : rien n'est su, et le rail ne dit rien.
        #expect(!model.badgesWereRead)

        await model.loadBadges()
        // Après : la liste est vide ET lue, donc le rail peut le dire.
        #expect(model.badgesWereRead)
        #expect(model.badges.isEmpty)
    }

    @Test("une lecture perdue laisse le rail muet au lieu de mentir")
    func failedBadgesStaySilent() async {
        let gateway = FakeRewardsGateway()
        gateway.badgesFailure = OverlearnRequestFailure(errorKey: "error.network")
        let model = store(gateway)
        await model.loadBadges()
        // Une panne n'est pas « aucun badge publié » : l'écran ne doit pas
        // apprendre à l'enfant qu'il n'y a rien à gagner.
        #expect(!model.badgesWereRead)
    }

    @Test("une lecture perdue ne vide pas les autres")
    func lecturePerdue() async {
        let gateway = FakeRewardsGateway()
        gateway.badgesFailure = OverlearnRequestFailure(errorKey: "error.network")
        gateway.choiceValue = AvatarChoice(skin: "teint-6")

        let model = store(gateway)
        await model.loadAvatarAndBadges()

        // Le refus est porté, et l'avatar reste affichable : un badge non lu
        // laisse une colonne incomplète, pas un écran vide.
        #expect(model.errorKey == "error.network")
        #expect(model.avatarChoice.skin == "teint-6")
        #expect(model.badges.isEmpty)
    }

    @Test("la progression lit les chiffres ET la liste à revoir")
    func progression() async {
        let gateway = FakeRewardsGateway()
        gateway.metricsValue = ChildMetrics(
            bySubject: ["francais": SubjectProgress(attempted: 5, solved: 4)],
            exercisesAttempted: 5, solved: 4, solvedWithoutHints: 3)
        gateway.reviewValue = [
            ReviewItem(exerciseId: "ex-3", subjectCode: "francais", prompt: "Pourquoi ?")
        ]

        let model = store(gateway)
        await model.loadProgress()

        #expect(model.metrics?.solvedWithoutHints == 3)
        #expect(model.toReview.count == 1)
        // La borne envoyée est une DEMANDE d'écran : la base la ramène entre 1
        // et 50, et le client n'a pas une seconde borne à tenir.
        #expect(gateway.reviewLimits == [10])
        #expect(!model.isLoadingProgress)
    }

    @Test("enregistrer l'avatar RELIT ce que la base a gardé")
    func enregistrement() async {
        let gateway = FakeRewardsGateway()
        let model = store(gateway)

        let choisi = AvatarChoice(skin: "teint-3", accessory: "medaille")
        let ok = await model.saveAvatar(choisi)

        #expect(ok)
        #expect(gateway.saved == [choisi])
        // Relu : l'écran montre ce qui EST enregistré, pas ce qu'on croit avoir
        // envoyé.
        #expect(gateway.choiceReads == 1)
        #expect(model.avatarChoice == choisi)
        #expect(model.successKey == "avatar.saved")
    }

    @Test("un refus de la base porte SA clé, et rien n'est annoncé comme enregistré")
    func refusDEnregistrement() async {
        let gateway = FakeRewardsGateway()
        gateway.saveFailure = OverlearnRequestFailure(errorKey: "error.OL017")
        let model = store(gateway)

        let ok = await model.saveAvatar(AvatarChoice(accessory: "medaille"))

        #expect(!ok)
        #expect(model.errorKey == "error.OL017")
        #expect(model.successKey == nil)
        #expect(gateway.saved.isEmpty)
    }

    @Test("OL010 veut dire « qui joue ? », ici comme ailleurs")
    func profilDisparu() async {
        let gateway = FakeRewardsGateway()
        gateway.badgesFailure = OverlearnRequestFailure(errorKey: "error.OL010")
        let model = store(gateway)
        await model.loadBadges()
        #expect(model.childIsGone)
    }
}
