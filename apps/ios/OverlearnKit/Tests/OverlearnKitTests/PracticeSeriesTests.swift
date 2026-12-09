import Foundation
import Testing

@testable import OverlearnKit

/**
 LA DÉRIVATION DE LA SÉRIE, SEULE ET SANS RÉSEAU.

 `PracticeSeries` est la deuxième implémentation d'une logique qui vit déjà dans
 le rendu de `apps/web/app/enfant/serie/[id]/page.tsx`, faute d'une fonction SQL
 qui conclue (l'en-tête du fichier dit pourquoi, et le rapport de phase nomme le
 besoin). Tant qu'elle est ici, elle est tenue par cette suite : chaque test
 fixe la MÊME conclusion que le web pour les mêmes données.

 Ce qu'elle vérifie n'est donc pas « l'écran avance » mais « l'écran conclut
 comme la base et comme le web » : ce qui règle une question, laquelle est en
 cours, et ce qu'une série vide ou close répond.
 */
@Suite("Dérivation de la série")
struct PracticeSeriesTests {
    private func exercise(_ id: String, type: ExerciseType = .reformulation) -> Exercise {
        Exercise(
            id: id, type: type, subjectCode: "francais",
            prompt: "Consigne \(id)", explanation: "Explication \(id)",
            choices: [ExerciseChoice(id: "a", label: "A"), ExerciseChoice(id: "b", label: "B")])
    }

    private func session(
        kind: AttemptSessionKind = .practice, textId: String? = nil, endedAt: Date? = nil
    ) -> AttemptSession {
        AttemptSession(
            id: "serie-1", childId: "enfant-1", kind: kind, subjectCode: "francais",
            levelCode: "cm1", textId: textId, endedAt: endedAt)
    }

    private func series(
        _ ids: [String], state: AttemptSessionState, kind: AttemptSessionKind = .practice,
        endedAt: Date? = nil
    ) -> PracticeSeries {
        PracticeSeries(
            session: session(kind: kind, endedAt: endedAt), state: state,
            exercises: ids.map { exercise($0) })
    }

    // ------------------------------------------------- quelles questions, et pourquoi

    @Test("un test de positionnement ne pose QUE des questions de positionnement")
    func placementTypes() {
        // Sans ce filtre, le test servirait les questions d'entraînement et ne
        // positionnerait rien : c'est la règle du web, à la ligne.
        #expect(practiceTypes(kind: .placement, hasText: false) == [.positioning])
        // Même avec un texte : le genre de la série l'emporte.
        #expect(practiceTypes(kind: .placement, hasText: true) == [.positioning])
    }

    @Test("une série rattachée à un texte ne pose que de la compréhension")
    func textTypes() {
        #expect(practiceTypes(kind: .practice, hasText: true) == [.comprehension])
    }

    @Test("un entraînement ordinaire pose reformulation ET compréhension")
    func practiceTypesDefault() {
        #expect(practiceTypes(kind: .practice, hasText: false) == [.reformulation, .comprehension])
    }

    @Test("le positionnement n'est JAMAIS posé par un entraînement")
    func positioningNeverLeaks() {
        // Un exercice de positionnement dans une série d'entraînement
        // compterait des points sur des questions qui servent à jauger.
        #expect(practiceTypes(kind: .practice, hasText: false).contains(.positioning) == false)
        #expect(practiceTypes(kind: .practice, hasText: true).contains(.positioning) == false)
    }

    // ------------------------------------------------------- ce qui règle une question

    @Test("une question trouvée est réglée")
    func settledWhenCorrect() {
        let s = series(
            ["ex-1", "ex-2"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [AttemptItemState(exerciseId: "ex-1", tries: 1, correct: true)]))
        #expect(s.isSettled(exercise("ex-1")))
        #expect(s.current?.id == "ex-2")
    }

    @Test("une question écartée est réglée, sans avoir été répondue")
    func settledWhenSkipped() {
        // Sauter vaut régler : la question a été retirée pendant la série, on
        // ne la repose pas, et elle n'entre dans aucun chiffre.
        let s = series(
            ["ex-1", "ex-2"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [AttemptItemState(exerciseId: "ex-1", tries: 0, skipped: true)]))
        #expect(s.isSettled(exercise("ex-1")))
        #expect(s.settledCount == 1)
    }

    @Test("une question est réglée quand les essais sont épuisés, et pas avant")
    func settledWhenTriesExhausted() {
        let plafond = 2
        let unEssai = series(
            ["ex-1"],
            state: AttemptSessionState(
                maxTries: plafond, items: [AttemptItemState(exerciseId: "ex-1", tries: 1)]))
        #expect(unEssai.isSettled(exercise("ex-1")) == false)
        #expect(unEssai.current?.id == "ex-1")

        let deuxEssais = series(
            ["ex-1"],
            state: AttemptSessionState(
                maxTries: plafond, items: [AttemptItemState(exerciseId: "ex-1", tries: 2)]))
        #expect(deuxEssais.isSettled(exercise("ex-1")))
        #expect(deuxEssais.current == nil)
    }

