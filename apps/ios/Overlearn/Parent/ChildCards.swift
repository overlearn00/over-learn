import OverlearnKit
import SwiftUI

/**
 LES CARTES D'ENFANT — la parité visuelle avec `/espace-parent` et `/qui-joue`.

 Les deux écrans montraient une pile de boutons bordés. Le web montre, lui, une
 carte par enfant : qui c'est, est-ce qu'il travaille, est-ce que ça avance. Ce
 fichier porte les trois pièces communes aux deux écrans, et rien d'autre.

 CE QUI N'EST PAS L'AVATAR, ET QUI NE PRÉTEND PAS L'ÊTRE. L'ADR 0051 décide que
 la géométrie de l'avatar est REDESSINÉE en natif, à partir d'une description
 partagée (`packages/avatar/shapes.json`), et place ce travail en I5 — il n'y a
 aucun SVG à convertir, les formes vivent aujourd'hui dans du JSX. En attendant,
 la carte porte un ROND TOKENISÉ ASSUMÉ : pas une image inventée, pas un emoji,
 pas une initiale qui ferait croire à un portrait. Les deux couleurs employées
 sont celles de l'avatar lui-même (`avatar.bg`, `avatar.outline`), donc rien de
 nouveau n'est décidé ici. Un avatar à moitié ressemblant serait pire qu'un rond
 assumé : l'enfant reconnaîtrait un dessin qui n'est pas le sien.

 UN SEUL ACCENT PAR ÉCRAN, et aucune de ces pièces ne le porte. Le corail reste
 sur le bouton qui fait avancer : « passer en mode enfant » dans l'espace
 parent. Sur « Qui joue ? », ce qui fait avancer est le choix d'un prénom, et il
 y en a plusieurs — les peindre en corail en ferait trois accents, donc aucun.
 */

/// Le rond qui tient la place de l'avatar jusqu'à I5.
struct ChildAvatarPlaceholder: View {
    let size: CGFloat
    let scheme: ColorScheme

