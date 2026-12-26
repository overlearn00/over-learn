import XCTest

/**
 Les familles, le journal, les réglages, les textes légaux, les formules, l'équipe et la
 simulation (lot A5).

 Aucune capture ne montre un mot de passe ou un code parental rempli, même fictif.
 */
final class AdminOfficeUITests: AdminUITestCase {
    /// Choisit une ligne d'un menu déroulant.
    private func choose(_ app: XCUIApplication, _ field: String, _ label: String) {
        scrollAndTap(app, "choix-\(field)")
        let line = app.buttons[label].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10), "\(label) n'est pas proposé")
        line.tap()
    }

    private func confirm(_ app: XCUIApplication, _ name: String) {
        waitFor(app, "annuler-geste")
        capture(app, name)
        element(app, "confirmer-geste").tap()
    }

    // ------------------------------------------------ les familles et le journal

    func testChercherUneFamilleParSonAdresse() {
        let app = openAdministration(role: "support")
        waitFor(app, "ecran-familles")
        fill(app, "adresse-famille", "personne@exemple.test")
        // Rien ne part pendant la frappe.
        XCTAssertFalse(element(app, "famille-introuvable").exists)
        scrollAndTap(app, "bouton-chercher-famille")
        waitFor(app, "famille-introuvable")
        capture(app, "admin-famille-introuvable")

        refill(app, "adresse-famille", "parent@exemple.test")
        XCTAssertFalse(element(app, "famille-introuvable").exists)
        scrollAndTap(app, "bouton-chercher-famille")
        seek(app, "dossier-famille")
        capture(app, "admin-famille")
    }

    func testLeJournalNeMontreJamaisUneCle() {
        let app = openList("journal", "ecran-journal")
        waitFor(app, "action-journal-1")
        capture(app, "admin-journal")
        seek(app, "action-journal-3")
        let raw = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS 'admin.journal'"))
        XCTAssertEqual(raw.count, 0)
        capture(app, "admin-journal-action-inconnue")
    }

    // -------------------------------------------- les réglages et les textes légaux

    func testChaqueReglageSEnregistreSeul() {
        let app = openList("settings", "ecran-reglages")
        waitFor(app, "champ-daily_question_count")
        capture(app, "admin-reglages")
        XCTAssertFalse(element(app, "enregistrer-daily_question_count").isEnabled)
        refill(app, "daily_question_count", "12")
        scrollAndTap(app, "enregistrer-daily_question_count")
        expectVisible(app, "message-succes")
        XCTAssertFalse(element(app, "enregistrer-daily_question_count").isEnabled)
        capture(app, "admin-reglage-enregistre")
        // Une nature inconnue se lit, et ne s'enregistre pas.
        seek(app, "reglage-feature_x")
        XCTAssertFalse(element(app, "enregistrer-feature_x").exists)
        seek(app, "lien-site")
        capture(app, "admin-reglages-bas")
    }

    /// La publication va jusqu'à sa confirmation, puis s'annule : aucun parcours ne publie.
    func testUneSaisieEmpecheDePublierUnTexteLegal() {
        let app = openList("legal", "liste-legal")
        seek(app, "ligne-cgu-1")
        capture(app, "admin-textes-legaux")
        // Publiée, une version n'a plus de bouton.
        XCTAssertFalse(element(app, "modifier-cgu-1").exists)
        seek(app, "modifier-cgu-2")
        scrollAndTap(app, "modifier-cgu-2")
        waitFor(app, "edition-legal")
        capture(app, "admin-texte-legal")
        seek(app, "bouton-publier")
        XCTAssertTrue(element(app, "bouton-publier").isEnabled)

        fill(app, "title", "Nouvelles ")
        seek(app, "motif-non-publiable")
        XCTAssertFalse(element(app, "bouton-publier").isEnabled)
        capture(app, "admin-texte-legal-non-enregistre")

        scrollAndTap(app, "bouton-annuler-saisie")
        scrollAndTap(app, "bouton-publier")
        waitFor(app, "annuler-geste")
        capture(app, "admin-texte-legal-a-publier")
        element(app, "annuler-geste").tap()
        XCTAssertTrue(waitFor(app, "bouton-publier").isEnabled)
    }

    // ----------------------------------------------------------------- les formules

    func testDeplacerPuisModifierUneFormule() {
        let app = openList("plans", "liste-plan")
        waitFor(app, "prix-formule-1")
        capture(app, "admin-formules")
        seek(app, "resynchroniser-formule-2")
        XCTAssertFalse(element(app, "resynchroniser-formule-1").exists)
        scrollAndTap(app, "monter-formule-2")
        // Déplacer ne dit rien, comme sur le site : c'est l'ordre qui change.
        XCTAssertTrue(element(app, "monter-formule-1").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "monter-formule-2").exists)
        capture(app, "admin-formules-2")

        seek(app, "modifier-formule-2")
        scrollAndTap(app, "modifier-formule-2")
        waitFor(app, "edition-plan")
        capture(app, "admin-formule")
        refill(app, "amount", "neuf euros")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-erreur")
        refill(app, "amount", "79,90")
        scrollAndTap(app, "bouton-enregistrer")
        waitFor(app, "liste-plan")
        expectVisible(app, "message-succes")
        capture(app, "admin-formule-enregistree")
    }

    // ------------------------------------------------------------------- l'équipe

    func testInviterPuisRetirerUnMembre() {
        let app = openList("team", "ecran-equipe")
        seek(app, "ligne-00000000-0000-0000-0000-000000000002")
        capture(app, "admin-equipe")
        fill(app, "email", "nouvelle@exemple.test")
        choose(app, "role", "Édition")
        scrollAndTap(app, "bouton-inviter")
        expectVisible(app, "message-succes")
        seek(app, "ligne-membre-neuf")
        tap(app, "bouton-supprimer", in: "ligne-membre-neuf")
        confirm(app, "admin-membre-a-retirer")
        expectVisible(app, "message-succes")
        XCTAssertFalse(element(app, "ligne-membre-neuf").exists)
    }

    func testRetirerSonPropreRoleQuitteLAdministration() {
        let app = openList("team", "ecran-equipe")
        let me = "ligne-00000000-0000-0000-0000-000000000001"
        tap(app, "bouton-supprimer", in: me)
        waitFor(app, "confirmer-geste").tap()
        let screen = element(app, "ecran-equipe")
        XCTAssertTrue(screen.waitForNonExistence(timeout: 20))
        XCTAssertFalse(element(app, "menu-administration").exists)
        capture(app, "admin-role-retire")
    }

    // --------------------------------------------------------------- la simulation

    func testFermeeLaSimulationNeMontreQueSaPhrase() {
        let app = openList("simulation", "ecran-simulation", ["-OLFakeSimulationClosed", "1"])
        waitFor(app, "simulation-fermee")
        XCTAssertFalse(element(app, "bouton-creer").exists)
        XCTAssertFalse(element(app, "bouton-supprimer-demo").exists)
        capture(app, "admin-simulation-fermee")
    }

    func testDeplacerLHeurePuisVoirCommeLEnfant() {
        let app = openList("simulation", "ecran-simulation")
        waitFor(app, "bouton-creer")
        capture(app, "admin-simulation")
        seek(app, "deplacer-heure-famille-1")
        refill(app, "famille-1", "3")
        scrollAndTap(app, "deplacer-heure-famille-1")
        expectVisible(app, "message-succes")
        capture(app, "admin-simulation-heure")

        scrollAndTap(app, "remettre-a-zero-famille-1")
        confirm(app, "admin-simulation-remise-a-zero")
        expectVisible(app, "message-succes")

        seek(app, "voir-enfant-1")
        scrollAndTap(app, "voir-enfant-1")
        waitFor(app, "vue-de-l-enfant")
        waitFor(app, "lecture-seule")
        capture(app, "admin-vue-enfant")
    }

    func testCreerUneFamilleDeTest() {
        let app = openList("simulation", "ecran-simulation")
        scrollAndTap(app, "bouton-creer")
        waitFor(app, "edition-famille-de-test")
        waitFor(app, "champ-display_name")
        capture(app, "admin-famille-de-test")
        fill(app, "display_name", "Famille neuve")
        scrollAndTap(app, "bouton-enregistrer")
        // Mal remplie, la demande ne part pas, et le dit.
        expectVisible(app, "message-erreur")
        capture(app, "admin-famille-de-test-refusee")
    }
}
