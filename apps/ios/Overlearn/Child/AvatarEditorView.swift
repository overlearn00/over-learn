import OverlearnKit
import SwiftUI

/**
 CONSTRUIRE SON AVATAR — l'aperçu suit la sélection, la base garde la vérité.

 L'APERÇU EST LOCAL, ET C'EST TOUT CE QUI EST LOCAL. Toucher une pièce change
 le dessin tout de suite : un enfant qui attendrait un aller-retour réseau à
 chaque essai n'essaierait pas. Mais rien n'est enregistré avant « Enregistrer »,
 et ce qui est enregistré est RELU — l'écran montre ce que la base a gardé, pas
 ce qu'on croit avoir envoyé.

 AUCUN CONTRÔLE DE DÉBLOCAGE ICI. `set_child_avatar` refuse une pièce non
 gagnée, inconnue ou rangée dans la mauvaise catégorie, et le réglage qui peut
 tout ouvrir (`avatar_unlock_mode`) vit en base. Le verrou affiché sur une pièce
 est de l'information, pas une barrière : il dit QUEL badge l'ouvre.

 LES PIÈCES VERROUILLÉES RESTENT VISIBLES ET DÉSACTIVÉES, avec le nom du badge.
 Les cacher ferait disparaître l'objectif : un enfant ne travaille pas pour
 quelque chose qu'il ignore (ADR 0051). Pour VoiceOver, elles sont annoncées
 comme désactivées AVEC leur condition — pas comme une pièce grise et muette.

 TEINT ET FOND PORTENT TOUJOURS UNE VALEUR : un avatar sans teint n'est pas un
 choix de style, c'est un trou. Les trois autres catégories peuvent rester
 vides, et proposent donc « Aucune » — ne pas porter de chapeau est une
 décision.
 */
struct AvatarEditorView: View {
    let rewards: RewardsStore
    let translations: TranslationStore
    let close: () -> Void

