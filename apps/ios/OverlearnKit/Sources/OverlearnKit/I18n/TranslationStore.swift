import Foundation
import Observation
import PostgREST

/**
 LES TEXTES D'INTERFACE : REPLI, CACHE, PUIS BASE — le deuxième des trois
 objets observables de longue vie (ADR 0049).

 Pourquoi les textes ne sont pas dans le binaire : Aïda corrige une phrase
 depuis l'administration, sans déploiement. Une application ne se redéploie pas,
 elle se re-soumet — si les textes vivaient dans le code, chaque virgule
 demanderait une revue d'Apple.

 Pourquoi un repli embarqué existe quand même : au PREMIER LANCEMENT et
 HORS-LIGNE, il n'y a pas de réponse réseau. Sans repli, l'application
 s'ouvrirait muette.

 L'ordre est donc, et dans ce sens :
   1. le repli embarqué (`fallback.fr.json`, généré depuis la base) ;
   2. le cache du dernier chargement réussi, s'il existe ;
   3. la base, à chaque ouverture.

 Et c'est l'UNE DES DEUX SEULES choses mises en cache dans cette application,
 avec les tokens (compilés dans le binaire). Aucune donnée métier n'est gardée :
 pas de liste de badges, pas d'état de série (ADR 0049).
 */
public protocol UIStringsGateway: Sendable {
    func fetch(locale: OverlearnLocale) async throws -> UIStrings
}

/// Le chargement depuis `ui_strings`, par PostgREST.
public final class SupabaseUIStringsGateway: UIStringsGateway {
    /// Sous la borne de PostgREST (`db-max-rows`, mille lignes), pour que
    /// chaque tranche soit rendue entière.
    private static let page = 500

    private let client: PostgrestClient

    public init(config: OverlearnConfig) {
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: [
                "apikey": config.publishableKey,
                "Authorization": "Bearer \(config.publishableKey)",
            ],
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            // Voir ChildGateway : la bibliothèque refait seule les lectures GET
            // trois fois, ce qui portait une panne de réseau à ~47 secondes de
            // silence. La panne est dite tout de suite ; refaire est un geste.
            retryEnabled: false
        )
    }

    private struct Row: Decodable {
        let key: String
        let value: String
    }

    public enum Problem: Error, Equatable {
        /// La base annonce plus de lignes qu'elle n'en a rendu. Correction de la
        /// phase F, côté web : PostgREST borne toute réponse à mille lignes SANS
        /// erreur, et un export tronqué avait perdu soixante-quatorze clés. Un
        /// corpus incomplet ne se voit pas en développement — il se voit chez un
        /// parent, sur un écran à moitié vide.
        case truncated(read: Int, announced: Int)
    }

    public func fetch(locale: OverlearnLocale) async throws -> UIStrings {
        var rows: [Row] = []
        var announced: Int?
        var offset = 0

        while true {
            let response: PostgrestResponse<[Row]> =
                try await client
                .from("ui_strings")
                .select("key,value", count: .exact)
                .eq("lang", value: locale.rawValue)
                .order("key")
                .range(from: offset, to: offset + Self.page - 1)
                .execute()

            let page = response.value
            if let count = response.count { announced = count }
            rows.append(contentsOf: page)
            offset += page.count

            if page.isEmpty { break }
            if let announced, rows.count >= announced { break }
        }

        if let announced, rows.count != announced {
            throw Problem.truncated(read: rows.count, announced: announced)
        }

        return Dictionary(rows.map { ($0.key, $0.value) }, uniquingKeysWith: { _, last in last })
    }
}

/**
 Le cache du dernier chargement réussi.

 Dans `Caches` et non dans `Documents` : le système peut le supprimer quand il
 manque de place, et c'est très bien — le repli embarqué reprend alors la main.
 Un cache qu'on sauvegarderait dans iCloud serait un corpus de textes de plus à
 garder à jour.
 */
public struct UIStringsCache: Sendable {
    private let directory: URL?

    public init(directory: URL? = nil) {
        self.directory =
            directory
            ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
    }

    private func file(_ locale: OverlearnLocale) -> URL? {
        directory?.appendingPathComponent("ui_strings.\(locale.rawValue).json")
    }

    public func read(_ locale: OverlearnLocale) -> UIStrings? {
        guard let file = file(locale), let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(UIStrings.self, from: data)
    }

    public func write(_ strings: UIStrings, _ locale: OverlearnLocale) {
        guard let file = file(locale), let data = try? JSONEncoder().encode(strings) else {
            return
        }
        try? data.write(to: file, options: .atomic)
    }
}

@Observable
@MainActor
public final class TranslationStore {
    public private(set) var translator: Translator
    /// La clé `ui_strings` du dernier refus de chargement, jamais son message.
    /// Un écran peut l'afficher ; aucun ne doit afficher l'erreur brute.
    public private(set) var errorKey: String?

