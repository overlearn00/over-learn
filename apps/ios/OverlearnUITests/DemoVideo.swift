import XCTest

/**
 LA MARCHE FILMÉE — UNE DÉMONSTRATION, PAS UNE TRACE D'EXÉCUTION.

 Ce fichier existe pour une seule raison : montrer l'application à quelqu'un
 qui ne l'a jamais vue tourner. Il traverse le produit d'un bout à l'autre —
 arrivée, consentement, premier enfant, « qui joue ? », une lecture, un
 exercice AVEC SON EXPLICATION, les réglages de l'enfant, l'espace parent —
 pendant que `scripts/demo-video-ios.sh` enregistre l'écran.

 CE QUI SÉPARE CE FICHIER DE `CaptureScreens`, ET C'EST TOUT LE SUJET.

 Une marche de capture va VITE : elle attend le strict nécessaire, prend son
 image, passe. Un humain, lui, lit. Un écran que personne n'a le temps de lire
 n'a pas été montré. Donc ici, et contrairement à tout le reste de cette suite :

   - CHAQUE ÉCRAN RESPIRE. Les pauses sont comptées en secondes de lecture, pas
     en millisecondes de réponse, et elles sont volontaires — ce ne sont pas des
     `sleep` posés pour contourner une attente mal écrite. Les attentes, elles,
     restent des `waitForExistence`.
   - LES GESTES SONT LENTS. Un défilement de lecture est un `press … thenDragTo`
     à vitesse `.slow`, qui ressemble à un pouce ; `swipeUp()` ressemble à un
     script qui déroule.
   - UN TEMPS APRÈS CHAQUE TRANSITION, pour que l'œil rattrape l'écran.

 LE RYTHME SE RÈGLE SANS RECOMPILER. `OL_DEMO_RYTHME` multiplie toutes les
 pauses : la durée visée est une fourchette (1 min 45 – 2 min 15), et la seule
 façon honnête de la tenir est de mesurer la vidéo puis de rejouer la marche
 avec un autre facteur, sur le même binaire (`test-without-building`).

 CE TEST NE PROUVE RIEN ET NE DOIT RIEN PROUVER. Il n'y a pas d'assertion sur
 le contenu : la Recette ne publie qu'en Quatrième, et ce que la base rend ce
 soir-là n'est pas notre affaire. Les seuls `XCTAssert` sont ceux SANS LESQUELS
 LA MARCHE S'ARRÊTERAIT AU MILIEU — un écran qui ne vient pas. Un échec dit
 lequel, pour que la vidéo ratée se diagnostique sans la regarder.

 IL EST IGNORÉ PAR DÉFAUT (`OL_DEMO=1`), comme les captures : il ne ralentit ni
 la CI ni une exécution locale.

 AUCUN IDENTIFIANT ICI. L'adresse, le mot de passe et le code parental arrivent
 par l'environnement du lanceur, tirés au hasard par le script et perdus avec
 lui (ADR 0065). Rien n'est écrit en dur, rien n'est journalisé, et le compte
 est effacé par le script — même si la marche échoue.
 */