    /// Le choix en cours d'édition. Il part de ce que la base a rendu, et il
    /// n'y retourne qu'à l'enregistrement.
    @State private var choice = AvatarChoice()
    /// A-t-on déjà repris le choix de la base ? Sans ce drapeau, chaque
    /// relecture écraserait les essais en cours.
    @State private var reprise = false

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }


    var body: some View {
        ChildScaffold(identifier: "ecran-avatar", messageTick: rewards.messageTick) {
            Text(translator("avatar.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            StatusMessage(
                key: rewards.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")
            StatusMessage(
                key: rewards.successKey, tone: .success, translator: translator,
                scheme: scheme, identifier: "message-succes")

            apercu

            ForEach(AvatarCategory.allCases) { category in
                categorie(category)
            }

            Button {
                Task { await rewards.saveAvatar(choice) }
            } label: {
                Text(translator("common.save"))
            }
            .buttonStyle(AccentButtonStyle(scheme: scheme))
            .disabled(rewards.isWorking)
            .accessibilityIdentifier("bouton-enregistrer-avatar")

            Button(action: close) {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour")
        }
        .task {
            await rewards.loadAvatarEditor()
            if !reprise {
                choice = defauts(rewards.avatarChoice)
                reprise = true
            }
        }
        // La base a pu ramener le choix à autre chose que ce qui a été envoyé :
        // l'aperçu suit alors la base, et non l'inverse.
        .onChange(of: rewards.avatarChoice) { _, enregistre in
            if reprise, rewards.successKey != nil { choice = defauts(enregistre) }
        }
    }

    /// L'aperçu, en grand. La phrase en dessous vient de `ui_strings` : une
    /// image sans texte ne dit rien à un lecteur d'écran, et le dessin est
    /// décoratif.
    private var apercu: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                AvatarPortrait(choice: choice, shapes: rewards.avatarShapes, size: .large)
                ChildProse(
                    text: translator("avatar.preview"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }
        }
        // LA CARTE EST L'ÉLÉMENT, PAS LE DESSIN. Le dessin est masqué pour
        // VoiceOver (il ne dit rien qui ne soit écrit à côté), et un élément
        // masqué n'existe pour aucun lecteur d'écran — donc pour aucun test non
        // plus. C'est la carte qui porte le nom et l'identifiant, et elle se lit
        // d'un bloc : « Voilà ton avatar. »
        .accessibilityElement(children: .combine)
        .accessibilityLabel(translator("avatar.preview"))
        .accessibilityIdentifier("apercu-avatar")
    }

    /// Une catégorie et ses pièces, l'une en dessous de l'autre : des pastilles
    /// côte à côte tomberaient sous la cible tactile de 44 points dès qu'un
    /// libellé est long.
    @ViewBuilder private func categorie(_ category: AvatarCategory) -> some View {
        let pieces = rewards.avatarItems.filter { $0.category == category }
        if !pieces.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: category.labelKey, translator: translator, scheme: scheme)

                if !category.isAlwaysSet {
                    bouton(
                        libelle: translator("avatar.none"),
                        choisi: choice[category] == nil,
                        ouvert: true,
                        condition: "",
                        identifier: "piece-\(category.rawValue)-aucune"
                    ) {
                        choice[category] = nil
                    }
                }

                ForEach(pieces) { piece in
                    bouton(
                        libelle: piece.label,
                        choisi: choice[category] == piece.itemKey,
                        ouvert: piece.isUnlocked,
                        condition: piece.isUnlocked
                            ? ""
                            : translator(
                                "avatar.locked.short",
                                ["badge": .text(piece.unlockBadgeLabel)]),
                        identifier: "piece-\(piece.itemKey)"
                    ) {
                        choice[category] = piece.itemKey
                    }
                }
            }
        }
    }

    /**
     UNE PIÈCE : son nom, son état, et sa condition quand elle est fermée.

     L'ÉTAT N'EST PAS PORTÉ PAR LA SEULE COULEUR : la pièce choisie est sur un
     aplat de pastille, les autres sur le fond creux, et VoiceOver l'annonce
     comme sélectionnée. Un enfant daltonien doit pouvoir dire laquelle il
     porte.

     PAS D'ACCENT CORAIL ICI, même sur la pièce choisie : l'accent de cet écran
     appartient à « Enregistrer », et lui seul fait avancer (règle de la charte,
     un seul accent par écran).

     L'IDENTIFIANT EST POSÉ EN DERNIER, après `.buttonStyle` et `.background` :
     posé avant, il reste sur une vue interne que l'arbre d'accessibilité
     n'expose pas, et le bouton n'existe pour aucun test (leçon du sélecteur de
     thème).
     */
    private func bouton(
        libelle: String,
        choisi: Bool,
        ouvert: Bool,
        condition: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(libelle)
                    .font(.overlearnBody(OverLearnTypography.textBody))
                if !condition.isEmpty {
                    Text(condition)
                        .font(.overlearnBody(OverLearnTypography.textLabel))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(minHeight: OverLearnSize.touchTarget)
        }
        .buttonStyle(.plain)
        .foregroundStyle(
            OverLearnTheme.color(
                ouvert
                    ? (choisi ? OverLearnComponent.chipFg : .textPrimary)
                    : .textSecondary, scheme)
        )
        .background(
            RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                .fill(
                    OverLearnTheme.color(
                        choisi ? OverLearnComponent.chipBg : OverLearnComponent.panelBg,
                        scheme))
        )
        .disabled(!ouvert || rewards.isWorking)
        .accessibilityAddTraits(choisi ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }

    /// Les deux catégories obligatoires reçoivent la PREMIÈRE pièce de leur
    /// catégorie quand rien n'est choisi — la première dans l'ordre d'Aïda
    /// (`sort_order`), et non un hasard. Même règle que `defaults` sur le web.
    private func defauts(_ enregistre: AvatarChoice) -> AvatarChoice {
        var complete = enregistre
        for category in AvatarCategory.allCases where category.isAlwaysSet {
            if complete[category] == nil {
                complete[category] = rewards.avatarItems.first { $0.category == category }?.itemKey
            }
        }
        return complete
    }
}
