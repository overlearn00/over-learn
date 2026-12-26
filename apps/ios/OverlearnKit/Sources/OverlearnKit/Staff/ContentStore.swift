import Foundation
import Observation

/// Le dernier refus d'un écran, sous sa forme affichable.
public struct ContentFailure: Sendable, Equatable {
    public let key: String
    /// La demande n'est jamais arrivée : refaire a un sens.
    public let isOffline: Bool

    init(_ error: any Error) {
        let failure =
            error as? OverlearnRequestFailure
            ?? OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        key = failure.errorKey
        isOffline = failure.isOffline
    }
}

// ----------------------------------------------------------------------- la liste

/// Une liste de contenus : les filtres partent à la base, l'ordre en vient.
@Observable
@MainActor
public final class ContentListStore {
    public let entity: ContentEntity
    public var filters = ContentFilters()
    public private(set) var items: [ContentItem] = []
    public private(set) var references = ContentReferences()
    public private(set) var workflow = WorkflowSettings()
    public private(set) var hasLoaded = false
    public private(set) var isWorking = false
    public private(set) var failure: ContentFailure?
    public private(set) var noticeKey: String?
    public private(set) var messageTick = 0

    private let gateway: any StaffGateway

    public init(entity: ContentEntity, gateway: any StaffGateway) {
        self.entity = entity
        self.gateway = gateway
    }

    public func load() async {
        let asked = filters
        let (gateway, entity) = (self.gateway, self.entity)
        do {
            async let items = gateway.contents(entity, asked)
            async let workflow = gateway.workflowSettings()
            // Les libellés ne changent pas d'un filtre à l'autre : lus une fois.
            if !hasLoaded { references = try await gateway.references(for: entity) }
            let next = try await (items, workflow)
            // Le filtre a changé pendant la lecture : une autre réponse arrive.
            guard asked == filters else { return }
            self.items = next.0
            self.workflow = next.1
            failure = nil
            hasLoaded = true
        } catch {
            guard asked == filters, !Task.isCancelled else { return }
            refuse(error)
        }
    }

    public func setStatus(_ status: ContentStatus, of item: ContentItem) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await gateway.setStatus(status, of: entity, id: item.id)
            announce("admin.statusChanged")
            await load()
        } catch {
            refuse(error)
        }
    }

    public func announce(_ key: String?) {
        noticeKey = key
        failure = nil
        if key != nil { messageTick += 1 }
    }

    private func refuse(_ error: any Error) {
        failure = ContentFailure(error)
        noticeKey = nil
        messageTick += 1
    }
}

// ------------------------------------------------------------------- l'historique

@Observable
@MainActor
public final class ContentHistoryStore {
    public let entity: ContentEntity
    public let id: String
    public private(set) var revisions: [ContentRevision] = []
    public private(set) var people: [String: String] = [:]
    public private(set) var hasLoaded = false
    public private(set) var isWorking = false
    public private(set) var failure: ContentFailure?
    public private(set) var noticeKey: String?
    public private(set) var messageTick = 0

    private let gateway: any StaffGateway
    private let role: StaffRole
    private let staff: StaffStore

    public init(entity: ContentEntity, id: String, role: StaffRole, staff: StaffStore) {
        self.entity = entity
        self.id = id
        self.role = role
        self.staff = staff
        self.gateway = staff.gateway
    }

    /// Qui a modifié : l'adresse, à défaut l'identifiant, `nil` pour le système.
    public func author(of revision: ContentRevision) -> String? {
        revision.changedBy.map { people[$0] ?? $0 }
    }

    public func load() async {
        do {
            revisions = try await gateway.revisions(entity, id: id)
            failure = nil
            hasLoaded = true
        } catch {
            guard !Task.isCancelled else { return }
            refuse(error)
            return
        }
        // `staff_list` est réservée à l'administrateur. Un éditeur voit
        // l'identifiant, comme sur le site.
        if role == .admin, people.isEmpty, let staff = try? await gateway.staff() {
            people = Dictionary(
                staff.compactMap { member in member.email.map { (member.userId, $0) } },
                uniquingKeysWith: { first, _ in first })
        }
    }

    /// Restaurer garde une version de l'état actuel : le geste s'annule. Ce qui
    /// était tapé porte sur l'état d'avant et le recouvrirait : on l'oublie.
    public func restore(_ revision: ContentRevision) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await gateway.restore(entity, id: id, revision: revision.revision)
            staff.forgetDrafts(entity.table, id: id)
            noticeKey = "admin.history.restored"
            messageTick += 1
            await load()
        } catch {
            refuse(error)
        }
    }

    private func refuse(_ error: any Error) {
        failure = ContentFailure(error)
        noticeKey = nil
        messageTick += 1
    }
}

