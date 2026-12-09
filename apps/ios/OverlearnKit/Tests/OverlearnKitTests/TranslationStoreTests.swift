import Foundation
import Testing

@testable import OverlearnKit

/// Un chargeur de textes de test : aucun réseau.
private final class FakeStringsGateway: UIStringsGateway, @unchecked Sendable {
    var byLocale: [OverlearnLocale: UIStrings] = [:]
    var failure: Error?
    var calls = 0

    func fetch(locale: OverlearnLocale) async throws -> UIStrings {
        calls += 1
        if let failure { throw failure }
        return byLocale[locale] ?? [:]
    }
}

private struct Boom: Error {}

@Suite("Textes : repli, cache, base")
@MainActor
struct TranslationStoreTests {
    /// Un domaine de préférences JETABLE par appel.
    ///
    /// Sans lui, un test qui appelle `use(.en)` écrit la langue dans les
    /// préférences RÉELLES du processus de test, et le test suivant démarre en
    /// anglais sans l'avoir demandé. On ne laisse rien derrière soi, et aucun
    /// test ne dépend de l'ordre.
    private func freshPreference() -> LocalePreference {
        LocalePreference(suiteName: "fr.overlearn.tests.\(UUID().uuidString)")
    }

    private func temporaryCache() -> UIStringsCache {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return UIStringsCache(directory: directory)
    }

    @Test("sans cache ni réseau, le repli embarqué parle déjà")
    func bundledFirst() {
        let store = TranslationStore(gateway: FakeStringsGateway(), cache: temporaryCache(), preference: freshPreference())
        // L'écran s'ouvre avant toute réponse réseau : il doit être lisible.
        #expect(store.translator("auth.signIn.submit") == "Se connecter")
    }

    @Test("la base prend le dessus sur le repli embarqué")
    func databaseWins() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["auth.signIn.submit": "Entrer"]
        let store = TranslationStore(
            gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        #expect(store.translator("auth.signIn.submit") == "Entrer")
        // Et une clé que la base ne rend pas retombe sur le repli, pas sur du
        // vide : c'est tout l'intérêt des trois niveaux.
        #expect(store.translator("theme.auto") == "Automatique")
    }

    @Test("un chargement réussi est mis en cache et sert au lancement suivant")
    func cached() async {
        let cache = temporaryCache()
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["theme.auto": "Auto (base)"]
        let first = TranslationStore(gateway: gateway, cache: cache, preference: freshPreference())
        await first.refresh()

        // Deuxième lancement, hors ligne : le cache doit parler avant le réseau.
        let offline = FakeStringsGateway()
        offline.failure = Boom()
        let second = TranslationStore(gateway: offline, cache: cache, preference: freshPreference())
        #expect(second.translator("theme.auto") == "Auto (base)")
    }

    @Test("un réseau coupé n'efface RIEN de ce qu'on avait")
    func failureKeepsText() async {
        let gateway = FakeStringsGateway()
        gateway.failure = Boom()
        let store = TranslationStore(
            gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        #expect(store.translator("auth.signIn.submit") == "Se connecter")
        // Le refus devient une clé de texte, jamais un message brut.
        #expect(store.errorKey == "error.generic")
    }

    @Test("en anglais, le français de la base est le second niveau")
    func englishFallsBackToFrench() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.en] = ["auth.signIn.submit": "Sign in"]
        gateway.byLocale[.fr] = ["theme.auto": "Automatique (base)"]
        let store = TranslationStore(locale: .en, gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        #expect(store.translator("auth.signIn.submit") == "Sign in")
        #expect(store.translator("theme.auto") == "Automatique (base)")
    }

    @Test("les clés introuvables sont relevées, et se voient en développement")
    func missingKeysRecorded() {
        let store = TranslationStore(gateway: FakeStringsGateway(), cache: temporaryCache(), preference: freshPreference())
        // En DEBUG la clé s'affiche, pour qu'un écran muet se remarque ; en
        // Release le vide reste (audit du 2026-12-07, `Translator`).
        #if DEBUG
            #expect(store.translator("clé.qui.n.existe.pas") == "clé.qui.n.existe.pas")
        #else
            #expect(store.translator("clé.qui.n.existe.pas") == "")
        #endif
        #expect(store.missingKeys.contains("clé.qui.n.existe.pas"))
    }

