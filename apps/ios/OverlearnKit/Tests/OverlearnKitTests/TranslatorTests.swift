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
