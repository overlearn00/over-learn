import Foundation

/**
 LES LECTURES ET LES ÉCRITURES DU LOT A3 : listes de référence, textes d'interface
 et site public.
 */
extension StaffGateway {
    // --------------------------------------------------- les listes de référence

    func referenceItems(_ list: ReferenceList) async throws -> [ReferenceItem] {
        try await self.list(list.query)
    }

    /// Une ligne, ou le refus OL034 : supprimée depuis que la liste s'est affichée.
    func referenceItem(_ list: ReferenceList, id: String) async throws -> ReferenceItem {
        let rows: [ReferenceItem] = try await self.list(list.query(id: id))
        guard let item = rows.first else { throw OverlearnRequestFailure(errorKey: "error.OL034") }
        return item
    }

    /// Les matières que cite la condition d'un badge, ou les badges qui débloquent une
    /// pièce d'avatar. Fermées ou en brouillon comprises : elles se nomment.
    func itemsCited(by list: ReferenceList) async throws -> [ReferenceItem] {
        switch list {
        case .badges: return try await referenceItems(.subjects)
        case .avatar: return try await referenceItems(.badges)
        case .subjects, .levels, .themes, .faq: return []
        }
    }

    /// Chaque compte échoue seul, et le dit : voir `LevelCounts`.
    func levelCounts() async -> LevelCounts {
        async let coverage = try? await coverageRows(includingClosed: true)
        async let children = try? await enrolledChildren()
        return await LevelCounts(coverage: coverage, children: children)
    }

    private func enrolledChildren() async throws -> [LevelChildren] {
        try await value("children_count_by_level")
    }

    /**
     Ce qui empêche de publier un thème ou un badge, ou de supprimer une question.

     Un appel par ligne, comme sur le site : ces listes tiennent sur un écran. Un motif
     non lu fait échouer la lecture entière : l'écran dirait sinon « Prêt à publier ».
     */
    func blockers(_ list: ReferenceList, _ ids: [String]) async throws -> [String: String] {
        guard let entity = list.entity else { return [:] }
        if list == .faq {
            return try await blockers(ids) { try await self.deleteBlocker(entity, id: $0) }
        }
        return list.explainsPublishing ? try await publishBlockers(entity, ids) : [:]
    }

    /// Ce qui empêche de publier chacune de ces lignes.
    func publishBlockers(
        _ entity: ContentEntity, _ ids: [String]
    ) async throws -> [String: String] {
        try await blockers(ids) { try await self.publishBlocker(entity, id: $0) }
    }

    private func blockers(
        _ ids: [String], _ ask: @escaping @Sendable (String) async throws -> String?
    ) async throws -> [String: String] {
        try await withThrowingTaskGroup(of: (String, String?).self) { group in
            for id in ids { group.addTask { (id, try await ask(id)) } }
            var result: [String: String] = [:]
            for try await (id, blocker) in group { result[id] = blocker }
            return result
        }
    }

    func highestRank(_ list: ReferenceList) async throws -> Int? {
        let rows: [ReferenceItem] = try await self.list(list.lastQuery)
        return rows.first?.sortOrder
    }

    func moveQuestion(id: String, up isUp: Bool) async throws {
        _ = try await call(
            "move_faq_item", ["p_id": .text(id), "p_direction": .text(isUp ? "up" : "down")])
    }

    // ------------------------------------------------------- les textes d'interface

    func missingTexts(_ language: EditLanguage) async throws -> [String] {
        // Le français est la référence : il ne lui manque rien, par définition.
        if language.isRequired { return [] }
        let rows: [MissingText] = try await value(
            "ui_strings_missing", ["p_lang": .text(language.rawValue)])
        return rows.map(\.key)
    }

    /// `nil` : cette clé n'est pas écrite dans cette langue.
    func interfaceText(_ key: String, _ language: EditLanguage) async throws -> InterfaceText? {
        let rows: [InterfaceText] = try await list(InterfaceTexts.one(key, language))
        return rows.first
    }

    func saveInterfaceText(
        _ key: String, _ language: EditLanguage, _ value: String
    ) async throws {
        try await upsert(
            table: InterfaceTexts.table,
            values: [
                "key": .text(key), "lang": .text(language.rawValue), "value": .text(value),
            ], keys: ["key", "lang"], column: "key")
    }

    // --------------------------------------------------------------- le site public

    func siteImages() async throws -> [AdminMedia] {
        try await list(MediaForm.query)
    }

    /// L'image du bandeau, ou une chaîne vide : l'accueil réel de l'élève.
    func heroImage() async throws -> String {
        let rows: [TextSetting] = try await list(
            AdminListQuery(
                table: "app_settings", columns: "value", filters: ["key": SiteHero.setting],
                order: "key", limit: 1))
        return rows.first?.value ?? ""
    }

    func chooseHeroImage(_ id: String) async throws {
        try await update(
            table: "app_settings", values: ["value": .text(id)], column: "key",
            equals: SiteHero.setting)
    }
}

private struct TextSetting: Decodable { let value: String? }
