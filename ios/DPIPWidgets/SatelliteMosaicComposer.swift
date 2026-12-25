import CoreGraphics
import CryptoKit
import Foundation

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

        guard let image = context.makeImage(), let png = WeatherImageryImageCodec.encodePNG(image) else {
            throw SatelliteMosaicError.encodingFailed
        }
        try Task.checkCancellation()
        return SatelliteMosaic(observation: observation, png: png, image: image)
    }

    private func decodeTile(_ data: Data) throws -> CGImage {
        guard data.count <= SatelliteTileGrid.maximumTileBytes else {
            throw SatelliteMosaicError.invalidImage
        }
        if Self.isMissingTile(data) { throw SatelliteMosaicError.missingTile }
        guard let image = WeatherImageryImageCodec.decodeWebP(data) else {
            throw SatelliteMosaicError.invalidImage
        }
        return image
    }

    static func isMissingTile(_ data: Data) -> Bool {
        let header = data.prefix(10)
        let isGIF = header.starts(with: "GIF87a".utf8) || header.starts(with: "GIF89a".utf8)
        return isGIF && header.dropFirst(6).elementsEqual([1, 0, 1, 0])
    }
}
