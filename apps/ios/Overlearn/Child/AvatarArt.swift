import OverlearnKit
import SwiftUI

/**
 L'AVATAR, DESSINÉ — aucun fichier image, aucun visage, aucun réseau.

 C'est l'option C de l'[ADR 0051](../../../docs/adr/0051-format-des-pieces-d-avatar-pour-le-natif.md) :
 les pièces sont redessinées en SwiftUI et leurs couleurs viennent de
 `OverLearnTheme`, donc du même `tokens.json` que le web, avec le même contrôle
 de contraste en CI. Les deux autres options ont été écartées là-bas, et pour
 des raisons qui tiennent encore : un PDF porte SES couleurs (il en faudrait un
 par teint, par nuance et par mode), et un PNG rendu par le serveur demanderait
 un appel réseau sur presque tous les écrans de l'enfant — qui n'aurait donc
 plus d'avatar hors ligne.

 CE QUI EST DUPLIQUÉ, ET CE QUI NE L'EST PAS. La géométrie existe en deux
 langages (trois avec Android) : c'est de la PRÉSENTATION, et l'arrondi d'un
 chapeau n'est pas une règle de produit. Ce qui n'est pas dupliqué : la liste
 des pièces (en base), le déblocage (en base), la couleur (dans les tokens).

 LA DETTE EST NOMMÉE, et elle a son lot : l'ADR 0051 décide que la géométrie
 devienne une donnée partagée (`packages/avatar/shapes.json`), lue par le web,
 iOS et Android. Tant qu'elle n'existe pas, la barrière `avatar-vocabulaire`
 compare les deux vocabulaires et échoue sur un écart — une coiffure ajoutée
 d'un seul côté ne peut pas passer en silence. Ce qu'elle ne peut PAS voir : un
 tracé retouché. C'est écrit dans le rapport du lot, pas caché.

 LE REPÈRE EST CELUI DU WEB : un carré de 120 × 120, comme le `viewBox` du
 composant React. Tous les nombres de ce fichier sont donc les mêmes que
 là-bas, à l'unité près, et une retouche se compare ligne à ligne.

 SANS VISAGE, par décision (ADR 0020) : un avatar qui sourit ou fronce les
 sourcils prête à l'élève une émotion que le produit n'a pas à lui prêter.
 */

/// Le repère du dessin, celui du `viewBox` web. Mis à l'échelle de la taille
/// demandée : rien n'est écrit en points ici.
private let repere: CGFloat = 120

/// Les deux tailles de la charte, par token — jamais une valeur en points.
enum AvatarSize {
    case small
    case large

    var side: CGFloat {
        switch self {
        case .small: return OverLearnSize.avatarSmall
        case .large: return OverLearnSize.avatarLarge
        }
    }
}

/**
 UN TRACÉ DANS LE REPÈRE DU WEB, mis à l'échelle du cadre réel.

 Chaque pièce décrit ses points en unités de 120, et cette forme les ramène à la
 taille demandée. C'est ce qui permet de transcrire les chemins du web tels
 quels : un nombre de ce fichier se relit dans `components/avatar.tsx`.
 */
private struct ScaledShape: Shape {
    /// `@Sendable` parce qu'une `Shape` l'est : la fermeture ne capture rien
    /// d'autre que des nombres, et le compilateur a raison de le demander.
    let build: @Sendable (inout Path) -> Void

    func path(in rect: CGRect) -> Path {
        var dessin = Path()
        build(&dessin)
        let facteur = min(rect.width, rect.height) / repere
        return dessin.applying(CGAffineTransform(scaleX: facteur, y: facteur))
    }
}

/// Un point du repère.
private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

