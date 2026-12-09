import Foundation
import Testing

@testable import OverlearnKit

/// L'ordre des replis, et la promesse qu'une clé brute n'atteint jamais l'écran.
@Suite("Traducteur")
struct TranslatorTests {
    @Test("la langue demandée passe devant le français de la base")
    func requestedWins() {
        let t = Translator(
            strings: ["k": "Hello"], locale: .en, frenchStrings: ["k": "Bonjour"], bundled: [:])
        #expect(t("k") == "Hello")
    }

    @Test("sans la langue demandée, le français de la base prend le relais")
    func frenchFallback() {
        let t = Translator(
            strings: [:], locale: .en, frenchStrings: ["k": "Bonjour"], bundled: [:])
        #expect(t("k") == "Bonjour")
    }

    @Test("sans la base, le repli embarqué prend le relais")
    func bundledFallback() {
        let t = Translator(strings: [:], locale: .fr, bundled: ["k": "Bonjour"])
        #expect(t("k") == "Bonjour")
    }

    @Test("une clé introuvable se voit en développement, et jamais chez le parent")
    func missingKeyIsLoudInDebugAndSilentInRelease() {
        let t = Translator(strings: [:], locale: .fr, bundled: [:])
        let value = t("child.home.greeting")

        // En DEBUG, la clé s'affiche : trois écrans de I2 sont partis muets
        // parce que le vide ne se remarquait pas pendant le développement
        // (audit du 2026-12-07). En Release, un parent n'a rien à faire d'un
        // identifiant technique, donc le vide reste.
        #if DEBUG
            #expect(value == "child.home.greeting")
        #else
            #expect(value == "")
        #endif

        // Dans les deux cas, le trou est RELEVÉ : c'est ce relevé que la page
        // de preuve et la CI lisent.
        #expect(t.missing.all.contains("child.home.greeting"))
    }

    @Test("interpolation PUIS typographie : la fine tombe après le nombre inséré")
    func orderOfOperations() {
        let t = Translator(strings: ["k": "Série : {days} jours"], locale: .fr, bundled: [:])
        #expect(t("k", ["days": 3]) == "Série\u{202F}: 3 jours")
    }

    @Test("le repli embarqué est présent dans le bundle et porte le corpus")
    func bundledFileIsThere() {
        // Ce test vérifie la CHAÎNE DE GÉNÉRATION : si pnpm i18n:pull n'a pas
        // écrit la copie du paquet, il n'y a plus de texte au premier
        // lancement, et l'application serait muette hors ligne.
        #expect(BundledFallback.french.count > 1000)
        #expect(BundledFallback.french["auth.signIn.submit"] == "Se connecter")
    }

    @Test("un texte anglais ne reçoit pas les espaces du français")
    func englishUntouched() {
        let t = Translator(strings: ["k": "Need help ?"], locale: .en, bundled: [:])
        #expect(t("k") == "Need help ?")
    }
}

/**
 UNE CLÉ ATTENDUE DE LA BASE (lot I9).

 Dictionnaires écrits ici, et non le corpus embarqué : ce qui est éprouvé est la
 RÈGLE de repli, et elle doit tenir quel que soit ce qu'Aïda a déjà posé.
 */
@Suite("Clé attendue et repli explicite")
struct ExpectedKeyTests {
    @Test("tant que la clé manque, c'est le texte du repli qui s'affiche")
    func fallsBackWhileMissing() {
        let traducteur = Translator(
            strings: ["error.generic": "Quelque chose n'a pas fonctionné. Réessayez."], locale: .fr,
            bundled: [:])
        #expect(
            traducteur("error.offline", orElse: "error.generic")
                == "Quelque chose n'a pas fonctionné. Réessayez.")
    }

    @Test("le jour où Aïda la pose, c'est elle qui parle — sans redéploiement")
    func prefersTheKeyOnceWritten() {
        let traducteur = Translator(
            strings: [
                "error.offline": "Pas de connexion pour l'instant.",
                "error.generic": "Quelque chose n'a pas fonctionné. Réessayez.",
            ], locale: .fr, bundled: [:])
        #expect(
            traducteur("error.offline", orElse: "error.generic")
                == "Pas de connexion pour l'instant.")
    }

    @Test("la clé absente est RELEVÉE : c'est la liste de travail d'Aïda")
    func recordsTheMissingKey() {
        let relevé = MissingKeyLog()
        let traducteur = Translator(
            strings: ["error.generic": "Échec."], locale: .fr, bundled: [:], missing: relevé)
        _ = traducteur("error.offline", orElse: "error.generic")
        #expect(relevé.all.contains("error.offline"))
        // Le repli, lui, a été trouvé : il n'a rien à faire dans le relevé.
        #expect(relevé.all.contains("error.generic") == false)
    }

    @Test("le repli passe par le chemin ordinaire : français de la base, puis repli embarqué")
    func fallbackUsesTheWholeChain() {
        let traducteur = Translator(
            strings: [:], locale: .en, frenchStrings: [:],
            bundled: ["error.generic": "Échec."])
        #expect(traducteur("error.offline", orElse: "error.generic") == "Échec.")
    }

    @Test("les variables d'un message arrivent aussi par le repli")
    func fallbackKeepsVariables() {
        let traducteur = Translator(
            strings: ["reste": "Il reste {n} pages."], locale: .fr, bundled: [:])
        #expect(traducteur("jamais.posee", orElse: "reste", ["n": 3]) == "Il reste 3 pages.")
    }
}
