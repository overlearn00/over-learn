import OverlearnKit
import SwiftUI

/// CONDITIONS ET CONFIDENTIALITÉ — port de `app/admin/mentions`. Un brouillon s'ouvre, une
/// version publiée se lit seulement.
struct LegalView: View {
    let translations: TranslationStore
    let go: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var store: LegalVersionsStore

    init(staff: StaffStore, translations: TranslationStore, go: @escaping (AdminRoute) -> Void) {
        self.translations = translations
        self.go = go
        _store = State(initialValue: LegalVersionsStore(staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.legal.title", translator: translator, scheme: scheme,
            identifier: "liste-legal", messageTick: store.state.messageTick
        ) {
            ScreenMessages(state: store.state, translator: translator, scheme: scheme) {
                Task { await store.load() }
            }
            StatusMessage(
                key: "admin.legal.intro", tone: .info, translator: translator, scheme: scheme)
            Button { go(.legal(id: nil)) } label: { Text(translator("admin.legal.new")) }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-creer")
            if store.state.hasLoaded, store.versions.isEmpty {
                AdminText(
                    text: translator("admin.legal.empty"), scheme: scheme, color: .textSecondary
                )
                .accessibilityIdentifier("liste-vide")
            }
            ForEach(store.versions) { row($0) }
        }
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    private func row(_ version: LegalVersion) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                LegalIdentity(version: version, translator: translator, scheme: scheme)
                AdminText(text: LocalisedEdit.read(version.title, .fr), scheme: scheme)
                if !version.isPublished {
                    Button { go(.legal(id: version.id)) } label: {
                        Text(translator("admin.action.edit"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityHint(version.version)
                    .accessibilityIdentifier("modifier-\(version.id)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(version.id)")
    }
}

/// Le type, l'identifiant, et si elle est publiée : ce qui nomme une version.
private struct LegalIdentity: View {
    let version: LegalVersion
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        SectionTitle(key: version.typeKey, translator: translator, scheme: scheme)
        AdminNote(text: version.version, scheme: scheme, identifier: "identifiant")
        if version.isPublished {
            if let date = version.publishedAt {
                AdminText(
                    text: translator(
                        "admin.legal.published",
                        ["date": .text(OverlearnFormat.date(date, translator.locale))]),
                    scheme: scheme, color: .textSecondary)
            }
            StatusMessage(
                key: "admin.legal.published.frozen", tone: .info, translator: translator,
                scheme: scheme, identifier: "version-figee")
        } else {
            AdminText(text: translator("admin.legal.draft"), scheme: scheme, color: .textSecondary)
        }
    }
}

/**
 ÉCRIRE UNE VERSION, LA CORRIGER, PUIS LA PUBLIER.

 PUBLIER EST IRRÉVERSIBLE : le bouton attend que tout soit enregistré, et la confirmation
 nomme le type et l'identifiant de ce qui part.
 */
struct LegalEditorView: View {
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var editor: LegalEditor

    init(
        id: String?, staff: StaffStore, translations: TranslationStore,
        close: @escaping () -> Void
    ) {
        self.translations = translations
        self.close = close
        _editor = State(initialValue: LegalEditor(id: id, staff: staff))
    }

    private var translator: Translator { translations.translator }
    private var isWorking: Bool { editor.state.isWorking }

    var body: some View {
        PageScaffold(
            titleKey: editor.isNew ? "admin.legal.new" : "admin.legal.title",
            translator: translator, scheme: scheme, identifier: "edition-legal",
            messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            if editor.state.hasLoaded {
                if let version = editor.version {
                    LegalIdentity(version: version, translator: translator, scheme: scheme)
                }
                if editor.canEdit { fields }
                if let version = editor.version, !version.isPublished { publication(version) }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
        .onChange(of: editor.isDone) { _, isDone in if isDone { close() } }
    }

    @ViewBuilder private var fields: some View {
        Group {
            if editor.isNew {
                StaffPicker(
                    titleKey: "admin.strings.key", field: LegalForm.type, form: $editor.form,
                    options: LegalVersion.types.map { ($0.rawValue, translator($0.typeKey)) },
                    translator: translator, scheme: scheme)
                StaffField(
                    titleKey: "admin.legal.version", field: LegalForm.version,
                    form: $editor.form, translator: translator, scheme: scheme,
                    hint: translator("admin.legal.version.hint"), isProse: false)
            }
            StaffField(
                titleKey: "admin.text.heading", field: LegalForm.title, form: $editor.form,
                translator: translator, scheme: scheme)
            StaffField(
                titleKey: "admin.text.body", field: LegalForm.body, form: $editor.form,
                translator: translator, scheme: scheme, lines: 10)
        }
        .disabled(isWorking)
        Button {
            closeKeyboard()
            Task { await editor.save() }
        } label: {
            Text(translator("common.save"))
        }
        .buttonStyle(AccentButtonStyle(scheme: scheme))
        .disabled(isWorking)
        .accessibilityIdentifier("bouton-enregistrer")
        if !editor.isNew, editor.form.isDirty {
            Button { editor.revert() } label: { Text(translator("common.cancel")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(isWorking)
                .accessibilityIdentifier("bouton-annuler-saisie")
        }
    }

    private func publication(_ version: LegalVersion) -> some View {
        let warning = translator("admin.legal.publish.warning")
        return TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                StatusMessage(
                    key: "admin.legal.publish.warning", tone: .error, translator: translator,
                    scheme: scheme, identifier: "publier-est-irreversible")
                DangerConfirmation(
                    titleKey: "admin.legal.publish",
                    message: "\(translator(version.typeKey)) · \(version.version)\n\n\(warning)",
                    isEnabled: editor.canPublish && !isWorking, identifier: "bouton-publier",
                    translator: translator, scheme: scheme
                ) { Task { await editor.publish() } }
                if editor.form.isDirty {
                    AdminNote(
                        text: translator("admin.legal.publish.unsaved"), scheme: scheme,
                        identifier: "motif-non-publiable")
                }
            }
        }
    }
}
