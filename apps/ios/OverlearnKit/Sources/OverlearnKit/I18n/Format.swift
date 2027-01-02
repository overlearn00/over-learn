import Foundation

/**
 FORMATAGE PAR LOCALE — port de `packages/i18n/src/format.ts`.

 Aucune date, aucun nombre, aucun prix ne s'assemble à la main : « 15 €/mois »
 s'écrit différemment en anglais, et un format écrit en dur casse dès la
 première langue ajoutée.

 Les équivalents de `Foundation` rendent la même chaîne que ceux d'`Intl` —
 vérifié sur ce poste pour les cas du projet, séparateur de milliers compris
 (U+202F en français, comme en JavaScript).
 */
public enum OverlearnFormat {
    /// Une date longue : « 29 novembre 2026 ».
    ///
    /// `timeZone` : le fuseau de la FAMILLE, quand la date dit un jour de
    /// l'enfant. Sans lui, celui de l'appareil.
    public static func date(
        _ value: Date, _ locale: OverlearnLocale, timeZone: String? = nil
    ) -> String {
        var style = Date.FormatStyle(date: .long).locale(locale.foundation)
        if let zone = timeZone.flatMap(TimeZone.init(identifier:)) { style.timeZone = zone }
        return value.formatted(style)
    }

    /// Une date moyenne : « 29 nov. 2026 ». C'est le `dateStyle: 'medium'` de
    /// la carte d'enfant du web, et c'est ce format-là parce qu'une carte
    /// étroite porte trois lignes : un mois écrit en entier les pousse à deux
    /// lignes sur un iPhone SE.
    public static func dateMedium(_ value: Date, _ locale: OverlearnLocale) -> String {
        value.formatted(Date.FormatStyle(date: .abbreviated).locale(locale.foundation))
    }

    /// Une date longue et l'heure courte : « 29 novembre 2026 à 10:00 ».
    public static func dateTime(_ value: Date, _ locale: OverlearnLocale) -> String {
        value.formatted(
            Date.FormatStyle(date: .long, time: .shortened).locale(locale.foundation))
    }

    public static func number(_ value: Double, _ locale: OverlearnLocale) -> String {
        value.formatted(.number.locale(locale.foundation))
    }

    /**
     Un prix, DEPUIS DES CENTIMES.

     Les montants circulent en centimes : un prix n'est jamais un flottant, et
     `Decimal` plutôt que `Double` pour que 1 550 centimes fassent 15,50 € et
     non 15,499999.

     `hideWholeCents` : un tarif rond s'écrit « 15 € » et non « 15,00 € ». Deux
     décimales inutiles donnent un air de facture. La règle ne s'applique QUE si
     le montant tombe juste — sinon on mentirait sur le prix.
     */
    public static func priceFromCents(
        _ cents: Int,
        _ locale: OverlearnLocale,
        currency: String = "EUR",
        hideWholeCents: Bool = false
    ) -> String {
        let amount = Decimal(cents) / 100
        let style = Decimal.FormatStyle.Currency(code: currency, locale: locale.foundation)
        if hideWholeCents, cents % 100 == 0 {
            return amount.formatted(style.precision(.fractionLength(0)))
        }
        return amount.formatted(style)
    }

    /// « hier », « dans 3 jours ». `numeric: auto` d'`Intl` correspond au style
    /// nommé de `Foundation` : c'est lui qui dit « hier » au lieu de « il y a
    /// 1 jour ».
    public static func relativeDays(_ days: Int, _ locale: OverlearnLocale) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale.foundation
        formatter.dateTimeStyle = .named
        return formatter.localizedString(from: DateComponents(day: days))
    }

    /**
     Une liste d'éléments, dans la langue.

     `disjunction` (« ou ») par défaut, et non `conjunction` (« et ») : une liste
     de suffixes autorisés offre des CHOIX. « Finir par A et B » demanderait les
     deux — c'est le défaut relevé à la recette du 11 novembre 2026, où un
     réglage recopié brut donnait « @test.overlearn.fr,.test ».
     */
    public static func list(
        _ values: [String], _ locale: OverlearnLocale, type: OverlearnListType = .or
    ) -> String {
        switch type {
        case .and:
            return values.formatted(.list(type: .and).locale(locale.foundation))
        case .or:
            return values.formatted(.list(type: .or).locale(locale.foundation))
        }
    }
}

/// « et » ou « ou ». Nommé ici plutôt que par le type imbriqué de `Foundation`,
/// pour que la signature publique du paquet ne change pas si Apple le renomme.
public enum OverlearnListType: Sendable {
    case and
    case or
}
