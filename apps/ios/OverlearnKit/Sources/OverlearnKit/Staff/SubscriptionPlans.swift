import Foundation

/// UNE FORMULE FACE À STRIPE. Ce qui n'a pas été lu est inconnu, jamais « synchronisée » :
/// le paiement de cette formule est peut-être refusé.
public enum StripeState: Sendable, Equatable {
    case synced, unsynced
    /// Sans montant ni clé, il n'y a rien à aligner.
    case irrelevant
    case unknown

    public var labelKey: String? {
        switch self {
        case .synced: return "admin.plans.state.synced"
        case .unsynced: return "admin.plans.state.unsynced"
        case .irrelevant: return nil
        case .unknown: return "admin.plans.state.unknown"
        }
    }
}

public struct StripeStates: Sendable, Equatable {
    /// Stripe est réglé sur le site. `nil` : pas lu.
    public let isConfigured: Bool?
    private let byCode: [String: StripeState]

    init(_ reply: SiteReply? = nil) {
        guard case .data(let body) = reply, let isConfigured = body["stripe"]?.asFlag,
            case .object(let plans) = body["plans"]
        else {
            self.isConfigured = nil
            byCode = [:]
            return
        }
        self.isConfigured = isConfigured
        byCode = plans.mapValues { state in
            switch state {
            case .text("synced"): return .synced
            case .text("unsynced"): return .unsynced
            case .null: return .irrelevant
            default: return .unknown
            }
        }
    }

    public subscript(_ code: String) -> StripeState { byCode[code] ?? .unknown }
}

/// Un montant tapé : en centimes, pas encore décidé, ou illisible.
public enum TypedAmount: Sendable, Equatable {
    case cents(Int)
    /// Vide : la formule attend son prix, et ne se met pas en vente.
    case undecided
    case unreadable

    /**
     « 9,90 », « 9.90 », « 12 » EN CENTIMES — port de `readAmount`.

     Aucun flottant n'y passe : les chiffres sont recollés, pas multipliés. Les espaces de
     toute sorte sont ignorées, un tableur en glisse d'insécables dans un montant copié.
     */
    public init(_ typed: String) {
        var clean = String.UnicodeScalarView()
        // U+FEFF : la marque d'ordre des octets, qu'un copier-coller emporte.
        clean.append(
            contentsOf: typed.unicodeScalars.filter {
                !$0.properties.isWhitespace && $0 != "\u{FEFF}"
            })
        var amount = String(clean)
        if amount.isEmpty {
            self = .undecided
            return
        }
        if let comma = amount.firstIndex(of: ",") {
            amount.replaceSubrange(comma...comma, with: ".")
        }
        guard amount.matches("[0-9]+(?:\\.[0-9]{1,2})?") else {
            self = .unreadable
            return
        }
        let parts = amount.split(separator: ".")
        let decimals = parts.count > 1 ? String(parts[1]) : ""
        let digits =
            String(parts[0]) + decimals.padding(toLength: 2, withPad: "0", startingAt: 0)
        // La colonne est un entier de 32 bits.
        guard let cents = Int32(digits) else {
            self = .unreadable
            return
        }
        self = .cents(Int(cents))
    }

    /// Ce que le champ montre : « 9,90 », sans symbole ni séparateur de milliers.
    static func typed(_ cents: Int, _ locale: OverlearnLocale) -> String {
        let decimals = String(cents % 100)
        let separator = locale.foundation.decimalSeparator ?? ","
        return "\(cents / 100)\(separator)\(decimals.count < 2 ? "0" : "")\(decimals)"
    }
}

public enum BillingInterval: String, Sendable, CaseIterable {
    case month, year

    public var labelKey: String {
        self == .year ? "admin.plans.interval.year" : "admin.plans.interval.month"
    }

    /// « {price} par mois », la phrase du site public.
    public var priceKey: String { self == .year ? "site.pricing.year" : "site.pricing.month" }
}

/**
 UNE FORMULE D'ABONNEMENT — port de `PlanRow`.

 C'est la gestion des prix par l'équipe, jamais un achat : rien de ce fichier n'est
 atteignable depuis le côté famille.
 */
public struct SubscriptionPlan: Decodable, Sendable, Equatable, Identifiable {
    public static let currency = "EUR"

    public let id: String
    public let code: String
    public let name: LocalisedText?
    let features: [String: [String]]?
    let amountCents: Int?
    let currency: String?
    let billingInterval: String?
    let trialDays: Int?
    public let isActive: Bool
    public let isDemo: Bool?
    let sortOrder: Int
    let stripeLookupKey: String?
    public let stripePriceId: String?

    enum CodingKeys: String, CodingKey {
        case id, code, name, features, currency
        case amountCents = "amount_cents"
        case billingInterval = "billing_interval"
        case trialDays = "trial_days"
        case isActive = "is_active"
        case isDemo = "is_demo"
        case sortOrder = "sort_order"
        case stripeLookupKey = "stripe_lookup_key"
        case stripePriceId = "stripe_price_id"
    }

    /// Le nom français, comme sur la page du site, à défaut le code.
    public var title: String {
        let name = LocalisedEdit.read(name, .fr)
        return name.isEmpty ? code : name
    }

    public var interval: BillingInterval { BillingInterval(rawValue: billingInterval ?? "") ?? .month }

    /// « 9,90 € », ou `nil` tant que le montant n'est pas décidé.
    public func price(_ locale: OverlearnLocale) -> String? {
        amountCents.map {
            OverlearnFormat.priceFromCents($0, locale, currency: currency ?? Self.currency)
        }
    }