    @Test("UN COMPTE EN ANGLAIS LIT LE MOT DE CONFIRMATION EN ANGLAIS")
    func accountLocaleCarriesTheDeletionKeyword() async {
        // CE QUE CE TEST EMPÊCHE DE REVENIR. `delete_account` compare le mot
        // recopié à `settings.delete.keyword` DANS `parents.locale` (OL068).
        // En I2, rien n'appliquait la langue du compte à l'affichage : un
        // parent en anglais lisait « saisissez SUPPRIMER », la base attendait
        // « DELETE », et son compte devenait IMPOSSIBLE à supprimer — donc
        // l'obligation 5.1.1(v) de l'App Store tombait (audit du 2026-12-07).
        let gateway = FakeStringsGateway()
        gateway.byLocale = [
            .fr: ["settings.delete.keyword": "SUPPRIMER"],
            .en: ["settings.delete.keyword": "DELETE"],
        ]
        let store = TranslationStore(
            gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        #expect(store.translator("settings.delete.keyword") == "SUPPRIMER")

        // `account_state()` dit que le compte est en anglais.
        await store.use(.en)
        #expect(store.locale == .en)
        #expect(store.translator("settings.delete.keyword") == "DELETE")
    }

    @Test("la langue retenue sur l'appareil est celle du prochain lancement")
    func localeIsRemembered() async {
        // Pour que le premier écran après un relancement ne s'affiche pas en
        // français le temps d'un aller-retour réseau — ce qui, pour le mot de
        // confirmation, afficherait le MAUVAIS mot.
        let suite = "fr.overlearn.tests.\(UUID().uuidString)"
        defer { UserDefaults.standard.removeSuite(named: suite) }
        let preference = LocalePreference(suiteName: suite)
        #expect(preference.read() == nil)

        let store = TranslationStore(
            gateway: FakeStringsGateway(), cache: temporaryCache(), preference: preference)
        await store.use(.en)
        #expect(preference.read() == .en)

        let next = TranslationStore(
            gateway: FakeStringsGateway(), cache: temporaryCache(), preference: preference)
        #expect(next.locale == .en)
    }

    // -----------------------------------------------------------------------
    // AJOUT DE I2 : la langue d'affichage suit celle du compte.
    // -----------------------------------------------------------------------

    @Test("changer de langue relit le corpus dans la nouvelle langue")
    func changingLocaleReloads() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["settings.delete.keyword": "SUPPRIMER"]
        gateway.byLocale[.en] = ["settings.delete.keyword": "DELETE"]
        let store = TranslationStore(locale: .fr, gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        #expect(store.translator("settings.delete.keyword") == "SUPPRIMER")

        await store.use(.en)

        #expect(store.locale == .en)
        #expect(store.translator("settings.delete.keyword") == "DELETE")
        // C'EST LA RAISON D'ÊTRE DE CE RÉGLAGE, et elle n'est pas cosmétique :
        // la base lit le mot de confirmation de la suppression dans
        // `parents.locale` (OL068). Si l'affichage ne suivait pas le compte,
        // l'écran demanderait « SUPPRIMER » quand la base attend « DELETE »
        // (ADR 0055).
    }

    @Test("demander la langue déjà employée ne relance aucun chargement")
    func sameLocaleIsANoop() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["theme.auto": "Auto"]
        let store = TranslationStore(locale: .fr, gateway: gateway, cache: temporaryCache(), preference: freshPreference())
        await store.refresh()
        let before = gateway.calls

        await store.use(.fr)

        #expect(gateway.calls == before)
        // Sans cette garde, chaque lecture de l'état du compte relancerait un
        // chargement complet des textes.
    }
}