final class DemoVideo: XCTestCase {
    private var rythme: TimeInterval = 1
    private var adresse = ""
    private var motDePasse = ""
    private var code = ""
    private var prenom = "Lina"
    private var niveau = "Quatrième"
    private var adresseDeLaBase = ""
    private var clePubliable = ""

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["OL_DEMO"] == "1", "marche filmée demandée par OL_DEMO=1 seulement")
        continueAfterFailure = false

        rythme = TimeInterval(env["OL_DEMO_RYTHME"] ?? "1") ?? 1
        adresse = env["OL_DEMO_EMAIL"] ?? ""
        motDePasse = env["OL_DEMO_PASSWORD"] ?? ""
        code = env["OL_DEMO_PIN"] ?? ""
        prenom = env["OL_DEMO_PRENOM"] ?? prenom
        niveau = env["OL_DEMO_NIVEAU"] ?? niveau
        adresseDeLaBase = env["OL_DEMO_URL"] ?? ""
        clePubliable = env["OL_DEMO_CLE"] ?? ""

        // Un manque est une erreur, jamais un saut : sans l'un des trois, la
        // marche s'arrêterait à l'écran suivant sans dire pourquoi.
        XCTAssertFalse(adresse.isEmpty, "OL_DEMO_EMAIL manque")
        XCTAssertFalse(motDePasse.isEmpty, "OL_DEMO_PASSWORD manque")
        XCTAssertFalse(code.isEmpty, "OL_DEMO_PIN manque")
    }

    // ------------------------------------------------------------------- outils

    /// Une pause de LECTURE, mise à l'échelle du rythme demandé.
    private func respire(_ secondes: TimeInterval) {
        Thread.sleep(forTimeInterval: secondes * rythme)
    }

    /**
     LE MARQUEUR QUE LE SCRIPT LIT POUR DÉCOUPER LA VIDÉO.

     L'enregistrement commence AVANT le test (le lanceur s'installe, l'écran
     montre encore le bureau d'iOS) et finit APRÈS. Le script horodate chaque
     ligne de la sortie de `xcodebuild` ; ces deux marqueurs lui donnent les
     bornes du film, au lieu de lui faire deviner une avance fixe qui change
     avec la machine et l'état du cache.

     `print`, et non `NSLog` : la sortie standard du lanceur est relayée par
     `xcodebuild`, le journal système ne l'est pas.
     */
    private func marqueur(_ nom: String) {
        print("OL-DEMO-MARQUEUR \(nom)")
        fflush(stdout)
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func attends(
        _ app: XCUIApplication, _ identifier: String, _ secondes: TimeInterval = 30,
        file: StaticString = #filePath, line: UInt = #line
    ) -> XCUIElement {
        let trouve = element(app, identifier)
        XCTAssertTrue(
            trouve.waitForExistence(timeout: secondes),
            "\(identifier) n'apparaît pas : la marche s'arrête là",
            file: file, line: line)
        return trouve
    }

    /// Le premier élément dont l'identifiant commence par ce préfixe.
    ///
    /// Le contenu de la Recette n'est pas connu d'avance : la ressource de
    /// lecture et les réponses d'un exercice portent des identifiants tirés de
    /// la base. On les cherche par leur FORME, et non par une valeur écrite ici
    /// qui mentirait dès qu'Aïda publie autre chose.
    private func premier(_ app: XCUIApplication, prefixe: String, _ secondes: TimeInterval = 30)
        -> XCUIElement?
    {
        let predicat = NSPredicate(format: "identifier BEGINSWITH %@", prefixe)
        let liste = app.descendants(matching: .any).matching(predicat)
        let fin = Date().addingTimeInterval(secondes)
        while Date() < fin {
            if liste.count > 0 {
                let candidat = liste.element(boundBy: 0)
                if candidat.exists { return candidat }
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return nil
    }

    /// Tous les éléments dont l'identifiant commence par ce préfixe.
    private func tous(_ app: XCUIApplication, prefixe: String) -> [XCUIElement] {
        let predicat = NSPredicate(format: "identifier BEGINSWITH %@", prefixe)
        let liste = app.descendants(matching: .any).matching(predicat)
        return (0..<liste.count).map { liste.element(boundBy: $0) }
    }

    /**
     UN DÉFILEMENT QUI RESSEMBLE À QUELQU'UN QUI LIT.

     `swipeUp()` jette la page : elle part, rebondit, et l'œil n'a rien suivi.
     Un appui suivi d'un glissement lent, puis d'un temps d'arrêt avant le
     relâchement, déplace le texte à vitesse de lecture et ne lance aucune
     inertie — c'est le geste d'un pouce, pas celui d'un script.
     */
    private func defile(_ app: XCUIApplication, _ fraction: CGFloat = 0.3) {
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
        let arrivee = app.coordinate(
            withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72 - fraction))
        depart.press(
            forDuration: 0.2, thenDragTo: arrivee, withVelocity: .slow,
            thenHoldForDuration: 0.5)
    }

    /// Amène une cible à portée, sans brusquerie.
    private func amene(_ app: XCUIApplication, _ cible: XCUIElement, essais: Int = 6) {
        for _ in 0..<essais {
            if cible.exists && cible.isHittable { return }
            defile(app, 0.25)
            respire(0.3)
        }
    }

    /**
     ÉCARTER LA BOÎTE D'iOS, QUI N'EST PAS DANS NOTRE APPLICATION.

     RELEVÉ LE 2026-12-10, SUR LA VIDÉO ELLE-MÊME. Après la connexion, iOS pose
     « Enregistrer le mot de passe ? » par-dessus l'écran de consentement — le
     champ de mot de passe déclare le remplissage automatique, et c'est voulu
     (`SignInView` : « le gestionnaire de mots de passe a le droit de travailler
     ici »). La boîte a avalé le tapotement de la seconde case, et l'écran a dit
     ce qu'il devait dire : « Les deux cases doivent être cochées pour
     continuer. » La marche, elle, attendait l'écran suivant.

     Elle appartient à SpringBoard, pas à l'application : `app.buttons` ne la
     voit pas. On la cherche donc là où elle est. « Plus tard » et non
     « Enregistrer » : rien de ce compte éphémère ne doit survivre à la session,
     pas même dans le Trousseau du simulateur.

     Les libellés anglais sont là parce que la langue de l'appareil n'est pas
     celle qu'on force dans l'application : un simulateur en anglais poserait la
     même boîte dans sa langue.
     */
    private func ecarteLaBoiteDuSysteme(_ delai: TimeInterval = 4) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for libelle in ["Plus tard", "Not Now", "Pas maintenant", "Later"] {
            let bouton = springboard.buttons[libelle].firstMatch
            if bouton.waitForExistence(timeout: delai) {
                bouton.tap()
                respire(0.8)
                return
            }
        }
    }

    /**
     COCHER, ET VÉRIFIER QUE C'EST COCHÉ.

     Un `tap()` qui n'atteint pas sa cible ne dit rien : il réussit. Le seul
     constat qui vaille est la VALEUR de l'interrupteur après le geste — « 1 »
     quand il est mis. Trois essais, puis on laisse la marche échouer là où le
     défaut est, et non trois écrans plus loin.
     */
    private func coche(_ interrupteur: XCUIElement, _ quoi: String) {
        for _ in 0..<3 {
            if (interrupteur.value as? String) == "1" { return }
            interrupteur.tap()
            respire(0.6)
        }
        XCTAssertEqual(
            interrupteur.value as? String, "1", "la case « \(quoi) » ne se coche pas")
    }

    private func tape(_ app: XCUIApplication, _ champ: XCUIElement, _ texte: String) {
        for _ in 0..<3 {
            champ.tap()
            if app.keyboards.element.waitForExistence(timeout: 5) { break }
        }
        champ.typeText(texte)
    }

    // --------------------------------------------------------------- la marche

    func testLaMarcheFilmee() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]

        /*
         LA BASE EST DÉSIGNÉE AU LANCEMENT, ET LA CLÉ N'EST ÉCRITE NULLE PART.

         L'application lit `OLSupabaseURL` et `OLSupabasePublishableKey` dans son
         `Info.plist`, alimentés par l'`xcconfig`. Or `Local.xcconfig` vit hors du
         dépôt : il manquait sur cette machine le 2026-12-10, et son champ de clé
         reste VOLONTAIREMENT VIDE — un fichier où un humain colle une clé est
         exactement celui qu'on retrouve un mois plus tard avec une clé dedans.

         `OverlearnConfig.fromBundle` écoute, EN DEBUG SEULEMENT, un
         remplacement par `UserDefaults`, donc par les arguments de lancement, et
         il passe AVANT l'`Info.plist` (une valeur vide y compte pour absente).
         Son propre commentaire dit que ce chemin existe pour la suite XCUITest :
         c'est celui-ci. En Release la porte est fermée, et une application
         installée ne peut pas être pointée ailleurs.

         La clé arrive donc du script, qui la demande à Supabase au moment où il
         en a besoin et la jette avec son processus. Elle est PUBLIABLE — elle
         voyage dans chaque binaire installé — et ne touche aucun fichier.
         */
        XCTAssertFalse(adresseDeLaBase.isEmpty, "OL_DEMO_URL manque")
        XCTAssertFalse(clePubliable.isEmpty, "OL_DEMO_CLE manque")
        app.launchArguments += [
            "-OLSupabaseURL", adresseDeLaBase,
            "-OLSupabasePublishableKey", clePubliable,
        ]
        app.launch()

        // ------------------------------------------------- 1. l'arrivée
        //
        // L'ÉCRAN DE CONNEXION EST LA PREMIÈRE CHOSE QU'UN PARENT VOIT, et la
        // marche y tape elle-même : la connexion automatique de recette
        // (`RecetteAutoSignIn`) irait trop vite pour qu'on voie l'écran.
        _ = attends(app, "ecran-connexion", 40)
        marqueur("debut")
        respire(3)

        tape(app, app.textFields.element(boundBy: 0), adresse)
        respire(1)
        tape(app, app.secureTextFields.element(boundBy: 0), motDePasse)
        respire(1.2)
        element(app, "bouton-connexion").tap()
        respire(1.5)
        // iOS propose d'enregistrer le mot de passe : la boîte se pose par
        // -dessus l'écran suivant et mange le premier geste qu'on y fait.
        ecarteLaBoiteDuSysteme()

        // ------------------------------------------------- 2. le consentement
        _ = attends(app, "ecran-consentement", 40)
        respire(3.5)
        coche(app.switches.element(boundBy: 0), "conditions générales")
        respire(0.9)
        coche(app.switches.element(boundBy: 1), "politique de confidentialité")
        respire(1.2)
        let consentement = element(app, "bouton-consentement")
        amene(app, consentement)
        consentement.tap()
        respire(1.2)

        // ------------------------------------------------- 3. le code parental
        _ = attends(app, "ecran-creation-code")
        respire(2.5)
        let codes = app.secureTextFields
        XCTAssertTrue(codes.element(boundBy: 0).waitForExistence(timeout: 10))
        tape(app, codes.element(boundBy: 0), code)
        respire(0.7)
        tape(app, codes.element(boundBy: 1), code)
        respire(1)
        let enregistreLeCode = element(app, "bouton-enregistrer-code")
        amene(app, enregistreLeCode)
        enregistreLeCode.tap()
        respire(1.2)
        // Le code est tapé dans deux champs sécurisés : iOS peut proposer de
        // l'enregistrer, lui aussi.
        ecarteLaBoiteDuSysteme(2)

        // ------------------------------------------------- 4. le premier enfant
        //
        // DEUX CHAMPS, ET RIEN D'AUTRE : le prénom et le niveau. C'est une
        // promesse du produit, et elle se lit à l'écran — raison pour laquelle
        // cet écran a droit à une pause plus longue que sa taille ne le
        // suggère.
        _ = attends(app, "ecran-premier-enfant")
        respire(3.5)
        tape(app, element(app, "champ-prenom"), prenom)
        respire(1.2)

        // Le menu du niveau : on l'ouvre, on laisse voir la liste, on choisit.
        element(app, "choix-niveau").tap()
        respire(1.6)
        let option = app.buttons[niveau].firstMatch
        if option.waitForExistence(timeout: 8) {
            option.tap()
        } else {
            let texte = app.staticTexts[niveau].firstMatch
            XCTAssertTrue(
                texte.waitForExistence(timeout: 5),
                "le niveau « \(niveau) » n'est pas dans la liste rendue par la base")
            texte.tap()
        }
        respire(1.6)
        let enregistreLEnfant = element(app, "bouton-enregistrer")
        amene(app, enregistreLEnfant)
        enregistreLEnfant.tap()
        respire(1.2)

        // ------------------------------------------------- 5. qui joue ?
        _ = attends(app, "ecran-qui-joue", 40)
        respire(3.2)
        guard let profil = premier(app, prefixe: "profil-") else {
            return XCTFail("aucune carte de profil sur « qui joue ? »")
        }
        profil.tap()
        respire(1.2)

        // ------------------------------------------------- 6. l'accueil enfant
        _ = attends(app, "ecran-accueil-enfant", 40)
        respire(3.5)
        defile(app, 0.3)
        respire(2.5)

        // ------------------------------------------------- 7. une lecture
        let cours = element(app, "bouton-cours")
        amene(app, cours)
        cours.tap()
        _ = attends(app, "ecran-cours", 40)
        respire(3.5)

        guard let ressource = premier(app, prefixe: "ressource-", 30) else {
            return XCTFail(
                "la bibliothèque ne rend aucune ressource : rien n'est publié pour ce niveau")
        }
        ressource.tap()
        _ = attends(app, "ecran-lecture", 40)
        _ = attends(app, "panneau-texte", 30)
        respire(4)
        defile(app, 0.28)
        respire(2.5)

        let pageSuivante = element(app, "bouton-page-suivante")
        if pageSuivante.exists || pageSuivante.waitForExistence(timeout: 5) {
            amene(app, pageSuivante)
            pageSuivante.tap()
            _ = attends(app, "panneau-texte", 30)
            respire(4)
        }

        let retourCours = element(app, "bouton-retour-cours")
        amene(app, retourCours)
        retourCours.tap()
        _ = attends(app, "ecran-cours", 30)
        respire(1.8)
        let retourAccueil = element(app, "bouton-retour-accueil")
        amene(app, retourAccueil)
        retourAccueil.tap()
        _ = attends(app, "ecran-accueil-enfant", 30)
        respire(1.2)

        // ------------------------------------------------- 8. les réglages
        //
        // LA LISIBILITÉ DYS EST UNE DÉCISION DE CHARTE, pas un détail d'écran :
        // la taille du texte et le thème sombre ont droit au temps qu'il faut
        // pour qu'on voie la phrase d'exemple changer sous le réglage.
        let reglages = element(app, "bouton-reglages-enfant")
        amene(app, reglages)
        reglages.tap()
        _ = attends(app, "ecran-reglages-enfant", 30)
        respire(2.8)

        // LE CRAN DE TAILLE NE SE TROUVE PAS PAR SON IDENTIFIANT, ET LE DÉPÔT
        // LE SAVAIT DÉJÀ.
        //
        // Deux erreurs successives ici, le 2026-12-10. La première : j'ai visé
        // `bouton-texte-plus-grand`, qui existe — mais dans le LECTEUR
        // (`ReadingView`, la barre du haut), pas sur cet écran. Mon contrôle
        // d'identifiants demandait seulement « cette chaîne existe-t-elle
        // quelque part dans l'application ? » : il a dit 39 sur 39, et envoyé
        // la marche sur un bouton situé trois écrans plus loin.
        //
        // La seconde : `bouton-taille-plus` est le bon nom (`ComfortPanel`,
        // « un réglage, deux boutons »), le bouton est bien à l'écran — la
        // vidéo de diagnostic le montre, « Taille du texte », A− A+ — et la
        // requête ne le trouve pas davantage. Le panneau entier porte
        // `.accessibilityIdentifier("confort-de-lecture")` sur sa carte, et
        // c'est cet identifiant-là que l'arbre rend pour ses boutons.
        //
        // `AccessibiliteUITests` l'avait écrit avant moi, dans son propre
        // commentaire : il parcourt cet écran EN RELEVANT LES LIBELLÉS,
        // « plutôt qu'en cherchant un identifiant ». On fait pareil, par rang :
        // le premier cran de la carte est la taille du texte, et dans un cran
        // le moins précède le plus — donc le second bouton de la carte. Le nom
        // est tout de même essayé d'abord : si l'arbre change, la marche
        // reprend le chemin propre sans qu'on y touche.
        //
        // Le relevé part dans le journal : la prochaine session qui butera ici
        // lira ce que l'arbre contenait vraiment, au lieu de le deviner.
        marqueur(
            "BOUTONS-REGLAGES "
                + app.buttons.allElementsBoundByIndex
                .prefix(14)
                .map { "\($0.identifier)=\($0.label)" }
                .joined(separator: " ~ "))

        let parNom = app.descendants(matching: .any)["bouton-taille-plus"]
        let crans = app.buttons.matching(identifier: "confort-de-lecture")
        let plusGrand = parNom.exists ? parNom : crans.element(boundBy: 1)

        // La phrase d'exemple est amenée à l'écran avec le bouton : c'est elle
        // qui rend le réglage visible — grossir un texte qu'on ne voit pas ne
        // montre rien. L'écran le dit de lui-même : « juger un interligne sans
        // rien lire est impossible ».
        if plusGrand.exists {
            amene(app, plusGrand)
            plusGrand.tap()
            respire(1.3)
            plusGrand.tap()
            respire(1.0)
            let exemple = element(app, "exemple-de-lecture")
            if exemple.exists { amene(app, exemple) }
            respire(2.6)
        } else {
            // ON NE TUE PAS LE FILM POUR UN CRAN. Le rapport dira que la
            // taille du texte n'a pas été montrée, et pourquoi ; un film qui
            // n'existe pas, lui, ne montre rien du tout.
            marqueur("MANQUE taille-du-texte : aucun cran trouvé sur l'écran")
            respire(2.0)
        }

        let sombre = element(app, "theme-dark")
        amene(app, sombre)
        sombre.tap()
        respire(3.5)

        let sortieDesReglages = element(app, "bouton-retour-accueil")
        amene(app, sortieDesReglages)
        sortieDesReglages.tap()
        _ = attends(app, "ecran-accueil-enfant", 30)
        respire(2)

        // ------------------------------------------------- 9. un exercice,
        //                                                      et son explication
        let commencer = element(app, "bouton-commencer")
        amene(app, commencer)
        guard commencer.exists else {
            return XCTFail("aucun exercice du jour : rien n'est publié pour ce niveau")
        }
        commencer.tap()
        _ = attends(app, "ecran-serie", 40)
        _ = attends(app, "consigne", 40)
        respire(4.5)

        repondJusquAuVerdict(app, lecture: 6)
        // « Question suivante » : la seconde question va plus vite, elle n'a
        // plus rien à apprendre au spectateur.
        let suivant = element(app, "bouton-suivant")
        if suivant.exists {
            amene(app, suivant)
            suivant.tap()
            if element(app, "consigne").waitForExistence(timeout: 20) {
                respire(2.5)
                repondJusquAuVerdict(app, lecture: 2.5)
                let encore = element(app, "bouton-suivant")
                if encore.exists {
                    amene(app, encore)
                    encore.tap()
                }
            }
        }

        // La fin de série, avec les chiffres rendus par la base.
        if element(app, "felicitations").waitForExistence(timeout: 25) {
            respire(3.2)
        }
        let retourApresSerie = element(app, "bouton-retour-accueil")
        if retourApresSerie.exists || retourApresSerie.waitForExistence(timeout: 10) {
            amene(app, retourApresSerie)
            retourApresSerie.tap()
            _ = attends(app, "ecran-accueil-enfant", 30)
            respire(2)
        }

        // ------------------------------------------------- 10. l'espace parent
        //
        // LA SORTIE PASSE PAR LE CODE, même pour l'adulte qui vient de le
        // poser : c'est le verrou de l'ADR 0050, et il se voit.
        let sortie = element(app, "bouton-sortir-mode-enfant")
        amene(app, sortie)
        sortie.tap()
        _ = attends(app, "ecran-verrou", 30)
        respire(2.5)
        tape(app, attends(app, "champ-code", 15), code)
        respire(0.8)
        element(app, "bouton-valider-code").tap()
        respire(1.5)

        // Deux issues possibles, selon ce que la porte a déverrouillé : « qui
        // joue ? » (le cas ordinaire après une sortie de mode enfant) ou
        // directement l'espace parent. On suit celle qui vient.
        if element(app, "ecran-qui-joue").waitForExistence(timeout: 20) {
            respire(2)
            let versEspaceParent = element(app, "bouton-espace-parent")
            amene(app, versEspaceParent)
            versEspaceParent.tap()
            if element(app, "ecran-verrou").waitForExistence(timeout: 8) {
                tape(app, attends(app, "champ-code", 10), code)
                respire(0.6)
                element(app, "bouton-valider-code").tap()
            }
        }
        _ = attends(app, "ecran-espace-parent", 40)
        respire(4)
        defile(app, 0.3)
        respire(3.5)

        marqueur("fin")
    }

    /**
     RÉPONDRE JUSQU'À CE QUE LE VERDICT TOMBE.

     Le contenu de la Recette est réel : personne ici ne sait quelle réponse est
     juste, et il n'est pas question d'en fabriquer une. La marche essaie donc
     les réponses dans l'ordre où l'écran les propose, et s'arrête au verdict.

     UN ESSAI RATÉ N'EST PAS UN ACCIDENT À CACHER : l'écran dit combien d'essais
     restent et NE RÉVÈLE PAS l'explication, ce qui est précisément la règle du
     produit. On le laisse se lire.

     `lecture` est le temps donné à l'EXPLICATION — le cœur du produit : « une
     réponse juste sans comprendre pourquoi ne sert à rien. »
     */
    private func repondJusquAuVerdict(_ app: XCUIApplication, lecture: TimeInterval) {
        let reponses = tous(app, prefixe: "reponse-")
        guard !reponses.isEmpty else {
            XCTFail("aucune réponse proposée : la question ne peut pas être jouée")
            return
        }

        for (rang, reponse) in reponses.enumerated() {
            guard reponse.exists else { continue }
            amene(app, reponse)
            reponse.tap()
            respire(1.2)
            let valider = element(app, "bouton-valider-reponse")
            amene(app, valider)
            valider.tap()

            // Le verdict, ou le compte des essais restants : les deux sont des
            // réponses du serveur, et c'est lui qui tranche.
            let verdict = element(app, "verdict")
            if verdict.waitForExistence(timeout: 20) {
                respire(2)
                let explication = element(app, "explication")
                if explication.exists || explication.waitForExistence(timeout: 10) {
                    amene(app, explication)
                }
                respire(lecture)
                return
            }
            if element(app, "essais-restants").waitForExistence(timeout: 10) {
                // Montré, pas masqué : l'essai raté fait partie de l'écran.
                respire(rang == 0 ? 3 : 1.5)
            }
        }
        XCTFail("aucune réponse n'a produit de verdict : la série ne se termine pas")
    }
}
