import OverlearnKit
import SwiftUI
import UIKit

/**
 CRÉER OU MODIFIER UN CONTENU — port des pages `nouveau` et `[id]` des exercices,
 des textes et des leçons.

 Le même écran pour les six : créer mène à modifier, sur place, avec le message du
 site. Ce qui distingue un exercice d'une leçon est son formulaire.
 */
struct ContentEditorView: View {
    let entity: ContentEntity
    let role: StaffRole
    let staff: StaffStore
    let translations: TranslationStore
    let go: (ContentRoute) -> Void
    let open: (AdminEntry) -> Void
    /// Le contenu est supprimé : retour à la liste.
    let deleted: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var editor: ContentEditor
    @State private var preview: ContentPreview?

    init(
        entity: ContentEntity, id: String?, role: StaffRole, authorId: String,
        timeZone: String?, staff: StaffStore, translations: TranslationStore,
        go: @escaping (ContentRoute) -> Void, open: @escaping (AdminEntry) -> Void,
        deleted: @escaping () -> Void
    ) {
        self.entity = entity
        self.role = role
        self.staff = staff
        self.translations = translations
        self.go = go
        self.open = open
        self.deleted = deleted
        _editor = State(
            initialValue: ContentEditor(
                entity: entity, id: id, authorId: authorId, timeZone: timeZone, staff: staff))
    }

    private var translator: Translator { translations.translator }
    private var words: ContentWords { ContentWords(entity) }

    var body: some View {
        PageScaffold(
            titleKey: editor.isNew ? words.createKey : words.editKey, translator: translator,
            scheme: scheme, identifier: "edition-\(entity.rawValue)",
            messageTick: editor.messageTick
        ) {
            messages
            switch editor.phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            case .failed:
                EmptyView()
            case .ready:
                if let item = editor.item {
                    publication(item)
                    EditLanguagePicker(
                        selection: $editor.language, isEmpty: editor.languageIsMissing,
                        translator: translator, scheme: scheme
                    )
                    .disabled(editor.isWorking)
                }
                // Ce qui serait tapé pendant l'enregistrement serait écrasé par
                // la relecture qui le suit.
                Group { fields }
                    .disabled(editor.isWorking)
                Button(action: save) { Text(translator("common.save")) }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(editor.isWorking)
                    .accessibilityIdentifier("bouton-enregistrer")
                Button { Task { preview = await editor.preview() } } label: {
                    Text(translator("admin.preview.title"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .opacity(editor.canPreview ? 1 : 0.6)
                .disabled(!editor.canPreview)
                .accessibilityIdentifier("bouton-apercu")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
        .fullScreenCover(item: $preview) { preview in
            ContentPreviewView(
                preview: preview, translations: translations,
                subjectName: { editor.references.subjectName($0, translator.locale) }
            ) { self.preview = nil }
        }
    }

    /// La saisie se ferme D'ABORD. Un champ resté actif reprenait la main une fois
    /// l'enregistrement fini, et ramenait la page à lui : « enregistré » se disait
    /// en haut, hors de vue.
    private func save() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        Task { await editor.save() }
    }

    @ViewBuilder private var messages: some View {
        StatusMessage(
            key: editor.noticeKey, tone: .success, translator: translator, scheme: scheme,
            identifier: "message-succes")
        StatusMessage(
            key: editor.form.messageKey ?? editor.failure?.key, tone: .error,
            translator: translator, scheme: scheme, identifier: "message-erreur",
            retry: editor.phase == .failed ? { Task { await editor.load() } } : nil)
    }

    // ------------------------------------------------------------- publication

    private func publication(_ item: ContentItem) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(heading(item))
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)
                StatusTag(status: item.status, translator: translator, scheme: scheme)
                publishState(item)
                TransitionButtons(
                    status: item.status, role: role, settings: editor.workflow,
                    publishBlocker: editor.publishBlocker, isWorking: editor.isWorking,
                    translator: translator, scheme: scheme
                ) { status in Task { await editor.setStatus(status) } }
                Button { go(.history(entity, id: item.id)) } label: {
                    Text(translator("admin.action.history"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-historique")
                DeleteButton(
                    blocker: editor.deleteBlocker, isWorking: editor.isWorking,
                    translator: translator, scheme: scheme
                ) {
                    Task {
                        guard await editor.delete() else { return }
                        staff.announce("admin.deleted")
                        deleted()
                    }
                }
            }
        }
    }

    private func heading(_ item: ContentItem) -> String {
        if case .exercise(let exercise) = item { return translator(exercise.type.labelKey) }
        return item.title(translator.locale)
    }

    /// Le motif est écrit sous « Publier » quand ce bouton existe. Sinon il se
    /// dit ici : un contenu en ligne peut avoir cessé d'être publiable.
    @ViewBuilder private func publishState(_ item: ContentItem) -> some View {
        let offersPublish = editor.workflow.transitions(from: item.status, role: role)
            .contains(.published)
        if let blocker = editor.publishBlocker {
            if !offersPublish {
                AdminText(
                    text: translator("admin.blocked", ["reason": .text(blocker)]),
                    scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textBodySmall
                )
                .accessibilityIdentifier("motif-non-publiable")
            }
        } else {
            AdminText(
                text: translator("admin.publishable"), scheme: scheme, color: .textSecondary,
                size: OverLearnTypography.textBodySmall
            )
            .accessibilityIdentifier("pret-a-publier")
        }
    }

    // ------------------------------------------------------------- formulaires

    @ViewBuilder private var fields: some View {
        switch entity {
        case .text:
            TextFields(
                editor: editor, form: $editor.form, translator: translator, scheme: scheme,
                open: open)
        case .lesson:
            LessonFields(
                editor: editor, form: $editor.form, translator: translator, scheme: scheme)
        default:
            ExerciseFields(
                editor: editor, form: $editor.form, translator: translator, scheme: scheme)
        }
        // Une décision de calendrier : à la modification, et en français.
        if !editor.isNew, editor.language.isRequired {
            PublishAtField(
                form: $editor.form, timeZone: editor.timeZone, translator: translator,
                scheme: scheme)
        }
    }
}

/// La matière et le niveau : le rangement, qui ne se traduit pas.
private struct FilingFields: View {
    let editor: ContentEditor
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        StaffPicker(
            titleKey: "admin.subject", field: "subject_code", form: form,
            options: editor.references.subjectOptions(translator.locale), translator: translator,
            scheme: scheme)
        StaffPicker(
            titleKey: "admin.level", field: "level_code", form: form,
            options: editor.references.levelOptions(translator), translator: translator,
            scheme: scheme)
    }
}

private struct ExerciseFields: View {
    let editor: ContentEditor
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme

