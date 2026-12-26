import XCTest

/// Les listes de référence, les textes d'interface et le site public (lot A3).
final class AdminReferenceUITests: AdminUITestCase {
    /// Remplace ce que porte un champ d'une ligne.
    private func refill(_ app: XCUIApplication, _ field: String, _ text: String) {
        scrollAndTap(app, "champ-\(field)")
        let target = element(app, "champ-\(field)")
        let current = target.value as? String ?? ""
        // Au bout du texte : les effacements partent du curseur.
        target.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        target.typeText(
            String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
    }

    /// Descend jusqu'à une carte. Hors de l'écran, une liste ne la dessine pas : elle
    /// n'existe pas encore.
    @discardableResult
    private func seek(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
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

    /// Un bouton d'UNE carte : ils portent le même nom d'une carte à l'autre.
    private func tap(_ app: XCUIApplication, _ identifier: String, in row: String) {
        let card = seek(app, row)
        let target = card.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 10), "\(identifier) absent de \(row)")
        for _ in 0..<12 where !target.isHittable { bring(app, target) }
        settle(target)
        target.tap()
    }

    func testRenommerUneMatiereEtVoirLesNiveaux() {
        let app = openList("subjects", "liste-subjects")
        waitFor(app, "ligne-maths")
        capture(app, "admin-matieres")
        scrollAndTap(app, "modifier-maths")
        waitFor(app, "edition-subjects")
        refill(app, "label", "")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-erreur")
        waitFor(app, "reproche-label")
        capture(app, "admin-matiere-refusee")
        fill(app, "label", "Les maths")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-succes")
        capture(app, "admin-matiere-enregistree")
        goBack(app)
        waitFor(app, "liste-subjects")

        goBack(app)
        scrollAndTap(app, "menu-levels")
        waitFor(app, "ligne-cm1")
        capture(app, "admin-niveaux")
        scrollAndTap(app, "modifier-cm1")
        waitFor(app, "enfants-inscrits")
        capture(app, "admin-niveau")
    }

    func testCreerUnTheme() {
        let app = openList("themes", "liste-themes")
        waitFor(app, "ligne-nature")
        capture(app, "admin-themes")
        scrollAndTap(app, "bouton-creer")
        fill(app, "identifier", "la-mer")
        fill(app, "label", "La mer")
        capture(app, "admin-theme-nouveau")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-succes")
        // L'identifiant ne se change plus.
        XCTAssertFalse(element(app, "champ-identifier").exists)
        goBack(app)
        waitFor(app, "ligne-la-mer")
    }

    func testUnBadgeSaConditionEtSonMotif() {
        let app = openList("badges", "liste-badges")
        waitFor(app, "ligne-trois-jours")
        capture(app, "admin-badges-1")
        app.swipeUp()
        capture(app, "admin-badges-2")
        seek(app, "modifier-as-des-maths")
        scrollAndTap(app, "modifier-as-des-maths")
        waitFor(app, "condition-actuelle")
        waitFor(app, "champ-rule_threshold")
        for page in 1...3 {
            capture(app, "admin-badge-\(page)")
            app.swipeUp()
        }
        goBack(app)
        seek(app, "modifier-or")
        scrollAndTap(app, "modifier-or")
        // La base dit pourquoi, et l'écran n'invente pas de condition.
        waitFor(app, "motif-non-publiable")
        XCTAssertFalse(element(app, "champ-rule_count").exists)
    }

    func testPublierUnePieceDAvatar() {
        let app = openList("avatar", "liste-avatar")
        waitFor(app, "ligne-lunettes")
        capture(app, "admin-avatar")
        XCTAssertFalse(element(app, "bouton-creer").exists)
        tap(app, "statut-vers-published", in: "ligne-lunettes")
        expectVisible(app, "message-succes")
    }

    func testDeplacerEtSupprimerUneQuestion() {
        let app = openList("faq", "liste-faq")
        waitFor(app, "ligne-faq-1")
        capture(app, "admin-questions")
        scrollAndTap(app, "descendre-faq-1")
        expectVisible(app, "message-succes")
        // La seconde est passée devant ; la première est dessous, ou pas encore dessinée.
        let (first, second) = (element(app, "ligne-faq-1"), waitFor(app, "ligne-faq-2"))
        settle(second)
        XCTAssertTrue(!first.exists || first.frame.minY > second.frame.minY)
        capture(app, "admin-question-descendue")

        tap(app, "bouton-supprimer", in: "ligne-faq-2")
        waitFor(app, "annuler-geste")
        capture(app, "admin-question-a-supprimer")
        element(app, "confirmer-geste").tap()
        expectVisible(app, "message-succes")
        XCTAssertFalse(element(app, "ligne-faq-2").exists)

        seek(app, "modifier-faq-1")
        scrollAndTap(app, "modifier-faq-1")
        waitFor(app, "edition-faq")
        capture(app, "admin-question")
    }

    // -------------------------------------- les textes d'interface et le site

    func testCorrigerUnTexteDepuisLeSite() {
        let app = openList("site", "ecran-site")
        waitFor(app, "bouton-voir-le-site")
        capture(app, "admin-site-1")
        app.swipeUp()
        capture(app, "admin-site-2")
        // Les formules sont pour plus tard : du texte, pas un bouton mort.
        waitFor(app, "lien-plans")
        XCTAssertFalse(app.buttons["lien-plans"].exists)
        scrollAndTap(app, "groupe-hero")
        seek(app, "modifier-welcome.intro")
        scrollAndTap(app, "modifier-welcome.intro")
        waitFor(app, "edition-texte-interface")
        capture(app, "admin-texte-interface")
        fill(app, "value", "Bonjour ")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-succes")
        goBack(app)
        // Le site, sa page encore dépliée.
        waitFor(app, "ecran-site")
        seek(app, "modifier-welcome.intro")
    }

    func testChercherUnTexteEtVoirSonHistorique() {
        let app = openList("strings", "liste-strings")
        waitFor(app, "champ-recherche")
        capture(app, "admin-textes-interface-1")
        fill(app, "recherche", "save")
        scrollAndTap(app, "bouton-chercher")
        seek(app, "modifier-common.save")
        capture(app, "admin-textes-interface-2")
        XCTAssertFalse(element(app, "ligne-common.cancel").exists)
        scrollAndTap(app, "modifier-common.save")
        waitFor(app, "version-texte-1")
        capture(app, "admin-texte-interface-historique")
    }
}
