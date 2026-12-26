import OverlearnKit
import SwiftUI

/// CHAQUE MOT DE L'APPLICATION — port de `app/admin/textes-interface`.
struct InterfaceTextsView: View {
    let translations: TranslationStore
    let edit: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var list: InterfaceTextsStore
    /// Un bouton, et pas une requête par lettre tapée.
    @State private var typed = ""

    init(
        staff: StaffStore, translations: TranslationStore, edit: @escaping (AdminRoute) -> Void
    ) {
        self.translations = translations
        self.edit = edit
        _list = State(initialValue: InterfaceTextsStore(gateway: staff.gateway))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.strings.title", translator: translator, scheme: scheme,
            identifier: "liste-strings", introKey: "admin.strings.intro",
            messageTick: list.state.messageTick
        ) {
            note("admin.strings.placeholders")
            note("admin.strings.icu")
            EditLanguagePicker(
                selection: $list.request.language, isEmpty: false, translator: translator,
                scheme: scheme)
            search
            ScreenMessages(state: list.state, translator: translator, scheme: scheme) {
                Task { await list.load() }
            }
            if list.state.hasLoaded {
                if !list.request.language.isRequired { missing }
                results
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await list.load() }
        .task(id: list.request) { await list.load() }
    }

    private func note(_ key: String) -> some View {
        AdminText(
            text: translator(key), scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
    }

    private var search: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                TokenField(
                    titleKey: "admin.strings.search", text: $typed, translator: translator,
                    scheme: scheme, identifier: "champ-recherche"
                )
                .submitLabel(.search)
                .onSubmit { submit() }
                note("admin.strings.search.hint")
            }
            Button { submit() } label: { Text(translator("admin.filter.submit")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-chercher")
        }
    }

    private func submit() {
        closeKeyboard()
        list.request.search = typed
    }

    private var missing: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "admin.strings.missing.title", translator: translator, scheme: scheme)
                note("admin.strings.missing.intro")
                if list.missing.isEmpty { note("admin.strings.missing.none") }
                ForEach(list.missing.prefix(InterfaceTexts.missingLimit), id: \.self) { name in
                    Button { edit(.interfaceText(name, list.request.language)) } label: {
                        Text(name)
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("manquant-\(name)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("traductions-manquantes")
    }

    @ViewBuilder private var results: some View {
        if list.items.isEmpty {
            note("admin.strings.empty")
                .accessibilityIdentifier("liste-vide")
        } else {
            LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ForEach(list.items) { text in
                    InterfaceTextCard(text: text, translator: translator, scheme: scheme) {
                        edit(.interfaceText(text.key, list.request.language))
                    }
                }
            }
            ListFooter(
                shown: list.items.count, query: list.query, translator: translator,
                scheme: scheme)
        }
    }
}

/// Un texte, sa clé, et le geste qui le corrige. Sert aussi au site public.
struct InterfaceTextCard: View {
    let text: InterfaceText
    let translator: Translator
    let scheme: ColorScheme
    let edit: () -> Void

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                AdminText(text: text.value, scheme: scheme)
                if let context = text.context, !context.isEmpty { detail(context) }
                detail(text.key)
                Button(action: edit) { Text(translator("admin.action.edit")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityLabel("\(translator("admin.action.edit")), \(text.key)")
                    .accessibilityIdentifier("modifier-\(text.key)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(text.key)")
    }

    private func detail(_ value: String) -> some View {
        AdminText(
            text: value, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
    }
}

/// UN TEXTE, corrigé dans une langue avec le français sous les yeux.
struct InterfaceTextView: View {
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var editor: InterfaceTextEditor

    init(key: String, language: EditLanguage, staff: StaffStore, translations: TranslationStore) {
        self.translations = translations
        _editor = State(
            initialValue: InterfaceTextEditor(key: key, language: language, staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.strings.title", translator: translator, scheme: scheme,
            identifier: "edition-texte-interface", messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            AdminColumn(title: translator("admin.strings.key"), value: editor.key, scheme: scheme)
            if let context = editor.context {
                AdminColumn(
                    title: translator("admin.strings.context"), value: context, scheme: scheme)
            }
            EditLanguagePicker(
                selection: $editor.language,
                isEmpty: editor.state.hasLoaded && editor.languageIsMissing,
                translator: translator, scheme: scheme
            )
            .disabled(editor.state.isWorking)
            if editor.state.hasLoaded { fields }
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: editor.language) { await editor.load() }
    }

    @ViewBuilder private var fields: some View {
        if let french = editor.reference {
            TokenCard(scheme: scheme) {
                AdminColumn(
                    title: translator(EditLanguage.fr.labelKey), value: french.value,
                    scheme: scheme)
            }
            .accessibilityIdentifier("reference-francaise")
        }
        StaffField(
            titleKey: "admin.strings.value", field: InterfaceTextEditor.field,
            form: $editor.form, translator: translator, scheme: scheme,
            hint: translator("admin.strings.placeholders"), lines: 4
        )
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
        history
    }

    @ViewBuilder private var history: some View {
        SectionTitle(key: "admin.strings.history", translator: translator, scheme: scheme)
        if editor.revisions.isEmpty {
            AdminText(
                text: translator("admin.strings.history.none"), scheme: scheme,
                color: .textSecondary)
        }
        ForEach(editor.revisions) { revision in
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    AdminText(
                        text: translator(
                            "admin.strings.history.was",
                            ["value": .text(revision.previousValue ?? "")]), scheme: scheme)
                    if let date = revision.changedAt {
                        AdminText(
                            text: translator(
                                "admin.updatedAt",
                                [
                                    "date": .text(
                                        OverlearnFormat.dateTime(date, translator.locale))
                                ]),
                            scheme: scheme, color: .textSecondary,
                            size: OverLearnTypography.textBodySmall)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("version-\(revision.id)")
        }
    }
}