    var body: some View {
        Circle()
            .fill(OverLearnTheme.color(.avatarBg, scheme))
            .overlay(
                Circle()
                    .strokeBorder(
                        OverLearnTheme.color(.avatarOutline, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            .frame(width: size, height: size)
            // Le prénom est écrit juste à côté : annoncer « image » ici ferait
            // dire deux fois la même chose à VoiceOver, pour un dessin qui ne
            // porte aucune information.
            .accessibilityHidden(true)
    }
}

/**
 UN ANNEAU, UNE MATIÈRE — et l'anneau ne porte jamais l'information seul.

 Le nom de la matière et la phrase (« 3 bonnes réponses sur 5 ») sont écrits
 dessous, et l'ensemble est un seul élément pour VoiceOver, nommé par cette
 phrase : un lecteur d'écran n'a pas à deviner un dessin. C'est la règle du
 composant web (`components/progress-ring.tsx`), reprise telle quelle.

 Les couleurs sont celles de la piste de progression, par RANG d'affichage de la
 matière et non par nom : les matières sont des données qu'Aïda crée, renomme et
 réordonne, donc une table « maths = or » écrite ici serait du contenu en dur.
 Trois teintes, puis on recommence — le nom reste écrit sous l'anneau.

 Le diamètre est la cible tactile de la charte (44 pt) et l'épaisseur du trait
 est celle de la piste (`track.height`) : deux tokens existants, aucun nombre
 inventé.
 */
struct SubjectRing: View {
    let attempted: Int
    let solved: Int
    let label: String
    let caption: String
    let rank: Int
    let scheme: ColorScheme
    /// L'identifiant est posé SUR L'ANNEAU et non sur la rangée : la rangée
    /// n'est pas un élément d'accessibilité (chaque anneau en est un), donc
    /// XCUITest ne la voit pas. Une suite qui cherchait la rangée échouait
    /// pendant que l'écran, lui, était juste.
    let identifier: String

    private var ratio: Double {
        guard attempted > 0 else { return 0 }
        return min(max(Double(solved) / Double(attempted), 0), 1)
    }

    /// Les trois teintes de la charte v2 laissées libres : le corail n'en fait
    /// pas partie, il habille le bouton qui fait avancer.
    private var track: (bg: OverLearnTheme.ColorToken, fill: OverLearnTheme.ColorToken) {
        switch rank % 3 {
        case 0: (OverLearnComponent.subjectATrackBg, OverLearnComponent.subjectATrackFill)
        case 1: (OverLearnComponent.subjectBTrackBg, OverLearnComponent.subjectBTrackFill)
        default: (OverLearnComponent.subjectCTrackBg, OverLearnComponent.subjectCTrackFill)
        }
    }

    var body: some View {
        VStack(spacing: OverLearnSpace.stack2xs) {
            ZStack {
                Circle()
                    .stroke(
                        OverLearnTheme.color(track.bg, scheme),
                        lineWidth: OverLearnSize.trackHeight)
                // Rien à tracer quand rien n'est trouvé : un trait de longueur
                // nulle à bout arrondi dessinerait quand même un point, qui se
                // lit comme un début de progression.
                if ratio > 0 {
                    Circle()
                        .trim(from: 0, to: ratio)
                        .stroke(
                            OverLearnTheme.color(track.fill, scheme),
                            style: StrokeStyle(
                                lineWidth: OverLearnSize.trackHeight, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: OverLearnSize.touchTarget, height: OverLearnSize.touchTarget)

            Text(label)
                .font(
                    .overlearnBody(
                        OverLearnTypography.textMeta, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            Text(caption)
                .font(.overlearnBody(OverLearnTypography.textMeta))
                .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) · \(caption)")
        .accessibilityIdentifier(identifier)
    }
}

/**
 LA CARTE D'UN ENFANT DANS L'ESPACE PARENT.

 L'ordre des questions est celui du web, et il n'est pas arbitraire : est-ce que
 mon enfant travaille (dernière série, série en cours), est-ce que ça avance
 (un anneau par matière). Les badges du web attendent I5 avec les icônes.

 LA CARTE PARAÎT AVANT SES CHIFFRES. Le prénom et le niveau viennent de la
 lecture des profils, déjà faite ; les quatre nombres arrivent ensuite, chacun
 quand sa réponse revient. Tant qu'une réponse manque, sa ligne n'est pas
 remplacée par un zéro — un zéro affiché serait un mensonge sur un enfant qui
 travaille.
 */
struct ChildOverviewCard: View {
    let child: ChildProfile
    let overview: ChildOverview?
    let subjects: [Subject]
    /// Le dénominateur du compte de badges, partagé par toutes les cartes.
    let badgesTotal: Int?
    let translator: Translator
    let locale: OverlearnLocale
    let scheme: ColorScheme

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                HStack(spacing: OverLearnSpace.stackSm) {
                    ChildAvatarPlaceholder(size: OverLearnSize.avatarSmall, scheme: scheme)
                    VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                        Text(child.firstName)
                            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            .accessibilityAddTraits(.isHeader)
                        Text(
                            translator(
                                "child.home.level",
                                ["level": .text(child.levelName(locale))])
                        )
                        .font(.overlearnBody(OverLearnTypography.textMeta))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    }
                }

                activity

                if let streak = overview?.streak, streak > 0 {
                    Text(
                        translator(
                            "child.home.streak", ["days": .number(Double(streak))])
                    )
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    .accessibilityIdentifier("serie-\(child.id)")
                }

                // LES BADGES SONT UN NOMBRE, PAS UNE IMAGE. Leur illustration
                // appartient à I5, avec l'avatar : un badge à moitié
                // ressemblant serait pire qu'un compte assumé, et un emoji
                // serait une image inventée. La phrase vient de `badges.count`,
                // qui porte déjà le pluriel et le « sur N ».
                if let earned = overview?.badgesEarned, let total = badgesTotal, total > 0 {
                    Text(
                        translator(
                            "badges.count",
                            [
                                "earned": .number(Double(earned)),
                                "total": .number(Double(total)),
                            ])
                    )
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    .accessibilityIdentifier("badges-\(child.id)")
                }

                if let metrics = overview?.metrics, !subjects.isEmpty {
                    HStack(alignment: .top, spacing: OverLearnSpace.stackXs) {
                        ForEach(Array(subjects.enumerated()), id: \.element.code) {
                            rank, subject in
                            let row = metrics.bySubject[subject.code]
                            SubjectRing(
                                attempted: row?.attempted ?? 0,
                                solved: row?.solved ?? 0,
                                label: subject.shortName(locale),
                                caption: caption(for: row),
                                rank: rank,
                                scheme: scheme,
                                identifier: "anneau-\(child.id)-\(subject.code)")
                        }
                    }
                }
            }
        }
        // LA CARTE EST UN GROUPE, PAS UNE ÉTIQUETTE POSÉE SUR TOUT CE QU'ELLE
        // CONTIENT. `accessibilityIdentifier` sur un conteneur SwiftUI DESCEND
        // sur chacun de ses descendants : sans `children: .contain`, les trois
        // anneaux portaient tous « carte-enfant-<id> » et leur propre
        // identifiant disparaissait. Le défaut ne se voyait qu'en lisant
        // l'arbre d'accessibilité — l'écran, lui, était juste.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("carte-enfant-\(child.id)")
    }

    /// La dernière série, ou son absence — et rien tant que la réponse n'est
    /// pas là, parce que « pas encore de série » serait faux pendant l'attente.
    @ViewBuilder private var activity: some View {
        if let date = overview?.lastActivity {
            Text(
                translator(
                    "parent.overview.lastActivity",
                    ["date": .text(OverlearnFormat.dateMedium(date, locale))])
            )
            .font(.overlearnBody(OverLearnTypography.textMeta))
            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            .accessibilityIdentifier("derniere-activite-\(child.id)")
        } else if overview?.isLoading == false {
            Text(translator("parent.overview.noActivity"))
                .font(.overlearnBody(OverLearnTypography.textMeta))
                .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                .accessibilityIdentifier("derniere-activite-\(child.id)")
        }
    }

    private func caption(for row: SubjectProgress?) -> String {
        guard let row, row.attempted > 0 else {
            return translator("parent.overview.subject.none")
        }
        return translator(
            "progress.ratio",
            [
                "correct": .number(Double(row.solved)),
                "total": .number(Double(row.attempted)),
            ])
    }
}

/**
 LA GRANDE CARTE TOUCHABLE DE « QUI JOUE ? ».

 L'écran s'adresse à un enfant de huit ans : il cherche son prénom, pas une
 ligne de tableau. Le rond, le prénom en grand, le niveau dessous, et toute la
 carte est la cible — pas seulement le texte.
 */
struct ChildPickerCard: View {
    let child: ChildProfile
    let translator: Translator
    let locale: OverlearnLocale
    let scheme: ColorScheme
    let isWorking: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: OverLearnSpace.stackSm) {
                ChildAvatarPlaceholder(size: OverLearnSize.avatarLarge, scheme: scheme)
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(child.firstName)
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    Text(
                        translator(
                            "child.home.level", ["level": .text(child.levelName(locale))])
                    )
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: OverLearnSize.avatarLarge)
            .padding(.vertical, OverLearnComponent.cardPaddingBlock)
            .padding(.horizontal, OverLearnComponent.cardPaddingInline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.cardBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.cardBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            // Toute la carte est touchable, bords compris : un enfant vise
            // large, et un creux entre le rond et le texte serait un trou.
            .contentShape(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius))
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
        .accessibilityIdentifier("profil-\(child.id)")
    }
}

/**
 UNE DESTINATION DE L'ESPACE PARENT : son icône, puis son libellé.

 LES MÊMES ICÔNES QUE LE WEB, et pas une ressemblance. Elles viennent de
 `lucide-react`, le jeu que `apps/web/components/icon.tsx` emploie, imprimées en
 PDF vectoriel par `pnpm ios:icones` depuis la géométrie du paquet installé :
 rien n'est redessiné, donc rien ne peut diverger. Le nom iOS est celui du
 registre web — « une icône par idée ».

 L'ICÔNE NE PORTE JAMAIS LE SENS. Elle est marquée comme décorative, parce que
 le libellé est juste à côté et vient de `ui_strings` : une icône seule serait
 intraduisible et muette pour un lecteur d'écran. C'est la règle du composant
 web, reprise mot pour mot.

 La teinte vient du token du texte, et l'image est une IMAGE DE GABARIT : un
 seul fichier suit le mode clair et le mode sombre, là où un PNG demanderait
 deux jeux.
 */
struct NavigationLabel: View {
    let key: String
    let icone: String
    let translator: Translator

    var body: some View {
        HStack(spacing: OverLearnSpace.stackXs) {
            Image(icone)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: OverLearnSize.icon, height: OverLearnSize.icon)
                .accessibilityHidden(true)
            Text(translator(key))
        }
    }
}