    private var isFrench: Bool { editor.language.isRequired }

    var body: some View {
        if isFrench {
            if editor.isNew || editor.typeIsEditable {
                StaffPicker(
                    titleKey: "admin.exercise.type", field: "type", form: form,
                    options: ExerciseType.allCases.map { ($0.rawValue, translator($0.labelKey)) },
                    translator: translator, scheme: scheme)
            }
            FilingFields(editor: editor, form: form, translator: translator, scheme: scheme)
            StaffPicker(
                titleKey: "admin.exercise.text", field: "text_id", form: form,
                options: [("", translator("admin.exercise.text.none"))]
                    + editor.references.texts.map {
                        ($0.id, localised($0.title, translator.locale, fallback: $0.slug))
                    },
                translator: translator, scheme: scheme,
                hint: translator("admin.exercise.text.hint"))
        }
        StaffField(
            titleKey: "admin.exercise.prompt", field: "prompt", form: form,
            translator: translator, scheme: scheme, lines: 3)
        ForEach(ExerciseForm.choiceIDs.indices, id: \.self) { slot in
            StaffField(
                titleKey: "admin.exercise.choice", titleVars: number(slot),
                field: ExerciseForm.choiceField(slot), form: form, translator: translator,
                scheme: scheme, hint: slot == 0 ? translator("admin.exercise.choice.hint") : nil)
        }
        if isFrench {
            StaffPicker(
                titleKey: "admin.exercise.correct", field: "correct", form: form,
                options: answers,
                translator: translator, scheme: scheme,
                hint: translator("admin.exercise.correct.hint"))
        }
        StaffField(
            titleKey: "admin.exercise.explanation", field: "explanation", form: form,
            translator: translator, scheme: scheme,
            hint: translator("admin.exercise.explanation.hint"), lines: 3)
    }

