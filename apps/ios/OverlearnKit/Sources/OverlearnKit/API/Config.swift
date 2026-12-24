import Foundation

/**
 L'ENVIRONNEMENT : adresse du projet Supabase et clé publiable.

 Les deux valeurs sont PUBLIQUES par construction — la clé publiable est déjà
 dans le navigateur de chaque visiteur, et ce n'est pas elle qui protège les
 données, c'est la RLS. Elles vivent donc dans un `xcconfig` du dépôt, lu par
 l'`Info.plist`, et jamais dans du code Swift : changer de projet (recette,
 production) ne doit pas demander de recompiler autre chose qu'un réglage.

 Ce qui n'y est JAMAIS : la clé secrète (`service_role`). Elle contourne la
 RLS, elle ne quitte pas le serveur, et l'application n'en a aucun usage, pas
 même « pour déboguer ».
 */
public struct OverlearnConfig: Sendable, Equatable {
    public let supabaseURL: URL
    public let publishableKey: String

    /// L'adresse du site, que visent les liens des courriels. Facultative : son
    /// absence n'empêche pas l'application de fonctionner.
    public let siteURL: URL?

    public init(supabaseURL: URL, publishableKey: String, siteURL: URL? = nil) {
        self.supabaseURL = supabaseURL
        self.publishableKey = publishableKey
        self.siteURL = siteURL
    }

    public enum Problem: Error, Equatable, CustomStringConvertible {
        case missing(key: String)
        case malformedURL(String)

        public var description: String {
            switch self {
            case .missing(let key):
                return
                    "\(key) absent de l'Info.plist : compléter apps/ios/Config/Overlearn.xcconfig."
            case .malformedURL(let value):
                return "Adresse Supabase illisible : « \(value) »."
            }
        }
    }

    /// Les clés de l'`Info.plist`, alimentées par l'`xcconfig`.
    public static let urlKey = "OLSupabaseURL"
    public static let publishableKeyKey = "OLSupabasePublishableKey"
    public static let siteURLKey = "OLSiteURL"

    /**
     Le remplacement d'environnement est-il écouté dans cette compilation ?

     `true` en DEBUG, `false` en Release. Exposé plutôt que caché parce qu'une
     garantie de sécurité qu'on ne peut pas interroger n'est pas vérifiable :
     `ConfigTests` lit cette valeur, et la suite échoue si un jour un Release
     redevient pointable.
     */
    public static var honoursEnvironmentOverrides: Bool {
        #if DEBUG
            return true
        #else
            return false
        #endif
    }

    /**
     Lit la configuration : en DEBUG un éventuel REMPLACEMENT, puis l'`Info.plist`.

     Le remplacement passe par `UserDefaults`, donc par les arguments de
     lancement (`-OLSupabaseURL https://…`). Il sert à deux choses, et à rien
     d'autre : la suite XCUITest, qui doit pouvoir lancer l'application sans
     dépendre d'un projet Supabase joignable, et un essai contre une autre base
     sans modifier l'`xcconfig`.

     IL N'EXISTE QU'EN DEBUG. Les deux valeurs sont bien publiques, mais ce
     n'est pas la question : un argument de lancement, ou une clé écrite dans
     les réglages de l'application, suffirait à faire parler une application
     INSTALLÉE à une autre base que la nôtre. Un parent y entrerait son adresse
     électronique et son mot de passe, et nous aurions construit nous-mêmes
     l'hameçonnage. En Release, la valeur ne peut venir que de l'`Info.plist`,
     donc de l'`xcconfig` compilé dans le paquet signé.

     Échoue FORT et tôt si une valeur manque : une application qui démarre sans
     adresse de base afficherait un écran de connexion qui ne peut pas
     fonctionner, et le parent ne saurait pas pourquoi.
     */
    public static func fromBundle(
        _ bundle: Bundle = .main,
        overrides: UserDefaults? = .standard,
        honouringOverrides: Bool = OverlearnConfig.honoursEnvironmentOverrides
    ) throws -> OverlearnConfig {
        // LA PORTE SE FERME ICI, EN UNE LIGNE. En Release, la source de
        // remplacement est écartée avant d'être lue une seule fois.
        //
        // `honouringOverrides` a pour valeur par défaut le drapeau de
        // compilation : un appel ordinaire, dans l'application, ne peut donc
        // pas rouvrir la porte en Release. Le paramètre existe pour que la
        // suite puisse jouer EN DEBUG le comportement d'un Release — sans lui,
        // la garantie ne serait vérifiée que par une exécution en
        // configuration Release, et elle ne le serait donc jamais.
        let source = honouringOverrides ? overrides : nil

        func value(_ key: String) -> String? {
            let overridden = source?.string(forKey: key)
            if let overridden, !overridden.isEmpty { return overridden }
            let fromBundle = bundle.object(forInfoDictionaryKey: key) as? String
            return (fromBundle?.isEmpty == false) ? fromBundle : nil
        }

        guard let rawURL = value(urlKey) else { throw Problem.missing(key: urlKey) }
        guard let key = value(publishableKeyKey) else {
            throw Problem.missing(key: publishableKeyKey)
        }

        guard let url = URL(string: rawURL), url.scheme != nil, url.host() != nil else {
            throw Problem.malformedURL(rawURL)
        }

        return OverlearnConfig(
            supabaseURL: url, publishableKey: key,
            siteURL: value(siteURLKey).flatMap { URL(string: $0) })
    }
}
