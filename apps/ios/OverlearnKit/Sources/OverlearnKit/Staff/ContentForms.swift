import Foundation

/**
 LA SAISIE DES CONTENUS — port de `exercices/actions.ts`, `textes/actions.ts`,
 `lecons/actions.ts` et `lib/publish-at.ts`.

 Des fonctions pures : un formulaire entre, une écriture ou un refus sort. Ce
 qu'elles contrôlent est la SAISIE, dans l'ordre du site, pour dire la même phrase
 au même moment. Le droit de publier, les transitions et ce qu'il faut pour
 publier restent en base.

 Les champs portent les noms du site (`choice_0`, `section_heading_1`…).
 */

/// Un refus de saisie : la phrase, et les champs qu'elle concerne.
public struct ContentRefusal: Error, Sendable, Equatable {
    public let messageKey: String
    public let fields: [String: String]

    init(_ messageKey: String, _ fields: [String: String] = [:]) {
        self.messageKey = messageKey
        self.fields = fields
    }

    /// « Le français est obligatoire », avec chaque champ laissé vide.
    static func french(_ form: StaffForm, _ required: [String]) -> ContentRefusal {
        let empty = required.filter { form.trimmed($0).isEmpty }
        return ContentRefusal(
            "admin.error.frRequired",
            Dictionary(uniqueKeysWithValues: empty.map { ($0, "common.required") }))
    }
}

