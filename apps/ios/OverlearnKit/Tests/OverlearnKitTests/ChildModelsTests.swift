import Foundation
import Testing

@testable import OverlearnKit

/**
 CE QUE LA BASE RÉPOND, ET CE QUE LE CLIENT EN LIT.

 Chaque test de cette suite part d'un `jsonb` écrit à la main — la forme exacte
 que rend une fonction SQL — et vérifie que le décodage ne décide rien : pas de
 zéro inventé, pas de question à moitié traduite, pas de plafond d'essais écrit
 en Swift.
 */
@Suite("Modèles de l'entraînement")
struct ChildModelsTests {
    private func decode<T: Decodable>(_ json: String, as type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    // ------------------------------------------------------ l'exercice du jour

    @Test("daily_exercise : une série à faire, avec sa matière et sa taille")
    func dailyAvailable() throws {
        let daily = try decode(
            """
            {"available": true, "day": "2026-12-09", "done_today": false,
             "subject_code": "francais", "item_count": 5, "minutes": 8}
            """, as: DailyExercise.self)
        #expect(daily.available)
        #expect(daily.doneToday == false)
        #expect(daily.subjectCode == "francais")
        #expect(daily.itemCount == 5)
        #expect(daily.minutes == 8)
    }

    @Test("daily_exercise : rien de publié — les trois champs restent absents")
    func dailyUnavailable() throws {
        // La fonction ne rend que `available` et `done_today` dans ce cas. Un
        // zéro à la place de l'absence ferait afficher « 0 question · environ
        // 0 min ».
        let daily = try decode(
            """
            {"available": false, "day": "2026-12-09", "done_today": true}
            """, as: DailyExercise.self)
        #expect(daily.available == false)
        #expect(daily.doneToday)
        #expect(daily.subjectCode == nil)
        #expect(daily.itemCount == nil)
        #expect(daily.minutes == nil)
    }

    // -------------------------------------------------------------- l'exercice

    private let contenuComplet = """
        {"id": "ex-1", "type": "comprehension", "subject_code": "francais",
         "text_id": "texte-1", "texts": {"slug": "lina-au-marche"},
         "content": {
           "fr": {"prompt": "Pourquoi Lina hésite-t-elle ?",
                  "explanation": "Parce qu'elle compte son budget.",
                  "choices": [{"id": "a", "label": "Elle a oublié sa liste"},
                              {"id": "b", "label": "Elle compte son budget"}]},
           "en": {"prompt": "Why does Lina hesitate?",
                  "explanation": "Because she is counting her budget.",
                  "choices": [{"id": "a", "label": "She forgot her list"},
                              {"id": "b", "label": "She is counting her budget"}]}}}
        """

    @Test("un exercice est rendu dans la langue demandée, consigne ET réponses")
    func exerciseInRequestedLanguage() throws {
        let row = try decode(contenuComplet, as: ExerciseRow.self)
        let anglais = row.localised(.en)
        #expect(anglais?.prompt == "Why does Lina hesitate?")
        #expect(anglais?.choices.map(\.label) == ["She forgot her list", "She is counting her budget"])
    }

    @Test("langue absente : TOUT vient du français, jamais un mélange")
    func exerciseFallsBackWholesale() throws {
        let json = """
            {"id": "ex-1", "type": "reformulation", "subject_code": "francais",
             "content": {"fr": {"prompt": "Quelle phrase dit la même chose ?",
                                "explanation": "Les deux disent le même déplacement.",
                                "choices": [{"id": "a", "label": "Elle reste"},
                                            {"id": "b", "label": "Elle s'en va"}]}}}
            """
        let row = try decode(json, as: ExerciseRow.self)
        // Une consigne anglaise avec des réponses françaises serait pire qu'une
        // question entièrement en français : on demande l'anglais, on obtient
        // le français en entier.
        let exercise = row.localised(.en)
        #expect(exercise?.prompt.contains("Quelle phrase") == true)
        #expect(exercise?.choices.count == 2)
        #expect(exercise?.choices.first?.label == "Elle reste")
    }

    @Test("la typographie française est posée à la lecture")
    func exerciseAppliesTypography() throws {
        let row = try decode(contenuComplet, as: ExerciseRow.self)
        let exercise = try #require(row.localised(.fr))
        // Une fine insécable avant le point d'interrogation : c'est ce que le
        // web montre (`applyTypography` dans `lib/content.ts`), et une question
        // de compréhension finit presque toujours par ce signe.
        #expect(exercise.prompt.contains("\u{202f}?"))
    }

    @Test("une question sans réponse n'est pas une question")
    func exerciseWithoutChoicesIsDropped() throws {
        let json = """
            {"id": "ex-1", "type": "reformulation", "subject_code": "francais",
             "content": {"fr": {"prompt": "Une consigne seule", "choices": []}}}
            """
        let row = try decode(json, as: ExerciseRow.self)
        #expect(row.localised(.fr) == nil)
    }

    @Test("la jointure texts arrive aussi en tableau, et le slug est lu")
    func exerciseTextJoinAcceptsBothShapes() throws {
        let objet = try decode(contenuComplet, as: ExerciseRow.self)
        #expect(objet.localised(.fr)?.textSlug == "lina-au-marche")

        let tableau = try decode(
            """
            {"id": "ex-2", "type": "comprehension", "subject_code": "francais",
             "texts": [{"slug": "lina-au-marche"}],
             "content": {"fr": {"prompt": "Et alors ?",
                                "choices": [{"id": "a", "label": "Rien"}]}}}
            """, as: ExerciseRow.self)
        // PostgREST rend un objet ou un tableau selon qu'il peut prouver
        // l'unicité de la relation. Décoder une seule forme ferait disparaître
        // TOUTE la question, pas seulement le bouton « relire le texte ».
        #expect(tableau.localised(.fr)?.textSlug == "lina-au-marche")
    }

    // --------------------------------------------------------- l'état de série

    /// Le `jsonb` de `practice_session_view`, dans la forme que la base rend :
    /// la question à plat comme une ligne d'`exercises`, et son état à côté.
    private static let vueDeSerie = """
        {"session": {"id": "s-1", "child_id": "c-1", "kind": "practice",
                     "subject_code": "francais", "level_code": "cm1",
                     "text_id": null, "ended_at": null},
         "ended": false, "max_tries": 2, "show_timer": false,
         "settled_count": 1, "total": 2,
         "current_exercise_id": "ex-2",
         "items": [{"id": "ex-1", "position": 1, "type": "reformulation",
                    "subject_code": "francais", "text_id": null,
                    "texts": {"slug": "lina-au-marche"},
                    "content": {"fr": {"prompt": "Reformule.",
                                       "explanation": "Parce que a.",
                                       "choices": [{"id": "a", "label": "Bonne"}]}},
                    "tries": 2, "correct": false, "skipped": false, "settled": true},
                   {"id": "ex-2", "position": 2, "type": "comprehension",
                    "subject_code": "francais", "text_id": null, "texts": null,
                    "content": {"fr": {"prompt": "Pourquoi ?",
                                       "explanation": "Parce que b.",
                                       "choices": [{"id": "b", "label": "Bonne"}]}},
                    "tries": 0, "correct": null, "skipped": null, "settled": false}]}
        """

    @Test("practice_session_view : l'état de chaque question, et celle qui est en cours")
    func practiceView() throws {
        let serie = try decode(Self.vueDeSerie, as: PracticeViewRow.self).localised(.fr)

        #expect(serie.maxTries == 2)
        #expect(serie.total == 2)
        #expect(serie.settledCount == 1)
        #expect(serie.item(id: "ex-1")?.tries == 2)
        #expect(serie.item(id: "ex-1")?.settled == true)
        // `bool_or` rend `null` sur un groupe vide : le faux est la bonne
        // lecture, et une erreur de décodage ferait perdre toute la série.
        #expect(serie.item(id: "ex-2")?.correct == false)
        #expect(serie.item(id: "ex-2")?.skipped == false)
        // La question en cours est celle que la BASE désigne, pas la première
        // non réglée recalculée ici : c'est tout l'objet du lot.
        #expect(serie.current?.exercise.id == "ex-2")
        #expect(serie.items.first?.exercise.textSlug == "lina-au-marche")
    }

    @Test("une série close ne désigne aucune question en cours")
    func practiceViewClosed() throws {
        let clos = Self.vueDeSerie
            .replacingOccurrences(of: "\"ended_at\": null", with: "\"ended_at\": \"2026-12-09T10:00:00Z\"")
            .replacingOccurrences(of: "\"current_exercise_id\": \"ex-2\"", with: "\"current_exercise_id\": null")
        let serie = try decode(clos, as: PracticeViewRow.self).localised(.fr)
        #expect(serie.current == nil)
        #expect(serie.isOver)
    }

    @Test("« réglée » n'a aucun repli écrit en Swift")
    func settledHasNoLocalDefault() {
        // C'est la conclusion que ce lot a déplacée en SQL. Un repli ici
        // recréerait la règle côté client — celle qu'on vient d'enlever.
        let sansRegle = Data(
            Self.vueDeSerie
                .replacingOccurrences(of: ", \"settled\": true", with: "")
                .utf8)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(PracticeViewRow.self, from: sansRegle)
        }
    }

