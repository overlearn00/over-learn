import Foundation
import Testing

@testable import OverlearnKit

/// Les lignes de la base que les écrans de la parité lisent.
@Suite("Parité avec le site : modèles")
struct PariteModelsTests {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    private let levels = [
        SchoolLevel(code: "cm1", label: ["fr": "CM1"]),
        SchoolLevel(code: "6e", label: ["fr": "6e"], isActive: false),
    ]

    @Test("un niveau fermé disparaît du choix, sauf pour l'enfant qui y est déjà")
    func closedLevel() {
        #expect(LevelChoices(levels: levels, childLevelCode: nil).options.map(\.code) == ["cm1"])
        #expect(LevelChoices(levels: levels, childLevelCode: "cm1").childLevelIsClosed == false)

        let choices = LevelChoices(levels: levels, childLevelCode: "6e")
        #expect(choices.options.map(\.code) == ["cm1", "6e"])
        #expect(choices.childLevelIsClosed)
    }

    @Test("un message se lit avec son enfant et son état, et un genre sans texte n'en a pas")
    func notification() throws {
        let badge = try decode(
            ParentNotification.self,
            """
            {"id":"n-1","kind":"badge","payload":{"child_id":"c-1"},
             "created_at":"2026-12-05T09:30:00+00:00","read_at":null}
            """)
        #expect(badge.childId == "c-1")
        #expect(badge.isRead == false)
        #expect(badge.createdAt != nil)
        #expect(badge.textKey == "notifications.badge")

        let summary = try decode(
            ParentNotification.self,
            """
            {"id":"n-2","kind":"weekly-summary","payload":{},
             "created_at":"2026-12-05T09:30:00+00:00","read_at":"2026-12-06T09:30:00+00:00"}
            """)
        #expect(summary.isRead)
        #expect(summary.textKey == nil)
    }

    @Test("les règles des messages viennent des réglages, avec un repli par valeur")
    func rules() throws {
        let rows = try decode(
            [AppSettingRow].self,
            """
            [{"key":"notifications_quiet_hours_start","value":22},
             {"key":"notifications_max_per_week","value":"beaucoup"}]
            """)
        #expect(
            NotificationRules(settings: rows)
                == NotificationRules(quietStart: 22, quietEnd: 8, maxPerWeek: 3))
    }

    @Test("un positionnement sans suggestion reste sans suggestion")
    func placement() throws {
        #expect(
            try decode(PlacementRow.self, #"{"result":{"suggested_level":"cm2"}}"#).suggestedLevel
                == "cm2")
        #expect(try decode(PlacementRow.self, #"{"result":{}}"#).suggestedLevel == nil)
        #expect(try decode(PlacementRow.self, #"{"result":null}"#).suggestedLevel == nil)
    }

    @Test("un positionnement terminé garde sa date, avec ou sans fraction de seconde")
    func placementDate() throws {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(
            try decode(
                PlacementRow.self, #"{"result":{},"ended_at":"2027-01-15T08:00:00+00:00"}"#
            ).placement == FinishedPlacement(suggestedLevelCode: nil, endedAt: day))
        #expect(
            try decode(
                PlacementRow.self, #"{"result":{},"ended_at":"2027-01-15T08:00:00.000+00:00"}"#
            ).endedAt == day)
    }

    @Test("un texte légal se découpe comme sur le site : intertitres et paragraphes")
    func legalPage() throws {
        let page = try decode(
            LegalPage.self,
            #"""
            {"version":"cgu-1","title":{"fr":"Conditions"},
             "body":{"fr":"# Un\n\nTexte **fort**.\n  ## Deux  \nFin."},
             "published_at":"2026-01-15T08:00:00+00:00"}
            """#)
        #expect(page.name(.fr) == "Conditions")
        #expect(page.publishedAt != nil)
        #expect(
            page.blocks(.fr) == [
                .heading("Un"), .paragraph("Texte fort."), .heading("Deux"), .paragraph("Fin."),
            ])
    }

    private struct SilentGateway: PublicGateway {
        func siteSettings() async throws -> SiteSettings { throw URLError(.timedOut) }
        func subjects() async throws -> [Subject] { throw URLError(.timedOut) }
        func languages() async throws -> [AppLanguage] { [AppLanguage(code: "fr")] }
        func legalPage(_ type: LegalDocumentType) async throws -> LegalPage? {
            throw OverlearnRequestFailure(errorKey: "error.offline")
        }
    }

    @Test("sans réseau, les inscriptions restent fermées et la démo ouverte")
    @MainActor
    func publicStoreFallbacks() async {
        let store = PublicStore(gateway: SilentGateway())
        await store.load()
        #expect(store.settings == SiteSettings(signUpOpen: false, demoOpen: true))
        #expect(store.languages.count == 1)
        await store.loadLegalPage(.terms)
        #expect(store.errorKey == "error.offline")
    }
}
