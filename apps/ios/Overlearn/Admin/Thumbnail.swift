import OverlearnKit
import SwiftUI

/// Le cadre d'une vignette, vide tant que l'image n'est pas là.
struct PictureFrame: View {
    let picture: Picture?
    /// `nil` : son nom est écrit juste à côté.
    var description: String?
    let scheme: ColorScheme

    var body: some View {
        RoundedRectangle(cornerRadius: OverLearnShape.radiusControl)
            .fill(OverLearnTheme.color(.surfaceSunken, scheme))
            .overlay {
                if let picture {
                    // Entière, comme sur le site : recadrée, on ne reconnaîtrait plus
                    // laquelle.
                    Image(decorative: picture.image, scale: 1)
                        .resizable()
                        .scaledToFit()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: OverLearnShape.radiusControl))
            .frame(width: OverLearnSize.thumb, height: OverLearnSize.thumb)
            .accessibilityElement()
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel(description ?? "")
            .accessibilityHidden(description == nil)
    }
}

/// Une image du stockage privé, ou la phrase qui dit qu'elle ne se lit pas.
struct Thumbnail: View {
    let path: String
    /// Toute la liste : ses adresses se demandent en un seul appel.
    let paths: [String]
    let thumbnails: Thumbnails
    /// Change quand il faut redemander une vignette illisible.
    var attempt = 0
    /// Dans une liste de choix, un cadre vide plutôt que la phrase à chaque ligne.
    var isCompact = false
    let translator: Translator
    let scheme: ColorScheme

    @Environment(\.displayScale) private var displayScale
    @State private var picture: Picture?
    @State private var isUnreadable = false

    private struct Request: Hashable {
        let path: String
        let attempt: Int
    }

    var body: some View {
        Group {
            if isUnreadable, !isCompact {
                AdminText(
                    text: translator("admin.media.notReadable"), scheme: scheme,
                    color: .textSecondary, size: OverLearnTypography.textBodySmall
                )
                .accessibilityIdentifier("image-illisible")
            } else {
                PictureFrame(picture: picture, scheme: scheme)
            }
        }
        .task(id: Request(path: path, attempt: attempt)) {
            let found = await thumbnails.picture(
                path, among: paths, side: PictureFrame.side(displayScale))
            // La ligne a quitté l'écran : son silence ne dit rien de l'image.
            guard !Task.isCancelled else { return }
            picture = found
            isUnreadable = found == nil
        }
    }
}

extension PictureFrame {
    /// Le côté d'une vignette, en pixels de cet écran.
    static func side(_ displayScale: CGFloat) -> Int {
        Int((OverLearnSize.thumb * displayScale).rounded(.up))
    }
}

/**
 CHOISIR UNE IMAGE EN LA VOYANT.

 Le menu du système n'affiche que du texte. Or deux descriptions se ressemblent, et c'est
 l'image qu'on reconnaît : le choix s'ouvre donc dans une feuille, avec les vignettes.
 */
struct MediaPicker: View {
    let titleKey: String
    let selection: Binding<String>
    /// Ce que dit le choix « aucune image », déjà traduit.
    let none: String
    let images: [AdminMedia]
    let thumbnails: Thumbnails
    let translator: Translator
    let scheme: ColorScheme
    var hint: String?
    let identifier: String

    @State private var isOpen = false

    private var chosen: AdminMedia? { images.first { $0.id == selection.wrappedValue } }
    private var paths: [String] { images.map(\.path) }

    /// Une image absente de la liste (au-delà du plafond) reste choisie, et visible.
    private var chosenName: String {
        if selection.wrappedValue.isEmpty { return none }
        return chosen?.name(translator.locale) ?? selection.wrappedValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            AdminText(
                text: translator(titleKey), scheme: scheme, color: .textSecondary,
                size: OverLearnTypography.textLabel)
            Button { isOpen = true } label: {
                HStack(spacing: OverLearnSpace.inlineSm) {
                    if let chosen { thumbnail(chosen) }
                    AdminText(text: chosenName, scheme: scheme)
                    MenuMark(scheme: scheme)
                }
                .padding(.horizontal, OverLearnSpace.inlineMd)
                .padding(.vertical, OverLearnSpace.stack2xs)
                .frame(maxWidth: .infinity, minHeight: OverLearnSize.control)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.fieldBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.fieldBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            .accessibilityLabel(translator(titleKey))
            .accessibilityValue(chosenName)
            .accessibilityIdentifier(identifier)
            if let hint {
                AdminText(
                    text: hint, scheme: scheme, color: .textMuted,
                    size: OverLearnTypography.textMeta)
            }
        }
        .sheet(isPresented: $isOpen) { choices }
    }

    private var choices: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                    option("", none, image: nil)
                    ForEach(images) { image in
                        option(image.id, image.name(translator.locale), image: image)
                    }
                }
                .padding(OverLearnSpace.pageGutter)
            }
            .pageBackground(scheme)
            .navigationTitle(translator(titleKey))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(translator("common.cancel")) { isOpen = false }
                        .accessibilityIdentifier("fermer-choix")
                }
            }
        }
        .tint(OverLearnTheme.color(.textLink, scheme))
    }

    private func option(_ value: String, _ name: String, image: AdminMedia?) -> some View {
        let isChosen = value == selection.wrappedValue
        return Button {
            selection.wrappedValue = value
            isOpen = false
        } label: {
            HStack(spacing: OverLearnSpace.inlineSm) {
                if let image { thumbnail(image) }
                AdminText(text: name, scheme: scheme)
            }
            .padding(OverLearnSpace.inlineSm)
            .frame(maxWidth: .infinity, minHeight: OverLearnSize.touchTarget, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnShape.radiusControl)
                    .fill(
                        OverLearnTheme.color(
                            isChosen ? .surfaceBrandSubtle : .surfacePage, scheme))
            )
            // Un contour, et pas seulement une teinte : la couleur seule ne se voit pas de
            // tout le monde.
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnShape.radiusControl)
                    .strokeBorder(
                        OverLearnTheme.color(
                            isChosen ? .brandPrimary : OverLearnComponent.fieldBorder, scheme),
                        lineWidth: isChosen
                            ? OverLearnShape.borderControl : OverLearnShape.borderHairline)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("image-\(value.isEmpty ? "aucune" : value)")
    }

    private func thumbnail(_ image: AdminMedia) -> some View {
        Thumbnail(
            path: image.path, paths: paths, thumbnails: thumbnails, isCompact: true,
            translator: translator, scheme: scheme)
    }
}