    /**
     LA LANGUE D'AFFICHAGE, QUI SUIT CELLE DU COMPTE (ajout de I2).

     Elle était `let` en I1, parce qu'aucun écran ne la changeait. L'espace
     parent en a deux besoins, et le second n'est pas du confort :

       1. les réglages offrent un choix de langue, qui écrit `parents.locale` —
          un choix qui ne changerait pas l'écran ne serait pas un choix ;
       2. le MOT À RECOPIER de la suppression de compte est lu par la base dans
          `parents.locale` (OL068). Le web porte deux langues à la fois — un
          cookie d'affichage qui passe devant la langue du compte — et a dû
          construire un second traducteur pour ne pas demander « SUPPRIMER »
          quand la base attend « DELETE » (ADR 0055). L'application n'a pas de
          cookie : en faisant suivre l'affichage au compte, les deux langues
          sont la même.

     ENCORE FALLAIT-IL L'APPELER. En I2, `use(_:)` n'était appelée que par le
     sélecteur des réglages, jamais avec `account_state().accountLocale` : un
     parent dont le compte était en anglais lisait « saisissez SUPPRIMER »
     pendant que la base attendait « DELETE », recevait OL068 à chaque essai, et
     ne pouvait PLUS JAMAIS supprimer son compte — l'obligation 5.1.1(v) de
     l'App Store tombait avec (audit du 2026-12-07). `ParentFlowView` applique
     maintenant la langue du compte dès que l'état répond.

     Ce n'est pas un cache de donnée métier (ADR 0049) : c'est une préférence
     d'affichage, et sa source de vérité reste `parents.locale` en base. On la
     retient quand même localement, pour que le premier écran après un
     relancement soit déjà dans la bonne langue — sans quoi l'application
     s'ouvre en français puis bascule, ce qui est laid et, le temps d'un
     aller-retour réseau, affiche le mauvais mot de confirmation.
     */
    public private(set) var locale: OverlearnLocale
    private let gateway: any UIStringsGateway
    private let cache: UIStringsCache
    private let preference: LocalePreference
    private let missing = MissingKeyLog()

    public init(
        locale: OverlearnLocale? = nil,
        gateway: any UIStringsGateway,
        cache: UIStringsCache = UIStringsCache(),
        preference: LocalePreference = LocalePreference()
    ) {
        // La langue retenue au dernier lancement, à défaut le français.
        let locale = locale ?? preference.read() ?? .default
        self.locale = locale
        self.gateway = gateway
        self.cache = cache
        self.preference = preference
        // On démarre avec ce qu'on a DÉJÀ : le cache s'il existe, le repli
        // embarqué sinon. Jamais un écran vide en attendant le réseau.
        self.translator = Translator(
            strings: cache.read(locale) ?? [:],
            locale: locale,
            frenchStrings: locale == .default ? [:] : (cache.read(.default) ?? [:]),
            missing: missing
        )
    }

    /// Relit le corpus depuis la base. Un échec n'efface rien : on garde les
    /// textes qu'on avait, parce qu'un réseau coupé ne doit pas vider l'écran.
    public func refresh() async {
        do {
            let strings = try await gateway.fetch(locale: locale)
            cache.write(strings, locale)

            var french = translator.frenchStrings
            if locale != .default {
                // Le français sert de second niveau : une traduction manquante
                // retombe sur lui, jamais sur la clé brute.
                if let fr = try? await gateway.fetch(locale: .default) {
                    cache.write(fr, .default)
                    french = fr
                }
            }

            translator = Translator(
                strings: strings, locale: locale, frenchStrings: french, missing: missing)
            errorKey = nil
        } catch {
            errorKey = OverlearnErrorKeys.generic
        }
    }

    /**
     Change la langue d'affichage, et relit le corpus.

     Appelée avec `parents.locale` dès qu'`account_state()` répond. Elle ne fait
     RIEN si la langue est déjà la bonne : sans cette garde, chaque lecture de
     l'état du compte relancerait un chargement complet des textes.
     */
    public func use(_ newLocale: OverlearnLocale) async {
        guard newLocale != locale else { return }
        locale = newLocale
        preference.write(newLocale)
        // On repart de ce qu'on a déjà pour cette langue — cache, puis repli
        // embarqué — afin que l'écran ne clignote pas en attendant le réseau.
        translator = Translator(
            strings: cache.read(newLocale) ?? [:],
            locale: newLocale,
            frenchStrings: newLocale == .default ? [:] : (cache.read(.default) ?? [:]),
            missing: missing
        )
        await refresh()
    }

    /// Les clés demandées et introuvables, pour une page de preuve ou un test.
    public var missingKeys: Set<String> { missing.all }
}


/**
 LA LANGUE D'AFFICHAGE RETENUE SUR L'APPAREIL.

 Dans `UserDefaults` et non dans le Trousseau, exprès : elle n'ouvre aucune
 porte et ne garde rien de confidentiel — c'est le même raisonnement que le
 réglage de thème. Mettre dans le Trousseau ce qui n'a pas besoin d'y être
 brouille ce qui s'y trouve vraiment (ADR 0050).

 Ce n'est PAS la source de vérité : `parents.locale`, en base, l'est. Ceci
 évite seulement que le premier écran après un relancement s'affiche dans la
 mauvaise langue le temps d'un aller-retour réseau — ce qui, pour le mot de
 confirmation de la suppression, afficherait le mauvais mot.

 `UserDefaults` est déjà déclaré au manifeste de confidentialité (CA92.1).
 */
public struct LocalePreference: Sendable {
    private let key = "fr.overlearn.locale"
    /// Le domaine à écrire. `nil` = celui de l'application ; la suite lui donne
    /// un domaine jetable, pour ne rien laisser sur le poste.
    private let suiteName: String?

    public init(suiteName: String? = nil) {
        self.suiteName = suiteName
    }

    /// `UserDefaults` n'est pas `Sendable`, donc on le rouvre à chaque accès
    /// plutôt que de le retenir : il est fait pour ça, et c'est deux appels par
    /// lancement.
    private var defaults: UserDefaults {
        guard let suiteName else { return .standard }
        return UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func read() -> OverlearnLocale? {
        guard let raw = defaults.string(forKey: key) else { return nil }
        return OverlearnLocale(rawValue: raw)
    }

    public func write(_ locale: OverlearnLocale) {
        defaults.set(locale.rawValue, forKey: key)
    }
}
