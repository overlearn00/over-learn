import Foundation
import Testing

@testable import OverlearnKit

/// Les pluriels et les variables, joués sur le fichier de vecteurs partagé.
/// Un cas s'ajoute DANS LE FICHIER, jamais ici (ADR 0053).
@Suite("ICU : pluriels et variables")
struct MessageTests {
    static let vectors: [IcuVector] = {
        try! Vectors.load("icu.json", as: VectorFile<IcuVector>.self).cas
    }()

    @Test("le fichier de vecteurs est lu et non vide")
    func fileIsRead() {
        // Un chemin cassé rendrait la boucle vide, donc verte : cette garde est
        // la seule chose qui s'en apercevrait.
        #expect(Self.vectors.count > 20)
    }

    @Test("vecteur partagé", arguments: MessageTests.vectors)
    func vector(_ vector: IcuVector) {
        let locale = OverlearnLocale(tolerant: vector.locale)
        #expect(formatMessage(vector.gabarit, vector.vars, locale) == vector.attendu)
    }

    @Test("les règles de pluriel répondent comme Intl.PluralRules")
    func pluralCategories() {
        #expect(PluralRules.select(0, .fr) == .one)
        #expect(PluralRules.select(1, .fr) == .one)
        #expect(PluralRules.select(2, .fr) == .other)
        #expect(PluralRules.select(1_000_000, .fr) == .many)
        #expect(PluralRules.select(2_000_000, .fr) == .many)
        #expect(PluralRules.select(1_000, .fr) == .other)
        // L'anglais met 0 au pluriel : c'est toute la raison d'écrire la forme
        // dans le texte plutôt que dans l'écran.
        #expect(PluralRules.select(0, .en) == .other)
        #expect(PluralRules.select(1, .en) == .one)
        #expect(PluralRules.select(2, .en) == .other)
    }

    @Test("select et selectordinal ne sont PAS pris en charge, comme en TypeScript")
    func unsupportedIcu() {
        // Le port doit s'arrêter au même endroit que l'original : un format à
        // moitié implémenté d'un seul côté accepterait des textes que l'autre
        // client ne sait pas lire. Un bloc `select` reste donc tel quel.
        let template = "{genre, select, f {Prête} other {Prêt}}"
        #expect(formatMessage(template, ["genre": "f"], .fr) == template)
    }

    @Test("une accolade orpheline laisse le reste tel quel")
    func unbalancedBrace() {
        #expect(formatMessage("Bonjour {name", ["name": "Aïda"], .fr) == "Bonjour {name")
    }
}
