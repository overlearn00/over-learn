import OverlearnKit
import SwiftUI

/**
 LA PROGRESSION D'UN ENFANT, vue par son parent — port de
 `/espace-parent/enfants/[id]/progres`.

 Des agrégats, et une phrase qui dit pourquoi : le parent voit ce qui est acquis
 et ce qui reste à revoir, jamais chaque réponse. Un enfant qui se sait relu
 réponse par réponse n'ose plus se tromper.

 Aucun bouton ne change le niveau suggéré par un positionnement : il s'applique
 depuis la fiche de l'enfant, comme sur le web.
 */
struct ChildProgressDetailView: View {
    let store: ParentStore
    let translations: TranslationStore
    let child: ChildProfile
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    /// Les chiffres de CET enfant : ceux du profil ouvert juste avant ne
    /// doivent pas paraître sous son prénom pendant la lecture.
    private var detail: ChildProgressDetail? {
        store.progress.flatMap { $0.childId == child.id ? $0 : nil }
    }

    var body: some View {
        PageScaffold(
            titleKey: "progress.parent.title", titleVars: ["name": .text(child.firstName)],
            translator: translator, scheme: scheme, identifier: "ecran-progression-enfant",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
                retry: detail == nil
                    ? { Task { await store.loadProgress(childId: child.id) } } : nil)

            if let detail {
                if detail.metrics.exercisesAttempted == 0 {
                    EmptyCard(
                        title: translator("progress.parent.empty.title"),
                        message: translator("progress.parent.empty"), scheme: scheme,
                        identifier: "progression-vide")
                } else {
                    figures(detail.metrics)
                    SubjectProgressList(
                        metrics: detail.metrics, subjects: store.subjects,
                        translator: translator, locale: locale, scheme: scheme)
                    ReviewList(
                        items: detail.toReview, subjects: store.subjects,
                        translator: translator, locale: locale, scheme: scheme)
                }
                placement(detail)
                ChildProse(
                    text: translator("progress.aggregate.note"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            } else if store.errorKey == nil {
                ChildProse(
                    text: translator("common.loading"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }

            Button(action: close) { Text(translator("common.back")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-retour")
        }
        .task { await store.loadProgress(childId: child.id) }
    }

    private func figures(_ metrics: ChildMetrics) -> some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            MetricCard(
                label: translator("progress.answered"), value: Double(metrics.exercisesAttempted),
                locale: locale, scheme: scheme, identifier: "chiffre-repondues")
            MetricCard(
                label: translator("progress.correct"), value: Double(metrics.solved),
                locale: locale, scheme: scheme, identifier: "chiffre-bonnes")
            MetricCard(
                label: translator("progress.without.hints"),
                value: Double(metrics.solvedWithoutHints),
                locale: locale, scheme: scheme, identifier: "chiffre-sans-aide")
            MetricCard(
                label: translator("progress.minutes"), value: metrics.minutesSpent,
                locale: locale, scheme: scheme, identifier: "chiffre-minutes")
        }
    }

    private func placement(_ detail: ChildProgressDetail) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                SectionTitle(key: "placement.title", translator: translator, scheme: scheme)
                ChildProse(
                    text: placementText(detail.placement),
                    scheme: scheme, size: OverLearnTypography.textBodySmall,
                    color: .textSecondary)
                    .accessibilityIdentifier("positionnement")
            }
        }
    }

    /// Le niveau conseillé, sinon la date du test, sinon « aucun test ».
    private func placementText(_ placement: FinishedPlacement?) -> String {
        if let code = placement?.suggestedLevelCode {
            let name = store.levels.first { $0.code == code }?.name(locale) ?? code
            return translator("placement.suggestion", ["level": .text(name)])
        }
        if let day = placement?.endedAt {
            return translator(
                "placement.taken",
                [
                    "date": .text(
                        OverlearnFormat.date(day, locale, timeZone: store.account?.timezone))
                ])
        }
        return translator("placement.none")
    }
}
