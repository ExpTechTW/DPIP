import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum SatelliteMosaicError: Error, Equatable {
    case incompleteGrid
    case mixedObservations
    case invalidCoordinate
    case duplicateCoordinate
    case missingTile
    case invalidImage
    case compositionFailed
    case encodingFailed
}

/// A validated image and the digest of its encoded contents. Timeline entries
/// retain the image reference alone, independently of the App Group files.
struct SatelliteImagery: Sendable {
    let image: CGImage
    let revision: Data

    init(image: CGImage, png: Data) {
        self.init(image: image, revision: Data(SHA256.hash(data: png)))
    }

    init(image: CGImage, revision: Data) {
        self.image = image
        self.revision = revision
    }
}

/// Only a complete, validated grid can produce a mosaic for publication.
struct SatelliteMosaic: Sendable {
    let observation: SatelliteObservation
    let png: Data
    let imagery: SatelliteImagery

    fileprivate init(observation: SatelliteObservation, png: Data, image: CGImage) {
        self.observation = observation
        self.png = png
        self.imagery = SatelliteImagery(image: image, png: png)
    }
}

struct SatelliteMosaicComposer {
    func compose(_ tiles: [SatelliteTile]) throws -> SatelliteMosaic {
        guard tiles.count == SatelliteTileGrid.coordinates.count, let observation = tiles.first?.observation else {
            throw SatelliteMosaicError.incompleteGrid
        }
        var seen: Set<SatelliteTileCoordinate> = []
        for tile in tiles {
            guard tile.observation == observation else { throw SatelliteMosaicError.mixedObservations }
            guard SatelliteTileGrid.contains(tile.coordinate) else { throw SatelliteMosaicError.invalidCoordinate }
            guard seen.insert(tile.coordinate).inserted else { throw SatelliteMosaicError.duplicateCoordinate }
        }

        let size = SatelliteTileGrid.size
        let tileSize = SatelliteTileGrid.tileSize
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { throw SatelliteMosaicError.compositionFailed }
        context.interpolationQuality = .none
        context.setShouldAntialias(false)
        context.setBlendMode(.copy)

        for tile in tiles {
            try Task.checkCancellation()
            try autoreleasepool {
                let image = try decodeTile(tile.webp)
                let x = (tile.coordinate.x - SatelliteTileGrid.columns.lowerBound) * tileSize
                // XYZ rows start in the north, while the bitmap CGContext
                // places y = 0 at the bottom of the mosaic.
                let y = (SatelliteTileGrid.rows.upperBound - tile.coordinate.y) * tileSize
                context.draw(image, in: CGRect(x: x, y: y, width: tileSize, height: tileSize))
            }
        }

        let png = NSMutableData()
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)
        else { throw SatelliteMosaicError.encodingFailed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw SatelliteMosaicError.encodingFailed }
        try Task.checkCancellation()
        return SatelliteMosaic(observation: observation, png: png as Data, image: image)
    }

    private func decodeTile(_ data: Data) throws -> CGImage {
        guard data.count <= SatelliteTileGrid.maximumTileBytes else {
            throw SatelliteMosaicError.invalidImage
        }
        if Self.isMissingTile(data) { throw SatelliteMosaicError.missingTile }
        guard Self.isSingleWebPContainer(data),
              let image = Self.decodeImage(data, type: .webP, size: SatelliteTileGrid.tileSize) else {
            throw SatelliteMosaicError.invalidImage
        }
        return image
    }

    static func isMissingTile(_ data: Data) -> Bool {
        let header = data.prefix(10)
        let isGIF = header.starts(with: "GIF87a".utf8) || header.starts(with: "GIF89a".utf8)
        return isGIF && header.dropFirst(6).elementsEqual([1, 0, 1, 0])
    }

    // Review the RIFF envelope before decoding. Image I/O can expose only the
    // first frame of a WebP animation on some OS releases.
    private static func isSingleWebPContainer(_ data: Data) -> Bool {
        data.withUnsafeBytes { bytes in
            guard bytes.count >= 20,
                  bytes.prefix(4).elementsEqual("RIFF".utf8),
                  bytes[8..<12].elementsEqual("WEBP".utf8) else { return false }
            func uint32(at offset: Int) -> Int {
                Int(UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
            }
            guard uint32(at: 4) == bytes.count - 8 else { return false }

            var offset = 12
            var imageCount = 0
            while bytes.count - offset >= 8 {
                let tag = bytes[offset..<(offset + 4)]
                let length = uint32(at: offset + 4)
                let content = offset + 8
                let paddedLength = length + (length % 2)
                guard paddedLength <= bytes.count - content else { return false }
                if tag.elementsEqual("ANIM".utf8) || tag.elementsEqual("ANMF".utf8) { return false }
                if tag.elementsEqual("VP8X".utf8) {
                    guard length == 10, bytes[content] & 0x02 == 0 else { return false }
                }
                if tag.elementsEqual("VP8 ".utf8) || tag.elementsEqual("VP8L".utf8) {
                    imageCount += 1
                }
                offset = content + paddedLength
            }
            return offset == bytes.count && imageCount == 1
        }
    }

    /// Check metadata before allocating decoded pixels, and force the decode
    /// so corrupt payloads cannot pass as valid image headers.
    static func decodeImage(_ data: Data, type: UTType, size: Int) -> CGImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options),
              CGImageSourceGetType(source) as String? == type.identifier,
              CGImageSourceGetCount(source) == 1,
              CGImageSourceGetStatus(source) == .statusComplete,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              properties[kCGImagePropertyPixelWidth] as? Int == size,
              properties[kCGImagePropertyPixelHeight] as? Int == size else { return nil }
        let decodeOptions = [kCGImageSourceShouldCache: true, kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, decodeOptions as CFDictionary),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
              image.width == size, image.height == size else { return nil }
        return image
    }
}