    @Test("le plafond vient de la base : le même état conclut autrement si Aïda le change")
    func maxTriesComesFromTheBase() {
        let items = [AttemptItemState(exerciseId: "ex-1", tries: 2)]
        let plafondDeux = series(
            ["ex-1"], state: AttemptSessionState(maxTries: 2, items: items))
        let plafondTrois = series(
            ["ex-1"], state: AttemptSessionState(maxTries: 3, items: items))
        // Deux essais faits : réglé sous un plafond de 2, encore ouvert sous 3.
        // C'est la preuve qu'aucun nombre n'est écrit dans cette dérivation.
        #expect(plafondDeux.isSettled(exercise("ex-1")))
        #expect(plafondTrois.isSettled(exercise("ex-1")) == false)
    }

    @Test("une question jamais tentée n'est pas réglée")
    func untouchedIsNotSettled() {
        let s = series(["ex-1"], state: AttemptSessionState(maxTries: 2, items: []))
        #expect(s.isSettled(exercise("ex-1")) == false)
        #expect(s.current?.id == "ex-1")
    }

    // ------------------------------------------------------------ laquelle est en cours

    @Test("la question en cours est la PREMIÈRE non réglée, dans l'ordre de la base")
    func currentIsFirstUnsettled() {
        // ex-1 trouvée, ex-2 encore ouverte, ex-3 déjà écartée : c'est ex-2 —
        // et surtout pas ex-3, que l'ordre d'arrivée mettrait en dernier.
        let s = series(
            ["ex-1", "ex-2", "ex-3"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [
                    AttemptItemState(exerciseId: "ex-1", tries: 1, correct: true),
                    AttemptItemState(exerciseId: "ex-3", skipped: true),
                ]))
        #expect(s.current?.id == "ex-2")
        #expect(s.settledCount == 2)
        #expect(s.total == 3)
        #expect(s.isOver == false)
    }

    @Test("tout réglé : plus de question en cours, la série est finie")
    func seriesOverWhenAllSettled() {
        let s = series(
            ["ex-1", "ex-2"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [
                    AttemptItemState(exerciseId: "ex-1", correct: true),
                    AttemptItemState(exerciseId: "ex-2", tries: 2),
                ]))
        #expect(s.current == nil)
        #expect(s.isOver)
        #expect(s.progress == 1)
    }

    @Test("une série close en base est finie, même s'il restait des questions")
    func closedSessionIsOver() {
        // « Terminer » au milieu d'une série mène au même écran de fin : la
        // ligne porte une date, et c'est elle qui tranche, pas le compte des
        // questions restantes.
        let s = series(
            ["ex-1", "ex-2"], state: AttemptSessionState(maxTries: 2, items: []),
            endedAt: Date(timeIntervalSince1970: 1_000))
        #expect(s.current?.id == "ex-1")
        #expect(s.isOver)
    }

    @Test("une série sans question ne divise pas par zéro")
    func emptySeries() {
        let s = series([], state: AttemptSessionState(maxTries: 2, items: []))
        #expect(s.total == 0)
        #expect(s.progress == 0)
        #expect(s.current == nil)
        #expect(s.isOver)
    }

    @Test("un état qui parle d'une question absente de la série ne la fait pas apparaître")
    func foreignItemIsIgnored() {
        // `attempt_session_state` rend les lignes de la série ; une question
        // dépubliée depuis peut y figurer sans être dans la liste lue. Elle ne
        // doit ni s'ajouter au total ni compter comme réglée.
        let s = series(
            ["ex-1"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [
                    AttemptItemState(exerciseId: "ex-1", correct: true),
                    AttemptItemState(exerciseId: "ex-parti", correct: true),
                ]))
        #expect(s.total == 1)
        #expect(s.settledCount == 1)
    }

    @Test("la barre d'avancement suit l'état de la base")
    func progressFollowsState() {
        let s = series(
            ["ex-1", "ex-2", "ex-3", "ex-4"],
            state: AttemptSessionState(
                maxTries: 2,
                items: [
                    AttemptItemState(exerciseId: "ex-1", correct: true),
                    AttemptItemState(exerciseId: "ex-2", tries: 2),
                ]))
        #expect(s.progress == 0.5)
    }

    @Test("une question est retrouvée par son identifiant, pour le retour sur la réponse")
    func lookupById() {
        let s = series(["ex-1", "ex-2"], state: AttemptSessionState(maxTries: 2, items: []))
        #expect(s.exercise(id: "ex-2")?.prompt == "Consigne ex-2")
        #expect(s.exercise(id: "ex-absent") == nil)
    }
}
