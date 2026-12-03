import Foundation
import SwiftUI

/**
 LE RÉGLAGE « AUTOMATIQUE / CLAIR / SOMBRE » (ADR 0044), côté natif.

 Trois choix, comme sur le web : « Automatique » suit le réglage de l'appareil,
 « Clair » et « Sombre » le forcent. Le réglage lui-même est une PRÉFÉRENCE
 D'AFFICHAGE de cet appareil, pas une donnée du compte : il vit dans
 `UserDefaults`, exactement comme le web le pose dans un cookie. Ce n'est pas un
 cache de donnée métier (interdit par l'ADR 0049) — rien ici ne décide quoi que
 ce soit, et rien ne se recalcule.

 Les couleurs viennent de `Tokens.swift`, généré depuis `tokens.json`. Aucune
 valeur n'est écrite ici : c'est tout l'objet des trois couches.
 */
public enum ThemeSetting: String, CaseIterable, Sendable, Identifiable {
    case automatic
    case light
    case dark

    public var id: String { rawValue }

    /// La clé `ui_strings` de son libellé. Le texte n'est PAS ici : il vient de
    /// la base, comme tous les textes (règle n° 1 de `CLAUDE.md`).
    public var labelKey: String {
        switch self {
        case .automatic: return "theme.auto"
        case .light: return "theme.light"
        case .dark: return "theme.dark"
        }
    }

    /// Le mode imposé à SwiftUI. `nil` pour « Automatique » : c'est ce qui rend
    /// la main au réglage du système, au lieu de deviner son état.
    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// Le mode effectif, celui dont on lit les couleurs.
    public func resolved(systemScheme: ColorScheme) -> ColorScheme {
        preferredColorScheme ?? systemScheme
    }
}

@Observable
@MainActor
public final class ThemeStore {
    private let defaults: UserDefaults
    private static let key = "fr.overlearn.theme"

    public var setting: ThemeSetting {
        didSet { defaults.set(setting.rawValue, forKey: Self.key) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Par défaut « Automatique » : un produit ne décide pas à la place du
        // système d'un parent qui a déjà choisi.
        self.setting =
            ThemeSetting(rawValue: defaults.string(forKey: Self.key) ?? "") ?? .automatic
    }
}
