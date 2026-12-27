import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import OverlearnKit

/// Un dessin de cette taille, dont chaque pixel vient de `color`.
private func drawing(
    _ width: Int, _ height: Int, alpha: CGImageAlphaInfo = .noneSkipLast,
    _ color: (_ x: Int, _ y: Int) -> (UInt8, UInt8, UInt8, UInt8)
) throws -> CGImage {
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    for y in 0..<height {
        for x in 0..<width {
            let start = (y * width + x) * 4
            (pixels[start], pixels[start + 1], pixels[start + 2], pixels[start + 3]) = color(x, y)
        }
    }
    let provider = try #require(CGDataProvider(data: Data(pixels) as CFData))
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    return try #require(
        CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue), provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent))
}

private func encoded(
    _ image: CGImage, _ type: String, _ properties: [CFString: Any] = [:]
) throws -> Data {
    let bytes = NSMutableData()
    let file = try #require(CGImageDestinationCreateWithData(bytes, type as CFString, 1, nil))
    CGImageDestinationAddImage(file, image, properties as CFDictionary)
    #expect(CGImageDestinationFinalize(file))
    return bytes as Data
}

private func properties(_ bytes: Data) throws -> [CFString: Any] {
    let source = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
    return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
}

/// Rouge plutôt que bleu, à ce point compté depuis le haut à gauche.
private func isRed(_ bytes: Data, _ x: Int, _ y: Int) throws -> Bool {
    let source = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let canvas = try #require(
        CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let pixels = try #require(canvas.data).assumingMemoryBound(to: UInt8.self)
    let start = (y * image.width + x) * 4
    return pixels[start] > 150 && pixels[start + 2] < 100
}

