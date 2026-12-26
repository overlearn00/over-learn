import XCTest

/**
 LES PARCOURS DE L'ADMINISTRATION NATIVE (ADR 0092).

 Même montage que `ParentAreaUITests` : une fausse base, qui rejoue les réponses
 sans décider de rien. `-OLFakeStaff` donne un rôle au compte, `-OLFakeStaffKeys`
 le nombre de clés déjà inscrites. Le code accepté est celui du montage
 (`TestBackend.correctSecondFactor`) : aucune vraie clé ne le produit.
 */
final class AdminUITests: XCTestCase {
    private let rightCode = "123456"
    private let wrongCode = "000000"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(role: String?, keys: Int = 0) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        if let role {
            app.launchArguments += ["-OLFakeStaff", role, "-OLFakeStaffKeys", "\(keys)"]
        }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    private func waitFor(
        _ app: XCUIApplication, _ identifier: String, _ seconds: TimeInterval = 20,
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let found = element(app, identifier)
        XCTAssertTrue(
            found.waitForExistence(timeout: seconds), "\(identifier) n'apparaît pas",
            file: file, line: line)
        return found
    }

    private func scrollAndTap(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let target = waitFor(app, identifier, file: file, line: line)
        for _ in 0..<8 where !target.isHittable { app.swipeUp() }
        XCTAssertTrue(target.isHittable, "\(identifier) hors d'atteinte", file: file, line: line)
        target.tap()
    }

    /// La CI publie ces images : c'est ainsi que l'écran se regarde sans appareil.
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func enterCode(_ app: XCUIApplication, _ code: String) {
        scrollAndTap(app, "champ-second-facteur")
        element(app, "champ-second-facteur").typeText(code)
    }

    private func openAdministration(role: String) -> XCUIApplication {
        let app = launch(role: role, keys: 1)
        waitFor(app, "ecran-second-facteur")
        enterCode(app, rightCode)
        scrollAndTap(app, "bouton-verifier-second-facteur")
        return app
    }

    /// Sur iPhone, le menu est derrière l'écran.
    private func openMenu(_ app: XCUIApplication) {
        if !element(app, "menu-administration").exists {
            app.navigationBars.buttons.firstMatch.tap()
        }
        waitFor(app, "menu-administration")
    }

    // ------------------------------------------------------------------- la porte

    func testUnCodeFauxNOuvrePasLAdministration() {
        let app = launch(role: "admin", keys: 1)
        waitFor(app, "ecran-second-facteur")
        enterCode(app, wrongCode)
        scrollAndTap(app, "bouton-verifier-second-facteur")
        waitFor(app, "message-erreur")
        capture(app, "admin-code-refuse")
        XCTAssertFalse(element(app, "ecran-tableau-de-bord").exists)

        enterCode(app, rightCode)
        scrollAndTap(app, "bouton-verifier-second-facteur")
        waitFor(app, "ecran-tableau-de-bord")
        waitFor(app, "message-succes")
        waitFor(app, "tuile-publie")
        for page in 1...5 {
            capture(app, "admin-tableau-\(page)")
            app.swipeUp()
        }
    }

    func testInscrireUnePremiereCle() {
        let app = launch(role: "admin")
        waitFor(app, "ecran-second-facteur")
        scrollAndTap(app, "bouton-inscrire-second-facteur")
        waitFor(app, "cle-second-facteur")
        waitFor(app, "bouton-copier-cle")
        enterCode(app, rightCode)
        capture(app, "admin-inscription")
        scrollAndTap(app, "bouton-confirmer-inscription")
        waitFor(app, "ecran-tableau-de-bord")
    }

    // -------------------------------------------------------------------- le menu

    func testLeMenuDitCeQuiNEstPasEncoreLa() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        waitFor(app, "role-equipe")
        waitFor(app, "etat-second-facteur")
        // Du texte, pas un bouton mort.
        waitFor(app, "menu-exercises")
        XCTAssertFalse(app.buttons["menu-exercises"].exists)
        XCTAssertTrue(app.buttons["menu-home"].exists)
        capture(app, "admin-menu-haut")
        app.swipeUp()
        capture(app, "admin-menu-bas")
    }

    func testUnRoleSupportNeVoitQueSesEntrees() {
        let app = openAdministration(role: "support")
        // Le tableau de bord n'est pas pour ce rôle : il arrive sur Sécurité.
        waitFor(app, "bouton-inscrire-seconde-cle")
        capture(app, "admin-securite")
        openMenu(app)
        waitFor(app, "menu-families")
        XCTAssertFalse(element(app, "menu-home").exists)
        XCTAssertFalse(element(app, "menu-team").exists)
    }

    // --------------------------------------------------------- retirer une clé

    func testRetirerLaCleRameneALaPorte() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        scrollAndTap(app, "menu-security")
        scrollAndTap(app, "bouton-retirer-cle-1")
        waitFor(app, "annuler-geste")
        element(app, "confirmer-geste").tap()
        waitFor(app, "bouton-inscrire-second-facteur")
        XCTAssertFalse(element(app, "ecran-tableau-de-bord").exists)
    }

    // ------------------------------------------------------- la famille, et retour

    func testLEspaceParentDemandeLeCodePuisRameneALAdministration() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        scrollAndTap(app, "bouton-espace-parent")
        waitFor(app, "ecran-verrou")
        let pin = app.secureTextFields["Code parental"]
        XCTAssertTrue(pin.waitForExistence(timeout: 10))
        pin.tap()
        pin.typeText("1234")
        waitFor(app, "bouton-valider-code").tap()
        waitFor(app, "ecran-espace-parent")
        scrollAndTap(app, "lien-administration")
        waitFor(app, "ecran-tableau-de-bord")
    }

    func testUnParentNeVoitPasLAdministration() {
        let app = launch(role: nil)
        waitFor(app, "ecran-qui-joue")
        XCTAssertFalse(element(app, "lien-administration").exists)
        XCTAssertFalse(element(app, "ecran-second-facteur").exists)
    }
}