// --------------------------------------------------------------------- l'édition

/**
 ÉCRIRE UN CONTENU : le créer, puis le modifier une langue à la fois.

 Un formulaire PAR LANGUE, et ce qui est tapé reste dans `StaffStore` le temps de
 la visite : passer du français à l'anglais ou quitter l'écran ne perd rien. Un
 refus non plus — la saisie reste, avec sa phrase.
 */
@Observable
@MainActor
public final class ContentEditor {
    public enum Phase: Sendable { case loading, ready, failed }

    public let entity: ContentEntity
    public let timeZone: String
    public private(set) var phase = Phase.loading
    /// `nil` tant que le contenu n'existe pas en base.
    public private(set) var item: ContentItem?
    public private(set) var references = ContentReferences()
    public private(set) var workflow = WorkflowSettings()
    /// Les motifs viennent de la base, comme les refus qu'ils annoncent.
    public private(set) var publishBlocker: String?
    public private(set) var deleteBlocker: String?
    public private(set) var typeIsEditable = false
    public private(set) var isWorking = false
    public private(set) var failure: ContentFailure?
    public private(set) var noticeKey: String?
    public private(set) var messageTick = 0
    public var language = EditLanguage.fr

    private var forms: [EditLanguage: StaffForm] = [:]
    private var id: String?
    private var answer: String?
    private let gateway: any StaffGateway
    private let staff: StaffStore
    private let authorId: String
    private let illustration: @Sendable (String) async throws -> Data

    public init(
        entity: ContentEntity, id: String?, authorId: String, timeZone: String?,
        staff: StaffStore
    ) {
        self.entity = entity
        self.id = id
        self.authorId = authorId
        self.timeZone = timeZone ?? PublishAt.defaultTimeZone
        self.staff = staff
        self.gateway = staff.gateway
        self.illustration = staff.illustration
        for language in EditLanguage.allCases {
            forms[language] = staff.draft(entity.table, id: id, language)
        }
    }

    public var form: StaffForm {
        get { forms[language] ?? StaffForm() }
        set {
            forms[language] = newValue
            remember(language)
        }
    }

    private func remember(_ language: EditLanguage) {
        staff.keep(forms[language], entity.table, id: id, language)
    }

    /// Les champs de proposition à montrer dans cette langue.
    public var choiceSlots: Range<Int> {
        var saved: [String: ExerciseBody] = [:]
        if case .exercise(let item) = item { saved = item.content }
        return ExerciseForm.slots(form, language: language, saved: saved)
    }

    public var isNew: Bool { id == nil }
    /// La base n'a rien dans cette langue : les enfants verront le français.
    public var languageIsMissing: Bool { item?.isMissing(language) ?? true }

    // -------------------------------------------------------------- la lecture

    public func load() async {
        // Revenir de l'historique relit sans effacer l'écran.
        if phase == .failed { phase = .loading }
        noticeKey = nil
        // Une version restaurée depuis l'historique a fait oublier les saisies :
        // cet écran, resté dessous, les oublie aussi.
        forms = forms.filter { language, form in
            !form.isDirty || staff.draft(entity.table, id: id, language) != nil
        }
        do {
            references = try await gateway.references(for: entity)
            if id != nil {
                try await read()
            } else if forms[.fr] == nil {
                forms[.fr] = blank()
            }
            failure = nil
            phase = .ready
        } catch {
            guard !Task.isCancelled else { return }
            refuse(error)
            if phase == .loading { phase = .failed }
        }
    }

    /// Relit le contenu et ce que la base en dit. Une langue en cours de saisie
    /// garde ce qui est tapé.
    private func read() async throws {
        guard let id else { return }
        let (gateway, entity) = (self.gateway, self.entity)
        async let item = gateway.content(entity, id: id)
        async let workflow = gateway.workflowSettings()
        async let publishBlocker = gateway.publishBlocker(entity, id: id)
        async let deleteBlocker = gateway.deleteBlocker(entity, id: id)
        if entity == .exercise {
            async let answer = gateway.exerciseAnswer(id: id)
            async let untouched = gateway.exerciseIsUntouched(id: id)
            (self.answer, typeIsEditable) = try await (answer, untouched)
        }
        let read = try await (item, workflow, publishBlocker, deleteBlocker)
        self.item = read.0
        self.workflow = read.1
        self.publishBlocker = read.2
        self.deleteBlocker = read.3
        for language in EditLanguage.allCases where forms[language]?.isDirty != true {
            forms[language] = form(of: read.0, language)
        }
    }