@Suite("Nettoyage d'une image")
struct ImageCleanerTests {
    /// Rouge à gauche, bleu à droite : on verra dans quel sens elle est posée.
    private func photo() throws -> Data {
        let image = try drawing(64, 32) { x, _ in x < 32 ? (255, 0, 0, 255) : (0, 0, 255, 255) }
        return try encoded(
            image, "public.jpeg",
            [
                kCGImagePropertyOrientation: 6,
                kCGImagePropertyGPSDictionary: [
                    kCGImagePropertyGPSLatitude: 48.85, kCGImagePropertyGPSLatitudeRef: "N",
                    kCGImagePropertyGPSLongitude: 2.35, kCGImagePropertyGPSLongitudeRef: "E",
                ],
                kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "Telephone"],
            ])
    }

    @Test("une photo avec position et orientation part droite et sans métadonnées")
    func metadata() throws {
        let original = try photo()
        // L'épreuve n'en est une que si l'original porte bien ce qu'on retire.
        let before = try properties(original)
        #expect(before[kCGImagePropertyGPSDictionary] != nil)
        #expect(before[kCGImagePropertyOrientation] as? Int == 6)
        #expect(original.range(of: Data("Telephone".utf8)) != nil)

        let sent = try #require(ImageCleaner.clean(original, name: nil))
        #expect(sent.format == .jpeg)
        #expect(ImageMetadata.removed(from: sent.bytes) == sent.bytes)
        #expect(sent.bytes.range(of: Data("Exif".utf8)) == nil)
        #expect(sent.bytes.range(of: Data("Telephone".utf8)) == nil)
        let after = try properties(sent.bytes)
        #expect(after[kCGImagePropertyGPSDictionary] == nil)
        #expect((after[kCGImagePropertyOrientation] as? Int ?? 1) == 1)

        // Un quart de tour vers la droite : la gauche passe en haut.
        #expect(sent.width == 32 && sent.height == 64)
        #expect(after[kCGImagePropertyPixelWidth] as? Int == 32)
        #expect(after[kCGImagePropertyPixelHeight] as? Int == 64)
        #expect(try isRed(sent.bytes, 16, 4))
        #expect(try !isRed(sent.bytes, 16, 59))
    }

    @Test("la transparence garde le PNG, une image opaque devient un JPEG")
    func formats() throws {
        let holed = try drawing(40, 30, alpha: .last) { x, _ in (255, 0, 0, x < 20 ? 0 : 255) }
        let png = try #require(
            ImageCleaner.clean(try encoded(holed, "public.png"), name: "a.png"))
        #expect(png.format == .png && png.path(suffix: "abc123") == "a-abc123.png")
        #expect(ImageMetadata.removed(from: png.bytes) == png.bytes)
        #expect(try properties(png.bytes)[kCGImagePropertyHasAlpha] as? Bool == true)

        // Le format permet la transparence, l'image n'en a pas : une capture d'écran.
        let opaque = try drawing(40, 30, alpha: .last) { _, _ in (255, 0, 0, 255) }
        let file = try encoded(opaque, "public.png")
        #expect(ImageCleaner.clean(file, name: "a.png")?.format == .jpeg)
    }

    @Test("une image trop lourde maigrit jusqu'à tenir")
    func heavy() throws {
        // Du bruit : rien ne se compresse plus mal.
        var seed: UInt32 = 1
        let noise = try drawing(2400, 1600) { _, _ in
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return (UInt8(seed >> 24), UInt8(seed >> 16 & 0xFF), UInt8(seed >> 8 & 0xFF), 255)
        }
        let original = try encoded(noise, "public.png")
        #expect(original.count > ImageBounds.maximumBytes)
        let sent = try #require(ImageCleaner.clean(original, name: "bruit.png"))
        #expect(sent.bytes.count <= ImageBounds.maximumBytes)
        #expect(sent.width < 2400)
        #expect(abs(Double(sent.width) / Double(sent.height) - 1.5) < 0.01)
        // La fiche dit les mesures du fichier envoyé.
        #expect(try properties(sent.bytes)[kCGImagePropertyPixelWidth] as? Int == sent.width)
    }

    @Test("un fichier qui n'est pas une image ne part pas")
    func notAnImage() {
        #expect(ImageCleaner.clean(Data("bonjour".utf8), name: "a.jpg") == nil)
        #expect(ImageCleaner.clean(Data(), name: nil) == nil)
        #expect(ImageMetadata.removed(from: Data("RIFF....WEBP".utf8)) == nil)
    }

    @Test("une vignette se décode petite")
    func thumbnail() throws {
        let image = try drawing(600, 300) { _, _ in (0, 0, 255, 255) }
        let bytes = try encoded(image, "public.jpeg")
        let small = try #require(ImageCleaner.thumbnail(bytes, side: 60)).image
        #expect(small.width == 60 && small.height == 30)
        // Jamais agrandie.
        #expect(ImageCleaner.thumbnail(bytes, side: 5000)?.image.width == 600)
    }

    @Test("un bloc de texte dans un PNG ne passe pas")
    func annotated() throws {
        let image = try drawing(8, 8) { _, _ in (0, 0, 255, 255) }
        let clean = try #require(ImageMetadata.removed(from: try encoded(image, "public.png")))
        // Juste après l'en-tête : longueur, nom, contenu, somme.
        let block = Data([0, 0, 0, 3]) + Data("tEXta=b".utf8) + Data(count: 4)
        let annotated = clean.prefix(33) + block + clean.dropFirst(33)
        #expect(ImageMetadata.removed(from: annotated) == clean)
    }
}

@Suite("Règles d'une image")
struct OutgoingImageTests {
    private func image(_ name: String?, _ format: ImageFormat = .jpeg) -> OutgoingImage {
        let (width, height) = (40, 30)
        return OutgoingImage(
            bytes: Data(count: 7), format: format, width: width, height: height, name: name)
    }

    @Test("le chemin garde le nom d'un fichier, sans accent ni signe")
    func paths() {
        func path(_ name: String?) -> String { image(name).path(suffix: "abc123") }
        #expect(path("Un été à la MER !.PNG") == "un-ete-a-la-mer-abc123.jpg")
        #expect(path("archive.tar.gz") == "archive-tar-abc123.jpg")
        #expect(path("???.jpg") == "image-abc123.jpg")
        let long = String(repeating: "a", count: 90)
        #expect(path("\(long).jpeg") == "\(long.prefix(48))-abc123.jpg")
        #expect(image(nil, .png).path(suffix: "abc123") == "image-abc123.png")
    }