    /// Une bonne réponse que la base n'a pas su dire reste à choisir : la ligne
    /// vide n'existe que dans ce cas.
    private var answers: [(value: String, label: String)] {
        let choices: [(value: String, label: String)] =
            ExerciseForm.choiceIDs.enumerated().map { slot, id in
                (id, translator("admin.exercise.choice", number(slot)))
            }
        guard form.wrappedValue["correct"].isEmpty else { return choices }
        return [("", translator("common.required"))] + choices
    }

    private func number(_ slot: Int) -> MessageVars { ["n": .number(Double(slot + 1))] }
}

private struct TextFields: View {
    let editor: ContentEditor
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme
    let open: (AdminEntry) -> Void

    var body: some View {
        if editor.language.isRequired {
            // Absent une fois publié : l'adresse circule déjà.
            if editor.isNew || editor.item?.status == .draft {
                SlugField(
                    titleKey: "admin.text.slug", form: form, translator: translator,
                    scheme: scheme)
            }
            FilingFields(editor: editor, form: form, translator: translator, scheme: scheme)
            StaffPicker(
                titleKey: "admin.text.theme", field: "theme_slug", form: form,
                options: editor.references.themes.map { ($0.slug, $0.name(translator.locale)) },
                translator: translator, scheme: scheme)
            if !editor.isNew {
                StaffPicker(
                    titleKey: "admin.text.media", field: "media_id", form: form,
                    options: [("", translator("admin.text.media.none"))]
                        + editor.references.media.map { ($0.id, $0.name(translator.locale)) },
                    translator: translator, scheme: scheme,
                    hint: translator("admin.text.media.hint"))
                AdminLink(
                    title: translator("admin.media.new"), entry: .media, translator: translator,
                    scheme: scheme, identifier: "lien-ajouter-image", open: open)
            }
        }
        StaffField(
            titleKey: "admin.text.heading", field: "heading", form: form, translator: translator,
            scheme: scheme)
        StaffField(
            titleKey: "admin.text.body", field: "body", form: form, translator: translator,
            scheme: scheme, lines: 8)
    }
}

/// L'identifiant d'adresse, avec l'aide que les textes et les leçons partagent.
private struct SlugField: View {
    let titleKey: String
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        StaffField(
            titleKey: titleKey, field: "slug", form: form, translator: translator,
            scheme: scheme, hint: translator("admin.text.slug.hint"), isProse: false)
    }
}

private struct LessonFields: View {
    let editor: ContentEditor
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        if editor.isNew {
            SlugField(
                titleKey: "admin.lesson.slug", form: form, translator: translator, scheme: scheme)
            FilingFields(editor: editor, form: form, translator: translator, scheme: scheme)
        }
        StaffField(
            titleKey: "admin.lesson.heading", field: "heading", form: form,
            translator: translator, scheme: scheme)
        StaffField(
            titleKey: "admin.lesson.summary", field: "summary", form: form,
            translator: translator, scheme: scheme, hint: translator("admin.lesson.summary.hint"),
            lines: 3)

        SectionTitle(key: "admin.lesson.sections", translator: translator, scheme: scheme)
        AdminText(
            text: translator("admin.lesson.sections.hint"), scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
        AdminText(
            text: translator(
                "admin.lesson.section.count",
                ["count": .number(Double(LessonForm.sectionCount(form.wrappedValue)))]),
            scheme: scheme, color: .textSecondary, size: OverLearnTypography.textBodySmall
        )
        .accessibilityIdentifier("compte-de-sections")

        ForEach(1...LessonForm.slots(form.wrappedValue), id: \.self) { section($0) }
    }

    private func section(_ number: Int) -> some View {
        let vars: MessageVars = ["number": .number(Double(number))]
        return TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                StaffField(
                    titleKey: "admin.lesson.section.heading", titleVars: vars,
                    field: LessonForm.headingField(number), form: form, translator: translator,
                    scheme: scheme)
                StaffField(
                    titleKey: "admin.lesson.section.body", titleVars: vars,
                    field: LessonForm.bodyField(number), form: form, translator: translator,
                    scheme: scheme, lines: 5)
                StaffPicker(
                    titleKey: "admin.lesson.section.kind", titleVars: vars,
                    field: LessonForm.kindField(number), form: form, options: kinds,
                    translator: translator, scheme: scheme)
            }
        }
    }

    private var kinds: [(value: String, label: String)] {
        [("", translator("admin.lesson.section.kind.none"))]
            + LessonSection.kinds.map { ($0, translator("lesson.kind.\($0)")) }
    }
}
