import OverlearnKit
import SwiftUI

/**
 MES PROGRÈS, côté élève.

 CE QUI EST MONTRÉ : ce qui a été fait, ce qui a été réussi, ce qui reste à
 revoir. CE QUI NE L'EST PAS : un pourcentage, un classement, du rouge. Un
 enfant qui lit « 42 % » n'apprend rien sur ce qu'il doit revoir ; il apprend
 seulement qu'il est mauvais. C'est la règle de l'écran web, et elle n'est pas
 négociable à l'arrivée sur iOS.

 AUCUN CHIFFRE N'EST CALCULÉ ICI. `child_metrics` compte PAR QUESTION, en SQL,
 et c'est la même fonction que l'écran de fin de série : les deux ne peuvent
 donc plus se contredire (revue de la phase D, point 15). `child_streak` compte
 les jours dans le fuseau de la famille. `child_to_review` nomme les questions
 qui ont résisté.

 LES TROIS CHIFFRES SONT GROS, et leur étiquette est petite : c'est le chiffre
 qu'on vient voir, pas son nom.

 UNE BARRE PAR MATIÈRE, et la phrase dessous. « 3 bonnes réponses sur 7 »
 demande un calcul ; une barre se lit sans compter. La phrase reste, pour
 VoiceOver et pour qui préfère les chiffres — jamais une information portée par
 la seule forme.

 « À REVOIR » RÉPOND À UNE AUTRE QUESTION QUE LES TROIS CHIFFRES, et c'est
 pourquoi les deux cohabitent : les nombres comptent le MEILLEUR résultat par
 question, donc une erreur corrigée disparaît — et ils ne peuvent jamais montrer
 ce qui a coincé (recette du 11 novembre 2026, n° 13).
 */
struct ChildProgressView: View {
    let rewards: RewardsStore
    /// Les matières, déjà lues par l'accueil : les redemander ici doublerait un
    /// appel pour afficher les mêmes mots.
    let subjects: [Subject]
    let translations: TranslationStore
    let close: () -> Void
    /// Aller s'entraîner. L'écran de progression est aussi l'endroit d'où on
    /// repart travailler — c'est le seul bouton d'accent de l'écran.
    let practice: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        ChildScaffold(identifier: "ecran-progres", messageTick: rewards.messageTick) {
            Text(translator("progress.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            StatusMessage(
                key: rewards.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")

            if let metrics = rewards.metrics {
                if metrics.exercisesAttempted == 0 {
                    OutlineCard(scheme: scheme) {
                        ChildProse(
                            text: translator("progress.empty"), scheme: scheme,
                            size: OverLearnTypography.textBody, color: .textSecondary)
                    }
                } else {
                    chiffres(metrics)
                    serie
                    SubjectProgressList(
                        metrics: metrics, subjects: subjects, translator: translator,
                        locale: locale, scheme: scheme)
                    ReviewList(
                        items: rewards.toReview, subjects: subjects, translator: translator,
                        locale: locale, scheme: scheme)
                    badgesGagnes
                }
            } else {
                // Pas encore lu : on le dit. Une page vide ressemble à une
                // panne, et « 0 question » serait un mensonge.
                ChildProse(
                    text: translator("common.loading"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }

            Button(action: practice) {
                Text(translator("child.menu.practice"))
            }
            .buttonStyle(AccentButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-entrainement")

            Button(action: close) {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour")
        }
        .task { await rewards.loadProgress() }
    }

    // ------------------------------------------------------- les trois chiffres
    private func chiffres(_ metrics: ChildMetrics) -> some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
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
        }
    }

    // ------------------------------------------------------------- la série
    @ViewBuilder private var serie: some View {
        // La pastille n'apparaît QUE s'il y a une série : « Série : 0 jour »
        // n'encourage personne. L'or est réservé aux moments de réussite.
        if let jours = rewards.streak, jours > 0 {
            Text(translator("child.home.streak", ["days": .number(Double(jours))]))
                .font(
                    .overlearnBody(
                        OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(OverLearnTheme.color(OverLearnComponent.celebrateFg, scheme))
                .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                .background(
                    Capsule()
                        .fill(OverLearnTheme.color(OverLearnComponent.celebrateBg, scheme))
                )
                .accessibilityIdentifier("pastille-serie")
        }
    }

    // ------------------------------------------------------- badges gagnés
    @ViewBuilder private var badgesGagnes: some View {
        let gagnes = rewards.earnedBadges
        if !gagnes.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "progress.badges", translator: translator, scheme: scheme)
                ForEach(gagnes) { badge in
                    BadgeChip(badge: badge, translator: translator)
                }
            }
        }
    }
}
