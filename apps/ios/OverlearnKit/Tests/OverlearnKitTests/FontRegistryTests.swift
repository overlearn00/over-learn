import CoreText
import Foundation
import Testing

@testable import OverlearnKit

/**
 LES POLICES EMBARQUÉES (ADR 0052).

 Ce que ces tests attrapent, et qui ne se voit pas autrement : une police qui
 ne charge pas. SwiftUI retombe alors SILENCIEUSEMENT sur la police système —
 l'écran s'affiche, il est simplement faux, et il faut avoir la maquette sous
 les yeux pour s'en apercevoir.

 Ils vérifient aussi que CoreText accepte bien nos `.woff2` : c'est la preuve
 qui autorise l'écart à l'ADR 0052 (fichiers du web plutôt que `.ttf` amont),
 et non une supposition.
 */
@Suite("Polices embarquées")
struct FontRegistryTests {
    @Test("les dix fichiers de police sont dans le bundle du paquet")
    func filesPresent() {
        let urls = OverlearnFonts.fontURLs()
        #expect(urls.count == 10)
        for url in urls {
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    @Test("CoreText lit chaque fichier et y trouve le nom PostScript attendu")
    func coreTextReadsWoff2() throws {
        for (family, names) in OverlearnFonts.files {
            for name in names {
                let url = try #require(
                    Bundle.module.url(forResource: "Fonts/\(name)", withExtension: "woff2"),
                    "fichier absent : \(name).woff2")
                let descriptors =
                    (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)
                        as? [CTFontDescriptor]) ?? []
                #expect(!descriptors.isEmpty, "CoreText refuse \(name).woff2")

                let postScriptNames = descriptors.compactMap {
                    CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String
                }
                // Le nom que le code demandera doit exister DANS le fichier :
                // un nom de famille au lieu d'un nom PostScript est l'erreur
                // classique, et elle ne se voit qu'à l'écran.
                let expected = OverlearnFonts.postScriptName(family, weight: 400)
                if let expected, name.contains("400") || !name.contains("700") {
                    #expect(
                        postScriptNames.contains(expected),
                        "\(name).woff2 ne contient pas \(expected) : \(postScriptNames)")
                }
            }
        }
    }

    @Test("les noms PostScript suivent la graisse, et le mono n'est pas embarqué")
    func postScriptNames() {
        #expect(OverlearnFonts.postScriptName(.lexend, weight: 400) == "Lexend-Regular")
        #expect(OverlearnFonts.postScriptName(.lexend, weight: 600) == "Lexend-SemiBold")
        #expect(OverlearnFonts.postScriptName(.lexend, weight: 700) == "Lexend-Bold")
        #expect(OverlearnFonts.postScriptName(.atkinson, weight: 700) == "AtkinsonHyperlegible-Bold")
        #expect(OverlearnFonts.postScriptName(.opendyslexic, weight: 700) == "OpenDyslexic-Bold")
        // La pile système : rien à embarquer, donc aucun nom à donner.
        #expect(OverlearnFonts.postScriptName(.systemMonospaced) == nil)
    }

    @Test("les cinq textes de licence sont embarqués")
    func licencesPresent() throws {
        // L'OFL l'exige : « each copy contains the above copyright notice and
        // this license ». Une application livrée sans ses licences serait en
        // infraction, et personne ne le verrait.
        let urls = OverlearnFonts.licenceURLs()
        #expect(urls.count == 5)
        for url in urls {
            let text = try String(contentsOf: url, encoding: .utf8)
            // L'ISC de lucide dit la même chose en dix lignes : « reproduire
            // l'avis de droit d'auteur ». C'est le seul point commun à
            // vérifier pour les cinq.
            #expect(text.contains("Copyright"))
            if !url.lastPathComponent.contains("ISC") {
                #expect(text.contains("SIL OPEN FONT LICENSE"))
            }
        }
    }

    @Test("l'enregistrement auprès du système réussit, et deux fois ne casse rien")
    func registration() {
        #expect(OverlearnFonts.register())
        #expect(OverlearnFonts.register())
    }
}
