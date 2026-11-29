import Foundation
import Testing

@testable import OverlearnKit

/// La configuration d'environnement : elle vient d'un `xcconfig`, jamais du
/// code Swift.
@Suite("Configuration")
struct ConfigTests {
    private final class FakeBundle: Bundle, @unchecked Sendable {
        var values: [String: Any] = [:]
        override func object(forInfoDictionaryKey key: String) -> Any? { values[key] }
    }

    @Test("une adresse et une clé lisibles donnent une configuration")
    func reads() throws {
        let bundle = FakeBundle()
        bundle.values = [
            OverlearnConfig.urlKey: "https://exemple.supabase.co",
            OverlearnConfig.publishableKeyKey: "sb_publishable_xxx",
        ]
        let config = try OverlearnConfig.fromBundle(bundle, overrides: nil)
        #expect(config.supabaseURL.host() == "exemple.supabase.co")
        #expect(config.publishableKey == "sb_publishable_xxx")
    }

    @Test("un argument de lancement remplace la valeur de l'Info.plist")
    func overrides() throws {
        let bundle = FakeBundle()
        bundle.values = [
            OverlearnConfig.urlKey: "https://recette.supabase.co",
            OverlearnConfig.publishableKeyKey: "sb_publishable_recette",
        ]
        let defaults = UserDefaults(suiteName: "fr.overlearn.tests.config")!
        defaults.removePersistentDomain(forName: "fr.overlearn.tests.config")
        defaults.set("https://autre.supabase.co", forKey: OverlearnConfig.urlKey)

        let config = try OverlearnConfig.fromBundle(bundle, overrides: defaults)
        // Le remplacement sert à la suite XCUITest, qui doit pouvoir lancer
        // l'application sans projet Supabase joignable.
        #expect(config.supabaseURL.host() == "autre.supabase.co")
        // Ce qui n'est pas remplacé vient toujours de l'Info.plist.
        #expect(config.publishableKey == "sb_publishable_recette")
    }

    @Test("une valeur manquante échoue tôt et le dit clairement")
    func missingValue() {
        let bundle = FakeBundle()
        bundle.values = [OverlearnConfig.urlKey: "https://exemple.supabase.co"]
        #expect(throws: OverlearnConfig.Problem.missing(key: OverlearnConfig.publishableKeyKey)) {
            try OverlearnConfig.fromBundle(bundle, overrides: nil)
        }
    }

    @Test("une adresse illisible échoue, au lieu de laisser un écran muet")
    func malformedURL() {
        let bundle = FakeBundle()
        bundle.values = [
            OverlearnConfig.urlKey: "https:",
            OverlearnConfig.publishableKeyKey: "sb_publishable_xxx",
        ]
        #expect(throws: OverlearnConfig.Problem.malformedURL("https:")) {
            try OverlearnConfig.fromBundle(bundle, overrides: nil)
        }
    }
}
