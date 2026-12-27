import OverlearnKit
import PhotosUI
import SwiftUI

/// LES IMAGES (lot A4) — port de `app/admin/medias`. Une ligne de tableau devient une carte.
struct MediaView: View {
    let role: StaffRole
    let authorId: String
    let staff: StaffStore
    let translations: TranslationStore
    let edit: (AdminMedia) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.displayScale) private var displayScale
    @State private var media: MediaStore
    @State private var isLibraryOpen = false
    @State private var isFileOpen = false
    @State private var photo: PhotosPickerItem?

    init(
        role: StaffRole, authorId: String, staff: StaffStore, translations: TranslationStore,
        edit: @escaping (AdminMedia) -> Void
    ) {
        self.role = role
        self.authorId = authorId
        self.staff = staff
        self.translations = translations
        self.edit = edit
        _media = State(initialValue: MediaStore(staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.media.title", translator: translator, scheme: scheme,
            identifier: "liste-media", introKey: "admin.media.intro",
            messageTick: media.state.messageTick
        ) {
            ScreenMessages(
                state: media.state, formMessageKey: media.form.messageKey, translator: translator,
                scheme: scheme
            ) { Task { await media.load() } }
            StatusMessage(
                key: "admin.media.exif", tone: .info, translator: translator, scheme: scheme,
                identifier: "note-metadonnees")
            upload
            if media.state.hasLoaded { results }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await media.load() }
        // Relue à chaque retour sur la liste.
        .task { await media.load() }
        // « Image supprimée » vient de la fiche, qui n'existe plus.
        .onChange(of: staff.noticeKey, initial: true) { _, key in
            guard let key else { return }
            media.announce(key)
            staff.announce(nil)
        }
        .photosPicker(
            isPresented: $isLibraryOpen, selection: $photo, matching: .images,
            preferredItemEncoding: .current)
        .onChange(of: photo) { _, chosen in
            guard let chosen else { return }
            photo = nil
            choose(name: nil) { try await chosen.loadTransferable(type: LibraryPhoto.self)?.bytes }
        }
        .fileImporter(isPresented: $isFileOpen, allowedContentTypes: [.image]) { result in
            if let url = try? result.get() { choose(url, name: url.lastPathComponent) }
        }
    }

    // ------------------------------------------------------------------ l'envoi

    private func choose(_ url: URL, name: String?) {
        choose(name: name) {
            try await BoundedFile.read(url, maximum: ImageBounds.maximumOriginalBytes)
        }
    }

    private func choose(name: String?, bytes: @escaping @Sendable () async throws -> Data?) {
        let side = PictureFrame.side(displayScale)
        Task { await media.choose(name: name, previewSide: side, bytes: bytes) }
    }

    private func openLibrary() {
        #if DEBUG
            if let url = TestBackend.chosenFile(.image) { return choose(url, name: nil) }
        #endif
        isLibraryOpen = true
    }

    private func openFiles() {
        #if DEBUG
            if let url = TestBackend.chosenFile(.image) {
                return choose(url, name: url.lastPathComponent)
            }
        #endif
        isFileOpen = true
    }

    private var upload: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: "admin.media.new", translator: translator, scheme: scheme)
                AdminText(
                    text: translator("admin.media.file.hint.native"), scheme: scheme,
                    color: .textSecondary, size: OverLearnTypography.textBodySmall)
                Button(action: openLibrary) { Text(translator("admin.media.library")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-phototheque")
                Button(action: openFiles) { Text(translator("admin.media.file")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-fichier")
                if media.chosen != nil {
                    // Le fichier nettoyé, tel qu'il partira.
                    PictureFrame(
                        picture: media.preview, description: chosenDescription, scheme: scheme
                    )
                    .accessibilityIdentifier("image-choisie")
                }
                StaffField(
                    titleKey: "admin.media.alt", field: MediaForm.field, form: $media.form,
                    translator: translator, scheme: scheme,
                    hint: translator("admin.media.alt.hint"), lines: 2)
                Button {
                    closeKeyboard()
                    Task { await media.send(authorId: authorId) }
                } label: {
                    Text(translator(media.state.isWorking ? "common.loading" : "admin.media.upload"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-envoyer-image")
            }
            .disabled(media.state.isWorking)
        }
        .accessibilityElement(children: .contain)
    }

    private var chosenDescription: String {
        let typed = media.form[MediaForm.field]
        return typed.isEmpty ? translator("admin.table.image") : typed
    }

    // --------------------------------------------------------------- la liste

    @ViewBuilder private var results: some View {
        if media.images.isEmpty {
            AdminText(text: translator("admin.media.empty"), scheme: scheme, color: .textSecondary)
                .accessibilityIdentifier("liste-vide")
        } else {
            let paths = media.images.map(\.path)
            // Seules les vignettes qu'on voit se chargent.
            LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ForEach(media.images) { row($0, paths) }
            }
            ListFooter(
                shown: media.images.count, query: MediaForm.query, translator: translator,
                scheme: scheme)
        }
    }

    private func row(_ image: AdminMedia, _ paths: [String]) -> some View {
        let name = image.name(translator.locale)
        return TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Thumbnail(
                    path: image.path, paths: paths, thumbnails: staff.thumbnails,
                    attempt: media.reads, translator: translator, scheme: scheme)
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(name)
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .accessibilityAddTraits(.isHeader)
                    AdminText(
                        text: image.path, scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textBodySmall)
                }
                Button { edit(image) } label: { Text(translator("admin.action.edit")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .disabled(media.state.isWorking)
                    .accessibilityLabel("\(translator("admin.action.edit")), \(name)")
                    .accessibilityIdentifier("modifier-\(image.id)")
                if let status = image.status {
                    StatusTag(status: status, translator: translator, scheme: scheme)
                    TransitionButtons(
                        status: status, role: role, settings: media.workflow,
                        publishBlocker: media.blockers[image.id],
                        isWorking: media.state.isWorking, translator: translator, scheme: scheme
                    ) { status in Task { await media.setStatus(status, of: image) } }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(image.id)")
    }
}

/// UNE IMAGE : sa description, et sa suppression pour un administrateur.
struct MediaEditorView: View {
    let role: StaffRole
    let staff: StaffStore
    let translations: TranslationStore
    let deleted: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var editor: MediaEditor

    init(
        id: String, role: StaffRole, staff: StaffStore, translations: TranslationStore,
        deleted: @escaping () -> Void
    ) {
        self.role = role
        self.staff = staff
        self.translations = translations
        self.deleted = deleted
        _editor = State(initialValue: MediaEditor(id: id, staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.media.title", title: editor.image?.name(translator.locale),
            translator: translator, scheme: scheme, identifier: "edition-media",
            messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            if let image = editor.image {
                Thumbnail(
                    path: image.path, paths: [image.path], thumbnails: staff.thumbnails,
                    translator: translator, scheme: scheme)
                note(image.path, "chemin")
                if let blocker = editor.blocker {
                    note(
                        translator("admin.blocked", ["reason": .text(blocker)]),
                        "motif-non-publiable")
                } else {
                    note(translator("admin.publishable"), "pret-a-publier")
                }
                StaffField(
                    titleKey: "admin.media.alt", field: MediaForm.field, form: $editor.form,
                    translator: translator, scheme: scheme,
                    hint: translator("admin.media.alt.hint"), lines: 2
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
                if MediaEditor.canDelete(role) {
                    DeleteButton(
                        titleKey: "admin.media.delete", blocker: nil,
                        isWorking: editor.state.isWorking, translator: translator, scheme: scheme
                    ) { Task { await delete() } }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
    }

    private func delete() async {
        guard await editor.delete() else { return }
        staff.announce("admin.media.deleted")
        deleted()
    }

    private func note(_ text: String, _ identifier: String) -> some View {
        AdminText(
            text: text, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall
        )
        .accessibilityIdentifier(identifier)
    }
}