    @Test("une photo de la photothèque ne donne pas son nom, et deux envois diffèrent")
    func library() throws {
        let photo = image(nil)
        let pattern = try Regex("image-[a-z0-9]{6}\\.jpg")
        #expect(photo.path().wholeMatch(of: pattern) != nil)
        #expect(Set((0..<20).map { _ in photo.path() }).count == 20)
    }

    @Test("la fiche dit les mesures du fichier envoyé")
    func record() {
        #expect(
            image("x.heic").record(
                path: "x-abc123.jpg", description: "  Une abeille ", authorId: "u-1") == [
                    "path": .text("x-abc123.jpg"), "mime_type": .text("image/jpeg"),
                    "byte_size": .integer(7), "width": .integer(40), "height": .integer(30),
                    "alt": .object(["fr": .text("Une abeille")]), "created_by": .text("u-1"),
                ])
    }

    @Test("une image trop grande se décode plus petit, avant d'allouer")
    func decodedSide() {
        #expect(ImageBounds.decodedSide(width: 4000, height: 3000) == 4000)
        #expect(ImageBounds.decodedSide(width: 5000, height: 6000) == 6000)
        for (width, height) in [(8160, 6120), (60_000, 60_000), (200_000, 1000)] {
            let side = ImageBounds.decodedSide(width: width, height: height)
            let other = side * min(width, height) / max(width, height)
            #expect(side * other <= ImageBounds.maximumPixels)
            #expect(side * other > ImageBounds.maximumPixels * 9 / 10)
        }
    }

    @Test("la réduction s'arrête au premier résultat qui tient")
    func reduction() throws {
        var attempts: [Int] = []
        let (width, height) = (4000, 3000)
        let result = try #require(
            ImageBounds.reduce(width: width, height: height) { width, height in
                attempts.append(width)
                return Data(count: width * height)
            })
        #expect(result.bytes.count == result.width * result.height)
        #expect(result.bytes.count <= ImageBounds.maximumBytes)
        // On n'a pas réduit pour rien.
        #expect(result.bytes.count > ImageBounds.maximumBytes / 2)
        #expect(attempts.first == 4000 && attempts.count <= 3)
        #expect(abs(Double(result.width) / Double(result.height) - 4.0 / 3) < 0.01)
        // Ce qui tient déjà ne perd rien.
        #expect(ImageBounds.reduce(width: 800, height: 600) { _, _ in Data(count: 10) }?.width == 800)
    }

    @Test("un encodeur qui échoue ou ne maigrit jamais ne tourne pas sans fin")
    func hopeless() {
        #expect(ImageBounds.reduce(width: 800, height: 600) { _, _ in nil } == nil)
        #expect(ImageBounds.reduce(width: 800, height: 600) { _, _ in Data() } == nil)
        let heavy = Data(count: ImageBounds.maximumBytes + 1)
        #expect(ImageBounds.reduce(width: 800, height: 600) { _, _ in heavy } == nil)
    }
}

/// Un stockage en mémoire, qui compte ce qu'on lui demande.
private final class FakeStorage: MediaStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [String] = []
    var missing: Set<String> = []
    var refusal: OverlearnRequestFailure?
    let picture: Data

    init(picture: Data = Data()) { self.picture = picture }

    var calls: [String] { lock.withLock { log } }
    func count(_ name: String) -> Int { calls.filter { $0.hasPrefix(name) }.count }
    private func note(_ call: String) { lock.withLock { log.append(call) } }

    func addresses(of paths: [String]) async throws -> [String: URL] {
        note("signe \(paths.count)")
        // Les autres vignettes arrivent pendant ce temps.
        try await Task.sleep(for: .milliseconds(20))
        return paths.filter { !missing.contains($0) }.reduce(into: [:]) {
            $0[$1] = URL(string: "https://stockage.test/\($1)")
        }
    }
    func read(_ address: URL) async throws -> Data {
        note("lit \(address.lastPathComponent)")
        return picture
    }
    func upload(_ bytes: Data, as format: ImageFormat, to path: String) async throws {
        if let refusal { throw refusal }
        note("envoie \(path)")
    }
    func remove(_ path: String) async { note("retire \(path)") }
}

