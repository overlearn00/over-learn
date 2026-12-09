import OverlearnKit
import SwiftUI

/**
 UNE RANGÉE QUI PASSE À LA LIGNE.

 SwiftUI n'en fournit pas : un `HStack` déborde et rogne, et c'est précisément
 ce qui arrive aux pastilles de filtre sur un iPhone SE, ou à des mots de
 lecture dès que l'enfant agrandit le texte. Un `ScrollView` horizontal n'est
 pas une réponse pour des MOTS : on ne lit pas un texte en faisant défiler
 chaque ligne à la main.

 C'est un `Layout` et non une grille de `HStack` calculés : le placement tient
 compte de la taille RÉELLE de chaque élément, donc du réglage de taille de
 texte du système, sans qu'aucun écran n'ait à estimer une largeur.

 LE SENS DE LECTURE EST LU DANS L'ENVIRONNEMENT, pas supposé : un `Layout` pose
 des coordonnées, et SwiftUI ne les retourne pas tout seul. En arabe (plus
 tard), la première pastille part donc de la droite, et aucune vue n'a à le
 savoir — même règle que les `margin-inline-start` du web.

 NON VÉRIFIÉ SUR UN VRAI RENDU DROITE-À-GAUCHE : l'arabe n'est pas encore une
 langue du produit, et il n'y a donc pas d'écran où le constater. Ce qui est
 tenu aujourd'hui, c'est qu'aucune constante physique n'est écrite ici.
 */
/**
 UNE COUPURE DE LIGNE DEMANDÉE PAR UN ÉLÉMENT.

 `WrappingRow` casse la ligne quand la place manque ; elle ne sait rien du
 texte qu'elle pose. Une fin de paragraphe n'est pas un manque de place : elle
 se décide dans le contenu, et c'est la vue qui la signale, par
 `wrappingRowBreak()`. L'élément marqué reste seul sur sa ligne : sa hauteur
 fait le blanc entre les deux paragraphes.
 */
struct WrappingRowBreak: LayoutValueKey {
    static let defaultValue = false
}

extension View {
    /// Marque cet élément comme une fin de paragraphe pour `WrappingRow`.
    func wrappingRowBreak() -> some View {
        layoutValue(key: WrappingRowBreak.self, value: true)
    }
}

struct WrappingRow: Layout {
    var spacing: CGFloat = OverLearnSpace.inlineSm
    /// L'espace vertical entre deux lignes. Par défaut le même : des lignes
    /// plus serrées que les éléments donnent une grille qui penche.
    var lineSpacing: CGFloat?
    /**
     LE SENS DE LECTURE, DONNÉ PAR LA VUE APPELANTE.

     Et non lu ici : `@Environment` dans un `Layout` rend TOUJOURS la valeur par
     défaut, et SwiftUI le dit lui-même à l'exécution (« Accessing
     Environment<LayoutDirection>'s value outside of being installed on a View.
     This will always read the default value »). Le relevé a été fait le
     2026-12-09, dans le journal des captures. Une mise en page qui lit un
     environnement muet ne se retournerait jamais en arabe, et personne ne
     saurait pourquoi.

     Il n'a donc pas de valeur par défaut : la vue qui l'emploie lit
     `@Environment(\.layoutDirection)`, là où l'environnement existe vraiment.
     */
    var direction: LayoutDirection

    func sizeThatFits(
        proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let lines = arrange(subviews: subviews, in: width)
        let height = lines.reduce(CGFloat.zero) { total, line in
            total + line.height
        }
        let gaps = CGFloat(max(lines.count - 1, 0)) * (lineSpacing ?? spacing)
        return CGSize(width: width, height: height + gaps)
    }

    /**
     LA TAILLE D'UN ÉLÉMENT, BORNÉE PAR LA LARGEUR DE LA RANGÉE.

     Mesurer avec `.unspecified` demande à l'élément sa taille idéale, sans
     limite : une pastille dont le texte est long répond alors plus large que
     l'écran, et elle est rognée au bord — relevé au parcours d'I6 en
     « accessibilité XXL », où « Atkinson Hyperlegible » sortait de sa carte.

     En proposant la largeur de la rangée, le même texte s'enroule DANS la
     pastille au lieu de déborder. Une étiquette qui passe à la ligne reste
     lisible ; une étiquette coupée ne l'est plus, et la charte dys refuse de
     faire deviner un mot à un enfant.
     */
    private func taille(_ subview: LayoutSubview, dans largeur: CGFloat) -> CGSize {
        // EN DEUX TEMPS, ET C'EST NÉCESSAIRE. Proposer la largeur à TOUS les
        // éléments les ferait grandir : un bouton de la charte porte
        // `frame(maxWidth: .infinity)`, donc il prend tout ce qu'on lui
        // propose, et « A− » « A+ » cessaient de tenir côte à côte.
        //
        // On demande donc d'abord la taille idéale ; on ne borne que
        // l'élément qui, à lui seul, dépasse la rangée. Les autres gardent
        // exactement la mise en page d'avant.
        let ideale = subview.sizeThatFits(.unspecified)
        guard ideale.width > largeur else { return ideale }
        return subview.sizeThatFits(ProposedViewSize(width: largeur, height: nil))
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        let lines = arrange(subviews: subviews, in: bounds.width)
        var y = bounds.minY

        for line in lines {
            var x = bounds.minX
            for index in line.indices {
                let size = taille(subviews[index], dans: bounds.width)
                // Le sens de lecture décide du bord de départ : à gauche en
                // français, à droite en arabe. Aucune vue ne l'écrit.
                let originX =
                    direction == .rightToLeft
                    ? bounds.maxX - (x - bounds.minX) - size.width : x
                subviews[index].place(
                    at: CGPoint(x: originX, y: y), anchor: .topLeading,
                    proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += line.height + (lineSpacing ?? spacing)
        }
    }

    private struct Line {
        var indices: [Int] = []
        var height: CGFloat = 0
    }

    private func arrange(subviews: Subviews, in width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        var x: CGFloat = 0

        for index in subviews.indices {
            let size = taille(subviews[index], dans: width)

            // UNE FIN DE PARAGRAPHE FERME LA LIGNE, quelle que soit la place
            // qui reste : sans cela, les deux paragraphes se suivent sur la
            // même ligne et se touchent.
            if subviews[index][WrappingRowBreak.self] {
                if !line.indices.isEmpty { lines.append(line) }
                var gap = Line()
                gap.indices = [index]
                gap.height = size.height
                lines.append(gap)
                line = Line()
                x = 0
                continue
            }

            // Un élément plus large que la rangée reste seul sur sa ligne : il
            // vaut mieux un mot qui déborde d'un cheveu qu'un mot coupé.
            if !line.indices.isEmpty, x + size.width > width {
                lines.append(line)
                line = Line()
                x = 0
            }
            line.indices.append(index)
            line.height = max(line.height, size.height)
            x += size.width + spacing
        }
        if !line.indices.isEmpty { lines.append(line) }
        return lines
    }
}
