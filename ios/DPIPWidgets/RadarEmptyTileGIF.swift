import Foundation

enum RadarEmptyTileGIF {
    // The deployed 35-byte marker lacks a color table and LZW end code.
    // ImageIO recognizes the container but exposes no frame. Only these exact
    // bytes get the exception; other GIFs must contain a decodable pixel.
    private static let upstreamMarker = Data([
        71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0, 0, 0, 33, 249, 4, 1, 0,
        0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 1, 0, 59
    ])

    static func isTransparentPixel(_ data: Data) -> Bool {
        if data == upstreamMarker { return true }
        guard (14...4096).contains(data.count) else { return false }
        let bytes = Array(data)
        guard bytes.prefix(6).elementsEqual("GIF89a".utf8),
              bytes[6..<10].elementsEqual([1, 0, 1, 0]) else { return false }

        let globalColors = paletteCount(bytes[10])
        var offset = 13 + globalColors * 3
        var transparentIndex: UInt8?
        var decodedPixel = false

        while offset < bytes.count {
            let tag = bytes[offset]
            offset += 1
            switch tag {
            case 0x21:
                guard offset < bytes.count else { return false }
                let label = bytes[offset]
                offset += 1
                switch label {
                case 0xF9:
                    guard !decodedPixel, transparentIndex == nil, bytes.count - offset >= 6,
                          bytes[offset] == 4, bytes[offset + 1] & 0xE1 == 1,
                          (bytes[offset + 1] >> 2) & 7 <= 3,
                          bytes[offset + 5] == 0 else { return false }
                    transparentIndex = bytes[offset + 4]
                    offset += 6
                case 0xFE:
                    guard readSubBlocks(bytes, offset: &offset) != nil else { return false }
                default:
                    // Application and plain-text extensions are outside the
                    // single transparent pixel contract.
                    return false
                }
            case 0x2C:
                guard !decodedPixel, let transparentIndex, bytes.count - offset >= 9,
                      bytes[offset..<(offset + 8)].elementsEqual([0, 0, 0, 0, 1, 0, 1, 0]),
                      bytes[offset + 8] & 0x18 == 0 else { return false }
                let localColors = paletteCount(bytes[offset + 8])
                let colors = localColors == 0 ? globalColors : localColors
                offset += 9 + localColors * 3
                guard Int(transparentIndex) < colors, offset < bytes.count else { return false }
                let minimumCodeSize = Int(bytes[offset])
                offset += 1
                guard (2...8).contains(minimumCodeSize),
                      let imageData = readSubBlocks(bytes, offset: &offset),
                      decodesPixel(imageData, minimumCodeSize: minimumCodeSize, index: Int(transparentIndex))
                else { return false }
                decodedPixel = true
            case 0x3B:
                return decodedPixel && offset == bytes.count
            default:
                return false
            }
        }
        return false
    }

    private static func paletteCount(_ flags: UInt8) -> Int {
        flags & 0x80 == 0 ? 0 : 1 << (Int(flags & 7) + 1)
    }

    private static func readSubBlocks(_ bytes: [UInt8], offset: inout Int) -> [UInt8]? {
        var contents: [UInt8] = []
        while offset < bytes.count {
            let count = Int(bytes[offset])
            offset += 1
            if count == 0 { return contents }
            guard count <= bytes.count - offset else { return nil }
            contents.append(contentsOf: bytes[offset..<(offset + count)])
            offset += count
        }
        return nil
    }

    private static func decodesPixel(_ data: [UInt8], minimumCodeSize: Int, index: Int) -> Bool {
        // Any second output symbol would exceed the one-pixel frame. With a
        // single literal between clear codes the LZW dictionary never grows.
        let clear = 1 << minimumCodeSize
        let end = clear + 1
        let width = minimumCodeSize + 1
        var bit = 0
        var sawClear = false
        var sawPixel = false
        while bit + width <= data.count * 8 {
            var code = 0
            for shift in 0..<width {
                code |= Int((data[bit / 8] >> (bit % 8)) & 1) << shift
                bit += 1
            }
            if code == clear {
                sawClear = true
            } else if code == end {
                return sawPixel && data.count == (bit + 7) / 8
            } else {
                guard sawClear, !sawPixel, code == index, code < clear else { return false }
                sawPixel = true
            }
        }
        return false
    }
}
