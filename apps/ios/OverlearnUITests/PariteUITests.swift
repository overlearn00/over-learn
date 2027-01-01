import XCTest

/// Avant `? ! : ;`, l'application met une espace fine insécable.
private let fine = "\u{202F}"

/**
 LES ÉCRANS DE LA PARITÉ AVEC LE SITE, parcourus et photographiés.

 Tout passe par le faux serveur (`-OLFakeBackend 1`). Chaque capture est jointe
 au résultat, et la CI les publie dans l'artefact `captures-ios`.
 */
final class PariteUITests: XCTestCase {
    private let lina = "11111111-1111-1111-1111-111111111111"
    private let noe = "22222222-2222-2222-2222-222222222222"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(_ flags: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        for flag in ["OLFakeBackend"] + flags { app.launchArguments += ["-\(flag)", "1"] }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    private func waitFor(
        _ app: XCUIApplication, _ identifier: String,
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let found = element(app, identifier)
        XCTAssertTrue(
            found.waitForExistence(timeout: 20), "\(identifier) n'apparaît pas",
            file: file, line: line)
        return found
    }

    /// Fait défiler jusqu'à l'élément, puis le touche.
    private func tap(
        _ app: XCUIApplication, _ identifier: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let found = waitFor(app, identifier, file: file, line: line)
        for _ in 0..<10 where !found.isHittable { app.swipeUp() }
        XCTAssertTrue(found.isHittable, "\(identifier) hors d'atteinte", file: file, line: line)
        found.tap()
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openParentArea(_ app: XCUIApplication) {
        waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        typeCode(app)
        waitFor(app, "ecran-espace-parent")
    }

    private func typeCode(_ app: XCUIApplication) {
        waitFor(app, "ecran-verrou")
        let field = app.secureTextFields["Code parental"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("1234")
        waitFor(app, "bouton-valider-code").tap()
    }

    // ----------------------------------------------------------- espace parent

    /// Lina a composé son avatar, Noé non : les deux ont un visage, sur les deux
    /// écrans. La sonde dit la branche prise ; la capture montre le dessin.
    func testUnEnfantSansAvatarAUnVisage() {
        let app = launch()
        waitFor(app, "ecran-qui-joue")
        waitFor(app, "sonde-avatar-\(lina)")
        waitFor(app, "sonde-defaut-\(noe)")
        capture(app, "avatars-qui-joue")
        openParentArea(app)
        let face = waitFor(app, "sonde-defaut-\(noe)")
        for _ in 0..<5 where !app.windows.firstMatch.frame.contains(face.frame) { app.swipeUp() }
        capture(app, "avatars-espace-parent")
    }

    func testLaProgressionDetailleeDUnEnfant() {
        let app = launch()
        openParentArea(app)
        tap(app, "lien-progression-\(lina)")
        waitFor(app, "ecran-progression-enfant")
        let minutes = waitFor(app, "chiffre-minutes")
        XCTAssertTrue(minutes.label.contains("47,5"), "minutes affichées : \(minutes.label)")
        capture(app, "progression-lina-haut")
        for _ in 0..<4 { app.swipeUp() }
        XCTAssertTrue(element(app, "positionnement").exists)
        capture(app, "progression-lina-bas")
        tap(app, "bouton-retour")
        waitFor(app, "ecran-espace-parent")
    }

    func testLaProgressionDUnEnfantQuiNARienCommence() {
        let app = launch()
        openParentArea(app)
        tap(app, "lien-progression-\(noe)")
        waitFor(app, "progression-vide")
        for _ in 0..<2 { app.swipeUp() }
        let placement = waitFor(app, "positionnement")
        XCTAssertTrue(
            placement.label.contains("Test passé le 15 janvier 2027"),
            "positionnement affiché : \(placement.label)")
        capture(app, "progression-vide")
    }

    func testLesMessagesSeLisentEtSeMarquentLus() {
        let app = launch()
        openParentArea(app)
        tap(app, "lien-messages")
        waitFor(app, "ecran-messages")
        waitFor(app, "message-msg-1")
        capture(app, "messages")
        tap(app, "bouton-tout-lu")
        let button = element(app, "bouton-tout-lu")
        // Plus rien à lire : le bouton reste, et ne se touche plus.
        let idle = expectation(
            for: NSPredicate(format: "isEnabled == false"), evaluatedWith: button)
        wait(for: [idle], timeout: 10)
        tap(app, "bouton-enregistrer-messages")
        waitFor(app, "message-succes")
        capture(app, "messages-lus")
    }

    func testUnNiveauFermeResteCeluiDeLEnfant() {
        let app = launch()
        openParentArea(app)
        tap(app, "lien-enfants")
        waitFor(app, "ecran-enfants")
        tap(app, "lien-modifier-\(noe)")
        waitFor(app, "ecran-modifier-enfant")
        waitFor(app, "choix-niveau-aide")
        let field = waitFor(app, "champ-prenom")
        field.tap()
        field.typeText("mie")
        capture(app, "niveau-ferme")
        tap(app, "bouton-enregistrer")
        waitFor(app, "ecran-enfants")
        XCTAssertTrue(app.staticTexts["Profil enregistré."].waitForExistence(timeout: 10))
        // Relu depuis la base : le niveau n'a pas bougé, l'aide est toujours là.
        tap(app, "lien-modifier-\(noe)")
        waitFor(app, "choix-niveau-aide")
    }

    // -------------------------------------------------------------- mode enfant

    func testLaBarreDOngletsMeneAuxQuatrePages() {
        let app = launch()
        waitFor(app, "profil-\(lina)").tap()
        waitFor(app, "ecran-accueil-enfant")
        XCTAssertTrue(waitFor(app, "onglet-home").isSelected)
        capture(app, "onglets-accueil")

        for (tab, screen) in [
            ("onglet-courses", "ecran-cours"), ("onglet-progress", "ecran-progres"),
            ("onglet-exercises", "ecran-choix-matiere"), ("onglet-home", "ecran-accueil-enfant"),
        ] {
            let button = waitFor(app, tab)
            let ready = expectation(
                for: NSPredicate(format: "isEnabled == true"), evaluatedWith: button)
            wait(for: [ready], timeout: 10)
            button.tap()
            waitFor(app, screen)
            XCTAssertTrue(element(app, tab).isSelected, "\(tab) n'est pas marqué comme choisi")
            capture(app, tab)
        }
    }

    /// Tant qu'un enfant a la main, « Qui joue ? » est derrière le code (ADR 0076).
    func testChangerDEnfantDemandeLeCode() {
        let app = launch()
        waitFor(app, "profil-\(lina)").tap()
        waitFor(app, "ecran-accueil-enfant")
        tap(app, "bouton-changer-enfant")

        // La porte AVANT « Qui joue ? », et elle dit ce qu'elle ouvre.
        waitFor(app, "ecran-verrou")
        XCTAssertFalse(element(app, "ecran-qui-joue").exists)
        XCTAssertTrue(app.staticTexts["Changer d'enfant"].exists)
        capture(app, "changer-enfant-verrou")

        // Annuler ramène chez Lina, pas à « Qui joue ? ».
        tap(app, "bouton-retour")
        waitFor(app, "ecran-accueil-enfant")
        XCTAssertTrue(app.staticTexts["Salut Lina"].waitForExistence(timeout: 10))
        capture(app, "changer-enfant")

        // Le bon code mène à « Qui joue ? », puis à l'autre enfant.
        tap(app, "bouton-changer-enfant")
        typeCode(app)
        waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-\(noe)").tap()
        waitFor(app, "ecran-accueil-enfant")
        XCTAssertTrue(app.staticTexts["Salut Noé"].waitForExistence(timeout: 10))

        // Le code vient d'être tapé : un second changement le redemande.
        tap(app, "bouton-changer-enfant")
        waitFor(app, "ecran-verrou")
        XCTAssertFalse(element(app, "ecran-qui-joue").exists)
    }

    func testLesTaillesDeTexteOntUnNom() {
        let app = launch()
        waitFor(app, "profil-\(lina)").tap()
        waitFor(app, "ecran-accueil-enfant")
        tap(app, "bouton-reglages-enfant")
        waitFor(app, "ecran-reglages-enfant")
        tap(app, "taille-3")
        let size = element(app, "taille-3")
        XCTAssertEqual(size.label, "Grand")
        let chosen = expectation(
            for: NSPredicate(format: "isSelected == true"), evaluatedWith: size)
        wait(for: [chosen], timeout: 10)
        capture(app, "tailles-nommees")
    }

    // ------------------------------------------------------------- sans compte

    func testLeMotDePasseOublie() {
        let app = launch("OLFakeSignedOut")
        waitFor(app, "ecran-connexion")
        capture(app, "connexion")
        tap(app, "lien-mot-de-passe-oublie")
        waitFor(app, "ecran-mot-de-passe-oublie")
        let field = waitFor(app, "champ-adresse")
        field.tap()
        field.typeText("parent@exemple.test")
        tap(app, "bouton-envoyer-lien")
        XCTAssertEqual(
            waitFor(app, "message-succes").label,
            "Si un compte existe pour cette adresse, le lien vient de partir.")
        capture(app, "mot-de-passe-oublie")
    }

    func testLInscriptionFermeeProposeLaDemo() {
        let app = launch("OLFakeSignedOut")
        waitFor(app, "ecran-connexion")
        tap(app, "lien-inscription")
        waitFor(app, "ecran-inscription-fermee")
        capture(app, "inscription-fermee")
        tap(app, "lien-demo")
        waitFor(app, "ecran-demo")
        capture(app, "demo-accueil")
        tap(app, "reponse-a")
        capture(app, "demo-exercice")
        tap(app, "bouton-valider-reponse")
        XCTAssertEqual(waitFor(app, "verdict").label, "Bien vu\(fine)!")
        capture(app, "demo-explication")
        tap(app, "bouton-quitter-demo")
        waitFor(app, "ecran-connexion")
    }

    func testLeServeurQuiRefuseUneInscriptionEstCompris() {
        let app = launch("OLFakeSignedOut", "OLFakeSignUpOpen")
        waitFor(app, "ecran-connexion")
        tap(app, "lien-inscription")
        waitFor(app, "ecran-inscription")
        let email = waitFor(app, "champ-adresse")
        email.tap()
        email.typeText("parent@exemple.test")
        tap(app, "bouton-inscription")
        XCTAssertEqual(
            waitFor(app, "message-erreur").label,
            "Les inscriptions ouvrent bientôt. En attendant, essayez la démo.")
        capture(app, "inscription-refusee")
    }

    func testLesTextesLegauxSeLisentSansCompte() {
        let app = launch("OLFakeSignedOut")
        waitFor(app, "ecran-connexion")
        tap(app, "lien-conditions")
        waitFor(app, "ecran-texte-legal")
        XCTAssertTrue(app.staticTexts["Article 1"].waitForExistence(timeout: 10))
        capture(app, "conditions")
    }

    func testLesTextesLegauxSeLisentAvantDeConsentir() {
        let app = launch("OLFakeOnboarding")
        waitFor(app, "ecran-consentement")
        tap(app, "lire-terms")
        waitFor(app, "ecran-texte-legal")
        capture(app, "consentement-lecture")
        tap(app, "bouton-retour")
        waitFor(app, "ecran-consentement")
    }
}
