import OverlearnKit
import SwiftUI

/**
 LES BADGES : une icône, un nom, un état écrit en mots.

 L'ÉTAT N'EST JAMAIS PORTÉ PAR LA SEULE COULEUR. La vignette gagnée est pleine,
 l'objectif est au contour et son icône atténuée, et le mot « Gagné » ou
 « À gagner » est écrit dans les deux cas. C'est la règle de la charte pour les
 élèves daltoniens, et c'est aussi ce qui rend l'écran lisible par VoiceOver.

 LA CONDITION EST ÉCRITE EN CLAIR, pour les deux états : un badge dont on ignore
 la règle n'est pas un objectif, c'est une surprise — et une surprise ne fait
 travailler personne. La phrase vient de `badges.description`, donc d'Aïda.
 */

/**
 L'ICÔNE D'UN BADGE — et le repli compte autant que l'icône.

 `badges.icon_name` est une DONNÉE : Aïda crée un badge depuis l'administration
 et choisit son icône. La liste n'est donc pas fermée, et un nom inconnu de
 l'application NE DOIT PAS laisser un vide. Le repli est une médaille générique
 (`award`), exactement comme dans `components/badge-icon.tsx` : un badge
 s'affiche toujours avec une image, c'est tout l'objet d'un badge.

 Les dessins viennent de lucide, imprimés en PDF vectoriel par `pnpm ios:icones`
 depuis le paquet installé (ADR 0051) : même nom, même pictogramme que le web,
 et rien n'est redessiné. Image de GABARIT, donc teintée à l'exécution par un
 token — un seul fichier suit le mode clair et le mode sombre.

 Décorative pour VoiceOver : le nom du badge est juste à côté, et il vient de la
 base.
 */
struct BadgeIcon: View {
    let name: String
    var tint: OverLearnTheme.ColorToken = .textPrimary
    var size: CGFloat = OverLearnSize.iconLarge

    @Environment(\.colorScheme) private var scheme

    /// Les icônes embarquées. Un nom hors de cette liste retombe sur `award`.
    /// Elle est tenue par `scripts/ios-icones.mjs` : ajouter une icône demande
    /// d'y ajouter une entrée, puis de régénérer.
    private static let embarquees: Set<String> = [
        "sprout", "target", "compass", "flame", "book", "medal", "award",
    ]

    var body: some View {
        Image(Self.embarquees.contains(name) ? name : "award")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(OverLearnTheme.color(tint, scheme))
            .accessibilityHidden(true)
    }
}

/**
 UNE PASTILLE DE BADGE — l'icône, le nom, et l'état en MOTS.

 Elle sert là où les badges ne sont pas le sujet de l'écran : la colonne de
 l'accueil, le bas de la progression. Comme le rail du web, elle montre les
 trois premiers badges de la liste rangée — donc les gagnés d'abord — et dit
 pour chacun « Gagné » ou « À gagner ». Montrer les gagnés SEULS cacherait ce
 qui reste à faire, et un enfant ne travaille pas pour un objectif qu'il ignore.

 L'OR EST RÉSERVÉ À LA RÉUSSITE : un badge gagné est sur l'aplat de fête, un
 badge à gagner sur le fond creux avec un filet. L'état est donc porté par la
 forme ET par le mot, jamais par la seule couleur.
 */
struct BadgeChip: View {
    let badge: ChildBadge
    /// Le traducteur, parce que l'état est un TEXTE : « Gagné » et « À gagner »
    /// viennent de `ui_strings`, comme le reste.
    let translator: Translator

    @Environment(\.colorScheme) private var scheme
    /**
     LA TAILLE DE TEXTE DU SYSTÈME, parce qu'une pastille ne peut pas rester une
     ligne à toutes les tailles.

     Relevé au parcours d'I6, sur un iPhone réglé en « accessibilité XXL » : le
     nom du badge et son état se chevauchaient dans la capsule, et « Dix sur
     dix » mangeait « Gagné ». Un `HStack` ne s'enroule pas — il comprime, puis
     il tronque. Aux tailles d'accessibilité, les trois morceaux s'empilent donc
     au lieu de se serrer : c'est exactement ce que fait le web, dont les
     pastilles passent en bloc sous `prefers-reduced-*` et aux grands zooms.

     `AnyLayout` échange la disposition SANS recréer les vues, donc sans perdre
     l'élément d'accessibilité combiné ni l'animation.
     */
    @Environment(\.dynamicTypeSize) private var tailleDeTexte

