import XCTest

/**
 LES PARCOURS DE L'ESPACE PARENT (XCUITest, ADR 0053).

 CE QU'ILS VÉRIFIENT, et pourquoi ce sont ceux-là. Deux écrans de la phase I2
 coûtent cher à rater, et aucun test ne les couvrait :

   - LA PORTE DU CODE PARENTAL. Un code faux doit refuser, et le dire. C'est le
     piège du portage : `verify_parent_pin` ne lève pas d'exception sur un code
     faux (le comptage des échecs doit survivre à la transaction), donc un appel
     RÉUSSI peut vouloir dire « refusé ». Un défaut ici ouvre l'espace parent à
     un enfant, et il ne se verrait pas en relisant le code.

   - LA CONFIRMATION DE SUPPRESSION DU COMPTE. Le mot à recopier est comparé à
     la CASSE PRÈS, et une recette du 11 novembre 2026 a supprimé un compte en
     tapant « supprimer » en minuscules pour éprouver le refus.

   - ET LA RÈGLE DE PRODUIT DE L'ADR 0050 : entrer en mode enfant REFERME
     l'espace parent. Elle ne se voit que dans un parcours — le code est juste,
     écran par écran.

 POURQUOI UNE FAUSSE BASE. L'application parle à Supabase, et aucune suite ne
 peut dépendre d'un projet joignable : un test qui échoue parce qu'un réseau est
 coupé apprend à ignorer les échecs. Le montage de test (`TestBackend`, DEBUG
 seulement, ADR 0061) rejoue les réponses de la base, SES STATUTS COMPRIS. Il ne
 décide d'aucune règle.

 Aucun test de comparaison d'images : les captures servent à la revue humaine,
 ce qui n'est pas la même chose qu'un test (ADR 0053).
 */
/**
 L'ESPACE FINE INSÉCABLE du français (U+202F).

 Les textes AFFICHÉS la portent devant `: ; ! ?` et après `«` : c'est la passe
 de typographie d'`OverlearnKit`, qui tourne au rendu et non en base. Le texte
 stocké garde l'espace ordinaire qu'Aïda a tapée, donc un littéral de test
 écrit au clavier ne correspond à AUCUN texte à l'écran. Écrite en échappement,
 jamais en littéral : des espaces invisibles recopiées d'un éditeur à l'autre se
 perdent sans bruit.
 */
private let fine = "\u{202F}"

