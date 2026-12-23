import CoreGraphics
import CryptoKit
import Foundation

/// ImageIO exposes straight RGBA for WebP with alpha. Copy the samples
/// directly so premultiplication cannot round off a reflectivity color.
struct RadarPixels: Sendable {
    let rgba: Data

    init?(_ image: CGImage) {
        guard image.bitsPerComponent == 8,
              image.colorSpace?.model == .rgb,
              let bytes = image.dataProvider?.data as Data?,
              image.bytesPerRow >= image.width * (image.bitsPerPixel / 8),
              bytes.count >= image.bytesPerRow * image.height else { return nil }

        let stride = image.bitsPerPixel / 8
        let order = image.bitmapInfo.intersection(.byteOrderMask)
        let littleEndian = order == .byteOrder32Little
        let rgb: [Int]
        let alpha: Int?
        switch (image.bitsPerPixel, image.alphaInfo, order) {
        case (32, .last, .byteOrderDefault), (32, .last, .byteOrder32Big):
            if image.bytesPerRow == image.width * 4 {
                rgba = Data(bytes.prefix(image.bytesPerRow * image.height))
                return
            }
            rgb = [0, 1, 2]
            alpha = 3
        case (32, .noneSkipFirst, _), (32, .first, _):
            rgb = littleEndian ? [2, 1, 0] : [1, 2, 3]
            alpha = image.alphaInfo == .first ? (littleEndian ? 3 : 0) : nil
        case (32, .noneSkipLast, _), (32, .last, .byteOrder32Little):
            rgb = littleEndian ? [3, 2, 1] : [0, 1, 2]
            alpha = image.alphaInfo == .last ? 0 : nil
        case (24, .none, .byteOrderDefault):
            rgb = [0, 1, 2]
            alpha = nil
        default:
            return nil
        }

        var pixels = Data(count: image.width * image.height * 4)
        pixels.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) in
            bytes.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
                for y in 0..<image.height {
                    for x in 0..<image.width {
                        let input = y * image.bytesPerRow + x * stride
                        let output = (y * image.width + x) * 4
                        destination[output] = source[input + rgb[0]]
                        destination[output + 1] = source[input + rgb[1]]
                        destination[output + 2] = source[input + rgb[2]]
                        destination[output + 3] = alpha.map { source[input + $0] } ?? 255
                    }
                }
            }
        }
        rgba = pixels
    }

    var isEmpty: Bool { Self.isEmpty(rgba) }

    static func isEmpty(_ rgba: Data) -> Bool {
        rgba.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            stride(from: 3, to: bytes.count, by: 4).allSatisfy { bytes[$0] == 0 }
        }
    }
}

struct RadarImagery: Sendable {
    let image: CGImage
    let revision: Data
    /// True when every alpha sample is zero across the complete grid.
    let isEmpty: Bool

    init?(rgba: Data, png: Data, isEmpty: Bool) {
        let size = WeatherImageryGrid.size
        guard rgba.count == size * size * 4,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: rgba as CFData),
              let image = CGImage(
                  width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                  space: colorSpace, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else { return nil }
        self.image = image
        revision = Data(SHA256.hash(data: png))
        self.isEmpty = isEmpty
    }
}

struct RadarMosaic: Sendable {
    let observation: RadarObservation
    let png: Data
    let imagery: RadarImagery

    fileprivate init(observation: RadarObservation, png: Data, imagery: RadarImagery) {
        self.observation = observation
        self.png = png
        self.imagery = imagery
    }
}

enum RadarMosaicError: Error, Equatable {
    case incompleteGrid
    case mixedTimestamps
    case mixedSourceNodes
    case duplicateCoordinate
    case encodingFailed
    case imageTooLarge
}

struct RadarMosaicComposer {
    func compose(_ tiles: [RadarTile]) throws -> RadarMosaic {
        guard tiles.count == WeatherImageryGrid.coordinates.count, let observation = tiles.first?.observation else {
            throw RadarMosaicError.incompleteGrid
        }

        let size = WeatherImageryGrid.size
        let tileSize = WeatherImageryGrid.tileSize
        var rgba = Data(count: size * size * 4)
        var seen: Set<WeatherImageryTileCoordinate> = []
        var isEmpty = true
        for tile in tiles {
            try Task.checkCancellation()
            guard WeatherImageryGrid.contains(tile.coordinate) else { throw RadarMosaicError.incompleteGrid }
            guard tile.observation.observedAtUnixSeconds == observation.observedAtUnixSeconds else {
                throw RadarMosaicError.mixedTimestamps
            }
            guard tile.observation.sourceNode == observation.sourceNode else { throw RadarMosaicError.mixedSourceNodes }
            guard seen.insert(tile.coordinate).inserted else { throw RadarMosaicError.duplicateCoordinate }
            guard let pixels = tile.pixels else { continue }
            if isEmpty { isEmpty = pixels.isEmpty }

            let x = (tile.coordinate.x - WeatherImageryGrid.columns.lowerBound) * tileSize
            let y = (tile.coordinate.y - WeatherImageryGrid.rows.lowerBound) * tileSize
            rgba.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) in
                pixels.rgba.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
                    for row in 0..<tileSize {
                        let offset = ((y + row) * size + x) * 4
                        destination[offset..<(offset + tileSize * 4)]
                            .copyBytes(from: source[(row * tileSize * 4)..<((row + 1) * tileSize * 4)])
                    }
                }
            }
        }

        let png = try RadarPNG.encode(rgba)
        guard let imagery = RadarImagery(rgba: rgba, png: png, isEmpty: isEmpty) else {
            throw RadarMosaicError.encodingFailed
        }
        try Task.checkCancellation()
        return RadarMosaic(observation: observation, png: png, imagery: imagery)
    }
}
