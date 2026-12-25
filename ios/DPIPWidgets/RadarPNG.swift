import Foundation
import zlib

/// Radar records own a fixed RGBA8 PNG representation. ImageIO can
/// premultiply PNG samples when reading on iOS, rounding low-alpha RGB
/// values. Keep the record's scanlines straight from write through read.
enum RadarPNG {
    static let maximumBytes = 1024 * 1024

    private static let imageDataTag = Data("IDAT".utf8)
    private static func prefix(width: Int, height: Int) -> Data {
        var header = Data()
        appendUInt32(UInt32(width), to: &header)
        appendUInt32(UInt32(height), to: &header)
        header.append(contentsOf: [8, 6, 0, 0, 0]) // RGBA8, deflate, no interlace.
        var bytes = Data([137, 80, 78, 71, 13, 10, 26, 10])
        appendChunk("IHDR", payload: header, to: &bytes)
        appendChunk("sRGB", payload: Data([0]), to: &bytes)
        return bytes
    }
    private static let suffix: Data = {
        var bytes = Data()
        appendChunk("IEND", payload: Data(), to: &bytes)
        return bytes
    }()

    static func encode(_ rgba: Data) throws -> Data {
        let size = WeatherImageryGrid.size
        let stride = size * 4
        let scanlineStride = stride + 1
        let scanlineBytes = size * scanlineStride
        guard rgba.count == size * stride else { throw RadarMosaicError.encodingFailed }
        var scanlines = Data(count: scanlineBytes)
        scanlines.withUnsafeMutableBytes { (rows: UnsafeMutableRawBufferPointer) in
            rgba.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
                for row in 0..<size {
                    // The zero-initialized filter byte selects PNG filter 0.
                    let start = row * scanlineStride + 1
                    rows[start..<(start + stride)].copyBytes(from: pixels[(row * stride)..<((row + 1) * stride)])
                }
            }
        }
        return try encodeScanlines(scanlines, width: size, height: size)
    }

    static func encodeScanlines(_ scanlines: Data, width: Int, height: Int) throws -> Data {
        guard (1...1300).contains(width), (1...1300).contains(height),
              scanlines.count == (width * 4 + 1) * height else { throw RadarMosaicError.encodingFailed }
        let prefix = prefix(width: width, height: height)
        let capacity = maximumBytes - prefix.count - suffix.count - 12
        var compressed = Data(count: capacity)
        var length = UInt(capacity)
        let result = compressed.withUnsafeMutableBytes { output in
            scanlines.withUnsafeBytes { input in
                compress2(output.bindMemory(to: UInt8.self).baseAddress, &length,
                          input.bindMemory(to: UInt8.self).baseAddress, UInt(scanlines.count), Z_DEFAULT_COMPRESSION)
            }
        }
        if result == Z_BUF_ERROR { throw RadarMosaicError.imageTooLarge }
        guard result == Z_OK else { throw RadarMosaicError.encodingFailed }
        var png = prefix
        appendChunk("IDAT", payload: compressed.prefix(Int(length)), to: &png)
        png.append(suffix)
        return png
    }

    static func decode(_ png: Data, width: Int = WeatherImageryGrid.size,
                       height: Int = WeatherImageryGrid.size) -> Data? {
        guard (1...1300).contains(width), (1...1300).contains(height) else { return nil }
        let prefix = prefix(width: width, height: height)
        let stride = width * 4
        let scanlineStride = stride + 1
        let scanlineBytes = height * scanlineStride
        // The cache accepts the exact PNG subset it writes: a fixed header,
        // one IDAT with a verified CRC and a complete zlib stream, then IEND.
        let start = png.startIndex + prefix.count
        guard png.count > prefix.count + 12 + suffix.count, png.count <= maximumBytes,
              png.starts(with: prefix), png.suffix(suffix.count) == suffix else { return nil }
        let payloadStart = start + 8
        let payloadEnd = png.endIndex - suffix.count - 4
        let length = payloadEnd - payloadStart
        guard readUInt32(png[start..<(start + 4)]) == length,
              png[(start + 4)..<payloadStart] == imageDataTag,
              readUInt32(png[payloadEnd..<(payloadEnd + 4)]) == checksum(png[(start + 4)..<payloadEnd]) else {
            return nil
        }

        var scanlines = Data(count: scanlineBytes)
        var decodedLength = UInt(scanlineBytes)
        var compressedLength = UInt(length)
        let result = scanlines.withUnsafeMutableBytes { output in
            png[payloadStart..<payloadEnd].withUnsafeBytes { input in
                uncompress2(output.bindMemory(to: UInt8.self).baseAddress, &decodedLength,
                            input.bindMemory(to: UInt8.self).baseAddress, &compressedLength)
            }
        }
        guard result == Z_OK, decodedLength == scanlineBytes, compressedLength == length else { return nil }

        var rgba = Data(count: height * stride)
        let valid = rgba.withUnsafeMutableBytes { (pixels: UnsafeMutableRawBufferPointer) in
            scanlines.withUnsafeBytes { (rows: UnsafeRawBufferPointer) in
                for row in 0..<height {
                    let offset = row * scanlineStride
                    guard rows[offset] == 0 else { return false }
                    pixels[(row * stride)..<((row + 1) * stride)]
                        .copyBytes(from: rows[(offset + 1)..<(offset + scanlineStride)])
                }
                return true
            }
        }
        return valid ? rgba : nil
    }

    private static func readUInt32(_ bytes: Data) -> UInt32 {
        bytes.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private static func appendUInt32(_ value: UInt32, to data: inout Data) {
        var bigEndian = value.bigEndian
        withUnsafeBytes(of: &bigEndian) { data.append(contentsOf: $0) }
    }

    private static func appendChunk(_ tag: String, payload: Data, to png: inout Data) {
        appendUInt32(UInt32(payload.count), to: &png)
        let start = png.endIndex
        png.append(contentsOf: tag.utf8)
        png.append(payload)
        let crc = checksum(png[start...])
        appendUInt32(crc, to: &png)
    }

    private static func checksum(_ bytes: Data) -> UInt32 {
        bytes.withUnsafeBytes {
            UInt32(crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, UInt32($0.count)))
        }
    }
}
