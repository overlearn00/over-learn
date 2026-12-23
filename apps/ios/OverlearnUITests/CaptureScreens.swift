import UIKit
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

    private func launch(emptyAccount: Bool = false, offline: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        // Le réglage de thème du parent, posé d'avance.
        app.launchArguments += ["-fr.overlearn.theme", scheme]
        if emptyAccount { app.launchArguments += ["-OLFakeOnboarding", "1"] }
        // Le simulateur n'a pas de mode avion : voir `TestBackend.isOffline`
        // pour ce que ce drapeau imite, et ce qu'il n'imite pas.
        if offline { app.launchArguments += ["-OLFakeOffline", "1"] }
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
    /// Écrit un relevé texte à côté des captures.
    ///
    /// Il existe parce qu'une capture d'écran ne peut pas tout prouver ici :
    /// le simulateur piloté par `xcodebuild` croit qu'un clavier matériel est
    /// branché, donc iOS ne DESSINE pas le pavé — alors qu'il l'expose bien à
    /// l'accessibilité. Ce que l'œil ne voit pas sur l'image, le relevé le
    /// nomme : le type du clavier monté, et la liste de ses touches.
    private func note(_ name: String, _ contents: String) {
        let file = folder.appendingPathComponent("\(name).txt")
        do { try Data(contents.utf8).write(to: file) } catch {
            XCTFail("relevé \(name) non écrit : \(error)")
        }
    }

    private func shoot(_ name: String) {
        let image = XCUIScreen.main.screenshot().pngRepresentation
        let file = folder.appendingPathComponent("\(name)-\(scheme).png")
        do { try image.write(to: file) } catch {
            XCTFail("capture \(name) non écrite : \(error)")
        }
    }

    // --------------------------------------- l'avatar, exigé et non pas espéré
    //
    // POURQUOI CES TRENTE LIGNES EXISTENT. Une capture a été livrée et revue sur
    // ce dépôt alors qu'elle montrait une roue de chargement sur fond vide :
    // « la marche est verte » voulait dire « le fichier a été écrit ». Une
    // marche de capture qui n'exige rien ne prouve rien, et c'est la deuxième
    // leçon du lot K.
    //
    // CE QUI NE SUFFISAIT PAS : chercher l'avatar dans l'arbre
    // d'accessibilité. Il est `accessibilityHidden(true)` à dessein — un prénom
    // suivi de « avatar, cheveux longs, casquette » serait pire que rien pour
    // un lecteur d'écran. XCUITest ne le voit donc pas, et c'est bien.
    //
    // CE QUI EST FAIT À LA PLACE : une sonde transparente, posée seulement sous
    // `-OLFakeBackend 1` (voir `ChildCards.swift`), dit QUELLE BRANCHE a été
    // prise et OÙ REGARDER. La preuve, elle, est lue sur les PIXELS de la
    // capture : un portrait composé peint plus de couleurs que le visage par défaut, un
    // écran qui charge en peint une.

    /// Les deux enfants du montage : Lina a composé son avatar, Noé non.
    private static let lina = "11111111-1111-1111-1111-111111111111"
    private static let noe = "22222222-2222-2222-2222-222222222222"

    /**
     LE NOMBRE DE COULEURS DISTINCTES dans le rectangle d'un élément.

     Les couleurs sont QUANTIFIÉES à huit niveaux par canal : sans cela,
     l'anticrénelage d'un seul cercle inventerait des dizaines de nuances et le
     compte ne voudrait plus rien dire. Avec, deux teintes voisines comptent pour
     une et seules des couleurs franchement différentes s'ajoutent.

     L'échelle de la capture est DÉDUITE et non supposée : `XCUIScreenshot` ne
     promet pas son facteur, et il n'est pas le même sur un iPhone à 3× et un
     iPad à 2×.
     */
    private func nombreDeCouleurs(
        _ app: XCUIApplication, dans element: XCUIElement,
        file: StaticString = #filePath, line: UInt = #line
    ) -> Int {
        guard let entiere = XCUIScreen.main.screenshot().image.cgImage else {
            XCTFail("capture illisible", file: file, line: line)
            return 0
        }
        let fenetre = app.windows.firstMatch.frame
        guard fenetre.width > 0 else {
            XCTFail("fenêtre de largeur nulle", file: file, line: line)
            return 0
        }
        let facteur = CGFloat(entiere.width) / fenetre.width
        let cadre = element.frame
        let zone = CGRect(
            x: (cadre.minX * facteur).rounded(.down),
            y: (cadre.minY * facteur).rounded(.down),
            width: (cadre.width * facteur).rounded(.down),
            height: (cadre.height * facteur).rounded(.down))
        guard zone.width >= 1, zone.height >= 1, let morceau = entiere.cropping(to: zone) else {
            XCTFail("rectangle vide pour \(element.identifier)", file: file, line: line)
            return 0
        }

        let largeur = morceau.width
        let hauteur = morceau.height
        var octets = [UInt8](repeating: 0, count: largeur * hauteur * 4)
        guard
            let contexte = octets.withUnsafeMutableBytes({ tampon in
                CGContext(
                    data: tampon.baseAddress, width: largeur, height: hauteur,
                    bitsPerComponent: 8, bytesPerRow: largeur * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            })
        else {
            XCTFail("contexte de lecture non créé", file: file, line: line)
            return 0
        }
        contexte.draw(
            morceau, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))

        var vues = Set<UInt16>()
        for pixel in stride(from: 0, to: octets.count, by: 4) {
            let r = UInt16(octets[pixel] >> 5)
            let v = UInt16(octets[pixel + 1] >> 5)
            let b = UInt16(octets[pixel + 2] >> 5)
            vues.insert(r << 6 | v << 3 | b)
        }
        return vues.count
    }

    /**
     L'ÉCRAN MONTRE BIEN UN AVATAR, ET LE VISAGE PAR DÉFAUT.

     Trois exigences, et chacune tombe sur un défaut différent :

       1. LA BRANCHE. `sonde-avatar-<Lina>` et `sonde-defaut-<Noé>` doivent exister
          toutes les deux. Un profil arrivé sans ses deux champs — migration non
          appliquée, décodeur cassé, second appel oublié — tomberait sur le défaut,
          et la première assertion échouerait au lieu de laisser passer une carte
          appauvrie qui ressemble à l'ancienne.
       2. LE DESSIN. Le rectangle de l'avatar doit porter plusieurs couleurs.
          Une roue de chargement, un fond vide ou un disque uni n'en portent pas
          assez : c'est la capture menteuse du 2026-12-08 qui échoue ici.
       3. LA DIFFÉRENCE. L'avatar doit porter STRICTEMENT PLUS de couleurs que le
          visage par défaut, au même endroit de la même capture. C'est l'assertion qui ne peut
          pas être satisfaite par accident : elle compare deux cartes du même
          écran, dans le même thème, à la même seconde — aucun seuil absolu à
          régler, et elle vaut en clair comme en sombre.

     Le relevé écrit les deux comptes à côté des captures, parce qu'un nombre
     qu'on peut relire vaut mieux qu'une assertion qu'on croit.
     */
    private func exigeLesDeuxAvatars(
        _ app: XCUIApplication, _ ecran: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let portrait = waitFor(app, "sonde-avatar-\(Self.lina)", 20, file: file, line: line)
        let defaut = waitFor(app, "sonde-defaut-\(Self.noe)", 20, file: file, line: line)

        let couleursDuPortrait = nombreDeCouleurs(app, dans: portrait, file: file, line: line)
        let couleursDuDefaut = nombreDeCouleurs(app, dans: defaut, file: file, line: line)

        XCTAssertGreaterThanOrEqual(
            couleursDuPortrait, 5,
            """
            \(ecran) : l'avatar de Lina ne porte que \(couleursDuPortrait) couleur(s). \
            Un portrait en peint au moins cinq (teint, contour, cheveux, tenue, fond) ; \
            un écran qui charge n'en peint qu'une.
            """,
            file: file, line: line)

        XCTAssertGreaterThan(
            couleursDuPortrait, couleursDuDefaut,
            """
            \(ecran) : l'avatar de Lina (\(couleursDuPortrait) couleurs) n'est pas plus \
            riche que le visage par défaut de Noé (\(couleursDuDefaut)). Les deux cartes se ressemblent \
            donc, et l'avatar n'est pas dessiné.
            """,
            file: file, line: line)

        note(
            "avatars-\(ecran)-\(scheme)",
            """
            Écran : \(ecran)   Thème : \(scheme)
            Lina (avatar composé) : \(couleursDuPortrait) couleurs distinctes, \
            cadre \(portrait.frame)
            Noé (sans avatar)     : \(couleursDuDefaut) couleurs distinctes, \
            cadre \(defaut.frame)

            Les couleurs sont quantifiées à huit niveaux par canal. Le compte de
            Lina doit être strictement supérieur à celui de Noé : c'est ce qui
            distingue un portrait composé du défaut, et un écran chargé d'un
            écran en attente.
            """)
    }

    /**
     LA MÊME EXIGENCE, ET LA COMPARAISON QUAND ELLE EST POSSIBLE.

     Dans l'espace parent, une carte porte en plus la dernière série, le compte
     de badges et un anneau par matière : les deux cartes sont hautes, et selon
     l'appareil la seconde peut être EN PARTIE SOUS LE BORD. Elle existe alors
     dans l'arbre d'accessibilité — qui ne s'arrête pas au cadre — mais son
     rectangle sort de l'image, et recadrer la capture dessus donnerait un
     compte de couleurs qui ne veut rien dire. Une assertion qui ne veut rien
     dire est pire que pas d'assertion.

     D'où la règle, qui n'invente rien : la BRANCHE des deux enfants est exigée
     toujours, le DESSIN du portrait est exigé toujours, et la COMPARAISON des
     deux n'est faite que si le rectangle du défaut tient ENTIÈREMENT dans la
     fenêtre. Le relevé dit laquelle des deux situations s'est présentée, pour
     qu'une revue sache ce qui a été vérifié ici et ce qui ne l'a pas été.

     Sur iPhone 17 Pro, les deux cartes tiennent et la comparaison a bien lieu :
     la première version de ce commentaire affirmait le contraire, et la capture
     la démentait.
     */
    private func exigeLAvatarDeLaPremiereCarte(
        _ app: XCUIApplication, _ ecran: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let portrait = waitFor(app, "sonde-avatar-\(Self.lina)", 20, file: file, line: line)
        let defaut = waitFor(app, "sonde-defaut-\(Self.noe)", 20, file: file, line: line)

        let couleurs = nombreDeCouleurs(app, dans: portrait, file: file, line: line)
        XCTAssertGreaterThanOrEqual(
            couleurs, 5,
            """
            \(ecran) : l'avatar de Lina ne porte que \(couleurs) couleur(s). \
            L'écran n'a donc pas fini de se dessiner, ou le portrait est un disque uni.
            """,
            file: file, line: line)

        let defautEntier = app.windows.firstMatch.frame.contains(defaut.frame)
        var ligneDuDefaut =
            "Noé (sans avatar)     : défaut présent dans l'arbre, rectangle hors du cadre "
            + "ici — pas de comparaison sur cet écran."
        if defautEntier {
            let couleursDuDefaut = nombreDeCouleurs(app, dans: defaut, file: file, line: line)
            XCTAssertGreaterThan(
                couleurs, couleursDuDefaut,
                """
                \(ecran) : l'avatar de Lina (\(couleurs) couleurs) n'est pas plus riche \
                que le visage par défaut de Noé (\(couleursDuDefaut)). L'avatar n'est donc pas dessiné.
                """,
                file: file, line: line)
            ligneDuDefaut =
                "Noé (sans avatar)     : \(couleursDuDefaut) couleurs distinctes, "
                + "cadre \(defaut.frame)"
        }

        note(
            "avatars-\(ecran)-\(scheme)",
            """
            Écran : \(ecran)   Thème : \(scheme)
            Lina (avatar composé) : \(couleurs) couleurs distinctes, cadre \(portrait.frame)
            \(ligneDuDefaut)

            Les couleurs sont quantifiées à huit niveaux par canal. La comparaison
            des deux n'a lieu que si le rectangle du défaut tient entièrement dans
            la fenêtre : sinon le recadrage sortirait de l'image, et le compte ne
            voudrait rien dire. Elle est faite en tout état de cause sur
            « Qui joue ? », où les deux cartes tiennent côte à côte.
            """)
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
        // L'ÉCRAN DOIT MONTRER LES DEUX CAS avant qu'on en garde une image :
        // l'avatar de Lina dessiné, le visage par défaut de Noé, et le premier plus riche
        // que le second.
        exigeLesDeuxAvatars(app, "qui-joue")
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
        exigeLAvatarDeLaPremiereCarte(app, "espace-parent")
        shoot("espace-parent")

        scrollTo(app, element(app, "lien-enfants"))
        element(app, "lien-enfants").tap()
        _ = waitFor(app, "ecran-enfants")
        shoot("liste-des-enfants")

        element(app, "lien-modifier-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-modifier-enfant")
        // UNE SEULE CAPTURE, PARCE QU'IL N'Y A QU'UN ÉCRAN.
        //
        // Il y en avait deux : « modifier-un-enfant », puis un `scrollTo` vers
        // le bouton de suppression et « supprimer-un-profil ». Les deux
        // fichiers étaient IDENTIQUES À L'OCTET PRÈS, dans les deux thèmes.
        //
        // La cause n'est pas une marche qui échoue : la « Zone sensible » et son
        // bouton ne sont pas un écran à part, c'est la moitié basse de
        // `ecran-modifier-enfant`. Sur l'appareil de référence, tout tient dans
        // un écran — `scrollTo` rend donc la main immédiatement (sa cible est
        // déjà atteignable) et la seconde prise rephotographie la première. Le
        // second nom promettait un écran qui n'existe pas.
        //
        // La capture qui reste montre les deux moitiés : le formulaire, puis la
        // zone sensible entière avec son avertissement, son champ de code et son
        // bouton. Rien n'est perdu — c'est la preuve qui est redevenue une.
        shoot("modifier-un-enfant")
        XCTAssertTrue(
            element(app, "bouton-supprimer-profil").exists,
            "la zone sensible doit être sur cette capture, pas sur une autre")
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

        /*
          LE FORMULAIRE EST REMPLI AVANT D'OUVRIR LA BOÎTE, et il faut le dire :
          depuis le défaut D2 (« on vérifie d'abord, on fait confirmer ensuite »),
          le bouton n'ouvre plus rien tant que la case n'est pas cochée, le mot
          pas recopié à la casse près et le code pas bien formé. Cette capture
          tapait le bouton sur un formulaire vide et attendait une boîte qui ne
          pouvait pas venir : elle échouait depuis ce correctif.

          Le mot attendu est le TEXTE de `settings.delete.keyword`, pas une
          constante de test : si Aïda le change en base, c'est ce que l'écran
          affiche qui change, et la capture suivra.
        */
        element(app, "case-definitif").tap()
        typeInto(app, element(app, "champ-mot-de-confirmation"), "SUPPRIMER")
        scrollTo(app, element(app, "champ-code-suppression-compte"))
        typeInto(app, element(app, "champ-code-suppression-compte"), "1234")
        scrollTo(app, element(app, "bouton-supprimer-compte"))
        shoot("supprimer-le-compte-formulaire-rempli")

        element(app, "bouton-supprimer-compte").tap()
        _ = waitFor(app, "confirmer-suppression-compte", 10)
        shoot("confirmation-de-suppression")
        element(app, "annuler-suppression-compte").tap()

        scrollTo(app, element(app, "lien-licences"))
        element(app, "lien-licences").tap()
        _ = waitFor(app, "ecran-licences")
        shoot("licences-des-polices")
    }

    // ------------------------------- les quatre corrections du lot du 2026-12-08
    //
    // ELLES NE SONT PAS DE LA DÉCORATION : la revue d'Ibrahima demande « la
    // preuve par l'observation, pas par le raisonnement » sur le clavier et le
    // remplissage automatique, et c'est la seule façon de la donner. Les
    // quatre sont prises sur le FAUX CLIENT (`-OLFakeBackend 1`) : les quatre
    // écrans sont derrière la connexion, et aucun agent ne tape un mot de
    // passe.

    /// C0 — « Me reconnecter maintenant » ramène à l'écran de connexion.
    ///
    /// Les deux captures sont le avant et le après d'UN SEUL appui. C'est tout
    /// le constat : l'écran ne bougeait pas.
    func testCaptureC0DeconnexionVisible() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typeInto(app, app.secureTextFields.element(boundBy: 0), "1234")
        element(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        scrollTo(app, element(app, "lien-reglages"))
        element(app, "lien-reglages").tap()
        _ = waitFor(app, "ecran-reglages")

        scrollTo(app, element(app, "bouton-reconnexion-fraiche"))
        shoot("c0-avant-reconnexion")
        element(app, "bouton-reconnexion-fraiche").tap()

        _ = waitFor(app, "ecran-connexion", 15)
        shoot("c0-apres-reconnexion")
    }

    /// C3 — un parent sans enfant atteint les Réglages et la suppression de
    /// compte. C'est l'exigence App Store 5.1.1(v), et c'était impossible.
    func testCaptureC3PremierEnfantNEstPasUneImpasse() throws {
        let app = launch(emptyAccount: true)

        // Consentement et code, pour atteindre « premier enfant » : c'est le
        // seul chemin, et c'est aussi celui d'un vrai parent.
        _ = waitFor(app, "ecran-consentement")
        app.switches.element(boundBy: 0).tap()
        app.switches.element(boundBy: 1).tap()
        scrollTo(app, element(app, "bouton-consentement"))
        element(app, "bouton-consentement").tap()

        _ = waitFor(app, "ecran-creation-code")
        let codes = app.secureTextFields
        XCTAssertTrue(codes.element(boundBy: 0).waitForExistence(timeout: 10))
        typeInto(app, codes.element(boundBy: 0), "1234")
        typeInto(app, codes.element(boundBy: 1), "1234")
        scrollTo(app, element(app, "bouton-enregistrer-code"))
        element(app, "bouton-enregistrer-code").tap()

        _ = waitFor(app, "ecran-premier-enfant")
        scrollTo(app, element(app, "bouton-espace-parent"))
        shoot("c3-premier-enfant-avec-sortie")

        // La sortie passe par `openParentArea()`, c'est-à-dire par la MÊME
        // porte que partout ailleurs — et donc par le même verrou. Ici elle
        // ne le montre pas, et c'est voulu : le parent vient de taper son
        // code à l'écran précédent, `createPin` a posé le drapeau de
        // déverrouillage, et lui redemander le code deux secondes plus tard
        // serait le défaut, pas la preuve. Le verrou sur cette surface est
        // capturé par `testCaptureC0DeconnexionVisible` et par
        // `testCaptureC1C2ClavierDuCodeSansRemplissage`.
        element(app, "bouton-espace-parent").tap()

        _ = waitFor(app, "ecran-espace-parent")
        shoot("c3-espace-parent-sans-enfant")

        scrollTo(app, element(app, "lien-reglages"))
        element(app, "lien-reglages").tap()
        _ = waitFor(app, "ecran-reglages")
        scrollTo(app, element(app, "bouton-supprimer-compte"))
        shoot("c3-suppression-de-compte-atteinte")
    }

    /// C1 + C2 — le clavier du champ de code, et ce qui n'est PAS au-dessus.
    ///
    /// La capture est de l'ÉCRAN ENTIER, clavier compris : c'est là que se lit
    /// ce qui compte. Le pavé numérique prouve C1 ; l'absence de rangée de
    /// suggestions et de touche de remplissage au-dessus du clavier prouve C2.
    /// Le champ est `isSecure`, donc iOS le traitait comme un mot de passe et
    /// proposait de l'enregistrer.
    func testCaptureC1C2ClavierDuCodeSansRemplissage() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")

        let code = waitFor(app, "champ-code")
        for _ in 0..<3 {
            code.tap()
            if app.keyboards.element.waitForExistence(timeout: 5) { break }
        }
        XCTAssertTrue(app.keyboards.element.exists, "le clavier n'est pas monté")
        shoot("c1-c2-clavier-du-code")

        // Le relevé, et c'est LUI la preuve de C1 et de C2.
        //
        // C1 : un pavé numérique monte des touches « 0 » à « 9 » et rien
        // d'autre ; un clavier de lettres monterait « a », « b », « espace »,
        // « Entrée ». La liste ci-dessous tranche sans interprétation.
        //
        // C2 : iOS pose ses affordances de remplissage DANS la barre du
        // clavier, comme des éléments d'accessibilité nommés — « Mots de
        // passe », « Passwords », « Depuis Messages », « From Messages »,
        // « AutoFill ». Leur absence de la liste est l'observation demandée.
        // On l'assène aussi comme une assertion, pour que la barrière tienne
        // sans relecture humaine.
        let clavier = app.keyboards.element
        let touches = clavier.buttons.allElementsBoundByIndex.map { bouton -> String in
            let libelle = bouton.label.isEmpty ? bouton.identifier : bouton.label
            return "  - " + libelle
        }
        // Un pavé logiciel monte des touches. Zéro touche veut dire qu'aucun
        // pavé n'est DESSINÉ : le simulateur a un clavier matériel branché, et
        // ce qu'XCUITest appelle alors « le clavier » est la barre de
        // raccourcis, vide. Le relevé doit le dire, sinon un résultat sans
        // interdit ressemble à une preuve alors qu'il n'y a rien eu à voir.
        let observationFaite = !touches.isEmpty
        let verdict =
            observationFaite
            ? "Observation faite : le pavé est monté et ses touches sont listées."
            : """
            OBSERVATION NON FAITE — ne pas lire ce relevé comme une preuve.

            Zéro touche : aucun clavier logiciel n'a été dessiné. Le simulateur
            piloté par xcodebuild a un clavier matériel branché, et sur cette
            machine (Xcode 27) il n'existe plus de Simulator.app pour le
            débrancher : l'application du simulateur est remplacée par
            DeviceHub, qui ne lit pas la préférence ConnectHardwareKeyboard du
            domaine com.apple.iphonesimulator.

            C1 (clavier numérique) et C2 (aucun remplissage) se vérifient donc
            à la main, geste 3 de docs/ios/i2-seconde-recette.md. Le test, lui,
            reste en place : le jour où il tourne là où un pavé se dessine, il
            liste les touches et refuse toute affordance de remplissage.
            """

        note(
            "c1-c2-releve-du-clavier",
            """
            Relevé pris pendant testCaptureC1C2ClavierDuCodeSansRemplissage.
            Écran : porte du code parental (champ-code, isSecure).

            Type de clavier monté : \(clavier.identifier)
            Nombre de touches : \(touches.count)

            \(verdict)

            Touches :
            \(touches.joined(separator: "\n"))
            """)

        let interdits = [
            "mot de passe", "mots de passe", "password", "passwords",
            "depuis messages", "from messages", "remplissage", "autofill",
            "code de vérification", "verification code",
        ]
        for bouton in clavier.buttons.allElementsBoundByIndex {
            let libelle = bouton.label.lowercased()
            for interdit in interdits where libelle.contains(interdit) {
                XCTFail(
                    "le clavier du code parental propose « \(bouton.label) » : "
                        + "le remplissage automatique est revenu (C2, ADR 0063)")
            }
        }

        // Un chiffre tapé, pour montrer le masquage ET que le pavé répond.
        code.typeText("1")
        shoot("c1-c2-clavier-du-code-un-chiffre")
    }

    /// C6 + C7 — un refus posé en haut d'une page défilée se voit quand même.
    ///
    /// Le geste est tout en bas (la carte de suppression d'un profil), la
    /// bannière tout en haut. Avant ce lot, le parent restait sur le bas de
    /// page et ne voyait rien : il concluait que son geste n'avait rien fait,
    /// et recommençait.
    func testCaptureC6RefusVisibleLaOuOnRegarde() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typeInto(app, app.secureTextFields.element(boundBy: 0), "1234")
        element(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        scrollTo(app, element(app, "lien-enfants"))
        element(app, "lien-enfants").tap()
        _ = waitFor(app, "ecran-enfants")
        element(app, "lien-modifier-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-modifier-enfant")

        // Le bas de la page, un code faux, et l'écran tel que le parent le voit
        // au moment où il appuie.
        scrollTo(app, element(app, "champ-code-suppression"))
        typeInto(app, element(app, "champ-code-suppression"), "9999")
        scrollTo(app, element(app, "bouton-supprimer-profil"))
        shoot("c6-avant-le-geste-bas-de-page")

        element(app, "bouton-supprimer-profil").tap()
        _ = waitFor(app, "confirmer-suppression-profil", 10)
        element(app, "confirmer-suppression-profil").tap()

        // Le refus arrive, et l'écran remonte jusqu'à lui.
        let message = waitFor(app, "message-erreur", 15)
        XCTAssertTrue(
            message.waitForExistence(timeout: 10), "le message de refus n'est pas apparu")
        shoot("c6-apres-le-refus-remonte")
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
        _ = waitFor(app, "ecran-accueil-enfant")
        shoot("accueil-enfant")
    }

    /**
     LA CARTE D'AIDE, telle qu'un enfant la trouve : depuis l'accueil, en un
     geste, sans code et sans question.
     */
    func testCapturesDeLAide() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "bouton-aide"))
        element(app, "bouton-aide").tap()
        _ = waitFor(app, "ecran-aide")
        _ = waitFor(app, "numero-119", 15)
        shoot("aide")
    }

    // ------------------------------------- le choix de matière et le positionnement

    /**
     CE QU'UN ENFANT VOIT QUAND IL CHOISIT LUI-MÊME.

     Trois états sur le même écran, et chacun vaut une capture : une matière
     jouable, une matière publiée mais vide pour ce niveau (elle est montrée,
     et elle le dit), et le test de positionnement, proposé dès qu'un exercice
     de ce type existe.

     La dernière capture est le test lui-même : une série de positionnement ne
     pose QUE des questions de ce type, et c'est ce que l'image prouve.
     */
    func testCapturesDuChoixDeMatiere() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        // Les pastilles « Mes matières » de l'accueil.
        scrollTo(app, element(app, "matiere-maths"))
        shoot("accueil-enfant-mes-matieres")

        // Une matière SANS exercice publié pour ce niveau : l'écran le dit.
        element(app, "matiere-maths").tap()
        _ = waitFor(app, "ecran-choix-matiere")
        _ = waitFor(app, "matiere-vide-maths", 20)
        shoot("choix-matiere-vide")

        // Retour, puis le français : jouable, et le test de positionnement
        // au-dessus.
        element(app, "bouton-retour-accueil").tap()
        _ = waitFor(app, "ecran-accueil-enfant")
        scrollTo(app, element(app, "matiere-francais"))
        element(app, "matiere-francais").tap()
        _ = waitFor(app, "ecran-choix-matiere")
        _ = waitFor(app, "bouton-commencer-francais", 20)
        shoot("choix-matiere")

        // LE TEST DE POSITIONNEMENT, et sa première question.
        element(app, "bouton-commencer-positionnement").tap()
        _ = waitFor(app, "ecran-serie")
        _ = waitFor(app, "consigne", 20)
        shoot("positionnement-question")

        element(app, "reponse-a").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        element(app, "bouton-suivant").tap()

        // L'écran de fin d'un positionnement dit ce qui NE CHANGE PAS.
        _ = waitFor(app, "positionnement-sans-effet", 20)
        shoot("positionnement-fin")
    }

    // ------------------------------------------------- la série de l'enfant (I3)

    /**
     LA SÉRIE, DU PREMIER ÉCRAN À L'ÉCRAN DE FIN.

     Six captures, et chacune montre un état que la revue ne peut pas déduire
     d'une autre : la question seule, un essai raté avec les essais restants et
     SANS explication, le retour sur la réponse où le verdict, la bonne réponse
     et l'explication arrivent ensemble, puis la fin avec ses chiffres.

     Elle tourne sur le FAUX CLIENT (`-OLFakeBackend 1`), qui imite ce que la
     base répondrait : trois questions, deux essais par question, réponses
     justes `b`, `a`, `c`. Les textes des réponses sont ceux du montage, donc la
     capture ne bouge pas d'un passage à l'autre.
     */
    func testCapturesDeLaSerie() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "bouton-commencer"))
        shoot("accueil-enfant-exercice-du-jour")
        element(app, "bouton-commencer").tap()

        // 1 — la question, avant tout geste.
        _ = waitFor(app, "ecran-serie")
        _ = waitFor(app, "consigne", 20)
        shoot("serie-question")

        // 2 — un essai raté : le message, les essais restants, et PAS
        // l'explication. C'est ce que la capture doit prouver.
        element(app, "reponse-a").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "essais-restants", 15)
        shoot("serie-essai-rate")

        // 3 — la bonne réponse : verdict, bonne réponse et explication, ensemble.
        element(app, "reponse-b").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        shoot("serie-retour-sur-la-reponse")

        // 4 — la deuxième question, pour montrer le compteur qui avance.
        element(app, "bouton-suivant").tap()
        _ = waitFor(app, "consigne", 15)
        shoot("serie-question-suivante")

        // 5 — on finit les deux questions restantes, bonnes réponses « a » puis
        // « c », pour atteindre l'écran de fin par le chemin ordinaire.
        element(app, "reponse-a").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        element(app, "bouton-suivant").tap()

        _ = waitFor(app, "consigne", 15)
        element(app, "reponse-c").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        shoot("serie-derniere-reponse")
        element(app, "bouton-suivant").tap()

        // 6 — la fin, avec les chiffres rendus par la base.
        _ = waitFor(app, "felicitations", 20)
        scrollTo(app, element(app, "bouton-retour-accueil"))
        shoot("serie-fin")

        // Et le retour : l'accueil montre « déjà fait aujourd'hui », parce que
        // la série a été close.
        element(app, "bouton-retour-accueil").tap()
        _ = waitFor(app, "ecran-accueil-enfant", 20)
        _ = waitFor(app, "pastille-deja-fait", 20)
        shoot("accueil-enfant-deja-fait")
    }

    // ------------------------------------------------- l'onglet « Cours » (I4)

    /**
     LA LECTURE, DE LA BIBLIOTHÈQUE À LA DERNIÈRE PAGE.

     Cinq captures, et chacune montre un état qu'aucune autre ne laisse deviner :
     la bibliothèque avec son avancement, un filtre APPLIQUÉ (la revue de la
     phase D du web avait trouvé qu'on ne le voyait pas), une leçon avec son
     étiquette de section, une page de texte, la même en plus grand et en police
     dys, puis la dernière page avec sa sortie.

     Elle tourne sur le FAUX CLIENT, qui imite ce que `child_library` et
     `resource_pages` répondraient : un texte de trois pages, une leçon de deux
     sections, et l'avancement RENDU par la base — jamais recompté dans l'écran.
     */
    func testCapturesDeLaLecture() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()

        // 1 — la bibliothèque : un texte et une leçon, avec leur avancement.
        _ = waitFor(app, "ecran-cours")
        _ = waitFor(app, "ressource-au-marche", 20)
        shoot("cours-bibliotheque")

        // 2 — un filtre appliqué, et qui SE VOIT : seules les leçons restent.
        element(app, "filtre-type-lesson").tap()
        _ = waitFor(app, "ressource-les-dizaines", 15)
        shoot("cours-filtre-lecons")

        // 3 — une leçon ouverte : l'étiquette de section vient de la base.
        element(app, "ressource-les-dizaines").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)
        shoot("lecture-lecon")

        // Retour, puis le texte thématique.
        element(app, "bouton-retour-cours").tap()
        _ = waitFor(app, "ecran-cours", 15)
        element(app, "filtre-type-tout").tap()
        _ = waitFor(app, "ressource-au-marche", 15)
        element(app, "ressource-au-marche").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)
        shoot("lecture-texte")

        // 4 — le confort : deux crans plus grand, et la police dys.
        element(app, "bouton-texte-plus-grand").tap()
        element(app, "bouton-texte-plus-grand").tap()
        element(app, "bouton-police-dys").tap()
        _ = waitFor(app, "panneau-texte", 15)
        shoot("lecture-confort")

        // 5 — la dernière page, et sa sortie. Le texte du montage a TROIS pages
        // et s'ouvre à la première : il faut deux gestes, pas un.
        for _ in 1...2 {
            scrollTo(app, element(app, "bouton-page-suivante"))
            element(app, "bouton-page-suivante").tap()
            _ = waitFor(app, "panneau-texte", 15)
        }
        scrollTo(app, element(app, "bouton-fin-lecture"))
        shoot("lecture-derniere-page")
    }

    // ----------------------------------- l'illustration de lecture (I8)

    /**
     L'ILLUSTRATION À L'ÉCRAN, ET SON ABSENCE — LES DEUX, DANS LE MÊME PARCOURS.

     Deux captures, et c'est leur PAIRE qui prouve quelque chose : une image
     seule ne dirait pas si l'écran sait se passer d'elle, et un écran sans
     image ne dirait pas si l'illustration arrive. Le montage donne une
     illustration au texte « Au marché » et aucune à la leçon « Les dizaines »,
     exactement pour que les deux cas soient atteignables sans dépendre de ce
     qu'Aïda a publié ce jour-là.

     La marche VÉRIFIE aussi, en plus de montrer : elle exige l'illustration sur
     le texte, et son absence sur la leçon. Une capture qui montrerait un écran
     vide passerait sans cela pour une preuve.
     */
    func testCapturesDeLIllustration() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()
        _ = waitFor(app, "ecran-cours")

        // 1 — UN TEXTE AVEC SON ILLUSTRATION, sous le titre.
        _ = waitFor(app, "ressource-au-marche", 20)
        element(app, "ressource-au-marche").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        // L'image est chargée APRÈS que le texte est à l'écran : on l'attend,
        // et c'est justement la preuve que la lecture ne l'attendait pas.
        XCTAssertTrue(
            waitFor(app, "illustration-ressource", 20).exists,
            "l'illustration du texte n'apparaît pas : la capture ne prouverait rien")
        shoot("i8-1-lecture-avec-illustration")

        // 2 — UNE RESSOURCE SANS ILLUSTRATION, et rien ne la remplace.
        element(app, "bouton-retour-cours").tap()
        _ = waitFor(app, "ecran-cours", 15)
        _ = waitFor(app, "ressource-les-dizaines", 15)
        element(app, "ressource-les-dizaines").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)
        XCTAssertFalse(
            app.images["illustration-ressource"].exists,
            "une ressource sans illustration ne doit rien afficher à sa place")
        XCTAssertFalse(
            app.otherElements["illustration-attente"].exists,
            "aucun tourniquet ne doit rester pour une image qui n'existe pas")
        shoot("i8-2-lecture-sans-illustration")
    }

    /**
     CE QUE L'ENFANT VOIT QUAND LE RÉSEAU MANQUE (lot I9).

     Un écran, deux choses à prouver : le message ne parle pas d'une opération
     qui « n'a pas abouti » comme si l'enfant avait raté quelque chose, et un
     bouton propose de redemander — un bouton, pas une boucle.

     CE QUE CETTE CAPTURE NE PROUVE PAS, et il faut le dire : le réseau n'est
     pas réellement coupé, parce que le simulateur ne sait pas le faire (voir
     `TestBackend.isOffline`). L'erreur est injectée à la frontière du
     transport ; tout le reste est du code de production. La distinction entre
     une panne et un refus est prouvée ailleurs, par
     `OfflineDistinctionTests` et `ReadingOfflineTests`, sur de vraies
     `URLError`.
     */
    func testCaptureHorsLigne() throws {
        let app = launch(offline: true)
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()
        _ = waitFor(app, "ecran-cours")

        // Le message, puis le bouton : l'un sans l'autre ne vaudrait rien.
        XCTAssertTrue(
            waitFor(app, "message-erreur", 20).exists,
            "aucun message : la capture ne montrerait pas l'état hors ligne")
        XCTAssertTrue(
            waitFor(app, "bouton-reessayer", 10).exists,
            "aucun bouton : l'enfant n'aurait aucun geste à faire")
        shoot("i9-1-cours-hors-ligne")
    }

    // ----------------------- progression, badges et avatar (I5)

    /**
     L'ACCUEIL AVEC SES RÉCOMPENSES, PUIS LES TROIS ÉCRANS QU'IL OUVRE.

     Chaque capture montre un état qu'aucune autre ne laisse deviner :

     - l'accueil avec l'avatar, sa bulle, la pastille de série et le rail des
       badges gagnés — la maquette d'Aïda, écran 1 ;
     - la progression : les trois chiffres, l'avancement par matière, et
       « À revoir » qui n'existe que si une question a résisté ;
     - les badges : un gagné (aplat) ET un à gagner (contour), sur la même
       image, parce que l'état ne doit pas se porter par la seule couleur ;
     - l'éditeur d'avatar, avec une pièce VERROUILLÉE et la condition qui
       l'ouvre — c'est la base qui refuse, l'écran ne fait que le dire.

     Elle tourne sur le FAUX CLIENT : `child_metrics`, `child_to_review`,
     `child_badges`, `avatar_items` et `avatar_message_today` répondent ce que
     la base répondrait. Aucun badge n'est gagné par l'application.
     */
    func testCapturesDesRecompenses() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()

        // 1 — l'accueil : avatar, bulle, série, badges.
        _ = waitFor(app, "ecran-accueil-enfant")
        _ = waitFor(app, "panneau-avatar", 20)
        shoot("accueil-enfant-recompenses")

        // 2 — la progression.
        scrollTo(app, element(app, "onglet-progress"))
        element(app, "onglet-progress").tap()
        _ = waitFor(app, "ecran-progres", 20)
        _ = waitFor(app, "matiere-progres-francais", 20)
        shoot("progres")
        scrollTo(app, element(app, "a-revoir-ex-3"))
        shoot("progres-a-revoir")
        element(app, "bouton-retour").tap()

        // 3 — les badges, les deux états sur la même image.
        _ = waitFor(app, "ecran-accueil-enfant", 20)
        scrollTo(app, element(app, "bouton-badges"))
        element(app, "bouton-badges").tap()
        _ = waitFor(app, "ecran-badges", 20)
        _ = waitFor(app, "badge-premier-exercice", 20)
        shoot("badges")
        element(app, "bouton-retour").tap()

        // 4 — l'éditeur d'avatar, et la pièce que la base garde fermée.
        _ = waitFor(app, "ecran-accueil-enfant", 20)
        scrollTo(app, element(app, "bouton-avatar"))
        element(app, "bouton-avatar").tap()
        _ = waitFor(app, "ecran-avatar", 20)
        _ = waitFor(app, "apercu-avatar", 20)
        shoot("avatar-editeur")
        scrollTo(app, element(app, "piece-medaille"))
        shoot("avatar-piece-verrouillee")

        // 5 — une pièce changée, et l'aperçu qui suit AVANT l'enregistrement :
        // l'enfant voit ce qu'il choisit, et la base garde le dernier mot.
        element(app, "piece-cheveux-tresses").tap()
        scrollTo(app, element(app, "apercu-avatar"))
        shoot("avatar-apercu-change")
        scrollTo(app, element(app, "bouton-enregistrer-avatar"))
        element(app, "bouton-enregistrer-avatar").tap()
        _ = waitFor(app, "message-succes", 20)
        shoot("avatar-enregistre")
    }

    /**
     LE PONT ENTRE LA LECTURE ET L'ENTRAÎNEMENT.

     Deux captures, et la seconde est la preuve : la dernière page d'un texte
     qui PORTE des questions montre « Passer aux questions » en corail, et
     « Retour aux cours » passe au contour. Un appui, et la série s'ouvre sur la
     question de ce texte — c'est ce que I4 avait laissé de côté.

     La leçon, elle, n'a pas de questions rattachées : sa dernière page garde
     « Retour aux cours » en corail, et aucun bouton ne promet des questions qui
     n'existent pas. C'est la capture `lecture-derniere-page` de la suite de la
     lecture qui le montre.
     */
    func testCaptureLePontVersLesQuestions() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()
        _ = waitFor(app, "ecran-cours", 20)
        element(app, "ressource-au-marche").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)

        // Le texte du montage a TROIS pages et s'ouvre à la première.
        for _ in 1...2 {
            scrollTo(app, element(app, "bouton-page-suivante"))
            element(app, "bouton-page-suivante").tap()
            _ = waitFor(app, "panneau-texte", 15)
        }
        scrollTo(app, element(app, "bouton-passer-aux-questions"))
        shoot("lecture-passer-aux-questions")

        // Et l'appui ouvre la série, rattachée au texte.
        element(app, "bouton-passer-aux-questions").tap()
        _ = waitFor(app, "consigne", 20)
        shoot("serie-depuis-un-texte")
    }

    /**
     LES QUATRE ÉCRANS D'I6, VUS PLUTÔT QUE DÉCLARÉS.

     Un test qui vérifie qu'un bouton existe ne dit rien de ce que l'enfant voit
     quand il l'atteint. Ces captures-là sont la preuve que « Reprendre », la
     relecture, les réglages de l'enfant et les badges de fin de série se
     dessinent — en clair comme en sombre, puisque le script les prend deux fois.
     */
    func testCapturesDesApportsDI6() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        // 1 — « Reprendre » sur l'accueil : le montage rend des lectures
        // commencées et non finies, donc la section porte des cartes.
        scrollTo(app, element(app, "reprendre-au-marche"))
        shoot("accueil-reprendre")

        // 2 — les réglages de l'enfant, atteints SANS le code parental.
        scrollTo(app, element(app, "bouton-reglages-enfant"))
        element(app, "bouton-reglages-enfant").tap()
        _ = waitFor(app, "ecran-reglages-enfant", 20)
        _ = waitFor(app, "exemple-de-lecture", 15)
        shoot("reglages-enfant")

        // 3 — la relecture depuis une question. L'EXERCICE DU JOUR NE CONVIENT
        // PAS : ses questions ne portent pas de texte, donc le bouton n'a rien
        // à rouvrir. On passe par le pont — un texte lu jusqu'au bout, puis
        // « Passer aux questions » —, qui est précisément le cas où un enfant
        // veut revoir ce qu'il vient de lire.
        element(app, "bouton-retour-accueil").tap()
        _ = waitFor(app, "ecran-accueil-enfant", 20)
        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()
        _ = waitFor(app, "ecran-cours", 20)
        element(app, "ressource-au-marche").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)
        for _ in 1...2 {
            scrollTo(app, element(app, "bouton-page-suivante"))
            element(app, "bouton-page-suivante").tap()
            _ = waitFor(app, "panneau-texte", 15)
        }
        scrollTo(app, element(app, "bouton-passer-aux-questions"))
        element(app, "bouton-passer-aux-questions").tap()
        _ = waitFor(app, "consigne", 20)

        // LA PREMIÈRE QUESTION N'EST PAS CELLE QU'ON CHERCHE : la série
        // commence par une reformulation, qui ne porte aucun texte — et c'est
        // juste, puisqu'il n'y a rien à relire. On la règle pour atteindre la
        // compréhension, qui, elle, est rattachée à « Au marché ».
        if !element(app, "bouton-relire-le-texte").waitForExistence(timeout: 3) {
            element(app, "reponse-b").tap()
            element(app, "bouton-valider-reponse").tap()
            _ = waitFor(app, "verdict", 15)
            element(app, "bouton-suivant").tap()
            _ = waitFor(app, "consigne", 15)
        }

        scrollTo(app, element(app, "bouton-relire-le-texte"))
        shoot("serie-bouton-relire")
        element(app, "bouton-relire-le-texte").tap()
        // ON ATTEND LE BOUTON DE RETOUR, et non un identifiant d'écran : quand
        // le texte s'ouvre, c'est le LECTEUR qui se dessine (`ecran-lecture`),
        // et `ecran-relecture` n'est que l'écran de refus. Le bouton « Revenir
        // aux questions », lui, n'existe que dans ce détour-là.
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "bouton-revenir-aux-questions", 15)
        shoot("relecture-revenir-aux-questions")

        // ET LE RETOUR RAMÈNE À LA SÉRIE, qui n'a pas bougé.
        element(app, "bouton-revenir-aux-questions").tap()
        _ = waitFor(app, "consigne", 20)
    }

    // ------------------------------------------- les captures de la fiche (I7)

    /**
     LES CINQ ÉCRANS DE LA FICHE APP STORE.

     Pas un parcours de recette : une vitrine. Un parent qui lit la fiche doit
     comprendre en cinq images ce que son enfant fera — on choisit donc un
     écran par promesse, et on les prend sur l'appareil que la fiche exige
     (iPhone 6,9 pouces et iPad 13 pouces, `OL_SIMULATEUR`).

     Elles tournent sur le FAUX CLIENT : aucune donnée d'un enfant réel ne peut
     se retrouver sur une page publique, et le contenu montré est le même à
     chaque prise, donc une capture se refait à l'identique.
     */
    func testCapturesDeLaFiche() throws {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")

        // 1 — « qui joue ? » : la première chose qu'on voit, et elle dit déjà
        // qu'un compte porte plusieurs enfants.
        shoot("fiche-1-qui-joue")

        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant", 20)

        // 2 — l'accueil de l'enfant : l'exercice du jour, la série en cours.
        scrollTo(app, element(app, "bouton-commencer"))
        shoot("fiche-2-accueil-enfant")

        // 3 — une question, avec son choix de réponses.
        element(app, "bouton-commencer").tap()
        _ = waitFor(app, "ecran-serie", 20)
        _ = waitFor(app, "consigne", 20)
        shoot("fiche-3-une-question")

        // 4 — LE RETOUR SUR LA RÉPONSE, qui est le cœur du produit : une
        // réponse juste ne se contente pas d'un vert, elle s'explique.
        element(app, "reponse-b").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        shoot("fiche-4-l-explication")

        // 5 — la lecture, l'autre moitié de l'application : un texte paginé,
        // avec ses réglages de confort.
        // On finit la série plutôt que de l'abandonner : il n'y a pas de sortie
        // au milieu, et c'est voulu — un enfant qui a commencé va au bout.
        element(app, "bouton-suivant").tap()
        _ = waitFor(app, "consigne", 15)
        element(app, "reponse-a").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        element(app, "bouton-suivant").tap()
        _ = waitFor(app, "consigne", 15)
        element(app, "reponse-c").tap()
        element(app, "bouton-valider-reponse").tap()
        _ = waitFor(app, "verdict", 15)
        element(app, "bouton-suivant").tap()
        _ = waitFor(app, "felicitations", 20)
        scrollTo(app, element(app, "bouton-retour-accueil"))
        element(app, "bouton-retour-accueil").tap()
        _ = waitFor(app, "ecran-accueil-enfant", 20)
        scrollTo(app, element(app, "onglet-courses"))
        element(app, "onglet-courses").tap()
        _ = waitFor(app, "ecran-cours", 20)
        element(app, "ressource-au-marche").tap()
        _ = waitFor(app, "ecran-lecture", 20)
        _ = waitFor(app, "panneau-texte", 15)
        shoot("fiche-5-la-lecture")
    }
}
