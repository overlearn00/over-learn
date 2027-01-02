import Foundation
import Testing

@testable import OverlearnKit

/**
 Les formats. Ce que ces tests protègent vraiment : que `Foundation` rende la
 MÊME chaîne qu'`Intl` sur les cas du projet. Les deux emploient ICU, mais pas
 forcément la même version — et le jour où un séparateur change, il doit changer
 ici, en rouge, et non dans une capture d'écran six mois plus tard.
 */
@Suite("Formats par locale")
struct FormatTests {
    @Test("le séparateur de milliers français est une espace fine insécable")
    func thousands() {
        #expect(OverlearnFormat.number(1000, .fr) == "1\u{202F}000")
        #expect(OverlearnFormat.number(1000, .en) == "1,000")
    }

    @Test("un prix vient de centimes, et les centimes ronds peuvent disparaître")
    func price() {
        // 15,50 € garde ses centimes : les cacher mentirait sur le prix.
        #expect(OverlearnFormat.priceFromCents(1550, .fr) == "15,50\u{00A0}€")
        #expect(
            OverlearnFormat.priceFromCents(1550, .fr, hideWholeCents: true) == "15,50\u{00A0}€")
        // Un tarif rond s'écrit « 15 € » : deux décimales inutiles donnent un
        // air de facture.
        #expect(OverlearnFormat.priceFromCents(1500, .fr, hideWholeCents: true) == "15\u{00A0}€")
        #expect(OverlearnFormat.priceFromCents(1500, .fr) == "15,00\u{00A0}€")
    }

    @Test("une date longue est écrite dans la langue")
    func dates() {
        let date = Date(timeIntervalSince1970: 1_795_946_400)  // 29/11/2026, 10:00 UTC
        #expect(OverlearnFormat.date(date, .fr) == "29 novembre 2026")
        #expect(OverlearnFormat.date(date, .en) == "November 29, 2026")
    }

    @Test("le jour s'écrit dans le fuseau de la famille, pas dans celui de l'appareil")
    func dateInFamilyTimezone() {
        let late = Date(timeIntervalSince1970: 1_799_969_400)  // 14/01/2027, 23:30 UTC
        #expect(OverlearnFormat.date(late, .fr, timeZone: "Europe/Paris") == "15 janvier 2027")
        #expect(
            OverlearnFormat.date(late, .fr, timeZone: "America/Guadeloupe") == "14 janvier 2027")
    }

    @Test("les jours relatifs disent « hier » et non « il y a 1 jour »")
    func relative() {
        #expect(OverlearnFormat.relativeDays(-1, .fr) == "hier")
        #expect(OverlearnFormat.relativeDays(3, .fr) == "dans 3 jours")
    }

    @Test("une liste de choix emploie « ou » par défaut, pas « et »")
    func lists() {
        // Une liste de suffixes autorisés offre des CHOIX : « finir par A et B »
        // demanderait les deux. Défaut relevé à la recette du 11/11/2026.
        #expect(OverlearnFormat.list(["a", "b", "c"], .fr) == "a, b ou c")
        #expect(OverlearnFormat.list(["a", "b", "c"], .fr, type: .and) == "a, b et c")
        #expect(OverlearnFormat.list(["a", "b", "c"], .en) == "a, b, or c")
    }
}