@Suite("Vignettes")
struct ThumbnailsTests {
    /// Une montre que le test avance.
    private final class Watch: @unchecked Sendable {
        private let lock = NSLock()
        private var instant = ContinuousClock.now
        var now: ContinuousClock.Instant { lock.withLock { instant } }
        func advance(_ duration: Duration) { lock.withLock { instant += duration } }
    }

    private func bytes() throws -> Data {
        try encoded(try drawing(8, 8) { _, _ in (0, 0, 255, 255) }, "public.png")
    }

    @Test("une liste se signe en un appel, et une vignette ne se lit qu'une fois")
    func oneSignature() async throws {
        let storage = FakeStorage(picture: try bytes())
        storage.missing = ["c"]
        let thumbnails = Thumbnails(storage: storage)
        let paths = ["a", "b", "c"]
        async let a = thumbnails.picture("a", among: paths, side: 8)
        async let b = thumbnails.picture("b", among: paths, side: 8)
        async let c = thumbnails.picture("c", among: paths, side: 8)
        let found = await [a, b, c].map { $0 != nil }
        #expect(found == [true, true, false])
        #expect(await thumbnails.picture("a", among: paths, side: 8) != nil)
        #expect(await thumbnails.picture("c", among: paths, side: 8) == nil)
        #expect(storage.count("signe") == 1 && storage.count("lit") == 2)
        // La liste est relue : le fichier est peut-être arrivé.
        storage.missing = []
        await thumbnails.renew()
        #expect(await thumbnails.picture("c", among: paths, side: 8) != nil)
        #expect(storage.count("signe") == 2)
    }

    @Test("les adresses se redemandent avant l'heure")
    func expiry() async throws {
        let (storage, watch) = (FakeStorage(picture: try bytes()), Watch())
        let thumbnails = Thumbnails(storage: storage) { watch.now }
        _ = await thumbnails.picture("a", among: ["a", "b"], side: 8)
        watch.advance(.seconds(54 * 60))
        _ = await thumbnails.picture("b", among: ["a", "b"], side: 8)
        #expect(storage.count("signe") == 1)
        watch.advance(.seconds(2 * 60))
        _ = await thumbnails.picture("a", among: ["a", "b"], side: 9)
        #expect(storage.count("signe") == 2)
    }
}

@Suite("Images de l'équipe")
@MainActor
struct MediaStoreTests {
    private static let row =
        #"{"id":"img-1","path":"p.jpg","status":"draft","alt":{"fr":"Avant","en":"Before"}}"#

    private func makeStaff(
        _ gateway: RecordingStaff, _ storage: FakeStorage
    ) -> StaffStore {
        StaffStore(gateway: gateway, auth: NoAuth(), storage: storage)
    }

    private func ready(_ staff: StaffStore) async throws -> MediaStore {
        let media = MediaStore(staff: staff)
        let photo = try encoded(try drawing(8, 8) { _, _ in (0, 0, 255, 255) }, "public.png")
        await media.choose(name: "Étal.png", previewSide: 8) { photo }
        media.form[MediaForm.field] = "Un étal"
        return media
    }

    @Test("sans fichier, puis sans description, rien ne part")
    func requirements() async throws {
        let storage = FakeStorage()
        let media = MediaStore(staff: makeStaff(RecordingStaff(), storage))
        await media.send(authorId: "u-1")
        #expect(media.form.messageKey == "admin.media.noFile")
        await media.choose(name: "a.jpg", previewSide: 8) { Data("bonjour".utf8) }
        #expect(media.state.failure?.key == "admin.media.unreadable" && media.chosen == nil)

        let silent = try await ready(makeStaff(RecordingStaff(), storage))
        #expect(silent.chosen != nil && silent.preview != nil)
        silent.form[MediaForm.field] = "  "
        await silent.send(authorId: "u-1")
        #expect(silent.form.messageKey == "admin.media.altRequired")
        // Le refus ne perd pas l'image choisie.
        #expect(silent.chosen != nil && storage.calls.isEmpty)
    }

