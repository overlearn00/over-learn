import Foundation

/**
 TRADUCTION DE L'INTERFACE — port de `packages/i18n/src/strings.ts`.

 Trois niveaux, dans cet ordre : langue demandée -> français de la base ->
 fichier de repli français embarqué (généré depuis la base par
 `pnpm i18n:pull`). Le dernier existe pour le PREMIER LANCEMENT et le
 HORS-LIGNE : sans lui, une app ouverte avant la réponse du réseau afficherait
 des clés brutes.

 Et jamais la clé brute à l'écran D'UN UTILISATEUR. Une clé introuvable rend une
 chaîne vide en Release — moins pire qu'un « home.cta.start » montré à un élève
 — et le trou se voit dans `missing`, que la page de preuve et les tests lisent.

 EN DEBUG, ELLE REND LA CLÉ. La version « vide partout » a laissé partir trois
 écrans muets en I2 : un bouton réduit à une bande vide que VoiceOver n'annonce
 pas, un écran de licences sans titre ni chapeau — donc une infraction à l'OFL
 invisible —, et un encadré d'abonnement vide. `missing` était bien rempli, mais
 personne ne le lisait en développant : il fallait que ça se VOIE à l'écran, là
 où on travaille. En Release, le vide reste la bonne réponse : un parent n'a
 rien à faire d'un identifiant technique.

 L'ORDRE DE LA FIN N'EST PAS NÉGOCIABLE : interpolation ICU, PUIS typographie.
 La fine insécable doit tomber après qu'un prénom ou un nombre a été inséré.
 */

public typealias UIStrings = [String: String]

/// Les clés demandées et introuvables. Une classe et non un `Set` rendu : un
/// écran garde le traducteur dans son environnement, et le relevé doit survivre
/// à la copie du traducteur.
public final class MissingKeyLog: @unchecked Sendable {
    private let lock = NSLock()
    private var keys: Set<String> = []

    public init() {}

    public func record(_ key: String) {
        lock.lock()
        keys.insert(key)
        lock.unlock()
    }

    public var all: Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return keys
    }
}

public struct Translator: Sendable {
    /// Textes de la langue demandée, tels que lus dans `ui_strings`.
    public let strings: UIStrings
    public let locale: OverlearnLocale
    /// Textes français issus de la base, employés avant le repli embarqué.
    public let frenchStrings: UIStrings
    /// Le repli embarqué dans l'application.
    public let bundled: UIStrings
    public let missing: MissingKeyLog

    public init(
        strings: UIStrings,
        locale: OverlearnLocale,
        frenchStrings: UIStrings = [:],
        bundled: UIStrings = BundledFallback.french,
        missing: MissingKeyLog = MissingKeyLog()
    ) {
        self.strings = strings
        self.locale = locale
        self.frenchStrings = frenchStrings
        self.bundled = bundled
        self.missing = missing
    }

    public func callAsFunction(_ key: String, _ vars: MessageVars? = nil) -> String {
        guard let value = strings[key] ?? frenchStrings[key] ?? bundled[key] else {
            missing.record(key)
            // Visible en développement, muet en production : voir l'en-tête.
            #if DEBUG
                return key
            #else
                return ""
            #endif
        }
        return applyTypography(formatMessage(value, vars, locale), locale)
    }

    /**
     UNE CLÉ ATTENDUE, ET LE TEXTE QUI TIENT SA PLACE EN ATTENDANT.

     Le contenu est écrit par Aïda, depuis l'administration ; aucun agent, aucun
     déploiement n'ajoute une ligne à `ui_strings`. Il arrive donc qu'un écran
     soit prêt à dire quelque chose de plus juste que ce que la base sait encore
     dire — c'est le cas de `error.offline`, qui remplacera « L'opération n'a
     pas abouti » par une phrase qui ne fait pas porter la panne à l'enfant.

     Cette fonction demande `key`, et retombe sur `orElse` tant que la première
     n'existe pas. Le jour où Aïda l'écrit, le texte change **sans
     redéploiement** : c'est exactement la règle du projet, et c'est pour cela
     que la clé attendue n'est pas une constante Swift déguisée.

     LA CLÉ MANQUANTE EST QUAND MÊME RELEVÉE (`missing`) : l'écran de
     développement qui liste les clés absentes est la liste de travail d'Aïda,
     et une clé qu'on remplace en silence n'y figurerait jamais.

     `orElse` doit exister dans le repli embarqué — la barrière
     `check-ios-keys.mjs` le vérifie, entrée par entrée, dans
     `apps/ios/cles-dynamiques.json`. Sans cela, « attendue » deviendrait une
     façon polie de partir muet.
     */
    public func callAsFunction(
        _ key: String, orElse fallbackKey: String, _ vars: MessageVars? = nil
    ) -> String {
        if let value = strings[key] ?? frenchStrings[key] ?? bundled[key] {
            return applyTypography(formatMessage(value, vars, locale), locale)
        }
        missing.record(key)
        return callAsFunction(fallbackKey, vars)
    }

    /// Le texte, ou `nil` s'il n'est pas écrit. Pour une valeur que la base peut inventer
    /// avant sa phrase : une action du journal, un groupe de réglages.
    public func ifWritten(_ key: String) -> String? {
        (strings[key] ?? frenchStrings[key] ?? bundled[key]).map {
            applyTypography(formatMessage($0, nil, locale), locale)
        }
    }
}

/// Fusionne les lignes de `ui_strings` : le français d'abord, la langue
/// demandée par-dessus.
public func mergeStrings(_ french: UIStrings, _ requested: UIStrings) -> UIStrings {
    french.merging(requested) { _, new in new }
}

/// Le repli français embarqué, lu une fois depuis les ressources du paquet.
public enum BundledFallback {
    public static let french: UIStrings = load()

    /// Le fichier manquant est une FAUTE DE CONSTRUCTION, pas un cas à
    /// tolérer : sans lui, l'application n'a aucun texte au premier lancement.
    /// On le dit fort en débogage, et on sert un dictionnaire vide en
    /// production — l'écran serait vide, mais l'application ne s'arrêterait pas
    /// au milieu d'une série.
    private static func load() -> UIStrings {
        guard let url = Bundle.module.url(forResource: "fallback.fr", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let strings = try? JSONDecoder().decode(UIStrings.self, from: data)
        else {
            assertionFailure(
                "fallback.fr.json absent des ressources du paquet : relancer pnpm i18n:pull.")
            return [:]
        }
        return strings
    }
}