    static let query = AdminListQuery(
        table: ContentEntity.plan.table,
        columns: "id,code,name,features,amount_cents,currency,billing_interval,trial_days,"
            + "is_active,is_demo,sort_order,stripe_lookup_key,stripe_price_id",
        order: "sort_order", then: "code", ascending: true)

    static func query(id: String) -> AdminListQuery {
        var query = query
        query.filters = ["id": id]
        query.limit = 1
        return query
    }

    /**
     MONTER OU DESCENDRE : les rangs à écrire, dans l'ordre. `plans` vient d'être relue.

     Deux voisines échangent leur rang : le journal garde deux lignes. Des rangs égaux
     n'ont pas d'échange possible, ils sont d'abord tous départagés par leur place.
     */
    static func move(
        _ plans: [SubscriptionPlan], _ id: String, up isUp: Bool
    ) -> [(id: String, rank: Int)] {
        guard let place = plans.firstIndex(where: { $0.id == id }) else { return [] }
        let other = isUp ? place - 1 : place + 1
        guard plans.indices.contains(other) else { return [] }
        if Set(plans.map(\.sortOrder)).count == plans.count {
            return [
                (plans[place].id, plans[other].sortOrder), (plans[other].id, plans[place].sortOrder),
            ]
        }
        var wanted = plans
        wanted.swapAt(place, other)
        return wanted.enumerated().filter { $0.element.sortOrder != $0.offset }
            .map { ($0.element.id, $0.offset) }
    }
}

/// DU FORMULAIRE À L'ÉCRITURE — port de `savePlanAction`, dans le même ordre de refus. La
/// base refuse les mêmes choses ; ici, elles se disent avant d'écrire.
public enum PlanForm {
    public static let code = "code"
    public static let amount = "amount"
    public static let currency = "currency"
    public static let interval = "interval"
    public static let trialDays = "trial_days"
    public static let lookupKey = "stripe_lookup_key"
    public static let isActive = "is_active"
    static let maxTrial = 90

    public static func name(_ language: EditLanguage) -> String { "name_\(language.rawValue)" }
    public static func features(_ language: EditLanguage) -> String {
        "features_\(language.rawValue)"
    }

    /// `plan` à `nil` : une création.
    static func edit(_ plan: SubscriptionPlan?, _ locale: OverlearnLocale) -> [String: String] {
        var values = [
            code: plan?.code ?? "",
            amount: plan?.amountCents.map { TypedAmount.typed($0, locale) } ?? "",
            currency: plan?.currency ?? SubscriptionPlan.currency,
            interval: (plan?.interval ?? .month).rawValue,
            trialDays: String(plan?.trialDays ?? 0),
            lookupKey: plan?.stripeLookupKey ?? "",
            isActive: ReferenceField.checked(plan?.isActive == true),
        ]
        for language in EditLanguage.allCases {
            values[name(language)] = LocalisedEdit.read(plan?.name, language)
            values[features(language)] =
                (plan?.features?[language.rawValue] ?? []).joined(separator: "\n")
        }
        return values
    }

    /// `current` est la ligne RELUE juste avant, `nil` à la création : ses langues que
    /// l'écran ne montre pas restent.
    static func patch(
        _ form: StaffForm, current: SubscriptionPlan?
    ) throws -> [String: StaffJSON] {
        func refusal(_ key: String, _ field: String) -> ContentRefusal {
            ContentRefusal(key, [field: key])
        }
        let slug = try ContentSlug.read(form, field: code)
        guard !form.trimmed(name(.fr)).isEmpty else {
            throw refusal("admin.error.frRequired", name(.fr))
        }
        let typed = TypedAmount(form[amount])
        guard typed != .unreadable else { throw refusal("admin.plans.error.amount", amount) }
        guard let trial = trial(form.trimmed(trialDays)) else {
            throw refusal("admin.plans.error.trial", trialDays)
        }
        let lookup = form.trimmed(lookupKey)
        guard lookup.isEmpty || lookup.matches("[a-z0-9_]{3,64}") else {
            throw refusal("admin.plans.error.lookup", lookupKey)
        }
        if form.isChecked(isActive), typed == .undecided {
            throw refusal("admin.plans.error.activeNeedsAmount", amount)
        }

        var names = current?.name ?? [:]
        var features = current?.features ?? [:]
        for language in EditLanguage.allCases {
            names = LocalisedEdit.write(names, language, form[name(language)])
            let points = form[Self.features(language)].components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            features[language.rawValue] = points.isEmpty && !language.isRequired ? nil : points
        }
        var cents = StaffJSON.null
        if case .cents(let value) = typed { cents = .integer(value) }
        return [
            "code": .text(slug), "name": localisedJSON(names),
            "features": .object(features.mapValues { .list($0.map(StaffJSON.text)) }),
            "amount_cents": cents, "currency": .text(form[currency]),
            "billing_interval": .text(form[interval]), "trial_days": .integer(trial),
            "stripe_lookup_key": lookup.isEmpty ? .null : .text(lookup),
            "is_active": .bool(form.isChecked(isActive)),
        ]
    }

    /// De zéro à quatre-vingt-dix ; vide vaut zéro, comme sur le site.
    private static func trial(_ typed: String) -> Int? {
        if typed.isEmpty { return 0 }
        guard typed.matches("[0-9]{1,4}"), let days = Int(typed), days <= maxTrial else {
            return nil
        }
        return days
    }
}
