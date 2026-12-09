import OverlearnKit
import SwiftUI

/**
 LA CARTE D'UNE RESSOURCE DE LECTURE — une seule, pour deux écrans.

 L'onglet « Cours » la pose pour toute la bibliothèque, et l'accueil la pose
 pour « Reprendre ». Le web a exactement la même : `ol-resource-card`, avec son
 titre, sa ligne « Français · Texte thématique » et sa barre d'avancement.

 ELLE EST ICI, ET PAS DANS CHAQUE ÉCRAN, pour la raison que `parite.md`
 répète à chaque fiche : deux rendus de la même carte finissent par dire deux
 choses différentes du même avancement, et c'est l'enfant qui arbitre.

 L'AVANCEMENT SE DIT EN MOTS, pas seulement en forme : la barre est masquée aux
 lecteurs d'écran, et la phrase au-dessous porte l'information. Les deux
 chiffres viennent de la base.
 */
struct ResourceCard: View {
    let entry: LibraryEntry
    /// Le libellé de la matière, déjà traduit par l'écran appelant : la carte
    /// ne lit rien et ne décide d'aucun nom.
    let subjectName: String
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(entry.title)
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // « Français · Texte thématique » : la phrase vient de
                // `ui_strings`, pas d'une concaténation écrite ici.
                Text(
                    translator(
                        "resource.meta",
                        [
                            "subject": .text(subjectName),
                            "type": .text(translator(entry.resourceType.labelKey)),
                        ])
                )
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

                if !entry.summary.isEmpty {
                    ChildProse(
                        text: entry.summary, scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                }

                ProgressTrack(
                    progress: Double(entry.pagesRead) / Double(max(entry.pagesTotal, 1)),
                    scheme: scheme)
                Text(progressLabel)
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            }
        }
    }

    /// La phrase d'avancement, telle que `ui_strings` la décline — « Terminé »,
    /// « Pas encore commencé », ou « n pages lues sur m » au pluriel juste.
    private var progressLabel: String {
        if entry.completed { return translator("courses.completed") }
        if entry.pagesRead == 0 { return translator("courses.progress.none") }
        return translator(
            "courses.progress",
            ["read": .number(Double(entry.pagesRead)), "total": .number(Double(entry.pagesTotal))])
    }
}
