import OverlearnKit
import SwiftUI

/**
 ONGLET « COURS » — LA BIBLIOTHÈQUE DE L'ÉLÈVE.

 Textes thématiques ET leçons, dans une seule liste : l'enfant cherche quelque
 chose à lire, pas un type de contenu (c'est la maquette d'Aïda, et le web fait
 de même dans `apps/web/app/enfant/lire/page.tsx`).

 LA LISTE, SON ORDRE ET L'AVANCEMENT VIENNENT DE `child_library`. L'écran ne
 trie pas, ne fusionne pas, ne compte pas : « 2 pages lues sur 3 » doit dire la
 même chose sur le téléphone et sur l'ordinateur familial.

 LES FILTRES REPARTENT EN BASE. Garder la bibliothèque entière pour en cacher la
 moitié reviendrait à filtrer deux fois, une fois bien et une fois autrement.

 L'ACCÈS FERMÉ MONTRE LE MUR, et aucun prix : un enfant n'a rien à acheter.
 */
struct CoursesView: View {
    let reading: ReadingStore
    /// L'accès et les matières sont DÉJÀ LUS par le modèle de l'accueil : les
    /// redemander ici doublerait deux appels pour afficher la même chose.
    let child: ChildStore
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    /// Le sens de lecture, lu ICI parce qu'une mise en page personnalisée ne
    /// peut pas le lire elle-même (voir `WrappingRow`).
    @Environment(\.layoutDirection) private var direction

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    /// Les trois choix de type. `nil` veut dire « tout », et le dit.
    private var typeFilters: [(type: ResourceType?, labelKey: String)] {
        [
            (nil, "courses.filter.all"),
            (.text, "courses.filter.texts"),
            (.lesson, "courses.filter.lessons"),
        ]
    }

    var body: some View {
        ChildScaffold(identifier: "ecran-cours", messageTick: reading.messageTick) {
            Text(translator("courses.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            ChildProse(
                text: translator("courses.intro"), scheme: scheme,
                size: OverLearnTypography.textBodySmall, color: .textSecondary)

            StatusMessage(
                key: reading.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")

            if child.accessIsClosed {
                PaywallCard(translator: translator, scheme: scheme)
            } else {
                filters
                list
            }

            Button {
                close()
            } label: {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour-accueil")
        }
        // La bibliothèque et le confort de lecture sont demandés en ENTRANT
        // dans l'onglet, pas au lancement de l'application : un enfant qui
        // vient faire son exercice du jour n'a pas à attendre une liste qu'il
        // ne regardera pas.
        .task { await reading.openLibrary() }
    }

    /**
     LES DEUX RANGÉES DE FILTRES SONT NOMMÉES, et la sélection se VOIT.

     Deux défauts relevés à la revue de la phase D du web, et ils tiennent ici :
     les deux rangées commençaient par « Tout » sans dire tout DE QUOI, et la
     pastille choisie ne se distinguait que pour un lecteur d'écran. Un filtre
     qu'on ne voit pas appliqué donne une bibliothèque qui semble vide.
     */
    @ViewBuilder private var filters: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            Text(translator("courses.filter.type"))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                .accessibilityAddTraits(.isHeader)

            chipRow {
                ForEach(typeFilters, id: \.labelKey) { filter in
                    chip(
                        label: translator(filter.labelKey),
                        selected: reading.typeFilter == filter.type,
                        identifier: "filtre-type-\(filter.type?.rawValue ?? "tout")"
                    ) {
                        await reading.filter(
                            type: filter.type, subjectCode: reading.subjectFilter)
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            Text(translator("courses.filter.subject"))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                .accessibilityAddTraits(.isHeader)

            chipRow {
                chip(
                    label: translator("courses.filter.all"),
                    selected: reading.subjectFilter == nil,
                    identifier: "filtre-matiere-toutes"
                ) {
                    await reading.filter(type: reading.typeFilter, subjectCode: nil)
                }
                ForEach(child.subjects) { subject in
                    chip(
                        label: subject.shortName(locale),
                        selected: reading.subjectFilter == subject.code,
                        identifier: "filtre-matiere-\(subject.code)"
                    ) {
                        await reading.filter(
                            type: reading.typeFilter, subjectCode: subject.code)
                    }
                }
            }
        }
    }

    @ViewBuilder private var list: some View {
        if !reading.libraryWasRead {
            // Tant que rien n'a été lu, on ATTEND : annoncer « rien pour ton
            // niveau » avant la réponse serait un mensonge le temps d'un réseau
            // lent.
            ChildProse(
                text: translator("common.loading"), scheme: scheme,
                size: OverLearnTypography.textBodySmall, color: .textSecondary)
        } else if reading.entries.isEmpty {
            ChildProse(text: translator("courses.empty"), scheme: scheme)
        } else {
            ForEach(reading.entries) { entry in
                Button {
                    Task { await reading.open(entry) }
                } label: {
                    card(entry)
                }
                .buttonStyle(.plain)
                .disabled(reading.isWorking)
                .accessibilityIdentifier("ressource-\(entry.slug)")
            }
        }
    }

    @ViewBuilder private func card(_ entry: LibraryEntry) -> some View {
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
                            "subject": .text(subjectName(entry.subjectCode)),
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

                /*
                  L'AVANCEMENT SE DIT EN MOTS, ET PAS SEULEMENT EN FORME.

                  La barre est décorative (`ProgressTrack` est masquée aux
                  lecteurs d'écran) : la phrase au-dessous porte l'information,
                  et c'est la base qui donne les deux chiffres.
                */
                ProgressTrack(
                    progress: Double(entry.pagesRead) / Double(max(entry.pagesTotal, 1)),
                    scheme: scheme)
                Text(progressLabel(entry))
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            }
        }
    }

    /// La phrase d'avancement, telle que `ui_strings` la décline — « Terminé »,
    /// « Pas encore commencé », ou « n pages lues sur m » au pluriel juste.
    private func progressLabel(_ entry: LibraryEntry) -> String {
        if entry.completed { return translator("courses.completed") }
        if entry.pagesRead == 0 { return translator("courses.progress.none") }
        return translator(
            "courses.progress",
            ["read": .number(Double(entry.pagesRead)), "total": .number(Double(entry.pagesTotal))])
    }

    private func subjectName(_ code: String) -> String {
        child.subjects.first { $0.code == code }?.name(locale) ?? ""
    }

    /// Une rangée de pastilles qui passe à la ligne : sur un petit téléphone et
    /// en Dynamic Type XXL, quatre matières ne tiennent pas sur une ligne.
    @ViewBuilder private func chipRow<Content: View>(
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) { content() }
    }

    @ViewBuilder private func chip(
        label: String, selected: Bool, identifier: String, action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            Text(label)
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                .frame(minHeight: OverLearnSize.touchTarget)
        }
        .buttonStyle(.plain)
        .foregroundStyle(
            OverLearnTheme.color(selected ? OverLearnComponent.chipFg : .textSecondary, scheme)
        )
        .background(
            RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                .fill(
                    OverLearnTheme.color(
                        selected ? OverLearnComponent.chipBg : OverLearnComponent.panelBg,
                        scheme))
        )
        .disabled(reading.isWorking)
        // VoiceOver doit dire LEQUEL est choisi : sans ce trait, les pastilles
        // s'annoncent à l'identique.
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }
}