extension StaffForm {
    func trimmed(_ field: String) -> String {
        self[field].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Une écriture : colonne → valeur.
public typealias ContentPatch = [String: StaffJSON]

// ------------------------------------------------------------ la date de sortie

/**
 LA DATE DE MISE EN LIGNE, dans le fuseau du COMPTE et jamais celui du téléphone.

 Trois cas et non deux : un champ VIDE demande « en ligne avec le statut », un
 champ MAL REMPLI est une erreur. Les confondre effacerait en silence une rentrée
 réglée la semaine d'avant.
 */
public enum PublishAt: Sendable, Equatable {
    case empty
    case at(String)
    case invalid

    public static let field = "publish_at"
    /// Le défaut de la base, quand le compte n'annonce pas son fuseau.
    public static let defaultTimeZone = "Europe/Paris"

    /// Ce que la personne a écrit. Postgres reçoit le NOM du fuseau et convertit
    /// lui-même : un décalage calculé en hiver serait faux en été.
    public static func parse(_ typed: String, timeZone: String) -> PublishAt {
        let value = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return .empty }
        guard
            value.matches(#"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}"#)
        else { return .invalid }
        return .at("\(value.replacingOccurrences(of: "T", with: " ")):00 \(timeZone)")
    }

    /// L'instant enregistré, écrit `AAAA-MM-JJTHH:MM` dans le fuseau du compte.
    public static func typed(from stored: String?, timeZone: String) -> String {
        guard let stored, let date = OverlearnTimestamp.date(from: stored) else { return "" }
        return typed(from: date, timeZone: timeZone)
    }

    public static func typed(from date: Date, timeZone: String) -> String {
        let parts = calendar(timeZone).dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        return String(
            format: "%04d-%02d-%02dT%02d:%02d", parts.year ?? 0, parts.month ?? 0,
            parts.day ?? 0, parts.hour ?? 0, parts.minute ?? 0)
    }

    /// L'instant que désigne le champ, pour le sélecteur de date.
    public static func date(from typed: String, timeZone: String) -> Date? {
        guard case .at = parse(typed, timeZone: timeZone) else { return nil }
        let numbers = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            .split { "-T:".contains($0) }.compactMap { Int($0) }
        guard numbers.count == 5 else { return nil }
        return calendar(timeZone).date(
            from: DateComponents(
                year: numbers[0], month: numbers[1], day: numbers[2], hour: numbers[3],
                minute: numbers[4]))
    }

    public static func calendar(_ timeZone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let zone = TimeZone(identifier: timeZone) ?? TimeZone(identifier: defaultTimeZone) {
            calendar.timeZone = zone
        }
        return calendar
    }

    /// Ce qu'il faut écrire. Un formulaire SANS ce champ (création, traduction)
    /// n'écrit rien : un `null` posé par accident effacerait une date réglée.
    static func patch(_ form: StaffForm, timeZone: String) throws -> ContentPatch {
        guard let typed = form.values[field] else { return [:] }
        switch parse(typed, timeZone: timeZone) {
        case .empty: return [field: .null]
        case .at(let value): return [field: .text(value)]
        case .invalid:
            throw ContentRefusal("admin.error.publishAt", [field: "admin.error.publishAt"])
        }
    }
}

extension String {
    /// La chaîne ENTIÈRE correspond, sauts de ligne compris.
    fileprivate func matches(_ pattern: String) -> Bool {
        range(of: "\\A(?:\(pattern))\\z", options: .regularExpression) != nil
    }
}

/// L'identifiant d'adresse : minuscules, chiffres et tirets.
public enum ContentSlug {
    public static func isValid(_ slug: String) -> Bool {
        slug.matches("[a-z0-9]+(?:-[a-z0-9]+)*")
    }

    static func read(_ form: StaffForm, field: String = "slug") throws -> String {
        let slug = form.trimmed(field)
        guard isValid(slug) else {
            throw ContentRefusal("admin.error.slug", [field: "admin.error.slug"])
        }
        return slug
    }
}

/// Le rangement, écrit en français seulement : une traduction traduit des
/// phrases, elle ne range pas un contenu.
private func filing(_ form: StaffForm) -> ContentPatch {
    var patch: ContentPatch = [:]
    for column in ["subject_code", "level_code"] where !form[column].isEmpty {
        patch[column] = .text(form[column])
    }
    return patch
}

func localisedJSON(_ text: LocalisedText) -> StaffJSON {
    .object(text.mapValues { .text($0) })
}

// ----------------------------------------------------------------- les exercices

public enum ExerciseForm {
    /// Six propositions au plus. Leur identifiant est leur POSITION.
    public static let choiceIDs = ["a", "b", "c", "d", "e", "f"]
    /// Un nouvel exercice en montre quatre.
    static let minSlots = 4

    public static func choiceField(_ slot: Int) -> String { "choice_\(slot)" }

    /**
     Les champs à montrer. En français, autant que de propositions enregistrées,
     quatre au moins et six au plus : à quatre fixes, la cinquième d'un exercice
     importé disparaissait au premier enregistrement. Dans une traduction,
     exactement celles du français.
     */
    static func slots(
        _ form: StaffForm, language: EditLanguage, saved: [String: ExerciseBody]
    ) -> Range<Int> {
        let count = min(
            saved[EditLanguage.fr.rawValue]?.choices.count ?? 0, choiceIDs.count)
        guard language.isRequired else { return 0..<count }
        // Une proposition tapée reste montrée, même si le français enregistré en a
        // perdu entre-temps : elle partirait sans être vue.
        let typed = (labels(form).lastIndex { !$0.isEmpty } ?? -1) + 1
        return 0..<max(count, typed, minSlots)
    }

    public static func blank(subject: String, level: String) -> StaffForm {
        StaffForm([
            "type": ExerciseType.reformulation.rawValue, "subject_code": subject,
            "level_code": level, "text_id": "", "correct": choiceIDs[0],
        ])
    }

    /// Le formulaire d'une langue. Le rangement, la bonne réponse et la date
    /// n'existent qu'en français.
    public static func edit(
        _ item: AdminExercise, answer: String?, language: EditLanguage, timeZone: String
    ) -> StaffForm {
        let french = item.content[EditLanguage.fr.rawValue]
        let body = item.content[language.rawValue]
        var values = ["prompt": body?.prompt ?? "", "explanation": body?.explanation ?? ""]
        for slot in choiceIDs.indices {
            if language.isRequired {
                let choices = body?.choices ?? []
                values[choiceField(slot)] = choices.indices.contains(slot) ? choices[slot].label : ""
            } else if let french, french.choices.indices.contains(slot) {
                // Une traduction suit l'IDENTIFIANT français, pas le rang.
                let id = french.choices[slot].id
                values[choiceField(slot)] = body?.choices.first { $0.id == id }?.label ?? ""
            }
        }
        if language.isRequired {
            // Réponse illisible, ou hors des champs : RIEN n'est coché, et
            // l'enregistrement la demande. Cocher la première changerait la bonne
            // réponse sans que personne l'ait décidé.
            let slot = french?.choices.firstIndex { $0.id == answer }
            values["correct"] =
                slot.flatMap { choiceIDs.indices.contains($0) ? choiceIDs[$0] : nil } ?? ""
            values["type"] = item.type.rawValue
            values["subject_code"] = item.subjectCode
            values["level_code"] = item.levelCode
            values["text_id"] = item.textId ?? ""
            values[PublishAt.field] = PublishAt.typed(from: item.publishAt, timeZone: timeZone)
        }
        return StaffForm(values)
    }

    static func labels(_ form: StaffForm) -> [String] {
        choiceIDs.indices.map { form.trimmed(choiceField($0)) }
    }

    /// Une proposition gardée : d'où elle vient, et son nouvel identifiant.
    struct Kept: Equatable {
        let slot: Int
        let choice: ExerciseChoice
    }

    /// Les champs vides disparaissent et les suivants REMONTENT : si la deuxième
    /// est vide et la troisième remplie, celle-ci devient `b`.
    static func compact(_ labels: [String]) -> [Kept] {
        labels.enumerated().filter { !$0.element.isEmpty }.enumerated().map { rank, kept in
            Kept(slot: kept.offset, choice: ExerciseChoice(id: choiceIDs[rank], label: kept.element))
        }
    }

    /// La bonne réponse, recalculée depuis la POSITION cochée. `nil` quand elle
    /// désigne un champ vide.
    static func answer(_ kept: [Kept], checked: String) -> String? {
        guard let slot = choiceIDs.firstIndex(of: checked) else { return nil }
        return kept.first { $0.slot == slot }?.choice.id
    }

    /// Le contenu après cette saisie, sans contrôle : sert à écrire ET à
    /// prévisualiser un brouillon incomplet.
    static func content(
        _ form: StaffForm, language: EditLanguage, current: [String: ExerciseBody]
    ) -> [String: ExerciseBody] {
        let french = EditLanguage.fr.rawValue
        let reference = current[french]?.choices ?? []
        let labels = labels(form)
        var content = current
        var body = ExerciseBody(
            prompt: form.trimmed("prompt"), explanation: form.trimmed("explanation"))

        if language.isRequired {
            let kept = compact(labels)
            body.choices = kept.map(\.choice)
            content[french] = body
            /*
              LES TRADUCTIONS SUIVENT LEUR PROPOSITION. La base exige les mêmes
              identifiants dans toutes les langues. Sans ce report, retirer la
              deuxième proposition et en ajouter une quatrième laisserait
              l'anglais de l'ancienne `b` sous la nouvelle `b` : même compte,
              mêmes identifiants, et une mauvaise réponse pour l'enfant.
            */
            for (code, translation) in current where code != french {
                content[code]?.choices = kept.compactMap { item in
                    guard reference.indices.contains(item.slot) else { return nil }
                    let old = reference[item.slot].id
                    return translation.choices.first { $0.id == old }
                        .map { ExerciseChoice(id: item.choice.id, label: $0.label) }
                }
            }
            return content
        }

        // Une autre langue traduit des étiquettes, elle ne change pas la
        // structure : pas de proposition française, pas de traduction.
        body.choices = zip(reference, labels).compactMap { choice, label in
            label.isEmpty ? nil : ExerciseChoice(id: choice.id, label: label)
        }
        // Entièrement vidée, la langue est RETIRÉE : la cascade de repli voit un
        // trou et sert le français.
        content[language.rawValue] = body == ExerciseBody() ? nil : body
        return content
    }

    /// Le même report, pour une traduction tapée et pas encore enregistrée.
    static func realign(_ translation: inout StaffForm, after french: StaffForm) {
        let kept = compact(labels(french))
        let typed = choiceIDs.indices.map { translation[choiceField($0)] }
        for rank in choiceIDs.indices {
            if kept.indices.contains(rank) {
                translation[choiceField(rank)] = typed[kept[rank].slot]
            } else {
                translation.remove(choiceField(rank))
            }
        }
    }

    private static func json(_ content: [String: ExerciseBody]) -> StaffJSON {
        .object(content.mapValues(\.json))
    }

    private static func needsText(_ form: StaffForm) -> Bool {
        form["type"] == ExerciseType.comprehension.rawValue && form["text_id"].isEmpty
    }
    private static let textRefusal = ContentRefusal(
        "admin.error.comprehensionNeedsText", ["text_id": "common.required"])
    private static let answerRefusal = ContentRefusal(
        "admin.error.correct", ["correct": "admin.error.correct"])

    /// Ce que le français doit contenir pour partir.
    private static func requireFrench(_ form: StaffForm) throws -> [Kept] {
        let required = ["prompt", "explanation"]
        guard required.allSatisfy({ !form.trimmed($0).isEmpty }) else {
            throw ContentRefusal.french(form, required)
        }
        let kept = compact(labels(form))
        guard kept.count >= 2 else { throw ContentRefusal("admin.error.choices") }
        return kept
    }

    /// Un exercice naît TOUJOURS en brouillon : publier est un geste séparé.
    public static func create(_ form: StaffForm) throws -> ContentPatch {
        guard ExerciseType(rawValue: form["type"]) != nil else {
            throw ContentRefusal(OverlearnErrorKeys.generic)
        }
        let kept = try requireFrench(form)
        if needsText(form) { throw textRefusal }
        guard let answer = answer(kept, checked: form["correct"]) else { throw answerRefusal }
        return [
            "type": .text(form["type"]),
            "subject_code": .text(form["subject_code"]),
            "level_code": .text(form["level_code"]),
            "text_id": form["text_id"].isEmpty ? .null : .text(form["text_id"]),
            "content": json(content(form, language: .fr, current: [:])),
            "correct_choice_id": .text(answer),
        ]
    }

    /// `current` est relu juste avant : une traduction enregistrée entre-temps par
    /// quelqu'un d'autre reste en place.
    public static func update(
        _ form: StaffForm, language: EditLanguage, current: [String: ExerciseBody],
        typeIsEditable: Bool, timeZone: String
    ) throws -> ContentPatch {
        var patch = try PublishAt.patch(form, timeZone: timeZone)
        if language.isRequired {
            let kept = try requireFrench(form)
            guard let answer = answer(kept, checked: form["correct"]) else { throw answerRefusal }
            if needsText(form) { throw textRefusal }
            patch["correct_choice_id"] = .text(answer)
            patch["text_id"] = form["text_id"].isEmpty ? .null : .text(form["text_id"])
            // La base refuse de toute façon un type changé sur une question qui a
            // servi (OL066).
            if typeIsEditable { patch["type"] = .text(form["type"]) }
            patch.merge(filing(form)) { _, new in new }
        }
        patch["content"] = json(content(form, language: language, current: current))
        return patch
    }
}

// -------------------------------------------------------------------- les textes

public enum TextForm {
    public static func blank(subject: String, level: String, theme: String) -> StaffForm {
        StaffForm(["subject_code": subject, "level_code": level, "theme_slug": theme])
    }

    public static func edit(
        _ item: AdminText, language: EditLanguage, timeZone: String
    ) -> StaffForm {
        var values = [
            "heading": LocalisedEdit.read(item.title, language),
            "body": LocalisedEdit.read(item.body, language),
        ]
        if language.isRequired {
            // Publiée, l'adresse circule déjà : le champ n'existe qu'en brouillon.
            if item.status == .draft { values["slug"] = item.slug }
            values["subject_code"] = item.subjectCode
            values["level_code"] = item.levelCode
            values["theme_slug"] = item.themeSlug
            values["media_id"] = item.mediaId ?? ""
            values[PublishAt.field] = PublishAt.typed(from: item.publishAt, timeZone: timeZone)
        }
        return StaffForm(values)
    }

    private static func requireFrench(_ form: StaffForm) throws {
        let required = ["heading", "body"]
        guard required.allSatisfy({ !form.trimmed($0).isEmpty }) else {
            throw ContentRefusal.french(form, required)
        }
    }

    public static func create(_ form: StaffForm) throws -> ContentPatch {
        let slug = try ContentSlug.read(form)
        try requireFrench(form)
        return [
            "slug": .text(slug),
            "subject_code": .text(form["subject_code"]),
            "level_code": .text(form["level_code"]),
            "theme_slug": .text(form["theme_slug"]),
            "title": localisedJSON(LocalisedEdit.write(nil, .fr, form["heading"])),
            "body": localisedJSON(LocalisedEdit.write(nil, .fr, form["body"])),
        ]
    }

    public static func update(
        _ form: StaffForm, language: EditLanguage, current: AdminText, timeZone: String
    ) throws -> ContentPatch {
        var patch = try PublishAt.patch(form, timeZone: timeZone)
        if language.isRequired {
            try requireFrench(form)
            patch.merge(filing(form)) { _, new in new }
            // Le statut RELU décide : quelqu'un a pu publier depuis l'ouverture.
            if form.values["slug"] != nil, current.status == .draft {
                patch["slug"] = .text(try ContentSlug.read(form))
            }
        }
        if !form["theme_slug"].isEmpty { patch["theme_slug"] = .text(form["theme_slug"]) }
        if let media = form.values["media_id"] {
            patch["media_id"] = media.isEmpty ? .null : .text(media)
        }
        patch["title"] = localisedJSON(LocalisedEdit.write(current.title, language, form["heading"]))
        patch["body"] = localisedJSON(LocalisedEdit.write(current.body, language, form["body"]))
        return patch
    }
}

// -------------------------------------------------------------------- les leçons

public enum LessonForm {
    /// Le plafond du schéma JSON : vingt pages.
    public static let maxSections = 20
    static let minSlots = 6

    public static func headingField(_ number: Int) -> String { "section_heading_\(number)" }
    public static func bodyField(_ number: Int) -> String { "section_body_\(number)" }
    public static func kindField(_ number: Int) -> String { "section_kind_\(number)" }

    public static func blank(subject: String, level: String) -> StaffForm {
        StaffForm(["subject_code": subject, "level_code": level])
    }

    public static func edit(
        _ item: AdminLesson, language: EditLanguage, timeZone: String
    ) -> StaffForm {
        let body = item.content[language.rawValue]
        var values = [
            "heading": LocalisedEdit.read(item.title, language), "summary": body?.summary ?? "",
        ]
        for (index, section) in (body?.sections ?? []).enumerated() {
            values[headingField(index + 1)] = section.heading
            values[bodyField(index + 1)] = section.body
            values[kindField(index + 1)] = section.kind ?? ""
        }
        if language.isRequired {
            values[PublishAt.field] = PublishAt.typed(from: item.publishAt, timeZone: timeZone)
        }
        return StaffForm(values)
    }

    /// Les sections qui partiront : titre ET contenu. Un trou au milieu n'emporte
    /// pas les suivantes.
    static func sections(_ form: StaffForm) -> [LessonSection] {
        (1...maxSections).compactMap { number in
            let heading = form.trimmed(headingField(number))
            let body = form.trimmed(bodyField(number))
            guard !heading.isEmpty, !body.isEmpty else { return nil }
            let kind = form[kindField(number)]
            return LessonSection(
                heading: heading, body: body,
                kind: LessonSection.kinds.contains(kind) ? kind : nil)
        }
    }

    public static func sectionCount(_ form: StaffForm) -> Int { sections(form).count }

    /// Combien d'emplacements montrer : deux de plus que le dernier entamé, six
    /// au moins, vingt au plus.
    public static func slots(_ form: StaffForm) -> Int {
        let last =
            (1...maxSections).last {
                !form.trimmed(headingField($0)).isEmpty || !form.trimmed(bodyField($0)).isEmpty
            } ?? 0
        return min(max(last + 2, minSlots), maxSections)
    }

    static func content(
        _ form: StaffForm, language: EditLanguage, current: [String: LessonBody]
    ) -> [String: LessonBody] {
        let body = LessonBody(summary: form.trimmed("summary"), sections: sections(form))
        var content = current
        content[language.rawValue] = body.summary.isEmpty || body.sections.isEmpty ? nil : body
        return content
    }

    private static func json(_ content: [String: LessonBody]) -> StaffJSON {
        .object(content.mapValues(\.json))
    }

    /**
     UNE SECTION À MOITIÉ REMPLIE EST REFUSÉE, dans toutes les langues.

     Laissée de côté sans rien dire, elle faisait perdre un texte tapé. Vide des
     deux côtés, elle reste ignorée, même avec une nature choisie.
     */
    private static func requireWholeSections(_ form: StaffForm) throws {
        var missing: [String: String] = [:]
        for number in 1...maxSections {
            let (heading, body) = (headingField(number), bodyField(number))
            let isUntitled = form.trimmed(heading).isEmpty
            guard isUntitled != form.trimmed(body).isEmpty else { continue }
            missing[isUntitled ? heading : body] = "common.required"
        }
        if !missing.isEmpty { throw ContentRefusal("common.required", missing) }
    }

    private static func requireFrench(_ form: StaffForm) throws {
        guard !form.trimmed("heading").isEmpty, !form.trimmed("summary").isEmpty,
            !sections(form).isEmpty
        else {
            var required = ["heading", "summary"]
            if sections(form).isEmpty { required += [headingField(1), bodyField(1)] }
            throw ContentRefusal.french(form, required)
        }
    }

    public static func create(_ form: StaffForm) throws -> ContentPatch {
        let slug = try ContentSlug.read(form)
        try requireWholeSections(form)
        try requireFrench(form)
        return [
            "slug": .text(slug),
            "subject_code": .text(form["subject_code"]),
            "level_code": .text(form["level_code"]),
            "title": localisedJSON(LocalisedEdit.write(nil, .fr, form["heading"])),
            "content": json(content(form, language: .fr, current: [:])),
        ]
    }

    /// Le site ne range pas une leçon après coup : ni matière, ni niveau, ni
    /// identifiant dans ce formulaire.
    public static func update(
        _ form: StaffForm, language: EditLanguage, current: AdminLesson, timeZone: String
    ) throws -> ContentPatch {
        var patch = try PublishAt.patch(form, timeZone: timeZone)
        try requireWholeSections(form)
        if language.isRequired { try requireFrench(form) }
        patch["title"] = localisedJSON(
            LocalisedEdit.write(current.title, language, form["heading"]))
        patch["content"] = json(content(form, language: language, current: current.content))
        return patch
    }
}
