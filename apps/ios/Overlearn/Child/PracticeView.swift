import OverlearnKit
import SwiftUI

/**
 LE LECTEUR D'EXERCICE.

 Quatre états, nommés dans `PracticeStage` et non devinés : la question, le
 retour sur la réponse, la fin de série, l'échec de lecture. Le web les porte
 dans son adresse (`?f=`, `?x=`, `?left=`) parce qu'une page rendue côté serveur
 n'a pas d'autre mémoire ; `docs/ios/parite.md` prévient que les reproduire ici
 en « URL internes » serait le piège.

 QUAND MONTRE-T-ON L'EXPLICATION ? Dès que la question est RÉGLÉE : bonne
 réponse, ou essais épuisés. Pas avant. L'afficher après un premier essai raté
 donnerait la réponse juste avant le second essai, et le second essai ne
 mesurerait plus rien. La règle du produit — « chaque exercice s'explique » —
 est tenue : aucune question ne se termine sans son explication.

 LA BONNE RÉPONSE EST DITE, elle aussi, et au même moment. Elle ne vient pas
 d'une colonne — un client ne peut pas lire `correct_choice_id` — mais de
 `settled_exercise_answer`, qui ne répond que sur une question déjà réglée dans
 CETTE série.

 L'ÉTAT N'EST JAMAIS GARDÉ : il est redemandé à la base après chaque réponse.
 Cette vue ne tient qu'une chose, et c'est de la saisie : le choix coché, qui
 n'existe pas encore pour la base.
 */