    @Test("le plafond d'essais n'a aucun repli écrit en Swift")
    func maxTriesHasNoLocalDefault() {
        // `app_setting_int('attempts_max_tries_per_item', 2)` porte son propre
        // défaut : un second défaut ici divergerait le jour où Aïda change le
        // premier. Une réponse sans ce champ est donc illisible, et le dit.
        let sansPlafond = Data(
            Self.vueDeSerie.replacingOccurrences(of: "\"max_tries\": 2, ", with: "").utf8)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(PracticeViewRow.self, from: sansPlafond)
        }
    }

    @Test("record_attempt : le saut se lit dans outcome, pas dans une absence d'erreur")
    func attemptOutcomeSkip() throws {
        let saut = try decode(
            """
            {"is_correct": false, "attempt_no": 3, "tries_left": 0, "hints_used": 0,
             "outcome": "skipped", "auto_skipped": true}
            """, as: AttemptOutcome.self)
        #expect(saut.wasSkipped)
        #expect(saut.autoSkipped)

        let reponse = try decode(
            """
            {"is_correct": true, "attempt_no": 1, "tries_left": 1, "hints_used": 0,
             "outcome": "answered", "auto_skipped": false}
            """, as: AttemptOutcome.self)
        #expect(reponse.wasSkipped == false)
        #expect(reponse.isCorrect)
        #expect(reponse.triesLeft == 1)
    }

    @Test("une série close est lue comme close, avec ou sans fraction de seconde")
    func sessionEndedAt() throws {
        let avec = try decode(
            """
            {"id": "s1", "child_id": "c1", "kind": "practice", "subject_code": "francais",
             "level_code": "cm1", "text_id": null, "ended_at": "2026-12-09T10:00:00.123456+00:00"}
            """, as: AttemptSession.self)
        #expect(avec.hasEnded)

        let sans = try decode(
            """
            {"id": "s1", "child_id": "c1", "kind": "placement", "subject_code": null,
             "level_code": "cm1", "text_id": null, "ended_at": "2026-12-09T10:00:00+00:00"}
            """, as: AttemptSession.self)
        #expect(sans.hasEnded)
        #expect(sans.kind == .placement)

        let ouverte = try decode(
            """
            {"id": "s1", "child_id": "c1", "kind": "practice", "subject_code": "francais",
             "level_code": "cm1", "text_id": null, "ended_at": null}
            """, as: AttemptSession.self)
        #expect(ouverte.hasEnded == false)
    }

    // --------------------------------------------------------- les chiffres

    @Test("child_metrics : les deux totaux de l'écran de fin sont LUS")
    func metricsTotals() throws {
        let metrics = try decode(
            """
            {"exercises_attempted": 3, "solved": 3, "solved_first_try": 2,
             "minutes_spent": 0.8, "by_subject": {"francais": {"attempted": 3, "solved": 3}}}
            """, as: ChildMetrics.self)
        #expect(metrics.exercisesAttempted == 3)
        #expect(metrics.solved == 3)
        #expect(metrics.isPerfect)
        // La base arrondit à UN DÉCIMAL, et l'écran l'écrit comme le site.
        #expect(metrics.minutesSpent == 0.8)
        #expect(OverlearnFormat.number(metrics.minutesSpent, .fr) == "0,8")
    }

    @Test("une série sans aucune réponse n'est pas « sans faute »")
    func emptySeriesIsNotPerfect() {
        let vide = ChildMetrics(bySubject: [:], exercisesAttempted: 0, solved: 0)
        // Zéro sur zéro n'est pas un sans-faute : féliciter quelqu'un qui n'a
        // rien répondu décrédibiliserait toutes les autres félicitations.
        #expect(vide.isPerfect == false)
    }
}
