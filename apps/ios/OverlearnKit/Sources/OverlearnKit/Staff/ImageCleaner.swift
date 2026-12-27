import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Une image décodée. `CGImage` ne change jamais après sa création : elle passe d'un fil à
/// l'autre sans risque.
public struct Picture: @unchecked Sendable {
    public let image: CGImage
}

/**
 NETTOYER UNE IMAGE SUR L'APPAREIL, AVANT L'ENVOI (lot A4).

 On décode les pixels et on écrit un NOUVEAU fichier. Rien de l'original n'est recopié :
 position, date, modèle de l'appareil et vignette d'avant recadrage n'ont aucun chemin
 pour partir.
 */
public enum ImageCleaner {
    /// L'image prête, ou `nil` si le système ne sait pas la décoder. À appeler hors du fil
    /// principal. `name` : `nil` pour une photo de la photothèque.
    static func clean(_ original: Data, name: String?) -> OutgoingImage? {
        guard let source = Source(original),
            let drawing = source.decode(
                side: ImageBounds.decodedSide(width: source.width, height: source.height))
        else { return nil }
        let format: ImageFormat = isTransparent(drawing) ? .png : .jpeg
        let encoded = ImageBounds.reduce(width: drawing.width, height: drawing.height) { width, height in
            autoreleasepool { encode(drawing, width, height, format) }
        }
        return encoded.map {
            OutgoingImage(
                bytes: $0.bytes, format: format, width: $0.width, height: $0.height, name: name)
        }
    }

    /// Une petite image, décodée petite. `side` : son plus grand côté, en pixels.
    static func thumbnail(_ bytes: Data, side: Int) -> Picture? {
        guard let source = Source(bytes) else { return nil }
        return source.decode(side: min(side, max(source.width, source.height))).map(Picture.init)
    }

    /// Un fichier d'image, dont on n'a lu que les dimensions.
    private struct Source {
        let source: CGImageSource
        let index: Int
        let width: Int
        let height: Int

        init?(_ bytes: Data) {
            let options = [kCGImageSourceShouldCache: false] as CFDictionary
            guard let source = CGImageSourceCreateWithData(bytes as CFData, options) else {
                return nil
            }
            let index = CGImageSourceGetPrimaryImageIndex(source)
            guard
                let properties = CGImageSourceCopyPropertiesAtIndex(source, index, options)
                    as? [CFString: Any],
                let width = properties[kCGImagePropertyPixelWidth] as? Int,
                let height = properties[kCGImagePropertyPixelHeight] as? Int,
                width > 0, height > 0
            else { return nil }
            (self.source, self.index, self.width, self.height) = (source, index, width, height)
        }

        /// Décodée à cette taille, et REDRESSÉE : l'orientation part avec les métadonnées,
        /// il faut donc l'appliquer aux pixels.
        func decode(side: Int) -> CGImage? {
            let options =
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: side,
                ] as [CFString: Any] as CFDictionary
            return CGImageSourceCreateThumbnailAtIndex(source, index, options)
        }
    }

    /// Huit bits par couleur, en sRVB : ni couche HDR, ni profil de l'appareil.
    private static func makeCanvas(
        _ width: Int, _ height: Int, _ alpha: CGImageAlphaInfo
    ) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: alpha.rawValue)
    }

    /// Un pixel au moins laisse voir le fond. Le format ne dit que la possibilité : une
    /// capture d'écran l'a, opaque de bord à bord, et pèserait trop lourd en PNG.
    private static func isTransparent(_ drawing: CGImage) -> Bool {
        switch drawing.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: break
        }
        guard let canvas = makeCanvas(drawing.width, drawing.height, .premultipliedLast) else {
            return false
        }
        canvas.draw(drawing, in: CGRect(x: 0, y: 0, width: drawing.width, height: drawing.height))
        guard let pixels = canvas.data else { return false }
        for row in 0..<drawing.height {
            let line = UnsafeRawBufferPointer(
                start: pixels + row * canvas.bytesPerRow, count: drawing.width * 4)
            // Rouge, vert, bleu, puis l'opacité.
            for alpha in stride(from: 3, to: line.count, by: 4) where line[alpha] != 0xFF {
                return true
            }
        }
        return false
    }

    /// Toujours un NOUVEAU dessin, même à taille égale : il ne garde que des pixels.
    private static func encode(
        _ drawing: CGImage, _ width: Int, _ height: Int, _ format: ImageFormat
    ) -> Data? {
        let alpha: CGImageAlphaInfo = format == .png ? .premultipliedLast : .noneSkipLast
        guard let canvas = makeCanvas(width, height, alpha) else { return nil }
        canvas.interpolationQuality = .high
        canvas.draw(drawing, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = NSMutableData()
        guard let image = canvas.makeImage(),
            let file = CGImageDestinationCreateWithData(
                bytes, (format == .png ? UTType.png : .jpeg).identifier as CFString, 1, nil)
        else { return nil }
        let options = [kCGImageDestinationLossyCompressionQuality: ImageBounds.quality]
        CGImageDestinationAddImage(file, image, options as CFDictionary)
        guard CGImageDestinationFinalize(file) else { return nil }
        return ImageMetadata.removed(from: bytes as Data)
    }
}
