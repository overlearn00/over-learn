import Foundation

/// Les champs des fiches de référence.
public enum ReferenceField {
    /// L'identifiant, seulement à la création : d'autres tables le citent.
    public static let identifier = "identifier"
    public static let label = "label"
    public static let shortLabel = "short_label"
    public static let description = "description"
    public static let icon = "icon_name"
    public static let order = "sort_order"
    public static let isActive = "is_active"

    public static let ruleKind = "rule_kind"
    public static let ruleCount = "rule_count"
    public static let ruleWithoutHints = "rule_without_hints"
    public static let ruleSubject = "rule_subject"
    public static let ruleThreshold = "rule_threshold"
    public static let ruleMinAnswers = "rule_min_answers"

    public static func question(_ language: EditLanguage) -> String {
        "question_\(language.rawValue)"
    }
    public static func answer(_ language: EditLanguage) -> String {
        "answer_\(language.rawValue)"
    }

    /// Une case à cocher, dans un formulaire qui ne porte que du texte.
    public static func checked(_ isOn: Bool) -> String { isOn ? "1" : "" }
}

extension StaffForm {
    public func isChecked(_ field: String) -> Bool { !self[field].isEmpty }

    /// Un entier tapé, tronqué comme sur le site ; zéro si ce n'est pas un nombre.
    func integer(_ field: String) -> Int {
        guard let value = Double(trimmed(field)), value.isFinite else { return 0 }
        // Au-delà, c'est la base qui refuse, et non une conversion qui arrête tout.
        return Int(min(max(value, -1e15), 1e15))
    }
}

/**
 LA SAISIE DES LISTES DE RÉFÉRENCE — port de `updateSubjectAction`,
 `updateLevelAction`, `createThemeAction`, `createBadgeAction`, `saveFaqItemAction`
 et de leurs sœurs.

 Comme pour les contenus : seules les erreurs de saisie sont dites ici, et un champ
 traduisible garde toutes ses autres langues.
 */
public enum ReferenceForm {
    private static let defaultIcon = "star"
    /// Les rangs restent espacés : deux échanges ne renumérotent pas la liste.
    private static let rankStep = 10

    /// Le rang d'une nouvelle question : à la fin.
    static func nextRank(after highest: Int?) -> Int { (highest ?? 0) + rankStep }

    // ---------------------------------------------------------- remplir l'écran

    /// `nil` : une création.
    static func edit(_ list: ReferenceList, _ item: ReferenceItem?) -> StaffForm {
        let isNew = item == nil
        func french(_ text: LocalisedText?) -> String { LocalisedEdit.read(text, .fr) }
        var values: [String: String] = [:]
        if isNew, list != .faq { values[ReferenceField.identifier] = "" }

        switch list {
        case .subjects:
            values[ReferenceField.label] = french(item?.label)
            values[ReferenceField.shortLabel] = french(item?.shortLabel)
            values[ReferenceField.order] = String(item?.sortOrder ?? 0)
        case .themes:
            values[ReferenceField.label] = french(item?.label)
            values[ReferenceField.description] = french(item?.description)
            values[ReferenceField.order] = String(item?.sortOrder ?? 0)
        case .badges:
            values[ReferenceField.label] = french(item?.label)
            values[ReferenceField.description] = french(item?.description)
            values[ReferenceField.icon] = item?.iconName ?? ""
            values[ReferenceField.order] = String(item?.sortOrder ?? 0)
            values.merge(BadgeRule.fields(item?.rule, isNew: isNew)) { _, new in new }
        case .faq:
            for language in EditLanguage.allCases {
                values[ReferenceField.question(language)] = LocalisedEdit.read(
                    item?.question, language)
                values[ReferenceField.answer(language)] = LocalisedEdit.read(
                    item?.answer, language)
            }
        case .levels, .avatar:
            break
        }
        // Un thème naît proposé : la case n'apparaît qu'ensuite.
        if let item, [.subjects, .levels, .themes].contains(list) {
            values[ReferenceField.isActive] = ReferenceField.checked(item.isActive)
        }
        return StaffForm(values)
    }

    // ------------------------------------------------------------ lire la saisie

    /// `current` est la ligne RELUE juste avant d'écrire, `nil` à la création.
    static func patch(
        _ list: ReferenceList, _ form: StaffForm, current: ReferenceItem?
    ) throws -> ContentPatch {
        var patch: ContentPatch = [:]
        if current == nil, list != .faq {
            patch[list.identifierColumn] = .text(
                try ContentSlug.read(form, field: ReferenceField.identifier))
        }
        let required = requiredFields(list)
        guard required.allSatisfy({ !form.trimmed($0).isEmpty }) else {
            throw ContentRefusal.french(form, required)
        }
        if form.values[ReferenceField.label] != nil {
            patch["label"] = french(current?.label, form, ReferenceField.label)
        }
        if form.values[ReferenceField.order] != nil {
            patch["sort_order"] = .integer(form.integer(ReferenceField.order))
        }
        if form.values[ReferenceField.isActive] != nil {
            patch["is_active"] = .bool(form.isChecked(ReferenceField.isActive))
        }
        switch list {
        case .subjects:
            patch["short_label"] = french(
                current?.shortLabel, form, ReferenceField.shortLabel)
        case .themes:
            patch["description"] = french(
                current?.description, form, ReferenceField.description)
        case .badges:
            patch["description"] = french(
                current?.description, form, ReferenceField.description)
            let icon = form.trimmed(ReferenceField.icon)
            if !icon.isEmpty {
                patch["icon_name"] = .text(icon)
            } else if current == nil {
                patch["icon_name"] = .text(defaultIcon)
            }
            if let kind = BadgeRuleKind(rawValue: form[ReferenceField.ruleKind]) {
                if kind == .subjectMastery, form.trimmed(ReferenceField.ruleSubject).isEmpty {
                    throw ContentRefusal(
                        "common.required", [ReferenceField.ruleSubject: "common.required"])
                }
                patch["rule"] = BadgeRule.write(kind, form)
            }
        case .faq:
            patch["question"] = bothLanguages(current?.question, form, ReferenceField.question)
            patch["answer"] = bothLanguages(current?.answer, form, ReferenceField.answer)
        case .levels, .avatar:
            break
        }
        return patch
    }

    private static func requiredFields(_ list: ReferenceList) -> [String] {
        switch list {
        case .subjects, .themes: return [ReferenceField.label]
        case .badges: return [ReferenceField.label, ReferenceField.description]
        case .faq: return [ReferenceField.question(.fr), ReferenceField.answer(.fr)]
        case .levels, .avatar: return []
        }
    }

    /**
     Le français d'un champ traduisible, les autres langues gardées.

     VIDÉ, LE CHAMP ENTIER EST RETIRÉ. Un libellé court ou une description sans
     français est refusé par la base, même s'il reste de l'anglais, et ce qu'on
     demande en le vidant est de revenir au libellé complet.
     */
    private static func french(
        _ saved: LocalisedText?, _ form: StaffForm, _ field: String
    ) -> StaffJSON {
        let text = LocalisedEdit.write(saved, .fr, form[field])
        return LocalisedEdit.read(text, .fr).isEmpty ? .null : localisedJSON(text)
    }

    private static func bothLanguages(
        _ saved: LocalisedText?, _ form: StaffForm, _ field: (EditLanguage) -> String
    ) -> StaffJSON {
        localisedJSON(
            EditLanguage.allCases.reduce(saved ?? [:]) { text, language in
                LocalisedEdit.write(text, language, form[field(language)])
            })
    }
}
