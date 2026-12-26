import XCTest

/**
 LES OUTILS DES PARCOURS DE L'ADMINISTRATION (ADR 0092). Aucune épreuve ici.

 Même montage que `ParentAreaUITests` : une fausse base, qui rejoue les réponses
 sans décider de rien. `-OLFakeStaff` donne un rôle au compte, `-OLFakeStaffKeys`
 le nombre de clés déjà inscrites. Le code accepté est celui du montage
 (`TestBackend.correctSecondFactor`) : aucune vraie clé ne le produit.
 */
class AdminUITestCase: XCTestCase {
    let rightCode = "123456"
    let wrongCode = "000000"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func launch(role: String?, keys: Int = 0) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        if let role {
            app.launchArguments += ["-OLFakeStaff", role, "-OLFakeStaffKeys", "\(keys)"]
        }
        app.launch()
        return app
    }

    func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    func waitFor(
        _ app: XCUIApplication, _ identifier: String, _ seconds: TimeInterval = 20,
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let found = element(app, identifier)
        XCTAssertTrue(
            found.waitForExistence(timeout: seconds), "\(identifier) n'apparaît pas",
            file: file, line: line)
        return found
    }

    /// Fait défiler VERS la cible. Loin, d'un grand geste ; près, d'un petit et
    /// sans élan : clavier ouvert, un grand geste sauterait par-dessus un champ,
    /// et il faut alors pouvoir remonter.
    func bring(_ app: XCUIApplication, _ target: XCUIElement) {
        let (screen, frame) = (app.frame.height, target.frame)
        if frame.minY > screen * 1.5 { return app.swipeUp() }
        let isAbove = frame.midY < screen * 0.25
        // Dans la marge, pour ne toucher ni un champ ni un bouton.
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.25))
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5))
        (isAbove ? high : low).press(
            forDuration: 0.05, thenDragTo: isAbove ? low : high, withVelocity: .default,
            thenHoldForDuration: 0.1)
    }

    /// Descend jusqu'à une carte. Hors de l'écran, une liste ne la dessine pas : elle
    /// n'existe pas encore.
    @discardableResult
    func seek(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let target = element(app, identifier)
        _ = target.waitForExistence(timeout: 5)
        for _ in 0..<10 where !target.exists {
            let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.8))
            let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.4))
            low.press(
                forDuration: 0.05, thenDragTo: high, withVelocity: .default,
                thenHoldForDuration: 0.1)
        }
        return waitFor(app, identifier, 5)
    }

    /// Attend que la page ne bouge plus : un toucher pendant qu'elle rebondit
    /// arrête le défilement et n'atteint pas le bouton.
    func settle(_ target: XCUIElement) {
        var last = target.frame
        for _ in 0..<10 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            let now = target.frame
            if now == last { return }
            last = now
        }
    }

    /// Un message doit se VOIR : écrit deux écrans plus haut, il ne dit rien.
    func expectVisible(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let message = waitFor(app, identifier, file: file, line: line)
        settle(message)
        XCTAssertTrue(message.isHittable, "\(identifier) hors de vue", file: file, line: line)
    }

    func scrollAndTap(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let target = waitFor(app, identifier, file: file, line: line)
        for _ in 0..<12 where !target.isHittable { bring(app, target) }
        settle(target)
        XCTAssertTrue(target.isHittable, "\(identifier) hors d'atteinte", file: file, line: line)
        target.tap()
    }

    /// La CI publie ces images : c'est ainsi que l'écran se regarde sans appareil.
    func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func enterCode(_ app: XCUIApplication, _ code: String) {
        scrollAndTap(app, "champ-second-facteur")
        element(app, "champ-second-facteur").typeText(code)
    }

    func openAdministration(role: String) -> XCUIApplication {
        let app = launch(role: role, keys: 1)
        waitFor(app, "ecran-second-facteur")
        enterCode(app, rightCode)
        scrollAndTap(app, "bouton-verifier-second-facteur")
        return app
    }

    /// Sur iPhone, le menu est derrière l'écran.
    func openMenu(_ app: XCUIApplication) {
        if !element(app, "menu-administration").exists {
            app.navigationBars.buttons.firstMatch.tap()
        }
        waitFor(app, "menu-administration")
    }

    /// Ouvre une entrée du menu depuis le tableau de bord.
    func openList(_ entry: String, _ screen: String) -> XCUIApplication {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        scrollAndTap(app, "menu-\(entry)")
        waitFor(app, screen)
        return app
    }

    /// Le retour de la barre de navigation.
    func goBack(_ app: XCUIApplication) {
        app.navigationBars.buttons.firstMatch.tap()
    }

    func fill(_ app: XCUIApplication, _ field: String, _ text: String) {
        scrollAndTap(app, "champ-\(field)")
        element(app, "champ-\(field)").typeText(text)
    }
}
