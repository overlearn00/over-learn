import Foundation
import Testing

@testable import OverlearnKit

/**
 CE QUI RESTE DE LA SÉRIE CÔTÉ CLIENT, ET CE QUI N'Y EST PLUS.

 Cette suite vérifiait une DÉRIVATION : ce qui règle une question, laquelle est
 en cours, quels types une série pose. Ces trois conclusions sont parties en SQL
 (`practice_session_view`, migration `20261209120000`) et sont désormais tenues
 par les épreuves pgTAP de `supabase/tests/C5_practice_session_view.sql` — qui
 les tentent par la porte publique, avec le rôle d'un parent, et qui peuvent
 changer le plafond d'`app_settings` pour montrer que la conclusion suit.

 Ce qui reste ici est de la PRÉSENTATION, et c'est tout ce qu'un client doit
 faire : retrouver la question que la base a désignée, compter ce qu'il affiche,
 et ne pas diviser par zéro. Si une épreuve de cette suite recommence un jour à
 décider ce qui est réglé, c'est que la logique est revenue dans le client.
 */
@Suite("La série, vue par l'écran")
struct PracticeSeriesTests {
    private func exercise(_ id: String, type: ExerciseType = .reformulation) -> Exercise {
        Exercise(
            id: id, type: type, subjectCode: "francais",
            prompt: "Consigne \(id)", explanation: "Explication \(id)",
            choices: [ExerciseChoice(id: "a", label: "A"), ExerciseChoice(id: "b", label: "B")])
    }

    private func item(_ id: String, settled: Bool = false) -> PracticeItem {
        PracticeItem(
            exercise: exercise(id), tries: settled ? 2 : 0, correct: false, skipped: false,
            settled: settled)
    }

    private func series(
        _ items: [PracticeItem], current: String?, endedAt: Date? = nil
    ) -> PracticeSeries {
        PracticeSeries(
            session: AttemptSession(
                id: "serie-1", childId: "enfant-1", kind: .practice, subjectCode: "francais",
                levelCode: "cm1", endedAt: endedAt),
            maxTries: 2,
            items: items,
            settledCount: items.filter(\.settled).count,
            currentExerciseId: current)
    }

    // ------------------------------------------- la question en cours est DONNÉE

    @Test("la question en cours est celle que la base désigne, pas la première non réglée")
    func currentComesFromTheBase() {
        /*
          LE TEST QUI DIT QUE LA RÈGLE A BIEN DÉMÉNAGÉ.

          Ici, la première question n'est pas réglée — et pourtant la base
          désigne la deuxième. L'écran suit la base. Avant ce lot, il aurait
          « corrigé » la réponse du serveur en reprenant la première, et c'est
          exactement la divergence qu'on vient de supprimer : le jour où la
          fonction SQL choisira autrement (un ordre, une reprise, une révision),
          aucun client n'aura à être modifié.
        */
        let s = series([item("ex-1"), item("ex-2")], current: "ex-2")
        #expect(s.current?.exercise.id == "ex-2")
    }

    @Test("une question en cours inconnue de la liste ne fait rien apparaître")
    func unknownCurrentIsIgnored() {
        // Une question dépubliée entre deux lectures : la base peut nommer un
        // identifiant que la liste ne porte plus. L'écran passe à la fin de
        // série plutôt que d'afficher une question qu'il n'a pas.
        let s = series([item("ex-1", settled: true)], current: "ex-9")
        #expect(s.current == nil)
        #expect(s.isOver)
    }

    @Test("aucune question en cours : la série est finie")
    func noCurrentMeansOver() {
        let s = series([item("ex-1", settled: true)], current: nil)
        #expect(s.isOver)
        #expect(s.progress == 1)
    }

    @Test("une série close est finie, même s'il restait une question à poser")
    func closedSessionIsOver() {
        // « Terminer » au milieu d'une série mène au même écran de fin : la
        // ligne porte une date, et c'est elle qui tranche.
        let s = series(
            [item("ex-1"), item("ex-2")], current: "ex-1",
            endedAt: Date(timeIntervalSince1970: 1_000))
        #expect(s.isOver)
    }

    // ------------------------------------------------------ ce que l'écran compte

    @Test("l'avancement compte les questions affichées")
    func progressCountsWhatIsShown() {
        let s = series(
            [item("ex-1", settled: true), item("ex-2", settled: true), item("ex-3")],
            current: "ex-3")
        #expect(s.total == 3)
        #expect(s.settledCount == 2)
        #expect(s.progress > 0.66 && s.progress < 0.67)
    }

    @Test("une série sans question ne divise pas par zéro")
    func emptySeries() {
        let s = series([], current: nil)
        #expect(s.total == 0)
        #expect(s.progress == 0)
        #expect(s.current == nil)
        #expect(s.isOver)
    }

    @Test("une question se retrouve par son identifiant, pour le retour sur la réponse")
    func itemById() {
        // C'est ainsi que l'écran retrouve CELLE qu'on vient de quitter :
        // l'état relu désigne déjà la suivante.
        let s = series([item("ex-1", settled: true), item("ex-2")], current: "ex-2")
        #expect(s.item(id: "ex-1")?.settled == true)
        #expect(s.item(id: "absente") == nil)
    }

    @Test("le plafond est porté par la série, jamais écrit dans l'écran")
    func maxTriesIsCarried() {
        // L'écran l'affiche (« il te reste 1 essai »), il ne le décide pas :
        // c'est `app_settings`, par la fonction SQL.
        let s = series([item("ex-1")], current: "ex-1")
        #expect(s.maxTries == 2)
    }
}
