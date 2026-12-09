import Foundation
import Testing

@testable import OverlearnKit

/**
 LE DÉCODAGE DE LA LECTURE.

 Ces épreuves tiennent trois promesses : la typographie française est posée sur
 la prose la plus lue du produit, le repli français fonctionne, et une ligne
 qu'on ne sait pas montrer DISPARAÎT au lieu d'ouvrir un écran vide.
 */
@Suite("Décodage de la lecture")
struct ReadingModelsTests {
    private func decode<T: Decodable>(_ json: String, as type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    @Test("UNE ENTRÉE DE BIBLIOTHÈQUE, avec son avancement déjà compté par la base")
    func libraryRowDecodes() throws {
        let row = try decode(
            """
            {"resource_id":"t-1","resource_type":"text","slug":"au-marche",
             "title":{"fr":"Au marché","en":"At the market"},
             "summary":{"fr":"Lina fait les courses."},
             "subject_code":"francais","level_code":"ce1",
             "pages_total":3,"pages_read":2,"last_page":2,"completed":false}
            """, as: LibraryRow.self)

        let entry = try #require(row.localised(.fr))
        #expect(entry.title == "Au marché")
        #expect(entry.pagesRead == 2)
        #expect(entry.lastPage == 2)
        #expect(entry.resourceType == .text)
        // L'identité tient au TYPE autant qu'à l'identifiant : un texte et une
        // leçon vivent dans deux tables et peuvent porter le même.
        #expect(entry.id == "text:t-1")
    }

    @Test("un type de ressource inconnu ne fabrique pas une ligne")
    func unknownTypeIsDropped() throws {
        // Si la base gagne un troisième type, cette version n'affirme pas
        // savoir le lire : la ligne disparaît, elle n'ouvre pas un écran vide.
        let row = try decode(
            """
            {"resource_id":"x-1","resource_type":"video","slug":"x",
             "title":{"fr":"Une vidéo"},"summary":null,
             "subject_code":"francais","level_code":"ce1",
             "pages_total":1,"pages_read":0,"last_page":1,"completed":false}
            """, as: LibraryRow.self)

        #expect(row.localised(.fr) == nil)
    }

    @Test("une entrée sans titre disparaît aussi")
    func titlelessEntryIsDropped() throws {
        let row = try decode(
            """
            {"resource_id":"t-2","resource_type":"lesson","slug":"vide",
             "title":{},"summary":null,
             "subject_code":"maths","level_code":"ce1",
             "pages_total":2,"pages_read":0,"last_page":1,"completed":false}
            """, as: LibraryRow.self)

        #expect(row.localised(.fr) == nil)
    }

    @Test("la langue demandée, puis le repli français — jamais une clé brute")
    func localeFallsBackToFrench() throws {
        let row = try decode(
            """
            {"resource_id":"t-3","resource_type":"text","slug":"s",
             "title":{"fr":"Au marché"},"summary":{"fr":"Un texte."},
             "subject_code":"francais","level_code":"ce1",
             "pages_total":1,"pages_read":0,"last_page":1,"completed":false}
            """, as: LibraryRow.self)

        let entry = try #require(row.localised(.en))
        #expect(entry.title == "Au marché")
    }

    @Test("LA TYPOGRAPHIE FRANÇAISE EST POSÉE SUR LA PAGE, titre compris")
    func pagesCarryFrenchTypography() throws {
        let page = try decode(
            """
            {"heading":"Pourquoi ?","body":"Elle demande : « c'est loin ? »","kind":"notion"}
            """, as: ResourcePageRow.self
        ).localised(.fr)

        // Une fine insécable devant « ? » et à l'intérieur des guillemets :
        // c'est sur une page de lecture qu'un guillemet seul en début de ligne
        // se voit le plus, et c'est là qu'un lecteur dys trébuche.
        #expect(page.heading == "Pourquoi\(narrowNoBreakSpace)?")
        #expect(page.body.contains("«\(narrowNoBreakSpace)c'est"))
        #expect(page.body.contains("loin\(narrowNoBreakSpace)?\(narrowNoBreakSpace)»"))
        #expect(page.kind == "notion")
    }

    @Test("une page sans titre ni étiquette reste une page")
    func headinglessPageStaysAPage() throws {
        let page = try decode(
            """
            {"heading":null,"body":"Elle rentre.","kind":null}
            """, as: ResourcePageRow.self
        ).localised(.fr)

        #expect(page.heading == nil)
        #expect(page.kind == nil)
        #expect(page.body == "Elle rentre.")
    }

    @Test("LE CONFORT ENREGISTRÉ EST LU AVEC PRUDENCE, et le thème n'est pas lu")
    func preferencesAreReadCarefully() throws {
        let row = try decode(
            """
            {"reading_preferences":{"size":1.35,"line":1.9,"letter":0.05,"rate":0.9,
             "font":"opendyslexic","theme":"sombre"}}
            """, as: ReadingPreferencesRow.self)

        #expect(row.preferences.size == 1.35)
        #expect(row.preferences.font == .opendyslexic)
        #expect(row.preferences.rate == 0.9)
        // Le thème est un réglage de l'appareil sur iOS : le lecteur ne le lit
        // pas, et ne le réécrit pas.
    }

    @Test("une police hors liste ou une clé absente retombe sur le défaut")
    func unknownFontFallsBack() throws {
        let row = try decode(
            """
            {"reading_preferences":{"size":null,"font":"comic"}}
            """, as: ReadingPreferencesRow.self)

        #expect(row.preferences.font == ReadingPreferences.fallback.font)
        #expect(row.preferences.size == ReadingPreferences.fallback.size)
    }

    @Test("un enfant sans réglage enregistré lit avec les défauts de la base")
    func absentPreferencesUseTheDefaults() throws {
        let row = try decode(
            """
            {"reading_preferences":null}
            """, as: ReadingPreferencesRow.self)
        #expect(row.preferences == ReadingPreferences.fallback)
    }

    // ---------------------------------------------------------- l'illustration

    @Test("LA FICHE RENDUE PAR LA BASE : pages et illustration en une réponse")
    func detailRowDecodes() throws {
        let row = try decode(
            """
            {"resource_type":"text","resource_id":"t-1","slug":"au-marche",
             "title":{"fr":"Au marché"},"subject_code":"francais","level_code":"ce1",
             "media_path":"marche/etal.jpg",
             "media_alt":{"fr":"Lina devant l'étal des fruits","en":"Lina at the fruit stall"},
             "pages":[{"heading":null,"body":"Lina hésite.","kind":null}]}
            """, as: ResourceDetailRow.self)

        let detail = row.localised(.fr)
        let illustration = try #require(detail.illustration)
        #expect(illustration.path == "marche/etal.jpg")
        #expect(illustration.alt == "Lina devant l'étal des fruits")
        #expect(illustration.isDescribed)
        #expect(detail.pages.count == 1)
    }

    @Test("PAS D'ILLUSTRATION : un null est le cas normal, pas une erreur")
    func detailRowWithoutIllustration() throws {
        let row = try decode(
            """
            {"media_path":null,"media_alt":null,
             "pages":[{"heading":null,"body":"Un corps.","kind":null}]}
            """, as: ResourceDetailRow.self)

        let detail = row.localised(.fr)
        #expect(detail.illustration == nil)
        // LA LECTURE N'EST PAS ENTAMÉE : c'est tout l'enjeu du lot H.
        #expect(detail.pages.count == 1)
    }

    @Test("UN CHEMIN SANS DESCRIPTION donne une image que le lecteur d'écran ignorera")
    func detailRowWithoutAlt() throws {
        let row = try decode(
            """
            {"media_path":"marche/etal.jpg","media_alt":null,"pages":[]}
            """, as: ResourceDetailRow.self)

        let illustration = try #require(row.localised(.fr).illustration)
        #expect(illustration.alt.isEmpty)
        // `isDescribed` est faux, et c'est ce qui FAIT MASQUER l'image à
        // VoiceOver : mieux vaut le silence qu'un nom de fichier lu à voix haute.
        #expect(!illustration.isDescribed)
    }

    @Test("une description seule ne fabrique pas une image")
    func altWithoutPathIsNotAnIllustration() throws {
        let row = try decode(
            """
            {"media_alt":{"fr":"Une description orpheline"},"pages":[]}
            """, as: ResourceDetailRow.self)

        #expect(row.localised(.fr).illustration == nil)
    }

    @Test("la description suit la langue demandée, puis le repli français")
    func altFallsBackToFrench() throws {
        let row = try decode(
            """
            {"media_path":"marche/etal.jpg",
             "media_alt":{"fr":"L'étal des fruits"},"pages":[]}
            """, as: ResourceDetailRow.self)

        // Demandée en anglais, rendue en français : une image décrite dans une
        // seule langue reste décrite, elle ne devient pas muette.
        let illustration = try #require(row.localised(.en).illustration)
        #expect(illustration.alt == "L'étal des fruits")
    }
}

/**
 LE DÉCOUPAGE EN MOTS.

 Même règle que `components/reading-screen.tsx` : ce qui est un mot ici est un
 mot là-bas, sinon « touche un mot » ne désigne pas la même chose sur le
 téléphone et sur l'ordinateur familial.
 */
@Suite("Découpage en mots")
struct ReadingWordsTests {
    @Test("LA PONCTUATION COLLÉE PAR UNE FINE INSÉCABLE RESTE DANS SON MOT")
    func narrowSpacesStayInsideWords() {
        let mots = readingWords("rayon fruits\(narrowNoBreakSpace)?")
        let vrais = mots.filter(\.isWord).map(\.text)

        // Deux mots, pas trois : couper sur la fine ferait du « ? » un mot à
        // toucher et à écouter seul.
        #expect(vrais == ["rayon", "fruits\(narrowNoBreakSpace)?"])
    }

