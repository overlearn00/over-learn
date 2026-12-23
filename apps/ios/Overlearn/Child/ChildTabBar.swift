import OverlearnKit
import SwiftUI

/// Les quatre onglets de l'élève, dans l'ordre du web (`child-shell.tsx`).
enum ChildTab: String, CaseIterable {
    case home
    case exercises
    case courses
    case progress

    /// Le nom de l'icône dans le catalogue, tiré des sources du web.
    var icon: String { rawValue }

    func label(_ translator: Translator) -> String {
        switch self {
        case .home: return translator("nav.tab.home")
        case .exercises: return translator("nav.tab.exercises")
        case .courses: return translator("nav.tab.courses")
        case .progress: return translator("nav.tab.progress")
        }
    }
}

/**
 LA BARRE D'ONGLETS DE L'ÉLÈVE.

 Dessinée et non `TabView` : les surfaces du mode enfant sont lues sur le modèle
 (`ChildModeView`), et un `TabView` garderait sa propre idée de l'écran courant.

 L'onglet actif ne repose pas sur la couleur seule : il porte aussi une graisse
 et le trait « sélectionné » (charte, élèves daltoniens).
 */
struct ChildTabBar: View {
    let current: ChildTab
    let translator: Translator
    let isEnabled: (ChildTab) -> Bool
    let select: (ChildTab) -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ChildTab.allCases, id: \.self) { tab in
                Button { select(tab) } label: { item(tab) }
                    .buttonStyle(.plain)
                    .disabled(!isEnabled(tab))
                    .accessibilityLabel(tab.label(translator))
                    .accessibilityAddTraits(
                        tab == current ? [.isButton, .isSelected] : .isButton)
                    .accessibilityShowsLargeContentViewer {
                        Text(tab.label(translator))
                    }
                    .accessibilityIdentifier("onglet-\(tab.rawValue)")
            }
        }
        .frame(maxWidth: OverLearnComponent.childMeasure)
        .frame(maxWidth: .infinity)
        .background(OverLearnTheme.color(OverLearnComponent.navBg, scheme))
        // Quatre libellés sur la largeur d'un téléphone : au-delà de ce cran, ils
        // ne tiennent plus. Comme la barre du système, la visionneuse agrandie
        // prend le relais (appui long).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(translator("nav.tabs.label"))
        .accessibilityIdentifier("barre-onglets")
    }

    private func item(_ tab: ChildTab) -> some View {
        VStack(spacing: OverLearnSpace.inlineXs) {
            Image(tab.icon)
                .resizable()
                .scaledToFit()
                .frame(width: OverLearnSize.iconLarge, height: OverLearnSize.iconLarge)
                .accessibilityHidden(true)
            Text(tab.label(translator))
                .font(
                    .overlearnBody(
                        OverLearnTypography.textCaption,
                        tab == current
                            ? OverLearnTypography.weightMedium
                            : OverLearnTypography.weightRegular)
                )
                .lineLimit(1)
        }
        .foregroundStyle(
            OverLearnTheme.color(
                tab == current ? OverLearnComponent.navFgActive : OverLearnComponent.navFg,
                scheme)
        )
        .frame(maxWidth: .infinity, minHeight: OverLearnComponent.navHeight)
        .contentShape(Rectangle())
    }
}
