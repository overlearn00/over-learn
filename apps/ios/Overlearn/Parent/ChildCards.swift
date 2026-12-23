import OverlearnKit
import SwiftUI

/**
 LES CARTES D'ENFANT — la parité visuelle avec `/espace-parent` et `/qui-joue`.

 Les deux écrans montraient une pile de boutons bordés. Le web montre, lui, une
 carte par enfant : qui c'est, est-ce qu'il travaille, est-ce que ça avance. Ce
 fichier porte les trois pièces communes aux deux écrans, et rien d'autre.

 L'AVATAR EST LÀ, ET IL VIENT AVEC LA CARTE (lot K). Il a longtemps manqué, et
 la raison était en base : `children_for_device()` ne rendait pas
 `children.avatar`, donc la carte portait un rond tokenisé assumé. Le lot J a
 ajouté les DEUX champs que les trois clients dessinent — le choix de l'enfant
 et la table des formes de ses pièces publiées — dans la MÊME réponse. La carte
 n'a donc aucun appel de plus à faire : relire `avatar_items` ici serait refaire
 en Swift la jointure que la base vient de descendre, et ce serait un second
 appel par carte.

 LE ROND N'A PAS DISPARU, IL A CHANGÉ DE SENS. Il ne tient plus la place d'un
 dessin à venir : c'est l'état d'un enfant qui n'a RIEN COMPOSÉ, et c'est le cas
 au premier lancement de tout le monde. `null` n'est pas une erreur, et un
 enfant sans avatar ne doit pas voir un trou. Les deux couleurs du rond sont
 celles de l'avatar lui-même (`avatar.bg`, `avatar.outline`) : il se lit comme
 un avatar vide, pas comme une pièce manquante.

 LES DEUX TAILLES VIENNENT DES TOKENS, et par le même chemin que l'avatar de
 l'enfant : `AvatarSize.small` vaut `OverLearnSize.avatarSmall`, `.large` vaut
 `OverLearnSize.avatarLarge`. Aucun nombre n'est écrit ici, et le rond de repli
 prend exactement la place qu'aurait prise le portrait — une carte ne change pas
 de hauteur selon qu'un enfant a composé son avatar ou non.

 L'AVATAR NE S'ANNONCE PAS, ET C'EST DÉJÀ LA RÈGLE DU PRODUIT. Les deux
 branches sont `accessibilityHidden(true)` : le portrait l'est dans
 `AvatarPortrait` lui-même (`AvatarArt.swift`), le rond l'est ici. Le prénom est
 écrit juste à côté et il est lu ; une image qui se décrirait « avatar de Lina,
 cheveux longs, casquette » ferait entendre trois choix de style avant chaque
 prénom, sur un écran dont le travail est de faire choisir un prénom. La règle
 est la même que pour les icônes de navigation, et un test la tient
 (`AccessibiliteUITests`).

 UN SEUL ACCENT PAR ÉCRAN, et aucune de ces pièces ne le porte. Le corail reste
 sur le bouton qui fait avancer : « passer en mode enfant » dans l'espace
 parent. Sur « Qui joue ? », ce qui fait avancer est le choix d'un prénom, et il
 y en a plusieurs — les peindre en corail en ferait trois accents, donc aucun.
 L'avatar, lui, porte les couleurs que l'ENFANT a choisies : elles viennent des
 tokens `avatar.*`, et le corail n'en fait pas partie.
 */

/**
 L'AVATAR D'UN ENFANT SUR UNE CARTE : son portrait, ou le rond.

 Le choix entre les deux est une LECTURE, pas une règle : `avatar` à `nil`
 signifie « cet enfant n'a rien composé », et c'est la base qui le dit. Rien
 n'est deviné ici, et aucun défaut n'est inventé — un portrait dessiné à partir
 de pièces supposées serait un dessin qui n'est pas le sien.

 `avatarShapes` à `nil` alors que `avatar` existe est un cas RÉEL et distinct :
 Aïda peut repasser en brouillon une pièce que des enfants portent déjà, et la
 migration `20261108090400_avatar_charte_v2.sql` l'a fait. Le choix est gardé en
 base, mais plus rien n'est publié : le dessinateur reçoit une table vide et
 retombe sur ses défauts (teint 1, pas de coiffure), comme sur le web. C'est un
 portrait appauvri, pas un rond — parce que l'enfant A composé quelque chose, et
 que la carte ne doit pas effacer ce fait.
 */
struct ChildCardAvatar: View {
    let child: ChildProfile
    let size: AvatarSize
    let scheme: ColorScheme

    var body: some View {
        if let choice = child.avatar {
            AvatarPortrait(choice: choice, shapes: child.avatarShapes ?? [:], size: size)
        } else {
            ChildAvatarPlaceholder(size: size.side, scheme: scheme)
        }
    }
}

