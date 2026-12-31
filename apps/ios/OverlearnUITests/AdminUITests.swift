import XCTest

/// L'entrée dans l'administration, son menu, et les contenus (lots A1 et A2).
final class AdminUITests: AdminUITestCase {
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

    func testLeMenuOuvreToutesSesEntrees() {
        let app = openAdministration(role: "admin")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        waitFor(app, "role-equipe")
        waitFor(app, "etat-second-facteur")
        XCTAssertTrue(app.buttons["menu-families"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["menu-home"].exists)
        XCTAssertTrue(app.buttons["menu-exercises"].exists)
        capture(app, "admin-menu-haut")
        app.swipeUp()
        capture(app, "admin-menu-bas")
    }

    func testUnRoleSupportNeVoitQueSesEntrees() {
        let app = openAdministration(role: "support")
        // Le tableau de bord n'est pas pour ce rôle : il arrive sur ce qui le regarde.
        waitFor(app, "ecran-familles")
        expectVisible(app, "message-succes")
        openMenu(app)
        waitFor(app, "menu-families")
        XCTAssertFalse(element(app, "menu-home").exists)
        XCTAssertFalse(element(app, "menu-team").exists)
        scrollAndTap(app, "menu-security")
        waitFor(app, "bouton-inscrire-seconde-cle")
        capture(app, "admin-securite")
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

    // Créer un exercice se joue en DEUX parcours : en un seul, une machine lente
    // de GitHub dépassait les 180 s accordées à un test.
    func testCommencerUnExerciceDepuisLeTableauDeBord() {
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
    }

    func testCreerUnExercice() {
        let app = openList("exercises", "liste-exercise")
        scrollAndTap(app, "bouton-creer")
        waitFor(app, "edition-exercise")
        fill(app, "prompt", "Que choisir")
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
        // Un seul « Retour » : celui du lecteur.
        waitFor(app, "bouton-retour-cours")
        XCTAssertFalse(element(app, "fermer-apercu").exists)
        capture(app, "admin-apercu-texte")
        element(app, "bouton-retour-cours").tap()
        waitFor(app, "edition-text")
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
        waitFor(app, "bouton-retour-cours")
        capture(app, "admin-apercu-lecon")
    }
}