struct PracticeView: View {
    let store: ChildStore
    let translations: TranslationStore
    /**
     RELIRE LE TEXTE D'UNE QUESTION, sans quitter la série.

     Le web pose le même lien (`practice.reread`) partout où une question de
     compréhension porte un texte : sur la question elle-même et sur le retour
     qui la règle. Il est nécessaire — l'exercice du jour peut poser la question
     d'un texte que l'enfant n'a pas ouvert, et répondre sans l'avoir lu n'est
     pas un exercice, c'est une devinette.

     La série ne bouge pas pendant ce temps : elle vit dans `ChildStore`, et le
     lecteur se pose DEVANT elle.
     */
    let reread: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    /// LE CHOIX COCHÉ, et rien d'autre. Il est remis à zéro à chaque nouvelle
    /// question : sans cela, la réponse « b » de la question précédente
    /// resterait cochée sur la suivante — et l'enfant validerait sans avoir
    /// choisi.
    @State private var selection = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        ChildScaffold(identifier: "ecran-serie", messageTick: store.messageTick) {
            switch store.stage {
            case .question(let exercise, let triesLeft):
                question(exercise, triesLeft: triesLeft)
            case .feedback(let feedback):
                self.feedback(feedback)
            case .finished(let summary):
                finished(summary)
            case .failed(let key):
                failure(key)
            case .loading, nil:
                loading
            }
        }
        // La question change : le choix coché repart à zéro.
        .onChange(of: currentExerciseId) { _, _ in selection = "" }
    }

    /// L'identifiant de la question posée, ou vide : c'est lui qui dit qu'on a
    /// changé de question, et non le compteur, qui ne bouge pas entre deux
    /// essais sur la même.
    private var currentExerciseId: String {
        if case .question(let exercise, _) = store.stage { return exercise.id }
        return ""
    }

    // ------------------------------------------------------------- l'attente

    private var loading: some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            ProgressView()
            Text(translator("common.loading"))
                .font(.overlearnBody(OverLearnTypography.textBody))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("serie-chargement")
    }

    // ------------------------------------------------------------ la question

    @ViewBuilder private func question(_ exercise: Exercise, triesLeft: Int?) -> some View {
        Text(translator("practice.title"))
            .titleStyle(OverLearnTypography.textTitle, scheme)
            .accessibilityAddTraits(.isHeader)

        if let series = store.series {
            // L'AVANCEMENT SE VOIT, IL NE SE COMPTE PAS — mais le compteur reste
            // écrit, pour le lecteur d'écran et pour qui préfère les chiffres.
            Text(
                translator(
                    "practice.question.counter",
                    [
                        "current": .number(Double(series.settledCount + 1)),
                        "total": .number(Double(series.total)),
                    ])
            )
            .font(.overlearnBody(OverLearnTypography.textBodySmall))
            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            .accessibilityIdentifier("compteur-questions")

            ProgressTrack(progress: series.progress, scheme: scheme)
        }

        StatusMessage(
            key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
            identifier: "message-erreur")
        // `info` et non `erreur` : une question RETIRÉE n'est pas une faute de
        // l'enfant. Le message est neutre et passé.
        StatusMessage(
            key: store.infoKey, tone: .info, translator: translator, scheme: scheme,
            identifier: "message-info")

        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ChildProse(text: exercise.prompt, scheme: scheme)
                    .accessibilityIdentifier("consigne")

                // IL RESTE UN ESSAI : on annonce l'erreur, et PAS l'explication.
                //
                // La phrase porte un nombre, donc elle est construite par le
                // traducteur ici et non par `StatusMessage`, qui ne prend qu'une
                // clé sans variables.
                if let triesLeft, triesLeft > 0 {
                    ChildProse(
                        text: translator(
                            "practice.try.again", ["count": .number(Double(triesLeft))]),
                        scheme: scheme,
                        size: OverLearnTypography.textBodySmall,
                        color: .feedbackErrorFg)
                        .accessibilityIdentifier("essais-restants")
                }

                AnswerCards(
                    choices: exercise.choices, selection: $selection,
                    legendKey: "practice.choose.answer", translator: translator,
                    scheme: scheme, isEnabled: !store.isWorking)

                // Le seul aplat corail de l'écran : c'est lui qui fait avancer.
                Button {
                    Task {
                        await store.answer(exerciseId: exercise.id, choiceId: selection)
                    }
                } label: {
                    Text(translator("practice.answer"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-valider-reponse")

                rereadButton(exercise)
            }
        }

        /*
          ARRÊTER EN COURS DE ROUTE MÈNE AU MÊME ÉCRAN DE FIN qu'une série menée
          jusqu'au bout. La recette du 11 novembre 2026 avait relevé l'inverse
          sur le web : « Terminer » au milieu d'une série renvoyait sur « Mes
          progrès », sans récapitulatif ni félicitations. L'enfant qui s'arrête
          à la troisième question sur cinq a quand même travaillé trois
          questions, et il ne l'apprenait nulle part.
        */
        Button {
            Task { await store.endSeries() }
        } label: {
            Text(translator("practice.finish"))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .disabled(store.isWorking)
        .accessibilityIdentifier("bouton-terminer")
    }

    // ------------------------------------------------- le retour sur la réponse

    @ViewBuilder private func feedback(_ feedback: PracticeFeedback) -> some View {
        Text(translator("practice.title"))
            .titleStyle(OverLearnTypography.textTitle, scheme)
            .accessibilityAddTraits(.isHeader)

        FeedbackPanel(isSuccess: feedback.wasCorrect, scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                // JAMAIS LA COULEUR SEULE : la phrase dit le verdict, et c'est
                // elle que VoiceOver annonce.
                Text(
                    translator(feedback.wasCorrect ? "practice.correct" : "practice.wrong")
                )
                .font(
                    .overlearnBody(
                        OverLearnTypography.textCardTitle, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(
                    OverLearnTheme.color(
                        feedback.wasCorrect ? .feedbackSuccessFg : .feedbackErrorFg, scheme)
                )
                .accessibilityIdentifier("verdict")

                ChildProse(text: feedback.exercise.prompt, scheme: scheme)

                // LA BONNE RÉPONSE, AVANT LE « POURQUOI ». Un élève qui s'est
                // trompé deux fois lit d'abord ce qu'il fallait répondre ;
                // l'explication n'a de sens qu'une fois la réponse connue.
                if let correctLabel = feedback.correctLabel {
                    ChildProse(
                        text: translator(
                            "practice.correct.answer", ["answer": .text(correctLabel)]),
                        scheme: scheme)
                        .accessibilityIdentifier("bonne-reponse")
                }

                if !feedback.exercise.explanation.isEmpty {
                    Text(translator("practice.explanation"))
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .accessibilityAddTraits(.isHeader)
                    ChildProse(text: feedback.exercise.explanation, scheme: scheme)
                        .accessibilityIdentifier("explication")
                }

                // C'est l'action qui fait avancer, donc le corail de l'écran.
                Button {
                    Task { await store.continueAfterFeedback() }
                } label: {
                    Text(
                        translator(feedback.hasNext ? "practice.next" : "practice.finish"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-suivant")

                rereadButton(feedback.exercise)
            }
        }
        // Pas d'identifiant sur le panneau : il écraserait celui du verdict, de
        // la bonne réponse, de l'explication et du bouton (voir le commentaire
        // de `ChildHomeView.dailyCard`). Le panneau se reconnaît à son verdict.
    }

    /**
     « RELIRE LE TEXTE » — seulement quand il y a un texte à relire.

     Le `slug` vient de la question (`exercises.texts(slug)`), donc de la base :
     l'écran ne devine pas quel texte va avec quelle question. Sans `slug`, pas
     de bouton — une question de reformulation n'a pas de texte, et un bouton
     qui n'ouvrirait rien est pire qu'un bouton absent.

     AU CONTOUR, jamais en corail : l'accent de cet écran appartient au bouton
     qui fait avancer (valider, puis continuer). Relire est un détour, utile,
     mais ce n'est pas ce qu'on attend de l'enfant.
     */
    @ViewBuilder private func rereadButton(_ exercise: Exercise) -> some View {
        if let slug = exercise.textSlug, !slug.isEmpty {
            Button {
                reread(slug)
            } label: {
                Text(translator("practice.reread"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .disabled(store.isWorking)
            .accessibilityIdentifier("bouton-relire-le-texte")
        }
    }

    // ------------------------------------------------------- la fin de série

    @ViewBuilder private func finished(_ summary: PracticeSummary) -> some View {
        Text(translator("practice.done.title"))
            .titleStyle(OverLearnTypography.textTitle, scheme)
            .accessibilityAddTraits(.isHeader)

        StatusMessage(
            key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
            identifier: "message-erreur")

        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                // LE MOMENT DE RÉCOMPENSE. L'avatar du web n'est pas là : il est
                // dessiné dans le code React (ADR 0020) et arrive en I5. La
                // phrase, elle, est la même — et c'est elle qui félicite.
                ChildProse(
                    text: translator(
                        summary.metrics.isPerfect
                            ? "practice.done.perfect" : "practice.done.praise"),
                    scheme: scheme)
                    .accessibilityIdentifier("felicitations")

                /*
                  LE SCORE VIENT DE LA BASE, ET IL EST DIT POSITIVEMENT.

                  « 2 bonnes réponses sur 2 » est un constat ; « Tu as réussi 2
                  questions sur 2 » est un travail reconnu. Et jamais de
                  pourcentage : un enfant qui lit « 50 % » n'apprend rien sur ce
                  qu'il doit revoir.
                */
                Text(
                    translator(
                        "practice.done.score",
                        [
                            "correct": .number(Double(summary.metrics.solved)),
                            "total": .number(Double(summary.metrics.exercisesAttempted)),
                        ])
                )
                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .accessibilityIdentifier("score")

                /*
                  FIN D'UN POSITIONNEMENT : on dit le score, et on dit aussi ce
                  qui NE SE PASSE PAS. Le niveau n'est pas changé — la règle qui
                  traduirait un score en niveau suggéré n'est pas tranchée
                  (décision d'Aïda), et un enfant déplacé sur un critère inventé
                  serait pire qu'un enfant non positionné.
                */
                if summary.isPlacement {
                    ChildProse(
                        text: translator("practice.placement.done"), scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                        .accessibilityIdentifier("positionnement-sans-effet")
                }
            }
        }

        /*
          LES BADGES TOMBÉS PENDANT CETTE SÉRIE (I6).

          Ils ne sont montrés que s'il y en a : une section « Badges gagnés »
          vide sur une série ordinaire dirait à l'enfant qu'il lui en manque.
          La liste vient de la base, bornée par l'heure de début de la série —
          un badge gagné hier n'est pas une récompense de maintenant.
        */
        if !summary.badges.isEmpty {
            SectionTitle(
                key: "practice.done.badges", translator: translator, scheme: scheme)
            ForEach(summary.badges) { badge in
                BadgeChip(badge: badge, translator: translator)
                    .accessibilityIdentifier("badge-de-la-serie-\(badge.code)")
            }
        }

        //
        // « FAIRE UNE AUTRE SÉRIE » n'est pas ici non plus, et c'est le lot
        // suivant : le bouton du web mène à l'écran de choix de matière, qui
        // n'existe pas encore. Un bouton dont la destination manque vaut moins
        // qu'un bouton absent. Le retour à l'accueil, lui, FERME la série —
        // un écran de fin qui la laisse ouverte compterait encore le temps
        // passé.

        Button {
            Task { await store.returnHome() }
        } label: {
            Text(translator("practice.done.home"))
        }
        .buttonStyle(AccentButtonStyle(scheme: scheme))
        .disabled(store.isWorking)
        .accessibilityIdentifier("bouton-retour-accueil")
    }

    // ------------------------------------------------------------- l'échec

    @ViewBuilder private func failure(_ key: String) -> some View {
        StatusMessage(
            key: key, tone: .error, translator: translator, scheme: scheme,
            identifier: "message-erreur")

        #if DEBUG
            if let diagnostic = store.lastDiagnostic {
                Text(diagnostic)
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .accessibilityIdentifier("diagnostic-echec")
            }
        #endif

        Button {
            Task { await store.returnHome() }
        } label: {
            Text(translator("common.back"))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityIdentifier("bouton-retour-accueil")
    }
}
