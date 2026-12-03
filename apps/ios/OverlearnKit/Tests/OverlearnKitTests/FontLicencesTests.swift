import Foundation
import Testing

@testable import OverlearnKit

/**
 LES LICENCES SONT-ELLES VRAIMENT DANS LE PAQUET, ET LISIBLES ?

 Ce n'est pas un test de confort. L'OFL pose une condition à la
 redistribution : « each copy contains the above copyright notice and this
 license ». Une copie, c'est l'application installée chez une famille. Si l'un
 des quatre fichiers sortait du bundle — un `Package.swift` modifié, un lien
 symbolique cassé —, nous redistribuerions quatre polices sans leur licence, et
 personne ne le verrait : l'écran afficherait trois cartes au lieu de quatre.

 C'est donc la suite qui le voit, et elle échoue.
 */
@Suite("Licences des polices")
struct FontLicencesTests {
    @Test("les quatre licences sont dans le paquet")
    func allFourArePresent() {
        let licences = OverlearnFonts.licences()
        #expect(licences.count == OverlearnFonts.licenceFiles.count)
        #expect(licences.count == 4)
    }

    @Test("chacune porte un texte, et c'est bien une OFL")
    func eachOneHasItsText() throws {
        for licence in OverlearnFonts.licences() {
            #expect(!licence.text.isEmpty, "\(licence.id) : texte vide")
            // Le marqueur de la licence elle-même. Un fichier tronqué ou
            // remplacé par un en-tête ne passerait pas.
            #expect(
                licence.text.contains("SIL OPEN FONT LICENSE")
                    || licence.text.contains("SIL Open Font License"),
                "\(licence.id) : ce n'est pas le texte d'une OFL")
            #expect(licence.text.count > 1000, "\(licence.id) : texte trop court pour une OFL")
        }
    }

    @Test("le nom affiché est celui de la police, pas celui du fichier")
    func familyNameIsReadable() {
        let families = Set(OverlearnFonts.licences().map(\.family))
        #expect(families == ["Fraunces", "Lexend", "AtkinsonHyperlegible", "OpenDyslexic"])
        // Le suffixe « -OFL » nomme la licence, qui est la même pour les
        // quatre : le répéter quatre fois à l'écran n'apprendrait rien.
    }

    @Test("chaque police embarquée a sa licence")
    func everyEmbeddedFamilyIsCovered() {
        // La vraie garantie : autant de licences que de familles embarquées.
        // Ajouter une cinquième police sans sa licence casse ce test.
        #expect(OverlearnFonts.files.count == OverlearnFonts.licences().count)
    }
}
