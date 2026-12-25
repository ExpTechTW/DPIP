import CoreGraphics
import Foundation

struct WeatherImageryTileCoordinate: Hashable, Sendable {
    let z: Int
    let x: Int
    let y: Int
}

struct WeatherImageryGrid: Equatable, Sendable {
    static let revision = 1
    static let zoom = 6
    static let columns = 52...54
    static let rows = 26...28
    static let tileSize = 256
    static let size = columns.count * tileSize
    static let maximumTileBytes = 256 * 1024

    static let nationwide = Self(z: zoom, x: columns, y: rows)
    static let coordinates = nationwide.tiles

    static func contains(_ coordinate: WeatherImageryTileCoordinate) -> Bool {
        nationwide.includes(coordinate)
    }

    let z: Int
    let x: ClosedRange<Int>
    let y: ClosedRange<Int>

    private init(z: Int, x: ClosedRange<Int>, y: ClosedRange<Int>) {
        self.z = z
        self.x = x
        self.y = y
    }

    /// XYZ tile bounds are half-open. An exact right or bottom edge
    /// belongs to the next tile and needs no additional request.
    init?(covering rect: CGRect, zoom: Int) {
        guard zoom == 8 || zoom == 9, rect.size.width > 0, rect.size.height > 0,
              rect.minX >= 0, rect.minY >= 0, rect.maxX <= Double(1 << zoom),
              rect.maxY <= Double(1 << zoom), rect.maxX > rect.minX, rect.maxY > rect.minY else { return nil }
        let x = Int(floor(rect.minX))...(Int(ceil(rect.maxX)) - 1)
        let y = Int(floor(rect.minY))...(Int(ceil(rect.maxY)) - 1)
        // Reserve the list request and a single retry even for a full grid.
        guard x.count * y.count <= 18 else { return nil }
        self.init(z: zoom, x: x, y: y)
    }

    var tiles: [WeatherImageryTileCoordinate] {
        y.flatMap { row in x.map { WeatherImageryTileCoordinate(z: z, x: $0, y: row) } }
    }

    func includes(_ coordinate: WeatherImageryTileCoordinate) -> Bool {
        coordinate.z == z && x.contains(coordinate.x) && y.contains(coordinate.y)
    }
}

enum WeatherImageryTileError: Error, Equatable {
    case invalidCoordinate
    case invalidResponse
    case httpStatus(Int)
    case httpRetryAfter(status: Int, value: String, responseDate: String? = nil)
    case missingTile
    case unexpectedContentType
    case responseTooLarge
    case invalidObservationList
}

enum WeatherImageryObservationList {
    static let maximumListBytes = 64 * 1024
    // Positive, ten-digit Unix seconds keep epoch millisecond identifiers out.
    static let validUnixSeconds: ClosedRange<Int64> = 1...9_999_999_999

    static func decode(_ data: Data, maximumObservations: Int) throws -> [Int64] {
        guard data.count <= maximumListBytes else { throw WeatherImageryTileError.responseTooLarge }
        let array = trimJSONWhitespace(data[...])
        guard array.first == 0x5B, array.last == 0x5D else {
            throw WeatherImageryTileError.invalidObservationList
        }
        let body = trimJSONWhitespace(array.dropFirst().dropLast())
        if body.isEmpty { return [] }

        // This endpoint has a narrow JSON grammar: an array of positive
        // decimal integers. Parsing the tokens preserves their exact bits and
        // rejects exponent/fraction spellings a numeric decoder may coerce.
        var observations: [Int64] = []
        var seconds: Int64 = 0
        for token in body.split(separator: 0x2C, maxSplits: maximumObservations, omittingEmptySubsequences: false) {
            let digits = trimJSONWhitespace(token)
            guard observations.count < maximumObservations,
                  let first = digits.first, (0x31...0x39).contains(first),
                  digits.allSatisfy({ (0x30...0x39).contains($0) }),
                  let value = Int64(String(decoding: digits, as: UTF8.self))
            else { throw WeatherImageryTileError.invalidObservationList }
            let (sum, overflow) = seconds.addingReportingOverflow(value)
            guard !overflow, validUnixSeconds.contains(sum) else {
                throw WeatherImageryTileError.invalidObservationList
            }
            observations.append(sum)
            seconds = sum
        }
        return observations
    }

    private static func trimJSONWhitespace(_ bytes: Data) -> Data {
        func isWhitespace(_ byte: UInt8) -> Bool {
            byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D
        }
        guard let first = bytes.firstIndex(where: { !isWhitespace($0) }),
              let last = bytes.lastIndex(where: { !isWhitespace($0) }) else { return Data() }
        return bytes[first...last]
    }
}

protocol WeatherImageryHTTPTransport: Sendable {
    func data(
        for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> WeatherImageryHTTPBody
}

struct WeatherImageryHTTPBody: Sendable {
    let data: Data
    let mimeType: String
}

struct WeatherImageryURLSessionTransport: WeatherImageryHTTPTransport {
    private let session: URLSession

    init(
        configuration: URLSessionConfiguration = .ephemeral,
        requestTimeout: TimeInterval
    ) {
        configuration.timeoutIntervalForRequest = requestTimeout
        // URLRequest's timeout is an idle timeout. Limit the entire transfer
        // as well so a trickle of bytes cannot keep a widget request alive.
        configuration.timeoutIntervalForResource = requestTimeout
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
    }

    func data(
        for request: URLRequest,
        maximumBytes: Int,
        acceptedMIMETypes: Set<String>,
        accountBytes: (@Sendable (Int) throws -> Void)? = nil
    ) async throws -> WeatherImageryHTTPBody {
        try Task.checkCancellation()
        let (bytes, response) = try await session.bytes(for: request, delegate: RejectRedirects())
        // Discarding the iterator alone need not cancel the underlying task.
        defer { bytes.task.cancel() }
        return try await withTaskCancellationHandler {
            // A received server hold survives cancellation. Do not start reading a cancelled body.
            guard let http = response as? HTTPURLResponse, http.url == request.url else {
                throw WeatherImageryTileError.invalidResponse
            }
            guard http.statusCode == 200 else {
                if let retryAfter = http.value(forHTTPHeaderField: "Retry-After") {
                    throw WeatherImageryTileError.httpRetryAfter(
                        status: http.statusCode, value: retryAfter,
                        responseDate: http.value(forHTTPHeaderField: "Date")
                    )
                }
                throw WeatherImageryTileError.httpStatus(http.statusCode)
            }
            try Task.checkCancellation()
            guard let responseType = http.mimeType?.lowercased(),
                  acceptedMIMETypes.contains(responseType) else {
                throw WeatherImageryTileError.unexpectedContentType
            }
            guard http.expectedContentLength <= Int64(maximumBytes) else {
                throw WeatherImageryTileError.responseTooLarge
            }

            var data = Data()
            if http.expectedContentLength > 0 {
                data.reserveCapacity(Int(http.expectedContentLength))
            }
            for try await byte in bytes {
                try accountBytes?(1)
                guard data.count < maximumBytes else { throw WeatherImageryTileError.responseTooLarge }
                data.append(byte)
            }
            try Task.checkCancellation()
            return WeatherImageryHTTPBody(data: data, mimeType: responseType)
        } onCancel: {
            bytes.task.cancel()
        }
    }

    private final class RejectRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }
}
