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
    private func temporaryCache() -> UIStringsCache {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return UIStringsCache(directory: directory)
    }

    @Test("sans cache ni réseau, le repli embarqué parle déjà")
    func bundledFirst() {
        let store = TranslationStore(gateway: FakeStringsGateway(), cache: temporaryCache())
        // L'écran s'ouvre avant toute réponse réseau : il doit être lisible.
        #expect(store.translator("auth.signIn.submit") == "Se connecter")
    }

    @Test("la base prend le dessus sur le repli embarqué")
    func databaseWins() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["auth.signIn.submit": "Entrer"]
        let store = TranslationStore(gateway: gateway, cache: temporaryCache())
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
        let first = TranslationStore(gateway: gateway, cache: cache)
        await first.refresh()

        // Deuxième lancement, hors ligne : le cache doit parler avant le réseau.
        let offline = FakeStringsGateway()
        offline.failure = Boom()
        let second = TranslationStore(gateway: offline, cache: cache)
        #expect(second.translator("theme.auto") == "Auto (base)")
    }

    @Test("un réseau coupé n'efface RIEN de ce qu'on avait")
    func failureKeepsText() async {
        let gateway = FakeStringsGateway()
        gateway.failure = Boom()
        let store = TranslationStore(gateway: gateway, cache: temporaryCache())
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
        let store = TranslationStore(locale: .en, gateway: gateway, cache: temporaryCache())
        await store.refresh()
        #expect(store.translator("auth.signIn.submit") == "Sign in")
        #expect(store.translator("theme.auto") == "Automatique (base)")
    }

    @Test("les clés introuvables sont relevées, pas affichées")
    func missingKeysRecorded() {
        let store = TranslationStore(gateway: FakeStringsGateway(), cache: temporaryCache())
        #expect(store.translator("clé.qui.n.existe.pas") == "")
        #expect(store.missingKeys.contains("clé.qui.n.existe.pas"))
    }

    // -----------------------------------------------------------------------
    // AJOUT DE I2 : la langue d'affichage suit celle du compte.
    // -----------------------------------------------------------------------

    @Test("changer de langue relit le corpus dans la nouvelle langue")
    func changingLocaleReloads() async {
        let gateway = FakeStringsGateway()
        gateway.byLocale[.fr] = ["settings.delete.keyword": "SUPPRIMER"]
        gateway.byLocale[.en] = ["settings.delete.keyword": "DELETE"]
        let store = TranslationStore(locale: .fr, gateway: gateway, cache: temporaryCache())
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
        let store = TranslationStore(locale: .fr, gateway: gateway, cache: temporaryCache())
        await store.refresh()
        let before = gateway.calls

        await store.use(.fr)

        #expect(gateway.calls == before)
        // Sans cette garde, chaque lecture de l'état du compte relancerait un
        // chargement complet des textes.
    }
}
