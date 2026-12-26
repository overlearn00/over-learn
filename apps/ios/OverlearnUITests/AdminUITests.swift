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

    /// Fait défiler VERS la cible. Loin, d'un grand geste ; près, d'un petit et
    /// sans élan : clavier ouvert, un grand geste sauterait par-dessus un champ,
    /// et il faut alors pouvoir remonter.
    private func bring(_ app: XCUIApplication, _ target: XCUIElement) {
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

    /// Attend que la page ne bouge plus : un toucher pendant qu'elle rebondit
    /// arrête le défilement et n'atteint pas le bouton.
    private func settle(_ target: XCUIElement) {
        var last = target.frame
        for _ in 0..<10 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            let now = target.frame
            if now == last { return }
            last = now
        }
    }

    /// Un message doit se VOIR : écrit deux écrans plus haut, il ne dit rien.
    private func expectVisible(
        _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let message = waitFor(app, identifier, file: file, line: line)
        settle(message)
        XCTAssertTrue(message.isHittable, "\(identifier) hors de vue", file: file, line: line)
    }

    private func scrollAndTap(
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

        // Le champ est vide, visible au-dessus du clavier, et déjà actif : le
        // bon code se tape sans rien toucher.
        let field = element(app, "champ-second-facteur")
        XCTAssertTrue(field.isHittable, "le champ du code est recouvert")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "le champ n'est plus actif")
        XCTAssertLessThanOrEqual(field.frame.maxY, app.keyboards.firstMatch.frame.minY)
        field.typeText(rightCode)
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
        waitFor(app, "menu-media")
        XCTAssertFalse(app.buttons["menu-media"].exists)
        XCTAssertTrue(app.buttons["menu-home"].exists)
        XCTAssertTrue(app.buttons["menu-exercises"].exists)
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

    // ------------------------------------------------------------- les contenus

    /// Ouvre une entrée du menu depuis le tableau de bord.
    private func openList(_ entry: String, _ screen: String) -> XCUIApplication {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        scrollAndTap(app, "menu-\(entry)")
        waitFor(app, screen)
        return app
    }

    /// Le retour de la barre de navigation.
    private func goBack(_ app: XCUIApplication) {
        app.navigationBars.buttons.firstMatch.tap()
    }

    private func fill(_ app: XCUIApplication, _ field: String, _ text: String) {
        scrollAndTap(app, "champ-\(field)")
        element(app, "champ-\(field)").typeText(text)
    }

    func testModifierUnExercice() {
        let app = openList("exercises", "liste-exercise")
        waitFor(app, "ligne-ex-1")
        capture(app, "admin-exercices-haut")
        app.swipeUp()
        capture(app, "admin-exercices-bas")
        scrollAndTap(app, "modifier-ex-1")

        waitFor(app, "edition-exercise")
        waitFor(app, "pret-a-publier")
        capture(app, "admin-exercice-1")
        for page in 2...4 {
            app.swipeUp()
            capture(app, "admin-exercice-\(page)")
        }

        // Une quatrième proposition s'ajoute aux trois autres.
        fill(app, "choice_3", "Quatrieme")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-succes")
        capture(app, "admin-exercice-enregistre")
    }

    func testUnNombreOuvreLaListeFiltree() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        scrollAndTap(app, "compte-exercise-published")
        waitFor(app, "liste-exercise")
        waitFor(app, "ligne-ex-2")
        XCTAssertFalse(element(app, "ligne-ex-1").exists)
        capture(app, "admin-exercices-publies")
    }

    func testCreerUnExerciceDepuisLeTableauDeBord() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        scrollAndTap(app, "commencer-exercises")
        waitFor(app, "edition-exercise")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-erreur")
        capture(app, "admin-exercice-refuse")

        fill(app, "prompt", "Que choisir")
        // Quitter l'écran ne perd pas ce qui est tapé. Derrière la création, il y
        // a la liste.
        goBack(app)
        waitFor(app, "liste-exercise")
        scrollAndTap(app, "bouton-creer")
        waitFor(app, "edition-exercise")
        XCTAssertEqual(waitFor(app, "champ-prompt").value as? String, "Que choisir")
        capture(app, "admin-exercice-repris")

        fill(app, "choice_0", "Un")
        fill(app, "choice_1", "Deux")
        fill(app, "explanation", "Parce que")
        scrollAndTap(app, "bouton-enregistrer")
        // L'exercice existe : son statut et ses gestes apparaissent.
        waitFor(app, "statut-draft")
        waitFor(app, "bouton-supprimer")
        expectVisible(app, "message-succes")
        capture(app, "admin-exercice-cree")
    }

    func testLApercuJoueLeVraiEcranDeLEnfant() {
        let app = openList("exercises", "liste-exercise")
        scrollAndTap(app, "modifier-ex-1")
        waitFor(app, "edition-exercise")
        scrollAndTap(app, "bouton-apercu")
        waitFor(app, "ecran-serie")
        capture(app, "admin-apercu-exercice")
        waitFor(app, "fermer-apercu").tap()
        waitFor(app, "edition-exercise")
    }

    func testLHistoriqueSeRestaure() {
        let app = openList("exercises", "liste-exercise")
        scrollAndTap(app, "modifier-ex-1")
        scrollAndTap(app, "bouton-historique")
        waitFor(app, "ecran-historique")
        waitFor(app, "version-2")
        capture(app, "admin-historique")
        scrollAndTap(app, "restaurer-2")
        waitFor(app, "message-succes")
        goBack(app)
        waitFor(app, "edition-exercise")
    }

    func testSupprimerRameneALaListe() {
        let app = openList("exercises", "liste-exercise")
        scrollAndTap(app, "modifier-ex-1")
        scrollAndTap(app, "bouton-supprimer")
        waitFor(app, "annuler-geste")
        element(app, "confirmer-geste").tap()
        waitFor(app, "liste-exercise")
        waitFor(app, "message-succes")
        XCTAssertFalse(element(app, "ligne-ex-1").exists)
    }

    func testUnTexteSaDateEtSonApercu() {
        let app = openList("texts", "liste-text")
        waitFor(app, "ligne-txt-1")
        capture(app, "admin-textes")
        scrollAndTap(app, "modifier-txt-1")
        waitFor(app, "edition-text")
        // Le motif vient de la base, et se lit avant de toucher « Publier ».
        waitFor(app, "motif-non-publiable")
        capture(app, "admin-texte-1")
        for page in 2...4 {
            app.swipeUp()
            capture(app, "admin-texte-\(page)")
        }
        waitFor(app, "date-de-mise-en-ligne")
        scrollAndTap(app, "bouton-apercu")
        waitFor(app, "fermer-apercu")
        capture(app, "admin-apercu-texte")
    }

    func testUneLeconEtSonApercu() {
        let app = openList("lessons", "liste-lesson")
        waitFor(app, "ligne-lec-1")
        capture(app, "admin-lecons")
        scrollAndTap(app, "modifier-lec-1")
        waitFor(app, "edition-lesson")
        // Publiée : la base refuserait de la supprimer, et le dit.
        waitFor(app, "motif-non-supprimable")
        capture(app, "admin-lecon-1")
        for page in 2...3 {
            app.swipeUp()
            capture(app, "admin-lecon-\(page)")
        }
        scrollAndTap(app, "bouton-apercu")
        waitFor(app, "fermer-apercu")
        capture(app, "admin-apercu-lecon")
    }
}
