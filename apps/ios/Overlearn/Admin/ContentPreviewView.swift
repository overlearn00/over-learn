import OverlearnKit
import SwiftUI

/**
 L'APERÇU : la série et le lecteur de l'enfant, tels quels.

 Aucun écran n'est refait ici. Ce qui change est la passerelle qui leur répond
 (`PreviewGateway`), et elle n'a aucune adresse où écrire.
 */
struct ContentPreviewView: View {
    let preview: ContentPreview
    let translations: TranslationStore
    let subjectName: (String) -> String
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var series: ChildStore?
    @State private var reading: ReadingStore?
    /// « Relire le texte », ouvert devant la question.
    @State private var rereading: ReadingStore?

    private var translator: Translator { translations.translator }
    private var showsReader: Bool { rereading != nil || reading?.reading != nil }

    var body: some View {
        NavigationStack {
            content
                .pageBackground(scheme)
                .navigationTitle(translator("admin.preview.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // Le lecteur a déjà son « Retour », en tête de page.
                    if !showsReader {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(translator("common.back"), action: close)
                                .accessibilityIdentifier("fermer-apercu")
                        }
                    }
                }
        }
        .tint(OverLearnTheme.color(.textLink, scheme))
        .task { await start() }
        // Leurs propres sorties (« Retour », « Revenir à l'accueil ») ferment
        // l'aperçu : il n'y a pas d'accueil derrière.
        .onChange(of: reading?.reading == nil) { wasClosed, isClosed in
            if !wasClosed, isClosed { close() }
        }
        .onChange(of: series?.stage == nil) { wasClosed, isClosed in
            if !wasClosed, isClosed { close() }
        }
    }

    @ViewBuilder private var content: some View {
        if let rereading {
            RereadView(
                reading: rereading, translations: translations, subjectName: subjectName,
                back: { self.rereading = nil })
        } else if let reading, let opened = reading.reading {
            ReadingView(
                reading: reading, opened: opened, translations: translations,
                subjectName: subjectName(opened.entry.subjectCode), startQuestions: {},
                backToQuestions: nil)
        } else if let series, series.stage != nil {
            PracticeView(store: series, translations: translations) { slug in
                let store = readingStore()
                rereading = store
                Task { await store.openText(slug: slug) }
            }
        } else {
            ScrollView {
                StatusMessage(
                    key: reading?.errorKey ?? series?.errorKey, tone: .error,
                    translator: translator, scheme: scheme, identifier: "message-erreur"
                )
                .padding(OverLearnSpace.pageGutter)
            }
        }
    }

    private func start() async {
        guard reading == nil, series == nil else { return }
        if let entry = preview.entry {
            let store = readingStore()
            await store.open(entry)
            reading = store
        } else {
            let store = ChildStore(
                gateway: preview.gateway, child: preview.child, locale: preview.locale)
            _ = await store.startSeries(kind: .practice, subjectCode: nil)
            series = store
        }
    }

    private func readingStore() -> ReadingStore {
        ReadingStore(gateway: preview.gateway, child: preview.child, locale: preview.locale)
    }
}
