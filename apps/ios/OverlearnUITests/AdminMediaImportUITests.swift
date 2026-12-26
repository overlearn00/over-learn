import XCTest

/**
 Les images, l'import et l'export (lot A4).

 Les sélecteurs de fichiers sont ceux du système : le montage rend à leur place une image
 et un CSV fictifs (`TestBackend.chosenFile`). Le reste est le vrai code, nettoyage de
 l'image compris.
 */
final class AdminMediaImportUITests: AdminUITestCase {
    // --------------------------------------------------------------- les images

    func testEnvoyerUneImage() {
        let app = openList("media", "liste-media")
        waitFor(app, "ligne-img-1")
        capture(app, "admin-images-1")

        // Sans fichier : rien ne part, et l'écran dit quoi.
        scrollAndTap(app, "bouton-envoyer-image")
        expectVisible(app, "message-erreur")
        capture(app, "admin-image-sans-fichier")

        scrollAndTap(app, "bouton-phototheque")
        waitFor(app, "image-choisie")
        scrollAndTap(app, "bouton-envoyer-image")
        waitFor(app, "reproche-alt")
        fill(app, "alt", "Un cercle clair")
        capture(app, "admin-image-prete")
        scrollAndTap(app, "bouton-envoyer-image")
        expectVisible(app, "message-succes")
        XCTAssertFalse(element(app, "image-choisie").exists)
        seek(app, "ligne-neuf-media")
        // Son fichier n'est plus au stockage : une phrase, pas un cadre vide.
        seek(app, "image-illisible")
        capture(app, "admin-images-2")
    }

    func testCorrigerPuisSupprimerUneImage() {
        let app = openList("media", "liste-media")
        seek(app, "modifier-img-1")
        scrollAndTap(app, "modifier-img-1")
        waitFor(app, "edition-media")
        waitFor(app, "pret-a-publier")
        capture(app, "admin-image")
        fill(app, "alt", "Au marché : ")
        scrollAndTap(app, "bouton-enregistrer")
        expectVisible(app, "message-succes")

        scrollAndTap(app, "bouton-supprimer")
        waitFor(app, "annuler-geste")
        capture(app, "admin-image-a-supprimer")
        element(app, "confirmer-geste").tap()
        waitFor(app, "liste-media")
        expectVisible(app, "message-succes")
        XCTAssertFalse(element(app, "ligne-img-1").exists)
    }

    /// Comme sur le site : un éditeur n'a pas de bouton qui refuserait.
    func testUnEditeurNeSupprimePasDImage() {
        let app = openAdministration(role: "editor")
        waitFor(app, "ecran-tableau-de-bord")
        openMenu(app)
        scrollAndTap(app, "menu-media")
        seek(app, "modifier-img-1")
        scrollAndTap(app, "modifier-img-1")
        waitFor(app, "bouton-enregistrer")
        XCTAssertFalse(element(app, "bouton-supprimer").exists)
    }

    func testChoisirLImageDUnTexteEnLaVoyant() {
        let app = openList("texts", "liste-text")
        scrollAndTap(app, "modifier-txt-1")
        waitFor(app, "edition-text")
        scrollAndTap(app, "choix-media_id")
        waitFor(app, "image-img-1")
        capture(app, "admin-choix-image")
        element(app, "image-img-1").tap()
        XCTAssertTrue(element(app, "image-img-1").waitForNonExistence(timeout: 10))
        let field = waitFor(app, "choix-media_id")
        XCTAssertEqual(field.value as? String, "Un étal de fruits")
        capture(app, "admin-image-choisie")
    }

    // ------------------------------------------------------- l'import et l'export

    func testImporterUnFichier() {
        let app = openList("importContent", "ecran-import")
        capture(app, "admin-import-1")
        scrollAndTap(app, "fichier-text")
        waitFor(app, "rapport-text")
        // Les lignes refusées ne se dessinent qu'à l'écran : on descend jusqu'à elles.
        seek(app, "refus-text-0")
        XCTAssertFalse(element(app, "en-ligne-text").exists)

        // La case change : le fichier gardé est vérifié à nouveau, et ce qui serait
        // modifié en ligne se lit avant le bouton.
        let option = element(app, "mettre-a-jour-text")
        for _ in 0..<12 where !option.isHittable { bring(app, option) }
        settle(option)
        option.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        waitFor(app, "en-ligne-text")
        capture(app, "admin-import-2")
        scrollAndTap(app, "importer-text")
        waitFor(app, "resultat-text")
        XCTAssertFalse(element(app, "importer-text").exists)
        capture(app, "admin-import-3")
    }

    func testExporterDitCeQuiNEntrePasDansLeFichier() {
        let app = openList("importContent", "ecran-import")
        scrollAndTap(app, "modele-lesson")
        expectVisible(app, "message-succes")
        scrollAndTap(app, "exporter-exercise-csv")
        waitFor(app, "exercices-laisses")
        XCTAssertFalse(element(app, "message-succes").exists)
        scrollAndTap(app, "exporter-sans-eux")
        expectVisible(app, "message-succes")
        app.swipeUp()
        app.swipeUp()
        app.swipeUp()
        capture(app, "admin-export")
    }
}
