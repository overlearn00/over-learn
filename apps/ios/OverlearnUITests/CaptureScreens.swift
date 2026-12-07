import XCTest

/**
 LES CAPTURES D'ÉCRAN DE REVUE, prises par la suite elle-même.

 Elles servent à la revue humaine — contraste, accent unique, texte qui tient
 dans la largeur, clair et sombre — et ne sont **pas** un test : aucune
 comparaison d'images n'est faite, et aucune n'échouerait sur un pixel
 (ADR 0053). Ce fichier existe pour une autre raison : une capture prise à la
 main se refait mal, se refait rarement, et finit par montrer un écran qui
 n'existe plus.

 CE TEST EST IGNORÉ par défaut. Il ne tourne que si l'environnement porte
 `OL_CAPTURE=1` ; sans cela, il ne ralentit ni la CI ni une exécution locale.
 Le thème vient de `OL_CAPTURE_SCHEME` (`light` ou `dark`), posé dans les
 réglages de l'application par un argument de lancement : c'est le réglage du
 parent, donc exactement le chemin qu'un parent emprunte, et non une bascule
 réservée aux tests.

 Les fichiers sont écrits dans le conteneur du lanceur, d'où
 `scripts/ios-captures.sh` les recopie vers `docs/screens/ios/i2/`.
 */
final class CaptureScreens: XCTestCase {
    private var scheme = "light"
    private var folder: URL!