/// Un cercle du repère, comme `<circle cx cy r>`.
private func cercle(_ chemin: inout Path, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    chemin.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

/**
 UN DEMI-CERCLE SUPÉRIEUR, l'arc `A r r 0 0 1` du web.

 Les trois arcs du composant web vont d'un bord à l'autre d'un cercle dont le
 diamètre fait exactement la distance entre les deux points : ce sont donc des
 demi-cercles, et non des arcs quelconques. L'écrire ainsi évite d'embarquer un
 analyseur d'arcs elliptiques pour trois usages — et dit ce que le dessin est.
 */
private func demiCercleHaut(
    _ chemin: inout Path, centre x: CGFloat, _ y: CGFloat, rayon r: CGFloat
) {
    chemin.addArc(
        center: p(x, y), radius: r, startAngle: .degrees(180), endAngle: .degrees(360),
        clockwise: false)
}

/**
 L'AVATAR COMPLET : jusqu'à cinq couches, dans l'ordre du web.

 Fond, buste habillé, cou et tête, coiffure, accessoire. L'ordre n'est pas
 décoratif : la cape bohème passe DERRIÈRE le buste, le col sépare la tête du
 buste sans trait noir, et la médaille se pose par-dessus la tenue.

 IL EST DÉCORATIF POUR VOICEOVER. L'avatar ne porte aucune information qui ne
 soit pas écrite à côté : le prénom de l'enfant est sur l'écran, le message de
 la bulle est du texte. Une image qui se décrirait « avatar de Lina, cheveux
 longs, casquette » ferait lire trois choix de style avant chaque écran.
 */
struct AvatarPortrait: View {
    let choice: AvatarChoice
    /// Clé de pièce -> clé de forme, lue en base (`avatar_items.shape_key`).
    let shapes: [String: String]
    var size: AvatarSize = .large

    @Environment(\.colorScheme) private var scheme

    /// La forme d'une pièce choisie. `nil` si rien n'est choisi, ou si la pièce
    /// n'est pas dans le catalogue lu.
    private func forme(_ key: String?) -> String? {
        guard let key, !key.isEmpty else { return nil }
        return shapes[key]
    }

    /// Teint 1 par défaut : il faut bien un visage, et le défaut est un choix
    /// explicite plutôt qu'un hasard d'ordre de table. Même règle que le web.
    private var teint: Color {
        let nuance = AvatarShape.skinShade(forme(choice.skin)) ?? 1
        return OverLearnTheme.color(peau(nuance), scheme)
    }

    private var contour: Color { OverLearnTheme.color(.avatarOutline, scheme) }

    var body: some View {
        ZStack {
            fond
            buste
            tete
            coiffure
            accessoire
        }
        .frame(width: size.side, height: size.side)
        // Le fond du cadre vient du token, comme la classe `.ol-avatar` du web :
        // une pièce de fond non choisie laisse un disque de couleur douce, pas
        // un trou dans la carte.
        .background(
            Circle().fill(OverLearnTheme.color(.avatarBg, scheme))
        )
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    // ------------------------------------------------------------- le fond
    @ViewBuilder private var fond: some View {
        switch AvatarShape.background(forme(choice.background)) {
        case .uni:
            Circle().fill(OverLearnTheme.color(.avatarBg, scheme))
        case .cercles:
            ZStack {
                Circle().fill(OverLearnTheme.color(.avatarBg, scheme))
                // Deux pastilles claires, posées comme sur le web (28,30 et
                // 94,86), à la même opacité.
                ScaledShape { cercle(&$0, 28, 30, 11) }
                    .fill(OverLearnTheme.color(.surfaceCard, scheme).opacity(0.7))
                ScaledShape { cercle(&$0, 94, 86, 14) }
                    .fill(OverLearnTheme.color(.surfaceCard, scheme).opacity(0.7))
            }
        case nil:
            EmptyView()
        }
    }

    // ------------------------------------------------------------ le buste
    @ViewBuilder private var buste: some View {
        if let style = AvatarShape.outfit(forme(choice.outfit)) {
            let palette = tenue(style)
            ZStack {
                if style == .boheme {
                    // La cape passe DERRIÈRE le buste.
                    ScaledShape { chemin in
                        chemin.move(to: p(16, 116))
                        chemin.addQuadCurve(to: p(104, 116), control: p(60, 72))
                        chemin.closeSubpath()
                    }
                    .fill(OverLearnTheme.color(palette.1, scheme))
                }

                ScaledShape { chemin in
                    chemin.move(to: p(26, 116))
                    chemin.addQuadCurve(to: p(60, 82), control: p(26, 82))
                    chemin.addQuadCurve(to: p(94, 116), control: p(94, 82))
                    chemin.closeSubpath()
                }
                .fill(OverLearnTheme.color(palette.0, scheme))
                .overlay(
                    ScaledShape { chemin in
                        chemin.move(to: p(26, 116))
                        chemin.addQuadCurve(to: p(60, 82), control: p(26, 82))
                        chemin.addQuadCurve(to: p(94, 116), control: p(94, 82))
                        chemin.closeSubpath()
                    }
                    .stroke(contour, lineWidth: trait(2))
                )

                // Le col, en seconde couleur : il sépare la tête du buste sans
                // trait noir.
                ScaledShape { chemin in
                    chemin.move(to: p(46, 84))
                    chemin.addQuadCurve(to: p(74, 84), control: p(60, 94))
                }
                .stroke(
                    OverLearnTheme.color(palette.1, scheme),
                    style: StrokeStyle(lineWidth: trait(5), lineCap: .round, lineJoin: .round))

                decorDeTenue(style, palette)
            }
        }
    }

    /// Ce qui distingue un style d'un autre, par-dessus la même construction.
    @ViewBuilder private func decorDeTenue(
        _ style: AvatarOutfitStyle, _ palette: (OverLearnTheme.ColorToken, OverLearnTheme.ColorToken, OverLearnTheme.ColorToken)
    ) -> some View {
        switch style {
        case .streetwear:
            ScaledShape { chemin in
                chemin.move(to: p(34, 92))
                chemin.addQuadCurve(to: p(86, 92), control: p(60, 74))
                chemin.addQuadCurve(to: p(34, 92), control: p(60, 84))
                chemin.closeSubpath()
            }
            .fill(OverLearnTheme.color(palette.2, scheme))
        case .gothique:
            ZStack {
                ScaledShape { cercle(&$0, 60, 100, 5) }
                    .fill(OverLearnTheme.color(palette.2, scheme))
                ScaledShape { chemin in
                    chemin.move(to: p(60, 105))
                    chemin.addLine(to: p(60, 112))
                }
                .stroke(OverLearnTheme.color(palette.2, scheme), lineWidth: trait(3))
            }
        case .classique:
            ZStack {
                ScaledShape { chemin in
                    chemin.move(to: p(54, 86))
                    chemin.addLine(to: p(60, 116))
                    chemin.addLine(to: p(66, 86))
                    chemin.closeSubpath()
                }
                .fill(OverLearnTheme.color(palette.1, scheme))
                ScaledShape { cercle(&$0, 60, 94, 5) }
                    .fill(OverLearnTheme.color(palette.2, scheme))
            }
        case .sportif:
            ZStack {
                ScaledShape { chemin in
                    chemin.move(to: p(30, 104))
                    chemin.addLine(to: p(90, 104))
                }
                .stroke(OverLearnTheme.color(palette.1, scheme), lineWidth: trait(6))
                ScaledShape { cercle(&$0, 60, 112, 5) }
                    .fill(OverLearnTheme.color(palette.2, scheme))
            }
        case .boheme:
            // La cape est déjà posée derrière le buste : rien de plus devant.
            EmptyView()
        }
    }

    // ----------------------------------------------------- le cou et la tête
    private var tete: some View {
        ZStack {
            ScaledShape { chemin in
                chemin.move(to: p(52, 74))
                chemin.addLine(to: p(68, 74))
                chemin.addLine(to: p(68, 86))
                chemin.addLine(to: p(52, 86))
                chemin.closeSubpath()
            }
            .fill(teint)

            // Les oreilles d'abord : la tête les recouvre à moitié, comme sur
            // le web où elles sont dessinées après le crâne mais sous la
            // coiffure.
            disque(32, 52, 6)
            disque(88, 52, 6)
            disque(60, 50, 28)
        }
    }

    /// Un disque de peau, avec son contour : la tête et les deux oreilles.
    private func disque(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> some View {
        ScaledShape { cercle(&$0, x, y, r) }
            .fill(teint)
            .overlay(
                ScaledShape { cercle(&$0, x, y, r) }
                    .stroke(contour, lineWidth: trait(2))
            )
    }

    // --------------------------------------------------------- la coiffure
    @ViewBuilder private var coiffure: some View {
        if let hair = AvatarShape.hair(forme(choice.hair)) {
            let couleur = OverLearnTheme.color(cheveux(hair.shade), scheme)
            switch hair.form {
            case .court:
                piece(couleur) { chemin in
                    chemin.move(to: p(32, 46))
                    demiCercleHaut(&chemin, centre: 60, 46, rayon: 28)
                    chemin.addQuadCurve(to: p(32, 46), control: p(60, 34))
                    chemin.closeSubpath()
                }
            case .long:
                ZStack {
                    piece(couleur) { chemin in
                        chemin.move(to: p(32, 46))
                        demiCercleHaut(&chemin, centre: 60, 46, rayon: 28)
                        chemin.addQuadCurve(to: p(32, 46), control: p(60, 32))
                        chemin.closeSubpath()
                    }
                    piece(couleur) { chemin in
                        chemin.move(to: p(30, 46))
                        chemin.addQuadCurve(to: p(32, 84), control: p(24, 72))
                        chemin.addQuadCurve(to: p(38, 50), control: p(40, 74))
                        chemin.closeSubpath()
                    }
                    piece(couleur) { chemin in
                        chemin.move(to: p(90, 46))
                        chemin.addQuadCurve(to: p(88, 84), control: p(96, 72))
                        chemin.addQuadCurve(to: p(82, 50), control: p(80, 74))
                        chemin.closeSubpath()
                    }
                }
            case .boucle:
                ZStack {
                    piece(couleur) { cercle(&$0, 40, 32, 13) }
                    piece(couleur) { cercle(&$0, 60, 25, 14) }
                    piece(couleur) { cercle(&$0, 80, 32, 13) }
                    piece(couleur) { cercle(&$0, 33, 46, 10) }
                    piece(couleur) { cercle(&$0, 87, 46, 10) }
                }
            case .tresses:
                ZStack {
                    piece(couleur) { chemin in
                        chemin.move(to: p(32, 46))
                        demiCercleHaut(&chemin, centre: 60, 46, rayon: 28)
                        chemin.addQuadCurve(to: p(32, 46), control: p(60, 32))
                        chemin.closeSubpath()
                    }
                    piece(couleur) { chemin in
                        chemin.move(to: p(28, 50))
                        chemin.addQuadCurve(to: p(28, 90), control: p(22, 76))
                        chemin.addQuadCurve(to: p(36, 52), control: p(36, 78))
                        chemin.closeSubpath()
                    }
                    piece(couleur) { chemin in
                        chemin.move(to: p(92, 50))
                        chemin.addQuadCurve(to: p(92, 90), control: p(98, 76))
                        chemin.addQuadCurve(to: p(84, 52), control: p(84, 78))
                        chemin.closeSubpath()
                    }
                    // Les deux perles : l'accent de la charte, et le seul
                    // endroit de la coiffure où il paraît.
                    piece(OverLearnTheme.color(.brandAccent, scheme)) { cercle(&$0, 30, 94, 5) }
                    piece(OverLearnTheme.color(.brandAccent, scheme)) { cercle(&$0, 90, 94, 5) }
                }
            case .foulard:
                ZStack {
                    piece(couleur) { chemin in
                        chemin.move(to: p(30, 52))
                        demiCercleHaut(&chemin, centre: 60, 52, rayon: 30)
                        chemin.addQuadCurve(to: p(30, 52), control: p(60, 36))
                        chemin.closeSubpath()
                    }
                    piece(couleur) { chemin in
                        chemin.move(to: p(88, 50))
                        chemin.addQuadCurve(to: p(98, 70), control: p(104, 58))
                        chemin.addQuadCurve(to: p(84, 56), control: p(86, 64))
                        chemin.closeSubpath()
                    }
                }
            }
        }
    }

    // -------------------------------------------------------- l'accessoire
    @ViewBuilder private var accessoire: some View {
        switch AvatarShape.accessory(forme(choice.accessory)) {
        case .lunettes:
            // Au trait, sans remplissage : des verres opaques cacheraient le
            // teint, et le web les dessine de la même façon.
            let encre = OverLearnTheme.color(.textPrimary, scheme)
            ZStack {
                ScaledShape { cercle(&$0, 48, 54, 11) }.stroke(encre, lineWidth: trait(3))
                ScaledShape { cercle(&$0, 72, 54, 11) }.stroke(encre, lineWidth: trait(3))
                ScaledShape { chemin in
                    chemin.move(to: p(59, 54))
                    chemin.addLine(to: p(61, 54))
                }
                .stroke(encre, lineWidth: trait(3))
            }
        case .casquette:
            let accent = OverLearnTheme.color(.brandAccent, scheme)
            ZStack {
                piece(accent) { chemin in
                    chemin.move(to: p(31, 42))
                    demiCercleHaut(&chemin, centre: 60, 42, rayon: 29)
                    chemin.closeSubpath()
                }
                piece(accent) { chemin in
                    chemin.move(to: p(60, 40))
                    chemin.addLine(to: p(104, 40))
                    chemin.addQuadCurve(to: p(60, 48), control: p(104, 48))
                    chemin.closeSubpath()
                }
            }
        case .etoile:
            piece(OverLearnTheme.color(.surfaceCelebrate, scheme)) { chemin in
                chemin.move(to: p(94, 20))
                for point in [
                    p(97, 28), p(105, 28), p(99, 33), p(101, 41), p(94, 36), p(87, 41),
                    p(89, 33), p(83, 28), p(91, 28),
                ] {
                    chemin.addLine(to: point)
                }
                chemin.closeSubpath()
            }
        case .medaille:
            // L'OR, et c'est le seul usage que la charte en autorise : un
            // moment de réussite. Cette pièce s'ouvre avec les sept jours
            // d'affilée.
            ZStack {
                ScaledShape { chemin in
                    chemin.move(to: p(52, 86))
                    chemin.addLine(to: p(60, 100))
                    chemin.addLine(to: p(68, 86))
                }
                .stroke(OverLearnTheme.color(.brandAccent, scheme), lineWidth: trait(4))
                piece(OverLearnTheme.color(.surfaceCelebrate, scheme)) {
                    cercle(&$0, 60, 106, 9)
                }
                ScaledShape { cercle(&$0, 60, 106, 4) }
                    .stroke(OverLearnTheme.color(.textOnCelebrate, scheme), lineWidth: trait(2))
            }
        case nil:
            EmptyView()
        }
    }

    // ------------------------------------------------------------ fabrique
    /// Une pièce pleine avec son contour, le motif de presque toutes les
    /// formes.
    private func piece(
        _ couleur: Color, _ build: @escaping @Sendable (inout Path) -> Void
    ) -> some View {
        ScaledShape(build: build)
            .fill(couleur)
            .overlay(ScaledShape(build: build).stroke(contour, lineWidth: trait(2)))
    }

    /// Une épaisseur de trait du repère, ramenée à l'échelle réelle. Un
    /// `lineWidth` de 2 sur un avatar de 52 points serait deux fois trop épais.
    private func trait(_ valeur: CGFloat) -> CGFloat { valeur * size.side / repere }

    // -------------------------------------------------- les tokens, par clé
    /// Les huit teints, numérotés et jamais nommés par une référence ethnique.
    private func peau(_ nuance: Int) -> OverLearnTheme.ColorToken {
        switch nuance {
        case 2: return .avatarSkin2
        case 3: return .avatarSkin3
        case 4: return .avatarSkin4
        case 5: return .avatarSkin5
        case 6: return .avatarSkin6
        case 7: return .avatarSkin7
        case 8: return .avatarSkin8
        default: return .avatarSkin1
        }
    }

    private func cheveux(_ nuance: Int) -> OverLearnTheme.ColorToken {
        switch nuance {
        case 2: return .avatarHair2
        case 3: return .avatarHair3
        case 4: return .avatarHair4
        default: return .avatarHair1
        }
    }

    /// Les trois couleurs d'un style. L'ordre compte : la première habille le
    /// buste, la deuxième le col, la troisième l'accent du style.
    private func tenue(_ style: AvatarOutfitStyle) -> (
        OverLearnTheme.ColorToken, OverLearnTheme.ColorToken, OverLearnTheme.ColorToken
    ) {
        switch style {
        case .streetwear:
            return (.avatarOutfitStreetwear1, .avatarOutfitStreetwear2, .avatarOutfitStreetwear3)
        case .gothique:
            return (.avatarOutfitGothique1, .avatarOutfitGothique2, .avatarOutfitGothique3)
        case .classique:
            return (.avatarOutfitClassique1, .avatarOutfitClassique2, .avatarOutfitClassique3)
        case .boheme:
            return (.avatarOutfitBoheme1, .avatarOutfitBoheme2, .avatarOutfitBoheme3)
        case .sportif:
            return (.avatarOutfitSportif1, .avatarOutfitSportif2, .avatarOutfitSportif3)
        }
    }
}