/// Le rond d'un enfant qui n'a pas encore composé son avatar.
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
 LA SONDE QUI REND LA CAPTURE VÉRIFIABLE — DEBUG ET FAUX CLIENT SEULEMENT.

 LE PROBLÈME, et il est réel : l'avatar est `accessibilityHidden(true)`, donc
 XCUITest ne le voit pas. Une marche de capture ne pouvait donc rien exiger de
 lui, et c'est exactement ainsi qu'une capture montrant une roue de chargement
 sur fond vide a été livrée et revue sur ce dépôt. « La capture est verte »
 voulait dire « le fichier a été écrit », pas « l'écran montrait quelque
 chose ».

 CE QU'ELLE EST : un calque TRANSPARENT de la taille exacte de l'avatar, posé
 par-dessus, qui porte un identifiant et rien d'autre. Il donne deux choses à la
 suite de capture :

   1. QUELLE BRANCHE a été prise — `sonde-avatar-<id>` ou `sonde-rond-<id>`. Un
      profil arrivé sans ses champs tomberait sur le rond, et l'assertion
      échouerait au lieu de laisser passer une carte appauvrie.
   2. OÙ REGARDER sur l'image. C'est le point : la suite recadre la capture sur
      ce rectangle et COMPTE LES COULEURS. Un portrait en peint plusieurs (teint,
      cheveux, tenue, contour) ; le rond en peint deux. Un écran qui n'a pas fini
      de charger n'en peint qu'une. La preuve porte donc sur les PIXELS, pas sur
      la présence d'un fichier.

 CE QU'ELLE N'EST PAS : elle n'existe pas dans l'application signée. `#if DEBUG`
 enveloppe sa seule implémentation utile, et `SWIFT_ACTIVE_COMPILATION_CONDITIONS`
 est vide en Release (`project.yml` le pose explicitement) ; en plus de cela,
 elle ne s'allume que sous `-OLFakeBackend 1`. Un parent n'a donc jamais un
 élément d'accessibilité de plus sur ses cartes, et VoiceOver n'annonce rien de
 nouveau — ce qui est tout l'enjeu de la décision écrite plus haut. Même
 raisonnement, et même garantie, que le montage de `TestBackend`.

 POURQUOI ELLE EST POSÉE PAR L'APPELANT, ET NON DANS `ChildCardAvatar`.
 `ChildPickerCard` enveloppe toute sa carte dans un `Button`, et SwiftUI FUSIONNE
 les descendants d'un bouton en un seul élément d'accessibilité : une sonde posée
 à l'intérieur existe à l'écran et reste introuvable par XCUITest. Elle se pose
 donc par-dessus le bouton, alignée sur son bord de début et décalée du même
 token de marge que l'avatar (`inset`) — un nombre lu dans les tokens, jamais
 écrit. Dans l'espace parent la carte est un `children: .contain`, ses
 descendants survivent, et la sonde se pose directement sur l'avatar sans
 décalage.
 */
extension View {
    @ViewBuilder fileprivate func sondeDAvatar(
        _ child: ChildProfile, _ size: AvatarSize, inset: CGFloat = 0
    ) -> some View {
        #if DEBUG
            if TestBackend.isRequested {
                let nom = child.avatar == nil ? "sonde-rond" : "sonde-avatar"
                overlay(alignment: .leading) {
                    Color.clear
                        .frame(width: size.side, height: size.side)
                        .accessibilityElement()
                        .accessibilityIdentifier("\(nom)-\(child.id)")
                        // Le décalage est POSÉ APRÈS l'élément : le rectangle
                        // que XCUITest lit est celui de l'avatar, pas celui de
                        // l'avatar plus sa marge. La suite recadre la capture
                        // dessus, donc l'écart se verrait sur le compte de
                        // couleurs.
                        .padding(.leading, inset)
                }
            } else {
                self
            }
        #else
            self
        #endif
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
 (un anneau par matière), qu'a-t-il gagné (trois derniers badges), et le lien
 vers sa progression détaillée.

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
                    ChildCardAvatar(child: child, size: .small, scheme: scheme)
                        .sondeDAvatar(child, .small)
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

                if let recent = overview?.recentBadges, !recent.isEmpty {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        Text(translator("parent.overview.badges"))
                            .font(
                                .overlearnBody(
                                    OverLearnTypography.textMeta,
                                    OverLearnTypography.weightMedium)
                            )
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                        ForEach(recent) { badge in
                            BadgeChip(badge: badge, translator: translator)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("derniers-badges-\(child.id)")
                }

                NavigationLink(value: ParentDestination.childProgress(child.id)) {
                    Text(translator("progress.see"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-progression-\(child.id)")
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
                ChildCardAvatar(child: child, size: .large, scheme: scheme)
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
        .sondeDAvatar(child, .large, inset: OverLearnComponent.cardPaddingInline)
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