    override func setUpWithError() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["OL_CAPTURE"] == "1",
            "captures demandées par OL_CAPTURE=1 seulement")
        continueAfterFailure = false
        scheme = ProcessInfo.processInfo.environment["OL_CAPTURE_SCHEME"] ?? "light"
        folder = try FileManager.default.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("captures", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    // ------------------------------------------------------------------- outils

    private func launch(emptyAccount: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        // Le réglage de thème du parent, posé d'avance.
        app.launchArguments += ["-fr.overlearn.theme", scheme]
        if emptyAccount { app.launchArguments += ["-OLFakeOnboarding", "1"] }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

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

    private func scrollTo(_ app: XCUIApplication, _ target: XCUIElement, attempts: Int = 8) {
        for _ in 0..<attempts {
            if target.exists && target.isHittable { return }
            app.swipeUp()
        }
    }

    /**
     TAPER DANS UN CHAMP EN S'ASSURANT QUE LE CLAVIER EST LÀ.

     Sur un simulateur **fraîchement créé** — et les planches de parité en
     créent deux à chaque passage —, le premier `tap()` sur un champ n'amène
     pas toujours le clavier : le champ existe, le focus n'est pas encore à
     lui, et `typeText` échoue sur « Neither element nor any descendant has
     keyboard focus ». Sur l'appareil de référence, déjà démarré cent fois, le
     cas ne se produit jamais : c'est exactement le genre de panne qui n'arrive
     que sur la machine de quelqu'un d'autre.

     Le clavier à l'écran sert de preuve du focus — il ne paraît que pour un
     champ qui l'a. On touche le champ À CHAQUE FOIS, même quand le clavier est
     déjà monté : deux champs de code se suivent, et sauter le geste écrirait le
     second code dans le premier champ. Trois essais, puis on tape quand même
     pour que l'échec dise ce qu'il a vu plutôt que de se taire.
     */
    private func typeInto(_ app: XCUIApplication, _ field: XCUIElement, _ text: String) {
        for _ in 0..<3 {
            field.tap()
            if app.keyboards.element.waitForExistence(timeout: 5) { break }
        }
        field.typeText(text)
    }

    /// Une capture de l'écran entier, nommée `<écran>-<thème>.png`.
    ///
    /// `XCUIScreen` et non `app.screenshot()` : la boîte de confirmation du
    /// système est posée au-dessus de l'application, et une capture de la seule
    /// fenêtre de l'application ne la montrerait pas.
    private func shoot(_ name: String) {
        let image = XCUIScreen.main.screenshot().pngRepresentation
        let file = folder.appendingPathComponent("\(name)-\(scheme).png")
        do { try image.write(to: file) } catch {
            XCTFail("capture \(name) non écrite : \(error)")
        }
    }

    // ------------------------------------------------------- la mise en route

    func testCapturesDeLaMiseEnRoute() throws {
        let app = launch(emptyAccount: true)

        _ = waitFor(app, "ecran-consentement")
        shoot("consentement")

        // Les deux cases, puis le bouton : l'écran suivant est la création du
        // code, dans l'ordre que `account_state()` impose.
        app.switches.element(boundBy: 0).tap()
        app.switches.element(boundBy: 1).tap()
        scrollTo(app, element(app, "bouton-consentement"))
        element(app, "bouton-consentement").tap()

        _ = waitFor(app, "ecran-creation-code")
        shoot("creation-du-code")

        let fields = app.secureTextFields
        XCTAssertTrue(fields.element(boundBy: 0).waitForExistence(timeout: 10))
        typeInto(app, fields.element(boundBy: 0), "1234")
        typeInto(app, fields.element(boundBy: 1), "1234")
        scrollTo(app, element(app, "bouton-enregistrer-code"))
        element(app, "bouton-enregistrer-code").tap()

        _ = waitFor(app, "ecran-premier-enfant")
        shoot("premier-profil-enfant")
    }

    // ------------------------------------------------- la famille et le verrou

    func testCapturesDeLEspaceParent() throws {
        let app = launch()

        _ = waitFor(app, "ecran-qui-joue")
        shoot("qui-joue")

        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        shoot("verrou-code-parental")

        // Un code faux, pour montrer le message de refus : c'est l'état que la
        // revue doit voir, pas l'écran vide.
        let pin = app.secureTextFields.element(boundBy: 0)
        typeInto(app, pin, "9999")
        element(app, "bouton-valider-code").tap()
        _ = waitFor(app, "message-erreur", 10)
        shoot("verrou-code-refuse")

        typeInto(app, pin, String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        pin.typeText("1234")
        element(app, "bouton-valider-code").tap()

        _ = waitFor(app, "ecran-espace-parent")
        shoot("espace-parent")

        scrollTo(app, element(app, "lien-enfants"))
        element(app, "lien-enfants").tap()
        _ = waitFor(app, "ecran-enfants")
        shoot("liste-des-enfants")

        element(app, "lien-modifier-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-modifier-enfant")
        shoot("modifier-un-enfant")
        scrollTo(app, element(app, "bouton-supprimer-profil"))
        shoot("supprimer-un-profil")
    }

    func testCapturesDesReglages() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        let pin = app.secureTextFields.element(boundBy: 0)
        typeInto(app, pin, "1234")
        element(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        scrollTo(app, element(app, "lien-reglages"))
        element(app, "lien-reglages").tap()
        _ = waitFor(app, "ecran-reglages")
        shoot("reglages")

        scrollTo(app, element(app, "bouton-supprimer-compte"))
        shoot("supprimer-le-compte")
        element(app, "bouton-supprimer-compte").tap()
        _ = waitFor(app, "confirmer-suppression-compte", 10)
        shoot("confirmation-de-suppression")
        element(app, "annuler-suppression-compte").tap()

        scrollTo(app, element(app, "lien-licences"))
        element(app, "lien-licences").tap()
        _ = waitFor(app, "ecran-licences")
        shoot("licences-des-polices")
    }

    func testCapturesDeLAbonnementEtDuModeEnfant() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        let pin = app.secureTextFields.element(boundBy: 0)
        typeInto(app, pin, "1234")
        element(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        scrollTo(app, element(app, "lien-abonnement"))
        element(app, "lien-abonnement").tap()
        _ = waitFor(app, "ecran-abonnement")
        shoot("abonnement-lecture-seule")

        // Retour, puis le mode enfant : l'écran adressé à l'enfant.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        _ = waitFor(app, "ecran-espace-parent")
        scrollTo(app, element(app, "bouton-mode-enfant"))
        element(app, "bouton-mode-enfant").tap()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-mode-enfant")
        shoot("mode-enfant")
    }
}