    private func blank() -> StaffForm {
        let subject = references.subjects.first?.code ?? ""
        let level = references.levels.first?.code ?? ""
        switch entity {
        case .text:
            return TextForm.blank(
                subject: subject, level: level, theme: references.themes.first?.slug ?? "")
        case .lesson: return LessonForm.blank(subject: subject, level: level)
        default: return ExerciseForm.blank(subject: subject, level: level)
        }
    }

    private func form(of item: ContentItem, _ language: EditLanguage) -> StaffForm {
        switch item {
        case .exercise(let item):
            return ExerciseForm.edit(item, answer: answer, language: language, timeZone: timeZone)
        case .text(let item):
            return TextForm.edit(item, language: language, timeZone: timeZone)
        case .lesson(let item):
            return LessonForm.edit(item, language: language, timeZone: timeZone)
        }
    }

    // ------------------------------------------------------------- les écritures

    public func save() async {
        await work {
            if let id {
                // Relu juste avant d'écrire : la traduction qu'une collègue vient
                // d'enregistrer ne doit pas repartir avec la nôtre.
                let current = try await gateway.content(entity, id: id)
                try await gateway.update(
                    table: entity.table, values: try patch(current), column: "id", equals: id)
                if entity == .exercise, language.isRequired, let french = forms[.fr],
                    var english = forms[.en], english.isDirty
                {
                    ExerciseForm.realign(&english, after: french)
                    forms[.en] = english
                    remember(.en)
                }
                accept("admin.saved")
            } else {
                var values = try creation()
                values["created_by"] = .text(authorId)
                let created = try await gateway.insert(
                    table: entity.table, values: values, column: "id")
                staff.forgetDrafts(entity.table, id: nil)
                id = created
                accept("admin.created")
            }
        }
    }

    private func creation() throws -> ContentPatch {
        switch entity {
        case .text: return try TextForm.create(form)
        case .lesson: return try LessonForm.create(form)
        default: return try ExerciseForm.create(form)
        }
    }

    private func patch(_ current: ContentItem) throws -> ContentPatch {
        switch current {
        case .exercise(let item):
            return try ExerciseForm.update(
                form, language: language, current: item.content, typeIsEditable: typeIsEditable,
                timeZone: timeZone)
        case .text(let item):
            return try TextForm.update(
                form, language: language, current: item, timeZone: timeZone)
        case .lesson(let item):
            return try LessonForm.update(
                form, language: language, current: item, timeZone: timeZone)
        }
    }

    public func setStatus(_ status: ContentStatus) async {
        guard let id else { return }
        await work {
            try await gateway.setStatus(status, of: entity, id: id)
            say("admin.statusChanged")
        }
    }