    @ViewBuilder private var fond: some View {
        let teinte = OverLearnTheme.color(
            badge.isEarned ? .surfaceCelebrate : OverLearnComponent.panelBg, scheme)
        if tailleDeTexte.isAccessibilitySize {
            RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius, style: .continuous)
                .fill(teinte)
        } else {
            Capsule().fill(teinte)
        }
    }

    @ViewBuilder private var contour: some View {
        let teinte = OverLearnTheme.color(OverLearnComponent.cardBorder, scheme)
        let trait = badge.isEarned ? 0 : OverLearnShape.borderHairline
        if tailleDeTexte.isAccessibilitySize {
            RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius, style: .continuous)
                .strokeBorder(teinte, lineWidth: trait)
        } else {
            Capsule().strokeBorder(teinte, lineWidth: trait)
        }
    }

    var body: some View {
        let disposition =
            tailleDeTexte.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: OverLearnSpace.stackXs))
            : AnyLayout(HStackLayout(spacing: OverLearnSpace.stackXs))
        return disposition {
            BadgeIcon(
                name: badge.iconName,
                tint: badge.isEarned ? .textOnCelebrate : .textSecondary,
                size: OverLearnSize.icon)
            Text(badge.label)
                .font(
                    .overlearnBody(
                        OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(
                    OverLearnTheme.color(
                        badge.isEarned ? .textOnCelebrate : .textPrimary, scheme))
            Text(translator(badge.isEarned ? "badges.earned" : "badges.to.earn"))
                .font(.overlearnBody(OverLearnTypography.textMeta))
                .foregroundStyle(
                    OverLearnTheme.color(
                        badge.isEarned ? .textOnCelebrate : .textSecondary, scheme))
        }
        .padding(.vertical, OverLearnComponent.chipPaddingBlock)
        .padding(.horizontal, OverLearnComponent.chipPaddingInline)
        // LA FORME SUIT LA DISPOSITION : une capsule haute de trois lignes
        // n'est plus une pastille, c'est un œuf. Empilée, elle devient le
        // rectangle arrondi des cartes — le même rayon, donc le même langage.
        .background(fond)
        .overlay(contour)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(
            badge.isEarned ? "badge-gagne-\(badge.code)" : "badge-a-gagner-\(badge.code)")
    }
}

/**
 LA GALERIE — gagnés ET à gagner, dans l'ordre rangé par la passerelle.

 Les gagnés d'abord : la carte de l'accueil annonçait « À gagner » pour un badge
 qui venait d'être gagné (revue de la phase D). L'ordre est celui de
 `ChildGateway.badges`, partagé avec l'accueil, pour que le même badge ne soit
 pas à deux places selon l'écran.

 LE COMPTE EST DIT EN MOTS, et positivement : « 1 badge gagné sur 5 » plutôt
 qu'un pourcentage. Un enfant qui lit « 20 % » n'apprend rien sur ce qu'il peut
 faire ensuite.
 */
struct BadgesView: View {
    let rewards: RewardsStore
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        ChildScaffold(identifier: "ecran-badges", messageTick: rewards.messageTick) {
            Text(translator("badges.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            StatusMessage(
                key: rewards.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")

            if rewards.badges.isEmpty {
                OutlineCard(scheme: scheme) {
                    ChildProse(
                        text: translator("badges.empty"), scheme: scheme,
                        size: OverLearnTypography.textBody, color: .textSecondary)
                }
            } else {
                ChildProse(
                    text: translator(
                        "badges.count",
                        [
                            "earned": .number(Double(rewards.earnedBadges.count)),
                            "total": .number(Double(rewards.badges.count)),
                        ]),
                    scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)

                ForEach(rewards.badges) { badge in
                    carte(badge)
                }
            }

            Button(action: close) {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour")
        }
        .task { await rewards.loadBadges() }
    }

    /// Une carte de badge. Les deux états se distinguent au premier regard —
    /// pleine ou au contour — ET en mots.
    private func carte(_ badge: ChildBadge) -> some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                BadgeIcon(
                    name: badge.iconName,
                    tint: badge.isEarned ? .textOnCelebrate : .textSecondary,
                    size: OverLearnSize.iconLarge
                )
                .padding(OverLearnSpace.stackXs)
                .background(
                    Circle()
                        .fill(
                            badge.isEarned
                                ? OverLearnTheme.color(.surfaceCelebrate, scheme)
                                : Color.clear
                        )
                        .overlay(
                            Circle().stroke(
                                OverLearnTheme.color(.borderSubtle, scheme),
                                lineWidth: badge.isEarned ? 0 : OverLearnShape.borderHairline)
                        )
                )

                Text(badge.label)
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)

                Text(translator(badge.isEarned ? "badges.earned" : "badges.to.earn"))
                    .font(
                        .overlearnBody(
                            OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                    )
                    .foregroundStyle(
                        OverLearnTheme.color(
                            badge.isEarned ? .textPrimary : .textSecondary, scheme))

                if !badge.description.isEmpty {
                    ChildProse(
                        text: badge.description, scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                }
            }
        }
        // Un seul élément pour VoiceOver : « Premier pas, gagné, ta première
        // bonne réponse ». Trois éléments feraient trois arrêts pour une seule
        // information.
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("badge-\(badge.code)")
    }
}