final class ParentAreaUITests: XCTestCase {
    /// Le code que la fausse base accepte (`TestBackend.correctPin`).
    private let rightPin = "1234"
    private let wrongPin = "9999"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        // Le montage de test : une application qui ne parle à personne, et dont
        // les textes viennent du repli embarqué.
        app.launchArguments += ["-OLFakeBackend", "1"]
        app.launch()
        return app
    }

    /// Un élément par son identifiant, quel que soit son type : un identifiant
    /// posé par SwiftUI n'atterrit pas toujours sur le TYPE qu'on croit.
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

    /// Fait défiler jusqu'à ce que l'élément soit touchable. Les écrans de
    /// réglages dépassent l'écran d'un iPhone, et `tap()` sur un élément hors
    /// champ échoue sans rien dire d'utile.
    private func scrollTo(
        _ app: XCUIApplication, _ element: XCUIElement, attempts: Int = 8
    ) -> Bool {
        for _ in 0..<attempts {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
        }
        return element.exists && element.isHittable
    }

    /// Vide un champ masqué, puis y tape un code. Un champ masqué garde la
    /// saisie précédente, et « 99991234 » n'est pas un code.
    private func typePin(_ app: XCUIApplication, _ pin: String, label: String = "Code parental") {
        let field = app.secureTextFields[label]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "champ « \(label) » absent")
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        field.typeText(pin)
    }

    // ----------------------------------------------------------------- l'entrée

    func testLApplicationOuvreSurQuiJoue() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        // L'écran s'adresse à l'enfant : son titre et son intro viennent de
        // `ui_strings`, donc du repli embarqué ici.
        XCTAssertTrue(app.staticTexts["Qui joue\(fine)?"].exists)
        XCTAssertTrue(app.staticTexts["Choisis ton prénom pour commencer."].exists)
    }

    func testQuiJoueMontreUneGrandeCarteParEnfant() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")

        // La carte EST la cible : on touche le profil par son identifiant, et
        // la carte entière le porte, pas seulement le texte du prénom.
        let card = waitFor(app, "profil-11111111-1111-1111-1111-111111111111")
        XCTAssertTrue(card.isHittable)
        XCTAssertTrue(app.staticTexts["Lina"].exists)
        XCTAssertTrue(app.staticTexts["Noé"].exists)
        // Une cible d'au moins 44 points de haut, la règle de la charte. La
        // carte porte un rond de 84, donc elle est largement au-dessus : ce
        // qu'on vérifie ici, c'est qu'elle n'est pas retombée à une ligne.
        XCTAssertGreaterThanOrEqual(card.frame.height, 44)
    }

    func testLEspaceParentMontreUneCarteParEnfantAvecSesChiffres() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        // Le prénom et le niveau d'abord : ils viennent de la lecture des
        // profils, et la carte existe sans attendre ses chiffres.
        let card = waitFor(app, "carte-enfant-11111111-1111-1111-1111-111111111111")
        XCTAssertTrue(card.exists)
        XCTAssertTrue(app.staticTexts["Lina"].exists)

        // Puis les chiffres, chacun quand sa réponse arrive. L'anneau ne porte
        // jamais l'information seul : la phrase est lisible à côté de lui.
        _ = waitFor(app, "anneau-11111111-1111-1111-1111-111111111111-francais", 10)
        XCTAssertTrue(
            app.staticTexts["Dernière série\(fine): 5 déc. 2026"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Série\(fine): 4 jours"].exists)

        // Le second enfant n'a rien commencé, et la carte le DIT plutôt que de
        // rester vide : c'est la différence entre « zéro » et « pas de
        // réponse ».
        _ = waitFor(app, "carte-enfant-22222222-2222-2222-2222-222222222222")
        XCTAssertTrue(app.staticTexts["Pas encore de série."].exists)
    }

    // ------------------------------------------------- la porte du code parental

    func testLaPorteDuCodeRefuseUnCodeFauxEtLeDit() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()

        // La porte, et elle dit POURQUOI elle est là.
        _ = waitFor(app, "ecran-verrou")
        XCTAssertTrue(app.staticTexts["Vous ouvrez l'espace parent."].exists)

        typePin(app, wrongPin)
        waitFor(app, "bouton-valider-code").tap()

        // Le refus est affiché, et l'espace parent n'est PAS ouvert.
        let message = waitFor(app, "message-erreur", 10)
        XCTAssertEqual(message.label, "Code incorrect.")
        XCTAssertTrue(element(app, "ecran-verrou").exists)
        XCTAssertFalse(element(app, "ecran-espace-parent").exists)
    }

    func testLaPorteDuCodeSOuvreAvecLeBonCode() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")

        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()

        _ = waitFor(app, "ecran-espace-parent")
        XCTAssertTrue(app.staticTexts["Espace parent"].exists)
    }

    func testCinqErreursVerrouillentEtLEcranLeDitTOUTDeSuite() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")

        for _ in 0..<5 {
            typePin(app, wrongPin)
            waitFor(app, "bouton-valider-code").tap()
            _ = waitFor(app, "message-erreur", 10)
        }

        // L'ESSAI QUI VERROUILLE LE DIT, et non le suivant : c'est le défaut
        // relevé à la recette du 11 novembre 2026 (n° 22). Entre les deux, le
        // parent cherchait son code.
        let message = element(app, "message-erreur")
        XCTAssertEqual(
            message.label, "Trop d'essais. Le code est bloqué pour quinze minutes.")
    }

    // -------------------------------------------- mode enfant et verrou parental

    /**
     LE TROU QUE LE PARCOURS VOISIN NE VOYAIT PAS.

     Le test suivant fait choisir un profil tout de suite après le bouton
     « mode enfant », et c'est `selectChild` qui referme le verrou. Entre les
     deux gestes il y a pourtant un écran, « Qui joue ? » — et c'est là que le
     téléphone change de mains. Un enfant qui ne choisit rien et touche
     « Espace parent » entrait SANS CODE pendant les trente minutes du parent.

     Ce test prend ce chemin-là et rien d'autre : bouton, puis la porte.
     */
    func testQuitterLEspaceParentRefermeLeVerrouAvantTouteSelection() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")

        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        XCTAssertTrue(scrollTo(app, element(app, "bouton-mode-enfant")))
        element(app, "bouton-mode-enfant").tap()
        _ = waitFor(app, "ecran-qui-joue")

        // AUCUN PROFIL N'EST CHOISI. On revient directement à la porte.
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        XCTAssertFalse(
            element(app, "ecran-espace-parent").waitForExistence(timeout: 2),
            "l'espace parent s'est ouvert sans code après le bouton mode enfant")
    }

    /**
     LA FENÊTRE SE REFERME SOUS L'ÉCRAN OUVERT, et le retour au premier plan le
     fait voir.

     Le défaut : `openParentArea()` lisait le drapeau UNE FOIS, puis la vue
     restait sur l'espace parent jusqu'à la relance de l'application. Un
     téléphone posé écran allumé sur l'espace parent y restait une heure, un
     jour — tout le travail sur la validité du drapeau ne servait à rien si la
     vue ne le relisait jamais.

     COMMENT LE TEST VOIT TRENTE MINUTES PASSER : `-OLClockFactor 120`
     accélère la montre de l'application cent vingt fois, donc la fenêtre
     s'épuise en quinze secondes de temps réel. Aucune durée n'est raccourcie
     et aucun garde n'est desserré — c'est l'horloge qui court, pas le verrou
     qui cède (voir `TestBackend.clock`).

     Le geste « poser le téléphone puis le reprendre » est celui d'un parent :
     verrouiller l'écran, ranger l'application. Les deux passent par
     l'arrière-plan.
     */
    func testLaFenetreSeRefermeAuRetourAuPremierPlan() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launchArguments += ["-OLFakeBackend", "1"]
        // Cent vingt fois plus vite : trente minutes en quinze secondes.
        app.launchArguments += ["-OLClockFactor", "120"]
        app.launch()

        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        // Le parent pose le téléphone. Vingt secondes de montre : la fenêtre
        // de trente minutes est passée, et la marge est large des deux côtés —
        // il en faudrait quinze pour l'épuiser, et l'entrée ci-dessus en a
        // consommé bien moins.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 20)
        app.activate()

        // L'ESPACE PARENT NE DOIT PLUS ÊTRE LÀ. Avant le correctif, il
        // revenait tel quel, sans que rien ne relise le drapeau.
        _ = waitFor(app, "ecran-verrou")
        XCTAssertFalse(
            element(app, "ecran-espace-parent").waitForExistence(timeout: 2),
            "l'espace parent est revenu au premier plan alors que la fenêtre était passée")
    }

    func testEntrerEnModeEnfantRefermeLEspaceParent() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")

        // Un adulte ouvre d'abord l'espace parent : sa fenêtre de trente
        // minutes est donc ouverte.
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")

        // Il repasse la main à l'enfant, qui choisit son prénom.
        XCTAssertTrue(scrollTo(app, element(app, "bouton-mode-enfant")))
        element(app, "bouton-mode-enfant").tap()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        // SORTIR DU MODE ENFANT REDEMANDE LE CODE, bien que le parent l'ait
        // tapé il y a quelques secondes. Sans cette règle, l'enfant reviendrait
        // au choix de profil, toucherait « espace parent » et entrerait sans
        // code (ADR 0050).
        waitFor(app, "bouton-sortir-mode-enfant").tap()
        _ = waitFor(app, "ecran-verrou")
        XCTAssertTrue(
            app.staticTexts[
                "Le mode enfant a été ouvert sur cet appareil\(fine): le code confirme qu'un adulte est revenu."
            ].exists)
    }

    /**
     LA SORTIE DU MODE ENFANT VA JUSQU'AU BOUT, et elle ne s'ouvre qu'au code.

     Le test précédent s'arrête au verrou. Celui-ci vérifie les deux issues,
     parce qu'un verrou qui refuse tout ne protège rien d'utile et qu'un verrou
     qui laisse passer un code faux ne protège rien du tout : un code faux est
     refusé, et le bon code ramène à « qui joue ? » — PAS à l'espace parent.
     Rendre la main à l'espace parent ici donnerait à l'enfant qui a vu le code
     une porte grande ouverte sur les réglages et la suppression du compte.
     */
    func testSortirDuModeEnfantRefuseUnCodeFauxPuisRamèneAuChoixDeProfil() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        XCTAssertTrue(scrollTo(app, element(app, "bouton-sortir-mode-enfant")))
        element(app, "bouton-sortir-mode-enfant").tap()
        _ = waitFor(app, "ecran-verrou")

        // Un code faux : l'écran le dit, et l'enfant reste dehors.
        typePin(app, wrongPin)
        waitFor(app, "bouton-valider-code").tap()
        XCTAssertEqual(waitFor(app, "message-erreur", 10).label, "Code incorrect.")
        XCTAssertTrue(element(app, "ecran-verrou").exists)

        // Le bon code : retour à « qui joue ? », et pas à l'espace parent.
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-qui-joue")
        XCTAssertFalse(element(app, "ecran-espace-parent").exists)
    }

    // ------------------------------------------------------------------ l'aide

    /**
     L'AIDE S'OUVRE SANS CONDITION, et elle ne demande rien.

     Pas de code, pas de compte, pas d'attente : trois numéros lisibles et
     appelables. Le test vérifie aussi que rien ne s'interpose — ni verrou, ni
     confirmation — entre l'enfant et le numéro.
     */
    func testLAideEstAtteinteDepuisLAccueilEtMontreLesTroisNuméros() {
        let app = launch()
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "profil-11111111-1111-1111-1111-111111111111").tap()
        _ = waitFor(app, "ecran-accueil-enfant")

        XCTAssertTrue(scrollTo(app, element(app, "bouton-aide")))
        element(app, "bouton-aide").tap()
        _ = waitFor(app, "ecran-aide")

        // AUCUN VERROU DEVANT L'AIDE.
        XCTAssertFalse(element(app, "ecran-verrou").exists)

        for numero in ["numero-119", "numero-3114", "numero-15"] {
            XCTAssertTrue(scrollTo(app, element(app, numero)), numero)
            // La cible tactile d'un numéro d'urgence tient la règle dys des
            // 44 points : on appelle dans l'urgence, parfois en pleurant.
            XCTAssertGreaterThanOrEqual(element(app, numero).frame.height, 44, numero)
        }

        // Et on revient d'où l'on vient.
        waitFor(app, "bouton-retour-accueil").tap()
        _ = waitFor(app, "ecran-accueil-enfant")
    }

    // ------------------------------------- la confirmation de suppression du compte

    private func openSettings(_ app: XCUIApplication) {
        _ = waitFor(app, "ecran-qui-joue")
        waitFor(app, "bouton-espace-parent").tap()
        _ = waitFor(app, "ecran-verrou")
        typePin(app, rightPin)
        waitFor(app, "bouton-valider-code").tap()
        _ = waitFor(app, "ecran-espace-parent")
        XCTAssertTrue(scrollTo(app, element(app, "lien-reglages")))
        element(app, "lien-reglages").tap()
        _ = waitFor(app, "ecran-reglages")
    }

    func testLaSuppressionDuCompteDemandeUneConfirmationExplicite() {
        let app = launch()
        openSettings(app)

        // L'avertissement est là, EN ENTIER : ce qui est effacé, ce que devient
        // l'abonnement, et que c'est définitif.
        XCTAssertTrue(scrollTo(app, element(app, "avertissement-suppression-compte")))
        XCTAssertEqual(
            element(app, "avertissement-suppression-compte").label,
            "Tout est effacé\(fine): le compte, les profils de vos enfants et leur progression. "
                + "Si vous avez un abonnement, sa résiliation est demandée, mais elle peut prendre du temps. "
                + "Pour éviter un prélèvement entre-temps, résiliez-le d'abord sur le site. "
                + "C'est définitif."
        )

        /*
          D'ABORD : UN FORMULAIRE VIDE N'OUVRE RIEN (défaut D2, correctif du
          2026-12-08). Faire confirmer une suppression déjà condamnée apprend
          au parent que la confirmation ne veut rien dire. Le refus se lit dans
          la carte, pas en haut de l'écran (défaut D5).
        */
        XCTAssertTrue(scrollTo(app, element(app, "bouton-supprimer-compte")))
        element(app, "bouton-supprimer-compte").tap()
        XCTAssertFalse(
            element(app, "confirmer-suppression-compte").waitForExistence(timeout: 3),
            "la boîte s'ouvre sur un formulaire vide")
        XCTAssertEqual(
            element(app, "message-refus-suppression-compte").label,
            "Je comprends que la suppression est définitive")

        // ENSUITE : le formulaire tenu, et la boîte s'ouvre.
        XCTAssertTrue(scrollTo(app, element(app, "case-definitif")))
        element(app, "case-definitif").tap()
        let word = app.textFields["Pour confirmer, saisissez SUPPRIMER"]
        XCTAssertTrue(word.waitForExistence(timeout: 10), "champ du mot absent")
        word.tap()
        word.typeText("SUPPRIMER")
        typePin(app, rightPin)

        XCTAssertTrue(scrollTo(app, element(app, "bouton-supprimer-compte")))
        element(app, "bouton-supprimer-compte").tap()

        // UNE BOÎTE DE CONFIRMATION, et son bouton dit ce qu'il fait.
        let confirm = element(app, "confirmer-suppression-compte")
        XCTAssertTrue(
            confirm.waitForExistence(timeout: 10),
            "La confirmation destructive n'apparaît pas")
        // ET LA BOÎTE A UNE SORTIE. C'est l'objet de la correction du
        // 2026-12-07 : la `confirmationDialog` d'iOS 26 ne rendait que
        // l'action destructrice, et le seul moyen de reculer était de toucher
        // à côté — un geste que personne n'a appris et que VoiceOver
        // n'annonce pas. Le test presse maintenant le vrai bouton.
        let cancel = element(app, "annuler-suppression-compte")
        XCTAssertTrue(
            cancel.waitForExistence(timeout: 10),
            "La boîte destructive n'offre aucune sortie")
        cancel.tap()

        // Annuler ne supprime rien : on est toujours dans les réglages.
        XCTAssertTrue(element(app, "ecran-reglages").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "ecran-connexion").exists)
    }

    func testLeMotDeConfirmationEstSensibleALaCasse() {
        let app = launch()
        openSettings(app)

        XCTAssertTrue(scrollTo(app, element(app, "case-definitif")))
        element(app, "case-definitif").tap()

        // « supprimer » en minuscules, exactement la saisie qui a supprimé un
        // compte à la recette du 11 novembre 2026.
        let word = app.textFields["Pour confirmer, saisissez SUPPRIMER"]
        XCTAssertTrue(word.waitForExistence(timeout: 10), "champ du mot absent")
        word.tap()
        word.typeText("supprimer")

        typePin(app, rightPin)

        XCTAssertTrue(scrollTo(app, element(app, "bouton-supprimer-compte")))
        element(app, "bouton-supprimer-compte").tap()

        /*
          LA BOÎTE NE S'OUVRE MÊME PAS, et c'est la correction du défaut D2 :
          la casse est vérifiée AVANT de faire confirmer. La garde de la base
          (`delete_account`, p_confirmation) n'a pas bougé — elle refuserait
          aussi —, mais le parent n'a plus à confirmer une action condamnée.

          Le refus se lit DANS la carte (`message-refus-suppression-compte`) et
          non en haut de l'écran : la zone sensible est tout en bas, et la
          recette du 2026-12-09 (défaut D5) a vu le parent renvoyé en haut de
          page sans comprendre ce qui venait d'être refusé.
        */
        XCTAssertFalse(
            element(app, "confirmer-suppression-compte").waitForExistence(timeout: 3),
            "« supprimer » en minuscules ouvre quand même la boîte")

        // LE COMPTE N'EST PAS SUPPRIMÉ, et le refus est affiché.
        let message = waitFor(app, "message-refus-suppression-compte", 10)
        XCTAssertEqual(message.label, "Le mot saisi ne correspond pas.")
        XCTAssertTrue(element(app, "ecran-reglages").exists)
    }

    // ------------------------------------------- la porte DEBUG reste fermée seule

    /// SANS L'ARGUMENT, LE MONTAGE DE TEST NE S'ALLUME PAS (ADR 0061).
    ///
    /// Le vrai câblage n'a pas de session, donc l'application s'arrête sur
    /// l'écran de connexion. Si le montage s'allumait de lui-même, on verrait
    /// « Qui joue ? » et deux prénoms fictifs — et il serait alors dans le
    /// binaire de Release sur la même logique.
    func testSansLeDrapeauAucuneFausseBaseNeMonte() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        // La même adresse injoignable que la suite de I1 : sans elle,
        // l'`xcconfig` versionné est vide et l'application s'arrête sur son
        // écran de configuration, qui n'est pas ce qu'on veut mesurer ici.
        app.launchArguments += [
            "-OLSupabaseURL", "https://exemple.test",
            "-OLSupabasePublishableKey", "sb_publishable_test",
        ]
        app.launch()

        XCTAssertTrue(
            element(app, "ecran-connexion").waitForExistence(timeout: 30),
            "l'écran de connexion n'apparaît pas")
        XCTAssertFalse(element(app, "ecran-qui-joue").exists)
        XCTAssertFalse(app.staticTexts["Lina"].exists)
    }

    // ---------------------------------------------------- les licences des polices

    func testLEcranDesLicencesMontreLesQuatreTextes() {
        let app = launch()
        openSettings(app)

        XCTAssertTrue(scrollTo(app, element(app, "lien-licences")))
        element(app, "lien-licences").tap()
        _ = waitFor(app, "ecran-licences")

        // Les quatre polices embarquées, chacune avec son texte : c'est la
        // condition de l'OFL, « each copy contains […] this license ».
        for family in ["Fraunces", "Lexend", "AtkinsonHyperlegible", "OpenDyslexic"] {
            XCTAssertTrue(
                app.staticTexts[family].waitForExistence(timeout: 5),
                "licence manquante : \(family)")
        }
    }
}
