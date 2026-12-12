import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum WeatherImageryImageCodec {
    static func decodeWebP(_ data: Data) -> CGImage? {
        guard data.count <= WeatherImageryGrid.maximumTileBytes, isSingleWebPContainer(data) else { return nil }
        return decodeImage(data, type: .webP, size: WeatherImageryGrid.tileSize)
    }

    static func encodePNG(_ image: CGImage) -> Data? {
        let png = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return png as Data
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