    /// Vrai quand le contenu n'existe plus : l'écran revient à la liste.
    public func delete() async -> Bool {
        guard let id, !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await gateway.delete(entity, id: id)
            staff.forgetDrafts(entity.table, id: id)
            return true
        } catch {
            refuse(error)
            return false
        }
    }

    /// Un geste, puis la relecture. Le geste réussi reste annoncé même si la
    /// relecture échoue : il a eu lieu.
    private func work(_ gesture: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await gesture()
        } catch let refusal as ContentRefusal {
            forms[language]?.refuse(refusal.messageKey, fields: refusal.fields)
            failure = nil
            noticeKey = nil
            messageTick += 1
            return
        } catch {
            refuse(error)
            return
        }
        do {
            try await read()
        } catch {
            failure = ContentFailure(error)
        }
    }

    private func accept(_ key: String) {
        forms[language]?.accept()
        remember(language)
        say(key)
    }

    private func say(_ key: String) {
        forms[language]?.clearMessage()
        noticeKey = key
        failure = nil
        messageTick += 1
    }

    /// Un refus de la base. La saisie n'est jamais touchée.
    private func refuse(_ error: any Error) {
        forms[language]?.clearMessage()
        failure = ContentFailure(error)
        noticeKey = nil
        messageTick += 1
    }

    // ---------------------------------------------------------------- l'aperçu

    private var locale: OverlearnLocale { OverlearnLocale(tolerant: language.rawValue) }

    private var exerciseContent: [String: ExerciseBody] {
        var current: [String: ExerciseBody] = [:]
        if case .exercise(let saved) = item { current = saved.content }
        return ExerciseForm.content(form, language: language, current: current)
    }

    private var lessonBody: LessonBody? {
        var current: [String: LessonBody] = [:]
        if case .lesson(let saved) = item { current = saved.content }
        let content = LessonForm.content(form, language: language, current: current)
        return content[language.rawValue] ?? content[EditLanguage.fr.rawValue]
    }

    private func typed(_ field: String, over saved: LocalisedText?) -> LocalisedText {
        LocalisedEdit.write(saved, language, form[field])
    }

    private var savedText: AdminText? {
        if case .text(let saved) = item { return saved }
        return nil
    }

    private var savedLesson: AdminLesson? {
        if case .lesson(let saved) = item { return saved }
        return nil
    }

    private func filed(_ column: String, _ saved: String?) -> String {
        form.values[column] ?? saved ?? ""
    }

    /// Il y a quelque chose à montrer dans cette langue, ou son repli.
    public var canPreview: Bool {
        switch entity {
        case .text: return !localised(typed("body", over: savedText?.body), locale).isEmpty
        case .lesson: return lessonBody != nil
        default: return previewedExercise(textSlug: nil) != nil
        }
    }

    private func previewedExercise(textSlug: String?) -> Exercise? {
        var type = form["type"]
        if case .exercise(let saved) = item, type.isEmpty { type = saved.type.rawValue }
        return ContentPreview.exercise(
            type: type, subject: filed("subject_code", item?.subjectCode),
            content: exerciseContent, textSlug: textSlug, locale: locale)
    }

    /// L'aperçu de ce qui est à l'écran, enregistré ou non.
    public func preview() async -> ContentPreview? {
        do {
            switch entity {
            case .text:
                let media = references.media.first {
                    $0.id == filed("media_id", savedText?.mediaId)
                }
                let reading = try await self.reading(
                    title: typed("heading", over: savedText?.title),
                    body: typed("body", over: savedText?.body), media: media)
                return preview(PreviewGateway(reading: reading, illustration: illustration), reading)
            case .lesson:
                guard let lessonBody else { return nil }
                let detail = ResourceDetailRow(
                    mediaPath: nil, mediaAlt: nil,
                    pages: lessonBody.sections.map {
                        ResourcePageRow(heading: $0.heading, body: $0.body, kind: $0.kind)
                    }
                ).localised(locale)
                let reading = self.reading(
                    .lesson, title: typed("heading", over: savedLesson?.title), detail)
                return preview(PreviewGateway(reading: reading, illustration: illustration), reading)
            default:
                return try await exercisePreview()
            }
        } catch {
            refuse(error)
            return nil
        }
    }

    private func exercisePreview() async throws -> ContentPreview? {
        // Le texte rattaché se relit depuis la question, comme pour l'enfant.
        var saved: String?
        if case .exercise(let item) = item { saved = item.textId }
        let textId = filed("text_id", saved)
        var attached: PreviewReading?
        if let text = references.texts.first(where: { $0.id == textId }) {
            attached = try await reading(title: text.title, body: text.body, media: nil)
        }
        guard let exercise = previewedExercise(textSlug: attached?.entry.slug) else { return nil }
        let correct =
            language.isRequired
            ? ExerciseForm.answer(
                ExerciseForm.compact(ExerciseForm.labels(form)), checked: form["correct"])
            : answer
        let gateway = PreviewGateway(
            exercise: exercise, correctId: correct, maxTries: try await self.gateway.maxTries(),
            reading: attached, illustration: illustration)
        return preview(gateway, nil)
    }

    private func reading(
        title: LocalisedText, body: LocalisedText, media: AdminMedia?
    ) async throws -> PreviewReading {
        let pages = try await gateway.pages(of: localised(body, locale))
        let detail = ResourceDetailRow(
            mediaPath: media?.path, mediaAlt: media?.alt,
            pages: pages.map { ResourcePageRow(heading: nil, body: $0, kind: nil) }
        ).localised(locale)
        return reading(.text, title: title, detail)
    }

    private func reading(
        _ type: ResourceType, title: LocalisedText, _ detail: ResourceDetail
    ) -> PreviewReading {
        PreviewReading(
            entry: ContentPreview.entry(
                type, slug: "apercu", title: title,
                subject: filed("subject_code", item?.subjectCode),
                level: filed("level_code", item?.levelCode), pages: detail.pages.count,
                locale: locale),
            detail: detail)
    }

    private func preview(_ gateway: PreviewGateway, _ reading: PreviewReading?) -> ContentPreview {
        ContentPreview(
            child: ContentPreview.child(level: filed("level_code", item?.levelCode)),
            gateway: gateway, entry: reading?.entry, locale: locale)
    }
}
