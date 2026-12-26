import CoreGraphics
import Foundation

/**
 CE QUI PART QUAND ON ENVOIE UNE IMAGE (lot A4) — port de `lib/{media,image}.ts`.

 Le site nettoie l'image sur son serveur ; une application n'en a pas, elle le fait donc
 sur l'appareil, AVANT l'envoi (`ImageCleaner`). Ici, les règles : chemin, bornes, fiche,
 et ce qui n'a pas le droit de partir.
 */

/// Les deux formats que l'application écrit. Le stockage accepte aussi le WebP.
public enum ImageFormat: String, Sendable {
    case jpeg, png

    var mimeType: String { "image/\(rawValue)" }
    var fileExtension: String { self == .jpeg ? "jpg" : "png" }
}

/// Le fichier qui part, et ses mesures : jamais celles de l'original.
public struct OutgoingImage: Sendable, Equatable {
    public let bytes: Data
    public let format: ImageFormat
    public let width: Int
    public let height: Int
    /// Le nom du fichier choisi, ou `nil` pour une photo de la photothèque : le nom que
    /// l'appareil lui donne porte sa date, parfois un prénom.
    let name: String?

    /// `mediaPath`. `suffix` : deux envois du même fichier ne s'écrasent pas.
    func path(suffix: String = Self.randomSuffix()) -> String {
        "\(Self.stem(name ?? ""))-\(suffix).\(format.fileExtension)"
    }

    /// La fiche. Le statut (brouillon) est celui que pose la table.
    func record(path: String, description: String, authorId: String) -> [String: StaffJSON] {
        [
            "path": .text(path), "mime_type": .text(format.mimeType),
            "byte_size": .integer(bytes.count), "width": .integer(width),
            "height": .integer(height),
            "alt": localisedJSON(LocalisedEdit.write(nil, .fr, description)),
            "created_by": .text(authorId),
        ]
    }

    private static func stem(_ name: String) -> String {
        let accents: ClosedRange<UInt32> = 0x300...0x36F
        let letters = name.decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { !accents.contains($0.value) }
        let stem = String(String.UnicodeScalarView(letters)).lowercased()
            .replacingOccurrences(of: #"\.[a-z0-9]+\z"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
            .prefix(48)
        return stem.isEmpty ? "image" : String(stem)
    }

    private static func randomSuffix() -> String {
        let alphabet = "0123456789abcdefghijklmnopqrstuvwxyz"
        return String((0..<6).compactMap { _ in alphabet.randomElement() })
    }
}

/// Les bornes du nettoyage, et la règle qui réduit.
public enum ImageBounds {
    /// Deux mégaoctets : la contrainte du seau et celle de la table.
    static let maximumBytes = 2_097_152
    /// Au-delà, le site refuse ; ici on décode plus petit.
    static let maximumPixels = 30_000_000
    /// La qualité du site.
    static let quality = 0.82
    /// Un fichier plus lourd ne se lit même pas : aucune photo n'en approche.
    public static let maximumOriginalBytes = 100 * 1024 * 1024

    /// Le plus grand côté à décoder. Il se décide sur les dimensions que le fichier
    /// annonce, AVANT d'allouer un seul pixel.
    static func decodedSide(width: Int, height: Int) -> Int {
        let (width, height) = (Double(width), Double(height))
        let ratio = min(1, (Double(maximumPixels) / (width * height)).squareRoot())
        return max(1, Int(max(width, height) * ratio))
    }

    struct Encoded: Equatable {
        let bytes: Data
        let width: Int
        let height: Int
    }

    /**
     RÉDUIT JUSQU'À CE QUE LE RÉSULTAT TIENNE. On garde la qualité et on baisse les
     dimensions : le poids suit à peu près la surface, d'où la racine carrée. À chaque tour
     l'image rétrécit d'au moins un dixième, donc la boucle finit.

     `nil` : même à un pixel, `encode` n'a rien rendu d'acceptable.
     */
    static func reduce(
        width: Int, height: Int, _ encode: (_ width: Int, _ height: Int) -> Data?
    ) -> Encoded? {
        var (width, height) = (width, height)
        while let bytes = encode(width, height), !bytes.isEmpty {
            if bytes.count <= maximumBytes {
                return Encoded(bytes: bytes, width: width, height: height)
            }
            if width == 1, height == 1 { return nil }
            let ratio = min(0.9, 0.9 * (Double(maximumBytes) / Double(bytes.count)).squareRoot())
            width = max(1, Int(Double(width) * ratio))
            height = max(1, Int(Double(height) * ratio))
        }
        return nil
    }
}

/**
 LE DERNIER GESTE AVANT L'ENVOI : retirer du fichier tout ce qui n'est pas l'image.

 Réécrire les pixels efface déjà la position et la date. Mais l'encodeur d'Apple ajoute
 ses propres métadonnées, et rien ne dit ce qu'une version suivante y mettra : ici, seul
 passe ce qui est nommé.
 */
enum ImageMetadata {
    /// Le même fichier, sans rien d'autre que l'image, ou `nil` s'il ne se lit pas.
    static func removed(from bytes: Data) -> Data? {
        let bytes = [UInt8](bytes)
        if bytes.starts(with: [0xFF, 0xD8]) { return jpeg(bytes) }
        if bytes.starts(with: pngSignature) { return png(bytes) }
        return nil
    }

    private static let pngSignature: [UInt8] = [
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ]

    /// Les blocs d'un PNG qui disent comment l'afficher, et rien de qui l'a pris.
    private static let pngBlocks: Set<String> = [
        "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "sRGB", "gAMA", "cHRM", "iCCP", "cICP", "sBIT",
        "bKGD", "pHYs",
    ]

    private static func jpeg(_ bytes: [UInt8]) -> Data? {
        var kept = Data(bytes[..<2])
        var index = 2
        while index + 4 <= bytes.count, bytes[index] == 0xFF {
            let marker = bytes[index + 1]
            // Les pixels commencent : il n'y a plus d'en-tête à lire.
            if marker == 0xDA {
                kept.append(contentsOf: bytes[index...])
                return kept
            }
            let end = index + 2 + Int(bytes[index + 2]) << 8 + Int(bytes[index + 3])
            guard end <= bytes.count, end >= index + 4 else { return nil }
            if isAllowed(marker, bytes[(index + 4)..<end]) {
                kept.append(contentsOf: bytes[index..<end])
            }
            index = end
        }
        return nil
    }

    /// L'en-tête JFIF, le profil de couleur et la note d'Adobe servent à l'affichage.
    private static func isAllowed(_ marker: UInt8, _ content: ArraySlice<UInt8>) -> Bool {
        switch marker {
        case 0xE0: return true
        case 0xE2: return content.starts(with: "ICC_PROFILE".utf8)
        case 0xEE: return content.starts(with: "Adobe".utf8)
        case 0xE1...0xEF, 0xFE: return false
        default: return true
        }
    }

    private static func png(_ bytes: [UInt8]) -> Data? {
        var kept = Data(pngSignature)
        var index = pngSignature.count
        while index + 12 <= bytes.count {
            let length = bytes[index..<(index + 4)].reduce(0) { $0 << 8 | Int($1) }
            // Longueur, nom, contenu, somme de contrôle.
            let end = index + 12 + length
            guard end <= bytes.count else { return nil }
            let name = String(decoding: bytes[(index + 4)..<(index + 8)], as: UTF8.self)
            if pngBlocks.contains(name) { kept.append(contentsOf: bytes[index..<end]) }
            if name == "IEND" { return kept }
            index = end
        }
        return nil
    }
}
