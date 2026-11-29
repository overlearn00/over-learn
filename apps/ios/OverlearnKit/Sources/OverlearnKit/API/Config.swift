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

    public init(supabaseURL: URL, publishableKey: String) {
        self.supabaseURL = supabaseURL
        self.publishableKey = publishableKey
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

    /**
     Lit la configuration : d'abord un éventuel REMPLACEMENT, puis l'`Info.plist`.

     Le remplacement passe par `UserDefaults`, donc par les arguments de
     lancement (`-OLSupabaseURL https://…`). Il sert à deux choses, et à rien
     d'autre : la suite XCUITest, qui doit pouvoir lancer l'application sans
     dépendre d'un projet Supabase joignable, et un essai contre une autre base
     sans modifier l'`xcconfig`. Les deux valeurs sont publiques ; il n'y a donc
     rien à protéger ici — et rien de secret ne passera jamais par ce chemin.

     Échoue FORT et tôt si une valeur manque : une application qui démarre sans
     adresse de base afficherait un écran de connexion qui ne peut pas
     fonctionner, et le parent ne saurait pas pourquoi.
     */
    public static func fromBundle(
        _ bundle: Bundle = .main, overrides: UserDefaults? = .standard
    ) throws -> OverlearnConfig {
        func value(_ key: String) -> String? {
            let overridden = overrides?.string(forKey: key)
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

        return OverlearnConfig(supabaseURL: url, publishableKey: key)
    }
}
