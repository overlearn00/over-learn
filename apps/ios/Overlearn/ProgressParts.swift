import OverlearnKit
import SwiftUI

/**
 LES PIÈCES D'UNE PROGRESSION, communes à l'enfant et à son parent.

 Les deux pages montrent les mêmes chiffres, rendus par les mêmes fonctions SQL.
 Deux dessins finiraient par dire la même chose de deux façons.
 */

/// Un chiffre et son étiquette, en colonne : trois grands nombres sur une ligne
/// de téléphone tomberaient à une taille où ils ne sont plus grands.
struct MetricCard: View {
    /// L'étiquette déjà traduite : chaque écran nomme sa clé en toutes lettres.
    let label: String
    let value: Int
    let locale: OverlearnLocale
    let scheme: ColorScheme
    let identifier: String

    var body: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(
                        .overlearnBody(
                            OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                    )
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                // Le nombre est écrit par `FormatStyle`, jamais par une
                // interpolation : la langue décide du séparateur de milliers.
                Text(OverlearnFormat.number(Double(value), locale))
                    .titleStyle(OverLearnTypography.textDisplay, scheme)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

/// Une barre par matière commencée, et la phrase dessous : jamais une
/// information portée par la seule forme.
struct SubjectProgressList: View {
    let metrics: ChildMetrics
    let subjects: [Subject]
    let translator: Translator
    let locale: OverlearnLocale
    let scheme: ColorScheme

    private var lines: [(subject: Subject, progress: SubjectProgress)] {
        subjects.compactMap { subject in
            metrics.bySubject[subject.code].map { (subject, $0) }
        }
    }

    var body: some View {
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "progress.by.subject", translator: translator, scheme: scheme)

                ForEach(lines, id: \.subject.code) { subject, progress in
                    OutlineCard(scheme: scheme) {
                        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                            Text(subject.name(locale))
                                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                                .accessibilityAddTraits(.isHeader)
                            // La part est calculée pour la barre, et c'est de
                            // l'affichage : aucune décision n'en dépend.
                            ProgressTrack(
                                progress: progress.attempted > 0
                                    ? Double(progress.solved) / Double(progress.attempted) : 0,
                                scheme: scheme)
                            ChildProse(
                                text: translator(
                                    "progress.ratio",
                                    [
                                        "correct": .number(Double(progress.solved)),
                                        "total": .number(Double(progress.attempted)),
                                    ]),
                                scheme: scheme,
                                size: OverLearnTypography.textBodySmall,
                                color: .textSecondary)
                        }
                    }
                    .accessibilityIdentifier("matiere-progres-\(subject.code)")
                }
            }
        }
    }
}

/// « À revoir » et non « Erreurs » : une invitation, pas un bulletin.
struct ReviewList: View {
    let items: [ReviewItem]
    let subjects: [Subject]
    let translator: Translator
    let locale: OverlearnLocale
    let scheme: ColorScheme

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "progress.review.title", translator: translator, scheme: scheme)
                ChildProse(
                    text: translator("progress.review.intro"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)

                ForEach(items) { item in
                    OutlineCard(scheme: scheme) {
                        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                            if let subject = subjects.first(where: {
                                $0.code == item.subjectCode
                            }) {
                                Text(subject.name(locale))
                                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                                    .accessibilityAddTraits(.isHeader)
                            }
                            // La consigne arrive telle qu'Aïda l'a écrite : les
                            // insécables se posent à l'écran, jamais en base.
                            ChildProse(
                                text: applyTypography(item.prompt, locale), scheme: scheme,
                                size: OverLearnTypography.textBody)
                        }
                    }
                    .accessibilityIdentifier("a-revoir-\(item.exerciseId)")
                }
            }
        }
    }
}
