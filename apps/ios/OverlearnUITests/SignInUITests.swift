import XCTest

/**
 LES PARCOURS (XCUITest, ADR 0053).

 Ce que cette suite vérifie en I1, et seulement cela : que l'application se
 lance, que l'écran de connexion est là avec ses deux champs et son bouton, que
 les textes du repli embarqué s'affichent (donc que la chaîne i18n fonctionne
 sans réseau), et que les trois thèmes se choisissent.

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

    func testEcranDeConnexionAffichéAvecSesChamps() {
        let app = launch()
        XCTAssertTrue(
            app.otherElements["ecran-connexion"].waitForExistence(timeout: 20),
            "L'écran de connexion n'apparaît pas.")
        XCTAssertTrue(app.textFields["Adresse électronique"].exists)
        XCTAssertTrue(app.secureTextFields["Mot de passe"].exists)
        XCTAssertTrue(app.buttons["bouton-connexion"].exists)
    }

    func testLesTextesViennentDuRepliEmbarqué() {
        let app = launch()
        _ = app.otherElements["ecran-connexion"].waitForExistence(timeout: 20)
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
        _ = app.otherElements["ecran-connexion"].waitForExistence(timeout: 20)

        for identifier in ["theme-dark", "theme-light", "theme-automatic"] {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(identifier) absent")
            button.tap()
            XCTAssertTrue(button.isSelected, "\(identifier) n'est pas marqué comme choisi")
        }
    }

    func testLaCibleTactileDesBoutonsAtteint44Points() {
        // Règle dys de la charte, tenue par un token. Un bouton plus petit est
        // un bouton qu'un enfant rate.
        let app = launch()
        _ = app.otherElements["ecran-connexion"].waitForExistence(timeout: 20)
        let submit = app.buttons["bouton-connexion"]
        XCTAssertGreaterThanOrEqual(submit.frame.height, 44)
        for identifier in ["theme-automatic", "theme-light", "theme-dark"] {
            XCTAssertGreaterThanOrEqual(app.buttons[identifier].frame.height, 44)
        }
    }
}
