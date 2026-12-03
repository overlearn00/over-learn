import SwiftUI
import Testing

@testable import OverlearnKit

/**
 Les tokens générés.

 Ce que ces tests NE font pas : revérifier le contraste. `check-contrast.mjs`
 le fait sur `tokens.json`, donc une fois pour les trois plateformes ; le
 refaire en Swift serait recalculer la même chose sur les mêmes valeurs
 (ADR 0003, et `docs/ios/etat-des-generateurs.md`, §1).

 Ce qu'ils font : vérifier que la GÉNÉRATION a bien produit les trois couches,
 que les deux modes répondent, et que les règles dys de la charte sont portées
 par des tokens et non par une vue.
 */
@Suite("Tokens générés")
struct TokensTests {
    @Test("les deux modes déclarent exactement les mêmes tokens de couleur")
    func bothModes() {
        // Un token présent dans un seul mode serait un texte invisible en
        // sombre, et personne ne le verrait avant la capture d'écran.
        #expect(OverLearnTheme.ColorToken.allCases.count == 80)
        // Les deux tableaux sont générés depuis les deux modes de tokens.json,
        // et le générateur échoue si l'un déclare une clé que l'autre ignore.
        // Ce qu'on vérifie ici : chaque token répond dans les deux modes, et
        // les deux modes ne sont pas le même tableau recopié.
        var différents = 0
        for token in OverLearnTheme.ColorToken.allCases {
            if OverLearnTheme.light(token) != OverLearnTheme.dark(token) { différents += 1 }
        }
        #expect(différents > 20)
    }

    @Test("le choix du mode passe par ColorScheme, sans drapeau à la main")
    func colorByScheme() {
        #expect(
            OverLearnTheme.color(.surfacePage, .light) == OverLearnTheme.Light.surfacePage)
        #expect(OverLearnTheme.color(.surfacePage, .dark) == OverLearnTheme.Dark.surfacePage)
    }

    @Test("la cible tactile de la charte dys vaut 44 points")
    func touchTarget() {
        // 2,75rem × 16 = 44. Si la conversion rem -> point se dérègle, c'est
        // ici que ça se voit, et pas sur un doigt d'enfant.
        #expect(OverLearnSize.touchTarget == 44)
    }

    @Test("l'interligne du texte courant et de la lecture reste dans les bornes dys")
    func leading() {
        // La charte demande 1,6 à 1,9. Les deux bornes sont des tokens.
        #expect(OverLearnTypography.leadingBody >= 1.6)
        #expect(OverLearnTypography.leadingReading <= 1.9)
        #expect(OverLearnTypography.leadingBody <= OverLearnTypography.leadingReading)
    }

    @Test("le texte courant ne descend jamais sous 16 points")
    func bodySize() {
        #expect(OverLearnTypography.textBody.points >= 16)
        // Et il grandit avec le réglage du système : sans `relativeTo`, un
        // lecteur qui demande de plus gros caractères n'obtiendrait rien.
        #expect(OverLearnTypography.textBody.relativeTo == .body)
    }

    @Test("les quatre tailles fluides du web exportent leur BORNE BASSE")
    func clampLowerBound() {
        // `clamp(1.25rem, …, 1.375rem)` -> 20 points, et non 22 : la borne
        // haute donnerait un titre de 56 points sur un iPhone SE.
        #expect(OverLearnTypography.textCardTitle.points == 20)
        #expect(OverLearnTypography.textTitle.points == 22)
        #expect(OverLearnTypography.textDisplay.points == 24)
        #expect(OverLearnTypography.textHero.points == 32)
    }

    @Test("le fond de page n'est JAMAIS blanc pur, dans les deux modes")
    func warmGreyPage() {
        // Règle de lisibilité dys de la charte. Le token porte un gris chaud ;
        // un blanc pur serait une régression invisible en revue de code.
        #expect(OverLearnTheme.Light.surfacePage != Color.white)
        #expect(OverLearnTheme.Light.surfacePage != Color(.sRGB, white: 1, opacity: 1))
        #expect(OverLearnTheme.Dark.surfacePage != Color(.sRGB, white: 1, opacity: 1))
    }

    @Test("la couche composant existe, et pointe vers la couche semantic")
    func componentLayer() {
        // Sans elle, l'ADR 0003 est enfreinte dès le premier bouton : un
        // composant référencerait une couleur semantic directement.
        #expect(OverLearnComponent.buttonPrimaryBg == OverLearnTheme.ColorToken.brandPrimary)
        #expect(OverLearnComponent.buttonMinSize == OverLearnSize.touchTarget)
        #expect(OverLearnComponent.readingLeading == OverLearnTypography.leadingReading)
    }

    @Test("les ombres portent leurs couches et leur TOKEN de couleur")
    func shadows() {
        #expect(OverLearnShadow.none.layers.isEmpty)
        #expect(OverLearnShadow.card.layers.count == 1)
        #expect(OverLearnShadow.raised.layers.count == 2)
        // Le rayon de SwiftUI vaut la moitié du flou CSS : la conversion est
        // écrite dans le générateur, pas dans une vue.
        #expect(OverLearnShadow.card.layers[0].radius == OverLearnShadow.card.layers[0].blur / 2)
        #expect(OverLearnShadow.card.layers[0].color == .shadowSoft)
    }

    @Test("les durées d'animation sont en secondes, l'unité de SwiftUI")
    func motion() {
        #expect(OverLearnMotion.durationFast == 0.12)
        #expect(OverLearnMotion.durationNormal == 0.22)
    }

    @Test("une mesure de lecture en ch devient des points")
    func readingMeasure() {
        // 68ch × 8 = 544. La largeur de lecture bornée est ce qui fait tenir
        // l'iPad sans écran spécifique (ADR 0047).
        #expect(OverLearnSize.readingMeasure == 544)
    }

    @Test("les familles de police sont des noms LOGIQUES, pas des variables CSS")
    func fontFamilies() {
        #expect(OverLearnTypography.fontHeading == .fraunces)
        #expect(OverLearnTypography.fontBody == .lexend)
        #expect(OverLearnComponent.readingFontOpendyslexic == .opendyslexic)
    }

    @Test("une graisse porte son nombre ET sa forme SwiftUI")
    func weights() {
        #expect(OverLearnTypography.weightHeading.numeric == 600)
        #expect(OverLearnTypography.weightHeading.swiftUI == .semibold)
    }
}