    @Test("les blancs sont gardés, pour que la page se réaffiche telle quelle")
    func blanksAreKept() {
        let mots = readingWords("Lina  hésite")
        #expect(mots.map(\.text) == ["Lina", "  ", "hésite"])
        #expect(mots.filter(\.isWord).map(\.rank) == [0, 1])
        // Un blanc n'a pas de rang : il ne se touche pas.
        #expect(mots.first { !$0.isWord }?.rank == -1)
    }

    @Test("LES POSITIONS SONT COMPTÉES EN UTF-16, comme les annonce la voix")
    func startsAreCountedInUTF16() {
        // `AVSpeechSynthesizer` annonce un `NSRange`. Compter en caractères
        // Swift décalerait le surlignage dès le premier accent.
        let body = "Noël arrive"
        let mots = readingWords(body)
        let second = try? #require(mots.last)

        #expect(second?.text == "arrive")
        #expect(second?.start == (body as NSString).range(of: "arrive").location)
    }

    @Test("une page vide ne fabrique aucun mot")
    func emptyBodyHasNoWords() {
        #expect(readingWords("").isEmpty)
    }

    @Test("UN SAUT DE PARAGRAPHE EST SIGNALÉ, et il n'est pas un blanc comme un autre")
    func paragraphBreaksAreFlagged() {
        // Le défaut relevé en recette : posé comme un blanc ordinaire, le
        // `\n\n` s'étalait en fin de ligne et les deux paragraphes se
        // touchaient (« longtemps.Au rayon »).
        let mots = readingWords("longtemps.\n\nAu rayon")

        #expect(mots.filter(\.isBreak).map(\.text) == ["\n\n"])
        // Un espace ordinaire n'est pas une coupure.
        #expect(mots.filter { !$0.isWord && !$0.isBreak }.map(\.text) == [" "])
        // Une coupure reste un blanc : elle ne se touche pas et n'a pas de rang.
        #expect(mots.first(where: \.isBreak)?.rank == -1)
    }
}
