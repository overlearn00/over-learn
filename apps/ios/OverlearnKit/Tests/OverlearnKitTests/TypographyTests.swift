import Foundation
import Testing

@testable import OverlearnKit

/// La typographie française, jouée sur le fichier de vecteurs partagé.
@Suite("Typographie française")
struct TypographyTests {
    static let vectors: [TypographyVector] = {
        try! Vectors.load("typographie.json", as: VectorFile<TypographyVector>.self).cas
    }()

    /// Pour lire les échecs : l'espace fine est invisible.
    static func show(_ text: String) -> String {
        text
            .replacingOccurrences(of: narrowNoBreakSpace, with: "[fine]")
            .replacingOccurrences(of: noBreakSpace, with: "[insec]")
    }

    @Test("le fichier de vecteurs est lu et non vide")
    func fileIsRead() {
        #expect(Self.vectors.count > 10)
    }

    @Test("vecteur partagé", arguments: TypographyTests.vectors)
    func vector(_ vector: TypographyVector) {
        let locale = OverlearnLocale(tolerant: vector.locale)
        #expect(
            Self.show(applyTypography(vector.entree, locale)) == Self.show(vector.attendu)
        )
    }

    @Test("la fonction est idempotente sur tous les vecteurs français")
    func idempotent() {
        for vector in Self.vectors where vector.locale == "fr" {
            let once = frenchTypography(vector.entree)
            #expect(Self.show(frenchTypography(once)) == Self.show(once))
        }
    }

    @Test("une chaîne vide reste vide")
    func empty() {
        #expect(frenchTypography("") == "")
    }
}
