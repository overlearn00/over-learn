import XCTest

/**
 LES PARCOURS (XCUITest, ADR 0053).

 Ce que cette suite vérifie en I1, et seulement cela : que l'application se
 lance, que l'écran de connexion est là avec ses deux champs et son bouton, que
 les textes du repli embarqué s'affichent (donc que la chaîne i18n fonctionne
 sans réseau), et que les trois thèmes se choisissent.

 POURQUOI LES SÉLECTEURS PASSENT PAR `descendants(matching: .any)` : un
 identifiant d'accessibilité posé par SwiftUI n'atterrit pas toujours sur le
 TYPE d'élément qu'on croit. `ecran-connexion` est posé sur un `ScrollView`,
 que XCUITest ne range pas dans `otherElements` ; la première version de cette
 suite le cherchait là et ne le trouvait jamais. Chercher par identifiant, sans
 présumer du type, est à la fois plus court et plus vrai.

 Ce qu'elle NE vérifie pas : une connexion réelle. Un parcours qui dépend d'un
 projet Supabase joignable échouerait pour une raison qui n'est pas un défaut de
 l'application, et un test qui échoue pour rien apprend à ignorer les échecs.
 La connexion réelle se vérifie à la main, et elle est notée comme telle dans la
 pull request.

 Aucun test de comparaison d'images : les captures servent à la revue humaine,
 ce qui n'est pas la même chose qu'un test (ADR 0053).
 */
final class SignInUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        // Une configuration de test : l'application doit se lancer et rester
        // lisible SANS projet Supabase joignable. Les appels réseau échouent,
        // le repli embarqué prend la main — et c'est précisément ce qu'on
        // vérifie. Les deux valeurs sont publiques par nature.
        app.launchArguments += [
            "-OLSupabaseURL", "https://exemple.test",
            "-OLSupabasePublishableKey", "sb_publishable_test",
        ]
        app.launch()
        return app
    }

    /// Un élément par son identifiant, quel que soit son type.
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Le premier affichage attend le réseau : la session du Trousseau et les
    /// textes partent ensemble et échouent au bout de dix secondes contre
    /// l'adresse de test (OverlearnHTTP). Trente secondes laissent la marge.
    private func waitForSignIn(_ app: XCUIApplication) -> XCUIElement {
        let submit = element(app, "bouton-connexion")
        XCTAssertTrue(
            submit.waitForExistence(timeout: 30), "L'écran de connexion n'apparaît pas.")
        return submit
    }

    func testEcranDeConnexionAffichéAvecSesChamps() {
        let app = launch()
        _ = waitForSignIn(app)
        XCTAssertTrue(app.textFields["Adresse électronique"].exists)
        XCTAssertTrue(app.secureTextFields["Mot de passe"].exists)
        XCTAssertTrue(element(app, "champ-adresse").exists)
        XCTAssertTrue(element(app, "champ-mot-de-passe").exists)
    }

    func testLesTextesViennentDuRepliEmbarqué() {
        let app = launch()
        _ = waitForSignIn(app)
        // Pas de réseau nécessaire : ces phrases sont dans fallback.fr.json,
        // généré depuis la base. Si elles manquent, le traducteur rend une
        // chaîne vide — jamais la clé brute — et ce test le voit.
        XCTAssertTrue(app.staticTexts["Se connecter"].exists)
        XCTAssertTrue(app.staticTexts["Thème"].exists)
        XCTAssertTrue(app.staticTexts["Automatique"].exists)
        XCTAssertTrue(app.staticTexts["Clair"].exists)
        XCTAssertTrue(app.staticTexts["Sombre"].exists)
    }

    func testLesTroisThèmesSeChoisissent() {
        let app = launch()
        _ = waitForSignIn(app)

        for identifier in ["theme-dark", "theme-light", "theme-automatic"] {
            let button = element(app, identifier)
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(identifier) absent")
            button.tap()
            XCTAssertTrue(button.isSelected, "\(identifier) n'est pas marqué comme choisi")
        }
    }

    func testLaCibleTactileDesBoutonsAtteint44Points() {
        // Règle dys de la charte, tenue par un token. Un bouton plus petit est
        // un bouton qu'un enfant rate.
        let app = launch()
        let submit = waitForSignIn(app)
        XCTAssertGreaterThanOrEqual(submit.frame.height, 44)
        for identifier in ["theme-automatic", "theme-light", "theme-dark"] {
            XCTAssertGreaterThanOrEqual(element(app, identifier).frame.height, 44)
        }
    }
}
