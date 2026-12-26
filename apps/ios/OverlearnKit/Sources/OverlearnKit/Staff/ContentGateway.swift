import Foundation

/**
 LES LECTURES ET LES ÉCRITURES DU LOT A2 : exercices, textes, leçons.

 Aucun statut n'est filtré et aucun rôle n'est vérifié : la politique `*_write_staff`
 rend les brouillons à l'équipe et à elle seule.
 */
extension StaffGateway {
    // ------------------------------------------------------------- les contenus

    public func contents(
        _ entity: ContentEntity, _ filters: ContentFilters = ContentFilters()
    ) async throws -> [ContentItem] {
        try await items(entity, filters.columns, limit: AdminListQuery.contentLimit)
    }

    /// Un contenu, ou le refus OL034 : supprimé depuis que la liste s'est affichée.
    public func content(_ entity: ContentEntity, id: String) async throws -> ContentItem {
        guard let item = try await items(entity, ["id": id], limit: 1).first else {
            throw OverlearnRequestFailure(errorKey: "error.OL034")
        }
        return item
    }

    private func items(
        _ entity: ContentEntity, _ filters: [String: String], limit: Int
    ) async throws -> [ContentItem] {
        func query(_ columns: String) -> AdminListQuery {
            AdminListQuery(
                table: entity.table, columns: columns, filters: filters, limit: limit)
        }
        switch entity {
        case .exercise:
            let rows: [AdminExercise] = try await list(query(AdminExercise.columns))
            return rows.map(ContentItem.exercise)
        case .text:
            let rows: [AdminText] = try await list(query(AdminText.columns))
            return rows.map(ContentItem.text)
        case .lesson:
            let rows: [AdminLesson] = try await list(query(AdminLesson.columns))
            return rows.map(ContentItem.lesson)
        default:
            throw OverlearnRequestFailure(errorKey: "error.OL035")
        }
    }

    /// La bonne réponse, par la fonction qui vérifie le rôle.
    public func exerciseAnswer(id: String) async throws -> String? {
        try await value("staff_exercise_answer", ["p_exercise_id": .text(id)])
    }

    /// Jamais publié, jamais tenté : son type peut encore changer.
    public func exerciseIsUntouched(id: String) async throws -> Bool {
        try await value("exercise_is_untouched", ["p_exercise_id": .text(id)])
    }

    // --------------------------------------------------------- les référentiels

    public func references(for entity: ContentEntity) async throws -> ContentReferences {
        async let subjects: [Subject] = ordered(
            "subjects", "code,label,short_label", ["is_active": "true"])
        // Tous les niveaux : un niveau fermé garde ses contenus.
        async let levels: [SchoolLevel] = ordered("school_levels", "code,label,is_active")
        async let themes: [AdminTheme] =
            try await entity == .text ? ordered("themes", "slug,label") : []
        async let media: [AdminMedia] =
            try await entity == .text
            ? list(
                AdminListQuery(table: "media", columns: "id,path,alt", order: "created_at")) : []
        async let texts: [AdminText] =
            try await entity == .exercise
            ? list(AdminListQuery(table: ContentEntity.text.table, columns: AdminText.columns))
            : []

        var references = ContentReferences()
        references.subjects = try await subjects
        references.levels = try await levels
        references.themes = try await themes
        references.media = try await media
        references.texts = try await texts
        return references
    }

    private func ordered<Row: Decodable>(
        _ table: String, _ columns: String, _ filters: [String: String] = [:]
    ) async throws -> [Row] {
        try await list(
            AdminListQuery(
                table: table, columns: columns, filters: filters, order: "sort_order",
                ascending: true))
    }

    // ----------------------------------------------------------- l'historique

    public func revisions(_ entity: ContentEntity, id: String) async throws -> [ContentRevision] {
        try await list(
            AdminListQuery(
                table: "content_revisions", columns: "id,revision,changed_at,changed_by,snapshot",
                filters: ["entity_type": entity.rawValue, "entity_id": id], order: "revision",
                limit: ContentRevision.limit))
    }

    public func restore(_ entity: ContentEntity, id: String, revision: Int) async throws {
        _ = try await call(
            "restore_content_revision",
            [
                "p_entity_type": .text(entity.rawValue), "p_entity_id": .text(id),
                "p_revision": .integer(revision),
            ])
    }

    // --------------------------------------------------------------- l'aperçu

    /// Le découpage en pages est celui de la BASE : un aperçu qui couperait
    /// ailleurs que l'écran de l'enfant ne montrerait rien d'utile.
    func pages(of body: String) async throws -> [String] {
        let size = try await setting("reading_page_chars", fallback: 900)
        return try await value(
            "paginate_body", ["p_body": .text(body), "p_chars": .integer(size)])
    }

    func maxTries() async throws -> Int {
        try await setting("attempts_max_tries_per_item", fallback: 2)
    }

    /// Un réglage entier. Le repli est celui d'`app_setting_int` en base.
    private func setting(_ key: String, fallback: Int) async throws -> Int {
        let rows: [IntegerSetting] = try await list(
            AdminListQuery(
                table: "app_settings", columns: "value", filters: ["key": key], order: "key",
                limit: 1))
        return rows.first?.value ?? fallback
    }
}

private struct IntegerSetting: Decodable { let value: Int }
