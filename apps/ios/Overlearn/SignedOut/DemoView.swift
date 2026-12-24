import OverlearnKit
import SwiftUI

/**
 LA DÉMONSTRATION — port de `/demo`.

 Trois choses, dans l'ordre du web : l'accueil de l'élève, un exercice avec son
 explication, une lecture. Aucun compte, aucune écriture : les textes viennent de
 `ui_strings`, les matières du référentiel public.
 */
struct DemoView: View {
    let translations: TranslationStore
    @Binding var path: [SignedOutDestination]

    @Environment(PublicStore.self) private var site
    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        if site.settings.demoOpen {
            open
        } else {
            PageScaffold(
                titleKey: "demo.title", translator: translator, scheme: scheme,
                identifier: "ecran-demo-fermee"
            ) {
                StatusMessage(
                    key: "demo.closed", tone: .info, translator: translator, scheme: scheme)
                exit
            }
        }
    }

    private var open: some View {
        PageScaffold(
            titleKey: "demo.title", translator: translator, scheme: scheme,
            identifier: "ecran-demo", introKey: "demo.intro"
        ) {
            TokenChip(
                text: translator("demo.badge"), scheme: scheme, foreground: OverLearnComponent.chipFg,
                background: OverLearnComponent.chipBg)
            note

            SectionTitle(key: "demo.home", translator: translator, scheme: scheme)
            ChildProse(text: translator("site.how.1.body"), scheme: scheme)
            DemoHomePreview(
                subjects: site.subjects, translator: translator, locale: locale, scheme: scheme)
            ChildProse(
                text: translator("site.hero.preview"), scheme: scheme,
                size: OverLearnTypography.textBodySmall, color: .textMuted)

            SectionTitle(key: "demo.exercise", translator: translator, scheme: scheme)
            ChildProse(text: translator("site.how.3.body"), scheme: scheme)
            SampleQuestionCard(translator: translator, scheme: scheme)
            note

            SectionTitle(key: "demo.reading", translator: translator, scheme: scheme)
            OutlineCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    Text(translator("demo.reading.title"))
                        .titleStyle(OverLearnTypography.textCardTitle, scheme)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(paragraphs, id: \.self) { ChildProse(text: $0, scheme: scheme) }
                }
            }

            if site.settings.signUpOpen {
                Button { path = [.signUp] } label: { Text(translator("welcome.cta.signUp")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("lien-inscription")
            }
            exit
        }
    }

    private var paragraphs: [String] {
        translator("demo.reading.body").components(separatedBy: "\n\n")
    }

    private var note: some View {
        ChildProse(
            text: translator("demo.note"), scheme: scheme,
            size: OverLearnTypography.textBodySmall, color: .textMuted)
    }

    private var exit: some View {
        Button { path = [] } label: { Text(translator("demo.exit")) }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-quitter-demo")
    }
}

/// L'accueil d'un élève, en figurant : rien n'y est touchable, et VoiceOver le
/// lit comme du texte.
private struct DemoHomePreview: View {
    let subjects: [Subject]
    let translator: Translator
    let locale: OverlearnLocale
    let scheme: ColorScheme

    /// L'avatar du figurant : les pièces de `demo-home.tsx`.
    private static let avatar = AvatarChoice(
        skin: "skin-3", hair: "hair-tresses", outfit: "outfit-boheme")
    private static let shapes = [
        "skin-3": "skin-3", "hair-tresses": "hair-tresses", "outfit-boheme": "outfit-boheme",
    ]

    var body: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                Text(
                    translator(
                        "site.preview.greeting", ["name": .text(translator("demo.child.name"))])
                )
                .titleStyle(OverLearnTypography.textTitle, scheme)
                TokenChip(
                    text: translator("child.home.streak", ["days": .number(7)]), scheme: scheme,
                    foreground: OverLearnComponent.celebrateFg,
                    background: OverLearnComponent.celebrateBg)

                HStack(alignment: .top, spacing: OverLearnSpace.stackSm) {
                    AvatarPortrait(choice: Self.avatar, shapes: Self.shapes, size: .small)
                    ChildProse(
                        text: translator("site.preview.message"), scheme: scheme,
                        size: OverLearnTypography.textBodySmall,
                        color: OverLearnComponent.bubbleFg)
                        .padding(OverLearnSpace.stackSm)
                        .background(
                            RoundedRectangle(cornerRadius: OverLearnComponent.bubbleRadius)
                                .fill(OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme))
                        )
                }

                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Eyebrow(key: "child.home.daily", translator: translator, scheme: scheme)
                    Text(translator("demo.reading.title"))
                        .titleStyle(OverLearnTypography.textCardTitle, scheme)
                    ChildProse(
                        text: translator(
                            "child.home.level",
                            ["level": .text(translator("demo.child.level"))]),
                        scheme: scheme, size: OverLearnTypography.textBodySmall,
                        color: .textSecondary)
                }

                if !subjects.isEmpty {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        Eyebrow(
                            key: "child.home.subjects", translator: translator, scheme: scheme)
                        ForEach(subjects) { subject in
                            TokenChip(
                                text: subject.shortName(locale), scheme: scheme,
                                foreground: OverLearnComponent.chipFg,
                                background: OverLearnComponent.chipBg)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("apercu-accueil")
    }
}

/// La question d'essai (`sample-question.tsx`). La bonne réponse est écrite ici
/// parce que la question l'est aussi, dans `ui_strings` : ce n'est pas un
/// exercice de la base, et rien n'est enregistré.
private struct SampleQuestionCard: View {
    let translator: Translator
    let scheme: ColorScheme

    @State private var selection = ""
    @State private var isAnswered = false

    private var choices: [ExerciseChoice] {
        [
            ExerciseChoice(id: "a", label: translator("site.sample.choice.a")),
            ExerciseChoice(id: "b", label: translator("site.sample.choice.b")),
            ExerciseChoice(id: "c", label: translator("site.sample.choice.c")),
        ]
    }

    private var isCorrect: Bool { selection == "a" }

    var body: some View {
        if isAnswered {
            FeedbackPanel(isSuccess: isCorrect, scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    ChildProse(
                        text: isCorrect
                            ? translator("practice.correct") : translator("practice.wrong"),
                        scheme: scheme, size: OverLearnTypography.textCardTitle,
                        color: isCorrect ? .feedbackSuccessFg : .feedbackErrorFg)
                        .accessibilityIdentifier("verdict")
                    ChildProse(text: translator("site.sample.prompt"), scheme: scheme)
                    Text(translator("practice.explanation"))
                        .titleStyle(OverLearnTypography.textCardTitle, scheme)
                        .accessibilityAddTraits(.isHeader)
                    // L'explication arrive dans les deux cas : c'est tout le
                    // propos.
                    ChildProse(text: translator("site.sample.explanation"), scheme: scheme)
                        .accessibilityIdentifier("explication")
                    Button {
                        selection = ""
                        isAnswered = false
                    } label: {
                        Text(translator("site.sample.again"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-reessayer-question")
                }
            }
        } else {
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    ChildProse(text: translator("site.sample.prompt"), scheme: scheme)
                    AnswerCards(
                        choices: choices, selection: $selection,
                        legendKey: "practice.choose.answer", translator: translator,
                        scheme: scheme, isEnabled: true)
                    Button { isAnswered = true } label: { Text(translator("practice.answer")) }
                        .buttonStyle(AccentButtonStyle(scheme: scheme))
                        .disabled(selection.isEmpty)
                        .accessibilityIdentifier("bouton-valider-reponse")
                }
            }
        }
    }
}
