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
                    parMatiere(metrics)
                    aRevoir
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
            chiffre("progress.answered", metrics.exercisesAttempted, "chiffre-repondues")
            chiffre("progress.correct", metrics.solved, "chiffre-bonnes")
            chiffre(
                "progress.without.hints", metrics.solvedWithoutHints, "chiffre-sans-aide")
        }
    }

    /**
     UN CHIFFRE ET SON ÉTIQUETTE — en colonne, et non en rangée.

     Le web les met côte à côte dès qu'il a la place. Sur un téléphone, trois
     grands nombres sur une ligne tombent à une taille où ils ne sont plus
     grands, et la règle dys (texte courant ≥ 16 px, et un chiffre qu'on vient
     lire mérite davantage) l'emporte sur la ressemblance de maquette.
     */
    private func chiffre(_ key: String, _ valeur: Int, _ identifier: String) -> some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 0) {
                Text(translator(key))
                    .font(
                        .overlearnBody(
                            OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                    )
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                // Le nombre est écrit par `Intl` — ici `FormatStyle` —, jamais
                // par une interpolation : la langue décide du séparateur de
                // milliers.
                Text(OverlearnFormat.number(Double(valeur), locale))
                    .titleStyle(OverLearnTypography.textDisplay, scheme)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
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

    // --------------------------------------------------------- par matière
    @ViewBuilder private func parMatiere(_ metrics: ChildMetrics) -> some View {
        let lignes = subjects.compactMap { subject -> (Subject, SubjectProgress)? in
            guard let ligne = metrics.bySubject[subject.code] else { return nil }
            return (subject, ligne)
        }

        if !lignes.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "progress.by.subject", translator: translator, scheme: scheme)

                ForEach(lignes, id: \.0.code) { subject, ligne in
                    OutlineCard(scheme: scheme) {
                        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                            Text(subject.name(locale))
                                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                                .accessibilityAddTraits(.isHeader)
                            // LA PART EST CALCULÉE POUR LA BARRE, et c'est de
                            // l'affichage : les deux nombres viennent de la
                            // base, et aucune décision ne pend à ce rapport —
                            // ni badge, ni niveau, ni droit.
                            ProgressTrack(
                                progress: ligne.attempted > 0
                                    ? Double(ligne.solved) / Double(ligne.attempted) : 0,
                                scheme: scheme)
                            ChildProse(
                                text: translator(
                                    "progress.ratio",
                                    [
                                        "correct": .number(Double(ligne.solved)),
                                        "total": .number(Double(ligne.attempted)),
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

    // ------------------------------------------------------------ à revoir
    @ViewBuilder private var aRevoir: some View {
        if !rewards.toReview.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "progress.review.title", translator: translator, scheme: scheme)
                // « À revoir » et non « Erreurs » : une invitation, pas un
                // bulletin.
                ChildProse(
                    text: translator("progress.review.intro"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)

                ForEach(rewards.toReview) { item in
                    OutlineCard(scheme: scheme) {
                        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                            if let matiere = subjects.first(where: {
                                $0.code == item.subjectCode
                            }) {
                                Text(matiere.name(locale))
                                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                    .foregroundStyle(
                                        OverLearnTheme.color(.textPrimary, scheme))
                                    .accessibilityAddTraits(.isHeader)
                            }
                            ChildProse(
                                text: typographie(item.prompt), scheme: scheme,
                                size: OverLearnTypography.textBody)
                        }
                    }
                    .accessibilityIdentifier("a-revoir-\(item.exerciseId)")
                }
            }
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

    /// La typographie française est posée À L'ÉCRAN, jamais en base : la
    /// consigne arrive telle qu'Aïda l'a écrite, et les insécables se mettent
    /// ici (même règle que le web, `applyTypography`).
    private func typographie(_ texte: String) -> String {
        applyTypography(texte, locale)
    }
}