    @Test("le fichier part, puis la fiche, et l'écran se vide")
    func sends() async throws {
        let (gateway, storage) = (RecordingStaff(), FakeStorage())
        let media = try await ready(makeStaff(gateway, storage))
        await media.send(authorId: "u-1")
        #expect(media.state.noticeKey == "admin.media.uploaded")
        #expect(media.chosen == nil && media.preview == nil && !media.form.isDirty)
        let path = try #require(gateway.writes.first?["path"]?.asText)
        #expect(path.hasPrefix("etal-") && storage.calls == ["envoie \(path)"])
        #expect(gateway.writes.first?["created_by"] == .text("u-1"))
    }

    @Test("une fiche refusée retire le fichier ; dans le doute, on le garde")
    func refusedRow() async throws {
        let refusal = OverlearnRequestFailure(errorKey: "error.forbidden")
        // La fiche n'existe pas.
        let (absent, first) = (RecordingStaff(), FakeStorage())
        let media = try await ready(makeStaff(absent, first))
        absent.refusal = refusal
        await media.send(authorId: "u-1")
        #expect(media.state.failure?.key == "error.forbidden" && first.count("retire") == 1)
        #expect(media.chosen != nil && media.form[MediaForm.field] == "Un étal")

        // Elle existe : seule la réponse s'est perdue.
        let (present, second) = (RecordingStaff(), FakeStorage())
        present.tables["media"] = "[\(Self.row)]"
        let lost = try await ready(makeStaff(present, second))
        present.refusal = refusal
        await lost.send(authorId: "u-1")
        #expect(lost.state.noticeKey == "admin.media.uploaded" && second.count("retire") == 0)

        // On ne sait pas.
        let (silent, third) = (RecordingStaff(), FakeStorage())
        let unknown = try await ready(makeStaff(silent, third))
        (silent.refusal, silent.readFailure) = (refusal, refusal)
        await unknown.send(authorId: "u-1")
        #expect(unknown.state.failure != nil && third.count("retire") == 0)
    }

    @Test("un envoi refusé par le stockage ne crée pas de fiche")
    func refusedUpload() async throws {
        let (gateway, storage) = (RecordingStaff(), FakeStorage())
        storage.refusal = OverlearnRequestFailure(errorKey: "admin.media.uploadFailed")
        let media = try await ready(makeStaff(gateway, storage))
        await media.send(authorId: "u-1")
        #expect(media.state.failure?.key == "admin.media.uploadFailed" && gateway.writes.isEmpty)
    }

    @Test("corriger la description garde les autres langues")
    func description() async {
        let gateway = RecordingStaff()
        gateway.tables["media"] = "[\(Self.row)]"
        let editor = MediaEditor(id: "img-1", staff: makeStaff(gateway, FakeStorage()))
        await editor.load()
        #expect(editor.form[MediaForm.field] == "Avant")
        editor.form[MediaForm.field] = " Après "
        await editor.save()
        #expect(
            gateway.writes == [["alt": .object(["fr": .text("Après"), "en": .text("Before")])]])
        editor.form[MediaForm.field] = ""
        await editor.save()
        #expect(editor.form.messageKey == "admin.media.altRequired" && gateway.writes.count == 1)
    }

    @Test("supprimer retire la fiche, puis le fichier, et jamais l'inverse")
    func delete() async {
        let (gateway, storage) = (RecordingStaff(), FakeStorage())
        gateway.tables["media"] = "[\(Self.row)]"
        let editor = MediaEditor(id: "img-1", staff: makeStaff(gateway, storage))
        gateway.refusal = OverlearnRequestFailure(errorKey: "error.forbidden")
        #expect(await editor.delete() == false)
        #expect(editor.state.failure?.key == "error.forbidden" && storage.calls.isEmpty)
        gateway.refusal = nil
        #expect(await editor.delete())
        #expect(gateway.calls.contains("remove media img-1") && storage.calls == ["retire p.jpg"])
        #expect(MediaEditor.canDelete(.admin) && !MediaEditor.canDelete(.editor))
    }
}
