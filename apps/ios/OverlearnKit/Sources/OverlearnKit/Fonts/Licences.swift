import Foundation

/**
 LES TEXTES DE LICENCE DES POLICES, LUS DEPUIS LE BUNDLE.

 Pourquoi un écran, et non un lien vers un site : l'OFL l'exige — « each copy
 contains the above copyright notice and this license ». Une copie, c'est le
 paquet `.ipa` installé chez une famille ; un lien ne voyage pas avec lui, et
 une page qui disparaît emporterait la licence. Les quatre fichiers sont donc
 embarqués depuis I1 (`FontRegistry`), et cet écran les rend LISIBLES — ce qui
 est l'autre moitié de la condition. L'ISC de lucide a rejoint la liste quand
 les icônes ont été embarquées : même obligation, même écran.

 LE TEXTE N'EST PAS TRADUIT, et ce n'est pas un oubli de la règle n° 1 de
 `CLAUDE.md` : une licence est un document juridique, et sa version opposable
 est celle que l'auteur a écrite. Le traduire serait en produire une autre.
 Tout ce qui ENTOURE le texte — titre, intro, nom de la police — vient de
 `ui_strings`.
 */
public struct FontLicence: Sendable, Equatable, Identifiable {
    /// Le nom du fichier, qui est aussi le nom de la police : « Lexend-OFL ».
    public let id: String
    /// Le nom affichable de la police, tiré du nom de fichier.
    public let family: String
    public let text: String

    public init(id: String, family: String, text: String) {
        self.id = id
        self.family = family
        self.text = text
    }
}

extension OverlearnFonts {
    /**
     Les licences, dans l'ordre de `licenceFiles` : les quatre polices, et le
     jeu d'icônes.

     Un fichier illisible est écarté SILENCIEUSEMENT à l'écran mais bruyamment
     en débogage : un écran de licences vide est une faute de construction, pas
     un cas à tolérer, et elle doit se voir sur le poste du développeur plutôt
     que chez une famille. `FontLicencesTests` échoue si l'une d'elles
     manque, ce qui est la vraie barrière.
     */
    public static func licences() -> [FontLicence] {
        licenceFiles.compactMap { name in
            guard let url = Bundle.module.url(forResource: "Licences/\(name)", withExtension: "txt"),
                let text = try? String(contentsOf: url, encoding: .utf8)
            else {
                assertionFailure("Licence absente du bundle : \(name).txt")
                return nil
            }
            // « Lexend-OFL » -> « Lexend », « Lucide-ISC » -> « Lucide ». Le
            // suffixe nomme la licence ; le répéter à chaque ligne de l'écran
            // n'apprendrait rien, et il n'y en a que deux sortes.
            let family = name.split(separator: "-").dropLast().joined(separator: "-")
            return FontLicence(id: name, family: family, text: text)
        }
    }
}
