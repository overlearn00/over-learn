import OverlearnKit
import SwiftUI

/**
 CRÉER OU MODIFIER UNE LIGNE D'UNE LISTE DE RÉFÉRENCE. Créer mène à modifier, sur
 place, comme pour les contenus.
 */
struct ReferenceEditorView: View {
    let kind: ReferenceList
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var editor: ReferenceEditor

    init(kind: ReferenceList, id: String?, staff: StaffStore, translations: TranslationStore) {
        self.kind = kind
        self.translations = translations
        _editor = State(initialValue: ReferenceEditor(list: kind, id: id, staff: staff))
    }

    private var translator: Translator { translations.translator }
    private var words: ReferenceWords { ReferenceWords(kind) }

    var body: some View {
        PageScaffold(
            titleKey: words.newKey, title: editor.item?.title(translator.locale),
            translator: translator, scheme: scheme, identifier: "edition-\(kind.rawValue)",
            messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            if editor.state.hasLoaded {
                if let item = editor.item { reminder(item) }
                // Ce qui serait tapé pendant l'enregistrement serait écrasé par la
                // relecture qui le suit.
                Group {
                    ReferenceFields(
                        kind: kind, form: $editor.form, subjects: editor.cited,
                        translator: translator, scheme: scheme)
                }
                .disabled(editor.state.isWorking)
                Button {
                    closeKeyboard()
                    Task { await editor.save() }
                } label: {
                    Text(translator("common.save"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(editor.state.isWorking)
                .accessibilityIdentifier("bouton-enregistrer")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
    }

    /// Ce qu'il faut savoir avant de changer : code, publication, enfants inscrits.
    @ViewBuilder private func reminder(_ item: ReferenceItem) -> some View {
        if kind != .faq { note(item.id, "identifiant") }
        if kind.explainsPublishing {
            if let blocker = editor.blocker {
                note(
                    translator("admin.blocked", ["reason": .text(blocker)]), "motif-non-publiable")
            } else {
                note(translator("admin.publishable"), "pret-a-publier")
            }
        }
        if let rule = translator.badgeRule(item.rule, subjects: editor.cited) {
            note(
                translator("admin.badge.rule.current", ["rule": .text(rule)]),
                "condition-actuelle")
        }
        if kind == .levels {
            // Répété ici : c'est l'écran où l'on ferme.
            AdminText(
                text: translator.children(editor.counts.children(item.id)), scheme: scheme
            )
            .accessibilityIdentifier("enfants-inscrits")
        }
    }

    private func note(_ text: String, _ identifier: String) -> some View {
        AdminText(
            text: text, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall
        )
        .accessibilityIdentifier(identifier)
    }
}

private struct ReferenceFields: View {
    let kind: ReferenceList
    let form: Binding<StaffForm>
    let subjects: [ReferenceItem]
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        if form.wrappedValue.values[ReferenceField.identifier] != nil {
            StaffField(
                titleKey: kind == .themes ? "admin.theme.slug" : "admin.badge.code",
                field: ReferenceField.identifier, form: form, translator: translator,
                scheme: scheme, isProse: false)
        }
        switch kind {
        case .subjects: subject
        case .levels:
            checkbox(
                "admin.level.active", ReferenceField.isActive,
                hint: translator("admin.level.active.hint"))
        case .themes: theme
        case .badges: badge
        case .faq: question
        case .avatar: EmptyView()
        }
    }

    @ViewBuilder private var subject: some View {
        field("admin.subject.label", ReferenceField.label)
        field(
            "admin.subject.shortLabel", ReferenceField.shortLabel,
            hint: translator("admin.subject.shortLabel.hint"))
        number("admin.subject.order", ReferenceField.order)
        checkbox("admin.subject.active", ReferenceField.isActive)
    }

    @ViewBuilder private var theme: some View {
        field("admin.theme.label", ReferenceField.label)
        field("admin.theme.description", ReferenceField.description, lines: 2)
        number("admin.theme.order", ReferenceField.order)
        if form.wrappedValue.values[ReferenceField.isActive] != nil {
            checkbox("admin.theme.active", ReferenceField.isActive)
        }
    }

    @ViewBuilder private var badge: some View {
        field("admin.badge.label", ReferenceField.label)
        field("admin.badge.description", ReferenceField.description, lines: 2)
        StaffField(
            titleKey: "admin.badge.icon", field: ReferenceField.icon, form: form,
            translator: translator, scheme: scheme, hint: translator("admin.badge.icon.hint"),
            isProse: false)
        number("admin.theme.order", ReferenceField.order)
        condition
    }

    /// La condition d'un badge : son genre, puis les seuls champs que ce genre emploie.
    @ViewBuilder private var condition: some View {
        let chosen = BadgeRuleKind(rawValue: form.wrappedValue[ReferenceField.ruleKind])
        // Aucune condition que l'écran sache dire : le choix reste vide, et la
        // condition telle quelle.
        picker(
            "admin.badge.rule", ReferenceField.ruleKind,
            BadgeRuleKind.allCases.map { ($0.rawValue, translator($0.labelKey)) })
        switch chosen {
        case .streakDays:
            number("admin.badge.rule.count", ReferenceField.ruleCount)
        case .correctAnswers:
            number("admin.badge.rule.count", ReferenceField.ruleCount)
            checkbox("admin.badge.rule.withoutHints", ReferenceField.ruleWithoutHints)
            picker(
                "admin.badge.rule.subject", ReferenceField.ruleSubject,
                [("", translator("admin.badge.rule.subject.any"))] + offeredSubjects)
        case .subjectMastery:
            picker(
                "admin.badge.rule.subject", ReferenceField.ruleSubject,
                offeredSubjects)
            number("admin.badge.rule.threshold", ReferenceField.ruleThreshold)
            number(
                "admin.badge.rule.minAnswers", ReferenceField.ruleMinAnswers,
                hint: translator("admin.badge.rule.minAnswers.hint"))
        case nil:
            EmptyView()
        }
    }

    private var offeredSubjects: [(value: String, label: String)] {
        subjects.filter(\.isActive).map { ($0.id, $0.title(translator.locale)) }
    }

    @ViewBuilder private var question: some View {
        AdminText(
            text: translator("admin.faq.lang.hint"), scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
        ForEach(EditLanguage.allCases) { language in
            let name = translator(language.labelKey)
            StaffField(
                titleKey: "admin.faq.question",
                title: "\(translator("admin.faq.question")) · \(name)",
                field: ReferenceField.question(language), form: form, translator: translator,
                scheme: scheme, lines: 2)
            StaffField(
                titleKey: "admin.faq.answer", title: "\(translator("admin.faq.answer")) · \(name)",
                field: ReferenceField.answer(language), form: form, translator: translator,
                scheme: scheme, lines: 4)
        }
    }

    // ----------------------------------------------------------------- briques

    private func field(
        _ titleKey: String, _ name: String, hint: String? = nil, lines: Int = 1
    ) -> some View {
        StaffField(
            titleKey: titleKey, field: name, form: form, translator: translator, scheme: scheme,
            hint: hint, lines: lines)
    }

    /// Pas de clavier à chiffres seuls : il n'a pas de touche pour le fermer.
    private func number(_ titleKey: String, _ name: String, hint: String? = nil) -> some View {
        StaffField(
            titleKey: titleKey, field: name, form: form, translator: translator, scheme: scheme,
            hint: hint, isProse: false, keyboard: .numbersAndPunctuation)
    }

    private func checkbox(_ titleKey: String, _ name: String, hint: String? = nil) -> some View {
        StaffCheckbox(
            titleKey: titleKey, field: name, form: form, translator: translator, scheme: scheme,
            hint: hint)
    }

    private func picker(
        _ titleKey: String, _ name: String, _ options: [(value: String, label: String)]
    ) -> some View {
        StaffPicker(
            titleKey: titleKey, field: name, form: form, options: options,
            translator: translator, scheme: scheme)
    }
}
