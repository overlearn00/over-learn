import OverlearnKit
import SwiftUI

/// IMPORT ET EXPORT EN MASSE (lot A4) — port de `app/admin/import`.
struct ImportView: View {
    let bulk: BulkStore
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    /// Le genre attend son fichier. À part de `isFileOpen` : la feuille se ferme avant de
    /// rendre ce qu'on y a choisi.
    @State private var awaited = BulkKind.text
    @State private var isFileOpen = false

    private var translator: Translator { translations.translator }

    /// UN SEUL ACCENT : trois rapports peuvent attendre à la fois, le premier porte le
    /// bouton corail.
    private var accented: BulkKind? {
        BulkKind.allCases.first { (bulk.state($0).report?.valid ?? 0) > 0 }
    }

    var body: some View {
        PageScaffold(
            titleKey: "admin.import.title", translator: translator, scheme: scheme,
            identifier: "ecran-import", introKey: "admin.import.intro",
            messageTick: bulk.messageTick
        ) {
            StatusMessage(
                key: bulk.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")
            StatusMessage(
                key: bulk.failureKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")
            StatusMessage(
                key: "admin.import.draftOnly", tone: .info, translator: translator,
                scheme: scheme, identifier: "note-brouillon")
            templates
            ForEach(BulkKind.allCases) { kind in
                ImportCard(
                    state: bulk.state(kind), isAccent: kind == accented, bulk: bulk,
                    translator: translator, scheme: scheme
                ) { openFiles(kind) }
            }
            // LE SÉLECTEUR QUI RANGE EST ICI, celui qui ouvre est sur la page : deux
            // sélecteurs de fichiers sur la même vue, et iOS a pu ne garder que le dernier.
            export
                .fileExporter(
                    isPresented: Binding(
                        get: { bulk.delivery.isPlacing && !Self.isRehearsed },
                        set: { if !$0 { bulk.pickerClosed() } }),
                    document: bulk.delivery.file.map { BulkDocument($0) },
                    contentTypes: bulk.delivery.file.map { [$0.format.contentType] } ?? [],
                    defaultFilename: bulk.delivery.file?.name
                ) { result in
                    switch result {
                    case .success: bulk.placed()
                    case .failure(let error): bulk.placingFailed(error)
                    }
                } onCancellation: {
                    bulk.abandon()
                }
        }
        .onDisappear { bulk.leave() }
        // Tous les fichiers, et non les seuls CSV : selon le tableur, un CSV arrive sans
        // son type et resterait grisé. La base refuse ce qui n'en est pas un.
        .fileImporter(isPresented: $isFileOpen, allowedContentTypes: [.data]) { result in
            if let url = try? result.get() { choose(awaited, url) }
        }
        .onChange(of: bulk.delivery.isPlacing) { _, isPlacing in
            if isPlacing, Self.isRehearsed { bulk.placed() }
        }
    }

    /// Le montage de test range le fichier lui-même : le sélecteur appartient au système.
    private static var isRehearsed: Bool {
        #if DEBUG
            return TestBackend.isRequested
        #else
            return false
        #endif
    }

    private func openFiles(_ kind: BulkKind) {
        #if DEBUG
            if let url = TestBackend.chosenFile(.data) { return choose(kind, url) }
        #endif
        awaited = kind
        isFileOpen = true
    }

    private func choose(_ kind: BulkKind, _ url: URL) {
        Task {
            await bulk.choose(kind) {
                try await BoundedFile.read(url, maximum: CSVFile.maximumBytes)
            }
        }
    }

    // ------------------------------------------------------------- les modèles

    private var templates: some View {
        card("admin.import.templates") {
            detail("admin.import.templates.intro")
            ForEach(BulkKind.allCases) { kind in
                button(kind.templateKey, "modele-\(kind.rawValue)") {
                    await bulk.prepareTemplate(kind)
                }
            }
        }
    }

    // ---------------------------------------------------------------- l'export

    /// Deux formats, et ce que chacun permet, dit avant de choisir.
    private var export: some View {
        card("admin.export.title") {
            detail("admin.export.intro")
            detail("admin.export.answerColumn")
            detail("admin.export.formats")
            ForEach(ExportFormat.allCases) { format in
                ForEach(BulkKind.allCases) { kind in
                    button(format.labelKey(kind), "exporter-\(kind.rawValue)-\(format.rawValue)") {
                        await bulk.export(kind, as: format, translator)
                    }
                }
            }
            if bulk.delivery.isWorking {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            }
            // Des exercices ne tiennent pas dans le fichier : dit AVANT de le remettre.
            if bulk.delivery.leftOut > 0 {
                StatusMessage(
                    key: "admin.export.tooManyChoices",
                    vars: ["count": .number(Double(bulk.delivery.leftOut))], tone: .info,
                    translator: translator, scheme: scheme, identifier: "exercices-laisses")
                button("admin.export.withoutThem", "exporter-sans-eux") { bulk.exportWithoutThem() }
                button("common.cancel", "abandonner-export") { bulk.abandon() }
            }
        }
    }

    // ----------------------------------------------------------------- briques

    private func card<Content: View>(
        _ titleKey: String, @ViewBuilder _ content: () -> Content
    ) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: titleKey, translator: translator, scheme: scheme)
                content()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func detail(_ key: String) -> some View {
        AdminText(
            text: translator(key), scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
    }

    private func button(
        _ key: String, _ identifier: String, _ action: @escaping @MainActor () async -> Void
    ) -> some View {
        Button { Task { await action() } } label: { Text(translator(key)) }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .disabled(bulk.delivery.isWorking)
            .accessibilityIdentifier(identifier)
    }
}

/// Un genre : son fichier, son option, son rapport, puis le bouton qui écrit.
private struct ImportCard: View {
    let state: ImportState
    let isAccent: Bool
    let bulk: BulkStore
    let translator: Translator
    let scheme: ColorScheme
    let openFiles: () -> Void

    private var kind: BulkKind { state.kind }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: kind.titleKey, translator: translator, scheme: scheme)
                // Dit ici, et pas seulement dans le modèle : c'est ce qui surprend.
                if kind == .lesson { detail(translator("admin.import.lesson.hint")) }
                Button(action: openFiles) {
                    Text(translator(state.isWorking ? "common.loading" : "admin.import.file"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                // Trois boutons portent le même nom : VoiceOver dit lequel.
                .accessibilityLabel(
                    "\(translator("admin.import.file")), \(translator(kind.titleKey))"
                )
                .accessibilityIdentifier("fichier-\(kind.rawValue)")
                detail(translator("admin.import.file.hint"))
                TokenCheckbox(
                    titleKey: "admin.import.update",
                    isOn: Binding(
                        get: { state.updatesExisting },
                        set: { isOn in Task { await bulk.setUpdatesExisting(isOn, kind) } }),
                    translator: translator, scheme: scheme,
                    identifier: "mettre-a-jour-\(kind.rawValue)")
                detail(translator("admin.import.update.hint"))
                StatusMessage(
                    key: state.failureKey, tone: .error, translator: translator, scheme: scheme,
                    identifier: "erreur-\(kind.rawValue)")
                if let report = state.report { read(report) }
                if let result = state.result { done(result) }
            }
            .disabled(state.isWorking)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("import-\(kind.rawValue)")
    }

    @ViewBuilder private func read(_ report: ImportReport) -> some View {
        AdminText(
            text: translator(
                "admin.import.report",
                [
                    "total": count(report.total), "valid": count(report.valid),
                    "rejected": count(report.rejected),
                ]), scheme: scheme
        )
        .accessibilityIdentifier("rapport-\(kind.rawValue)")
        // La seule information qui peut faire changer d'avis : avant le bouton.
        if report.publishedUpdates > 0 {
            StatusMessage(
                key: "admin.import.publishedWarning",
                vars: ["count": count(report.publishedUpdates)], tone: .info,
                translator: translator, scheme: scheme, identifier: "en-ligne-\(kind.rawValue)")
        }
        // Deux mille lignes refusées ne se dessinent pas d'un coup.
        LazyVStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            ForEach(Array(report.refused.enumerated()), id: \.offset) { rank, line in
                detail(
                    translator(
                        "admin.import.line",
                        [
                            "line": count(line.line),
                            "errors": .text(line.errors.joined(separator: " · ")),
                        ])
                )
                .accessibilityIdentifier("refus-\(kind.rawValue)-\(rank)")
            }
        }
        if report.valid > 0 {
            Button { Task { await bulk.confirm(kind) } } label: {
                Text(translator("admin.import.confirm", ["count": count(report.valid)]))
            }
            .buttonStyle(
                isAccent
                    ? AnyButtonStyle(AccentButtonStyle(scheme: scheme))
                    : AnyButtonStyle(SecondaryButtonStyle(scheme: scheme))
            )
            .disabled(!state.canConfirm)
            .accessibilityIdentifier("importer-\(kind.rawValue)")
        }
    }

    @ViewBuilder private func done(_ result: ImportResult) -> some View {
        StatusMessage(
            key: "admin.import.done",
            vars: [
                "imported": count(result.imported), "created": count(result.created),
                "updated": count(result.updated), "rejected": count(result.rejected.count),
            ], tone: .success, translator: translator, scheme: scheme,
            identifier: "resultat-\(kind.rawValue)")
        // Sur un import ordinaire, « dont 0 mis à jour » serait du bruit.
        if result.updated > 0 {
            detail(translator("admin.import.updated", ["updated": count(result.updated)]))
        }
    }

    private func count(_ number: Int) -> MessageValue { .number(Double(number)) }

    private func detail(_ text: String) -> some View {
        AdminText(
            text: text, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
    }
}
