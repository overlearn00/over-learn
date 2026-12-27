import Foundation

/**
 LES BRIQUES DE FORMULAIRE DES LOTS A2 À A5 — port de `lib/form-state.ts` et de
 l'édition par langue de `lib/admin.ts`.

 Des valeurs et des fonctions pures : elles se testent sans écran, et un
 formulaire de vingt champs n'a pas besoin d'autre chose.
 */

/**
 L'ÉTAT D'UN FORMULAIRE, QUI GARDE LA SAISIE APRÈS UN REFUS.

 `values` n'est jamais vidé par `refuse` : perdre vingt minutes de rédaction
 parce qu'un champ manquait est le défaut que la phase F du site a corrigé. Un
 secret n'a rien à faire ici.
 */
public struct StaffForm: Sendable, Equatable {
    public private(set) var values: [String: String]
    /// La clé du message général, et celles des champs en cause.
    public private(set) var messageKey: String?
    public private(set) var fieldErrors: [String: String] = [:]
    /// Change à chaque refus : l'écran remonte jusqu'au message, même quand la
    /// phrase est identique deux fois de suite.
    public private(set) var revision = 0
    private var saved: [String: String]

    public init(_ values: [String: String] = [:]) {
        self.values = values
        self.saved = values
    }

    public subscript(_ field: String) -> String {
        get { values[field] ?? "" }
        set {
            values[field] = newValue
            // Corriger un champ efface SON reproche, pas ceux des autres.
            fieldErrors[field] = nil
        }
    }

    /// Des modifications seraient perdues en quittant l'écran. Un champ vidé et un
    /// champ jamais rempli disent la même chose.
    public var isDirty: Bool {
        values.filter { !$0.value.isEmpty } != saved.filter { !$0.value.isEmpty }
    }

    /// Ce champ, lui, reste à enregistrer.
    public func isDirty(_ field: String) -> Bool { self[field] != (saved[field] ?? "") }

    /// Ce champ vient d'être enregistré ; les autres saisies attendent encore.
    mutating func accept(_ field: String) {
        clearMessage()
        saved[field] = self[field]
    }

    /// La base a été relue. Ce qui était tapé et pas enregistré reste.
    mutating func rebase(_ fresh: [String: String]) {
        values = fresh.merging(values.filter { fresh[$0.key] != nil && isDirty($0.key) }) { $1 }
        saved = fresh
    }

    /// Retire un champ que l'écran ne montre plus.
    mutating func remove(_ field: String) {
        values[field] = nil
        fieldErrors[field] = nil
    }

    public mutating func refuse(_ messageKey: String, fields: [String: String] = [:]) {
        self.messageKey = messageKey
        fieldErrors = fields
        revision += 1
    }

    public mutating func accept() {
        clearMessage()
        saved = values
    }

    /// « Annuler » : la saisie redevient ce que la base contient.
    mutating func revert() {
        clearMessage()
        values = saved
    }

    /// Un autre geste a parlé depuis : le reproche précédent s'efface, la saisie
    /// reste à enregistrer.
    public mutating func clearMessage() {
        messageKey = nil
        fieldErrors = [:]
    }
}

/// Les deux langues d'édition du site (`EDIT_LANGS`).
public enum EditLanguage: String, Sendable, CaseIterable, Identifiable {
    case fr, en
    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .fr: return "admin.lang.fr"
        case .en: return "admin.lang.en"
        }
    }

    /// Le français est la langue de repli de tout le produit : il est exigé.
    public var isRequired: Bool { self == .fr }
}

/// Un champ traduisible, édité une langue à la fois.
public enum LocalisedEdit {
    public static func read(_ text: LocalisedText?, _ language: EditLanguage) -> String {
        text?[language.rawValue] ?? ""
    }

    /// Réécrit UNE langue en gardant les autres. Vidée, elle est RETIRÉE : la
    /// cascade de repli voit alors un trou et sert le français, au lieu
    /// d'afficher un blanc.
    public static func write(
        _ text: LocalisedText?, _ language: EditLanguage, _ value: String
    ) -> LocalisedText {
        var result = text ?? [:]
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        result[language.rawValue] = trimmed.isEmpty ? nil : trimmed
        return result
    }
}
