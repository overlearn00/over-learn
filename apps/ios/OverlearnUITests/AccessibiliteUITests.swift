import XCTest

/**
 CE QUE VOICEOVER DIRAIT, VÉRIFIÉ PLUTÔT QU'AFFIRMÉ (I6).

 Une passe d'accessibilité qu'on n'a pas parcourue n'est pas une passe
 d'accessibilité. Mais un parcours à la main ne se refait pas : il se raconte
 une fois, puis il se périme. Ce fichier tient la part qui se vérifie à chaque
 exécution.

 CE QU'IL CONTRÔLE, sur les écrans de l'enfant :

   - **Chaque bouton porte un libellé non vide.** `XCUIElement.label` EST ce que
     VoiceOver prononce : un bouton sans libellé est annoncé « bouton », et un
     enfant au lecteur d'écran ne sait pas ce qu'il va déclencher.
   - **Chaque cible fait au moins 44 points de haut.** C'est la règle de la
     charte, et c'est aussi ce qui permet d'atteindre un bouton sans viser.
   - **Aucune capitale dans un libellé lu.** La charte dys les écarte ; une
     étiquette tout en capitales se lit mal, et certains lecteurs d'écran
     l'épellent lettre à lettre.

 CE QU'IL NE CONTRÔLE PAS, et qu'il faut dire : l'ORDRE de lecture, la qualité
 d'une formulation, et ce que donne un vrai balayage au doigt. Ces trois
 choses-là se regardent, et elles l'ont été au parcours du 2026-12-09 — qui a
 trouvé deux défauts de mise en page en « accessibilité XXL », tous deux
 corrigés (pastilles de badge empilées, rangée qui borne un élément trop large).
 */
final class AccessibiliteUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        app.launch()
        return app
    }

    @discardableResult
    private func waitFor(_ app: XCUIApplication, _ id: String, _ seconds: TimeInterval = 20)
        -> XCUIElement
    {
        let element = app.descendants(matching: .any)[id]
        XCTAssertTrue(
            element.waitForExistence(timeout: seconds), "l'élément « \(id) » n'est pas apparu")
        return element
    }

    /// Les libellés que le système prononce, pour tous les boutons visibles.
    private func controleLesBoutons(_ app: XCUIApplication, ecran: String) {
        let boutons = app.buttons.allElementsBoundByIndex
        XCTAssertFalse(boutons.isEmpty, "\(ecran) : aucun bouton trouvé, le parcours ne prouve rien")
        for bouton in boutons where bouton.exists && bouton.isHittable {
            let libelle = bouton.label.trimmingCharacters(in: .whitespacesAndNewlines)
            XCTAssertFalse(
                libelle.isEmpty,
                "\(ecran) : un bouton sans libellé — VoiceOver annoncerait « bouton » et rien d'autre")

            // La hauteur, et non l'aire : un bouton large mais plat se rate.
            XCTAssertGreaterThanOrEqual(
                bouton.frame.height, 44,
                "\(ecran) : « \(libelle) » fait \(bouton.frame.height) points de haut, sous les 44 de la charte"
            )

            // Les capitales : une étiquette entière en majuscules (deux lettres
            // au moins, pour ne pas accuser « A+ » ni « OK »).
            let lettres = libelle.filter { $0.isLetter }
            if lettres.count > 2 {
                XCTAssertNotEqual(
                    libelle, libelle.localizedUppercase,
                    "\(ecran) : « \(libelle) » est tout en capitales, ce que la charte dys écarte")
            }
        }
    }

    func testLesEcransDeLEnfantSeLisentAuLecteurDEcran() throws {
        let app = launch()

        _ = waitFor(app, "ecran-qui-joue")
        controleLesBoutons(app, ecran: "qui joue")

        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")
        controleLesBoutons(app, ecran: "accueil de l'enfant")

        // Les réglages de l'enfant : l'écran neuf d'I6, et celui qui porte le
        // plus de contrôles — donc le plus exposé à un libellé oublié.
        let reglages = app.descendants(matching: .any)["bouton-reglages-enfant"]
        if reglages.exists {
            reglages.tap()
            _ = waitFor(app, "ecran-reglages-enfant")
            controleLesBoutons(app, ecran: "réglages de l'enfant")

            // La phrase d'exemple est un TEXTE, pas un bouton : elle doit être
            // lue, donc exister dans l'arbre.
            _ = waitFor(app, "exemple-de-lecture", 15)
        }
    }

    /**
     LES CRANS DU CONFORT SE DISENT EN MOTS, et non par le signe écrit dessus.

     « A− » à l'oreille ne veut rien dire : un lecteur d'écran l'épelle, ou le
     prononce « A moins ». Chaque cran porte donc un libellé d'accessibilité
     (`reading.size.smaller.label` → « Réduire le texte »), et ce test l'exige
     en parcourant TOUS les boutons de l'écran de réglages — plutôt qu'en
     cherchant un identifiant, parce que ce qu'on contrôle ici est ce que le
     système PRONONCE, pas ce que le code a nommé.
     */
    func testLesCransDuConfortSeDisentEnMots() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        let reglages = app.descendants(matching: .any)["bouton-reglages-enfant"]
        for _ in 0..<8 where !reglages.isHittable {
            app.swipeUp()
        }
        reglages.tap()
        _ = waitFor(app, "ecran-reglages-enfant")

        // Le panneau est plus haut que l'écran : on descend en relevant ce
        // qu'on croise, comme le ferait un enfant au doigt.
        var vus: [String] = []
        for _ in 0..<8 {
            vus.append(contentsOf: app.buttons.allElementsBoundByIndex.map { $0.label })
            app.swipeUp()
        }
        vus.append(contentsOf: app.buttons.allElementsBoundByIndex.map { $0.label })

        XCTAssertFalse(vus.isEmpty, "aucun bouton relevé : le parcours ne prouve rien")
        for libelle in vus {
            XCTAssertFalse(
                libelle == "A−" || libelle == "A+" || libelle == "A-",
                "un cran du confort est annoncé « \(libelle) » : le signe écrit sur le bouton n'est pas un mot"
            )
        }

        // Et la preuve POSITIVE : au moins un cran annoncé en toutes lettres.
        XCTAssertTrue(
            vus.contains { $0.contains("texte") || $0.contains("Réduire") || $0.contains("Agrandir") },
            "aucun libellé de cran en toutes lettres parmi : \(Set(vus).sorted())")
    }
}
