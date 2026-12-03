import Foundation

/// Langues servies et sens d'écriture. Port de `packages/i18n/src/locale.ts`.
///
/// L'arabe n'est pas livré, mais il figure ici dès maintenant : c'est ce qui
/// force le code à passer par `direction` au lieu de supposer « de gauche à
/// droite », et donc à rester compatible RTL.
public enum OverlearnLocale: String, CaseIterable, Sendable {
    case fr
    case en

    public static let `default`: OverlearnLocale = .fr

    /// Lit une langue non fiable (réglage, en-tête, profil) et retombe sur le
    /// français — jamais sur rien.
    public init(tolerant value: String?) {
        self = OverlearnLocale(rawValue: value ?? "") ?? .default
    }

    public enum Direction: String, Sendable {
        case ltr
        case rtl
    }

    public var direction: Direction {
        switch self {
        case .fr, .en: return .ltr
        }
    }

    /// La locale système correspondante, pour les formats (`Foundation` veut un
    /// identifiant régional : « fr_FR » et non « fr », sinon le séparateur de
    /// milliers et la devise ne sont pas ceux du pays).
    public var foundation: Locale {
        switch self {
        case .fr: return Locale(identifier: "fr_FR")
        case .en: return Locale(identifier: "en_US")
        }
    }
}

/// Le sens d'écriture d'une langue quelconque, y compris non servie.
public func overlearnDirection(for locale: String) -> OverlearnLocale.Direction {
    locale == "ar" ? .rtl : .ltr
}
