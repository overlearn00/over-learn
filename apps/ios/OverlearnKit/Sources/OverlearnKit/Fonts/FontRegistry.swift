import CoreText
import Foundation
import SwiftUI

/**
 LES QUATRE POLICES DE LA CHARTE, EMBARQUÉES (ADR 0052).

 Auto-hébergées, jamais un CDN : aucune adresse IP d'enfant ne part chez
 personne. Sur iOS, « auto-hébergé » veut dire « dans le binaire ».

 LES FICHIERS SONT CEUX DU WEB, à l'octet près : les ressources du paquet sont
 des liens symboliques vers `apps/web/app/fonts/`. Un second jeu de fichiers
 voudrait dire un jour deux versions de Lexend, et personne ne verrait laquelle
 est servie où.

 CE SONT DES `.woff2`, ET C'EST UN ÉCART ASSUMÉ À L'ADR 0052, qui prévoyait les
 `.ttf` amont. Trois raisons, dans cet ordre : les `.ttf` ne sont pas dans le
 dépôt et les télécharger n'est pas une décision de Claude ; CoreText lit le
 WOFF2 (vérifié sur ce poste, et c'est ce que prouve `FontRegistryTests`) ;
 et redistribuer le fichier tel qu'il nous a été donné laisse la question du
 nom réservé à l'amont, exactement comme sur le web. À rouvrir avec Ibrahima :
 voir l'ADR 0060.

 ENREGISTREMENT PROGRAMMATIQUE, et non `UIAppFonts` dans l'`Info.plist` :
 `UIAppFonts` attend des `.ttf` / `.otf` posés à la racine du bundle de
 l'application, et nos fichiers sont des `.woff2` dans le bundle du PAQUET.
 `CTFontManagerRegisterFontsForURLs` les prend, et l'enregistrement est vérifié
 par un test plutôt que supposé.
 */
public enum OverlearnFonts {
    /// Les fichiers embarqués, par famille. L'ordre compte pour la lecture :
    /// `latin` puis `latin-ext`, comme sur le web (le français a besoin des
    /// deux — œ, ÿ et les capitales accentuées vivent dans `latin-ext`).
    public static let files: [OverLearnFontFamily: [String]] = [
        .lexend: ["lexend-400-700-latin", "lexend-400-700-latin-ext"],
        .fraunces: ["fraunces-400-700-latin", "fraunces-400-700-latin-ext"],
        .atkinson: [
            "atkinson-hyperlegible-400-latin", "atkinson-hyperlegible-400-latin-ext",
            "atkinson-hyperlegible-700-latin", "atkinson-hyperlegible-700-latin-ext",
        ],
        // OpenDyslexic n'est distribué qu'en `latin` par Fontsource : accepté,
        // c'est une police de confort de lecture, pas la police d'interface.
        .opendyslexic: ["opendyslexic-400-latin", "opendyslexic-700-latin"],
    ]

    /// Les textes de licence embarqués. L'OFL l'exige : « each copy contains the
    /// above copyright notice and this license ». Un écran les rend lisibles
    /// (phase I2, écran des mentions) ; ils sont dans le bundle dès maintenant
    /// pour qu'aucune version livrée n'en soit dépourvue.
    /// Les textes de licence embarqués. Les quatre polices sous OFL, et le jeu
    /// d'icônes lucide sous ISC depuis que ses pictogrammes voyagent dans
    /// l'application (ADR 0051) : l'ISC demande la reproduction de son avis de
    /// droit d'auteur, exactement comme l'OFL demande la sienne.
    public static let licenceFiles = [
        "Fraunces-OFL", "Lexend-OFL", "AtkinsonHyperlegible-OFL", "OpenDyslexic-OFL",
        "Lucide-ISC",
    ]

    /// Les adresses des fichiers de police dans le bundle du paquet.
    public static func fontURLs() -> [URL] {
        files.values.flatMap { $0 }.sorted().compactMap { name in
            Bundle.module.url(forResource: "Fonts/\(name)", withExtension: "woff2")
        }
    }

    public static func licenceURLs() -> [URL] {
        licenceFiles.compactMap { name in
            Bundle.module.url(forResource: "Licences/\(name)", withExtension: "txt")
        }
    }

    /// Enregistre les polices auprès du système. Idempotent : un second appel
    /// ne double rien (CoreText refuse un enregistrement déjà fait, ce qui
    /// n'est pas une erreur ici).
    @discardableResult
    public static func register() -> Bool {
        let urls = fontURLs()
        guard !urls.isEmpty else {
            assertionFailure("Aucune police dans le bundle du paquet.")
            return false
        }
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true) { _, _ in true }
        return true
    }

    /**
     Le nom POSTSCRIPT de la police, pour une famille et une graisse.

     C'est l'erreur classique de l'embarquement : donner un nom de FAMILLE
     (« Lexend ») au lieu du nom PostScript (« Lexend-Regular »). La police ne
     charge pas, et SwiftUI retombe silencieusement sur la police système — on
     ne voit rien, sinon que « ça ne ressemble pas à la maquette ».

     Ces noms décrivent les FICHIERS, pas les tokens : ils vivent donc ici et
     non dans `tokens.json`.
     */
    public static func postScriptName(
        _ family: OverLearnFontFamily, weight: Int = 400
    ) -> String? {
        switch family {
        case .lexend:
            // Fichier variable, mais CoreText en expose les instances nommées.
            switch weight {
            case ..<500: return "Lexend-Regular"
            case ..<600: return "Lexend-Medium"
            case ..<700: return "Lexend-SemiBold"
            default: return "Lexend-Bold"
            }
        case .fraunces:
            // Une seule instance nommée (l'axe de poids est variable) : c'est
            // SwiftUI qui demande la graisse au fichier.
            return "Fraunces-Regular"
        case .atkinson:
            return weight >= 700 ? "AtkinsonHyperlegible-Bold" : "AtkinsonHyperlegible-Regular"
        case .opendyslexic:
            return weight >= 700 ? "OpenDyslexic-Bold" : "OpenDyslexic-Regular"
        case .systemMonospaced:
            // Pas une police embarquée : la pile système.
            return nil
        }
    }
}
