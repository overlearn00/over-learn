import SwiftUI
import Testing

@testable import OverlearnKit

/// Le réglage « Automatique / Clair / Sombre » (ADR 0044).
@Suite("Thème")
@MainActor
struct ThemeTests {
    private func emptyDefaults(_ name: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: "fr.overlearn.tests.\(name)")!
        defaults.removePersistentDomain(forName: "fr.overlearn.tests.\(name)")
        return defaults
    }

    @Test("« Automatique » rend la main au système, et ne devine pas son état")
    func automatic() {
        #expect(ThemeSetting.automatic.preferredColorScheme == nil)
        #expect(ThemeSetting.automatic.resolved(systemScheme: .dark) == .dark)
        #expect(ThemeSetting.automatic.resolved(systemScheme: .light) == .light)
    }

    @Test("« Clair » et « Sombre » forcent le mode, même si le système dit l'inverse")
    func forced() {
        #expect(ThemeSetting.light.resolved(systemScheme: .dark) == .light)
        #expect(ThemeSetting.dark.resolved(systemScheme: .light) == .dark)
    }

    @Test("les trois libellés viennent de ui_strings, jamais du code")
    func labelsAreKeys() {
        #expect(ThemeSetting.automatic.labelKey == "theme.auto")
        #expect(ThemeSetting.light.labelKey == "theme.light")
        #expect(ThemeSetting.dark.labelKey == "theme.dark")
        // Et les trois clés existent dans le corpus : un réglage dont le
        // libellé manque s'afficherait vide (le traducteur ne rend jamais la
        // clé brute).
        for setting in ThemeSetting.allCases {
            #expect(BundledFallback.french[setting.labelKey] != nil)
        }
    }

    @Test("le réglage par défaut est « Automatique »")
    func defaultSetting() {
        let store = ThemeStore(defaults: emptyDefaults("default"))
        #expect(store.setting == .automatic)
    }

    @Test("le réglage choisi survit au relancement de l'application")
    func persisted() {
        let defaults = emptyDefaults("persist")
        let first = ThemeStore(defaults: defaults)
        first.setting = .dark
        let second = ThemeStore(defaults: defaults)
        #expect(second.setting == .dark)
    }
}
