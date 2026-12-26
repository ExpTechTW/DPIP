import Foundation

struct SatelliteObservation: Equatable, Sendable {
    static let node = "tnn1"
    static let channel = 13
    static let style = "normal"

    /// The API's Unix-second identifier and the start of the observation interval.
    let observedAtUnixSeconds: Int64

    init?(observedAtUnixSeconds: Int64) {
        // The API uses positive Unix seconds. Limit the identifier to ten
        // digits (through 2286) to reject current epoch millisecond values.
        guard (1...9_999_999_999).contains(observedAtUnixSeconds) else { return nil }
        self.observedAtUnixSeconds = observedAtUnixSeconds
    }

    var observedAt: Date { Date(timeIntervalSince1970: TimeInterval(observedAtUnixSeconds)) }
}

struct SatelliteTileCoordinate: Hashable, Sendable {
    let z: Int
    let x: Int
    let y: Int
}

enum SatelliteTileGrid {
    static let revision = 1
    static let zoom = 6
    static let columns = 52...54
    static let rows = 26...28
    static let tileSize = 256
    static let size = columns.count * tileSize
    static let maximumTileBytes = 256 * 1024

    static let coordinates = rows.flatMap { y in
        columns.map { x in SatelliteTileCoordinate(z: zoom, x: x, y: y) }
    }

    static func contains(_ coordinate: SatelliteTileCoordinate) -> Bool {
        coordinate.z == zoom && columns.contains(coordinate.x) && rows.contains(coordinate.y)
    }
}

struct SatelliteTile: Sendable {
    let observation: SatelliteObservation
    let coordinate: SatelliteTileCoordinate
    let webp: Data
}

enum SatelliteTileError: Error, Equatable {
    case invalidCoordinate
    case invalidResponse
    case httpStatus(Int)
    case httpRetryAfter(status: Int, value: String, responseDate: String? = nil)
    case missingTile
    case unexpectedContentType
    case responseTooLarge
    case invalidObservationList
}

/// Account for body bytes as they are consumed, including partial bodies
/// followed by a transport error. A throwing callback stops the transfer.
protocol SatelliteHTTPTransport: Sendable {
    func data(
        for request: URLRequest,
        maximumBytes: Int,
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data
}

extension SatelliteHTTPTransport {
    func data(for request: URLRequest, maximumBytes: Int, mimeType: String) async throws -> Data {
        try await data(for: request, maximumBytes: maximumBytes, mimeType: mimeType, accountBytes: nil)
    }
}

struct SatelliteTileClient: Sendable {
    static let requestTimeout: TimeInterval = 4
    static let maximumListBytes = 64 * 1024
    private static let maximumObservations = 512
    private static let path = "/api/v2/tiles/satellite/\(SatelliteObservation.channel)"

    private let transport: any SatelliteHTTPTransport

    init(transport: any SatelliteHTTPTransport = SatelliteURLSessionTransport()) {
        self.transport = transport
    }

    func fetchObservations() async throws -> [SatelliteObservation] {
        let data = try await fetch(
            from: "https://api.core-tnn1.exptech.dev\(Self.path)/list",
            maximumBytes: Self.maximumListBytes,
            mimeType: "application/json"
        )
        return try Self.decodeObservations(data)
    }

    func fetchTile(
        for observation: SatelliteObservation,
        at coordinate: SatelliteTileCoordinate
    ) async throws -> SatelliteTile {
        guard SatelliteTileGrid.contains(coordinate) else {
            throw SatelliteTileError.invalidCoordinate
        }
        let tilePath = "\(Self.path)/\(SatelliteObservation.style)/\(observation.observedAtUnixSeconds)"
            + "/\(coordinate.z)/\(coordinate.x)/\(coordinate.y).webp"
        let data = try await fetch(
            from: "https://static.core-tnn1.exptech.dev\(tilePath)",
            maximumBytes: SatelliteTileGrid.maximumTileBytes,
            mimeType: "image/webp"
        )
        if SatelliteMosaicComposer.isMissingTile(data) { throw SatelliteTileError.missingTile }
        return SatelliteTile(observation: observation, coordinate: coordinate, webp: data)
    }

    private func fetch(from endpoint: String, maximumBytes: Int, mimeType: String) async throws -> Data {
        try Task.checkCancellation()
        guard let url = URL(string: endpoint) else { throw SatelliteTileError.invalidResponse }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: Self.requestTimeout)
        request.httpMethod = "GET"
        request.setValue(mimeType, forHTTPHeaderField: "Accept")
        let data = try await transport.data(for: request, maximumBytes: maximumBytes, mimeType: mimeType)
        try Task.checkCancellation()
        guard data.count <= maximumBytes else { throw SatelliteTileError.responseTooLarge }
        return data
    }

    static func decodeObservations(_ data: Data) throws -> [SatelliteObservation] {
        guard data.count <= maximumListBytes else { throw SatelliteTileError.responseTooLarge }
        let array = trimJSONWhitespace(data[...])
        guard array.first == 0x5B, array.last == 0x5D else {
            throw SatelliteTileError.invalidObservationList
        }
        let body = trimJSONWhitespace(array.dropFirst().dropLast())
        if body.isEmpty { return [] }

        // This endpoint has a narrow JSON grammar: an array of positive
        // decimal integers. Parsing the tokens preserves their exact bits and
        // rejects exponent/fraction spellings a numeric decoder may coerce.
        var observations: [SatelliteObservation] = []
        var seconds: Int64 = 0
        for token in body.split(separator: 0x2C, maxSplits: maximumObservations, omittingEmptySubsequences: false) {
            let digits = trimJSONWhitespace(token)
            guard observations.count < maximumObservations,
                  let first = digits.first, (0x31...0x39).contains(first),
                  digits.allSatisfy({ (0x30...0x39).contains($0) }),
                  let value = Int64(String(decoding: digits, as: UTF8.self))
            else { throw SatelliteTileError.invalidObservationList }
            let (sum, overflow) = seconds.addingReportingOverflow(value)
            guard !overflow, let observation = SatelliteObservation(observedAtUnixSeconds: sum) else {
                throw SatelliteTileError.invalidObservationList
            }
            observations.append(observation)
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

struct SatelliteURLSessionTransport: SatelliteHTTPTransport {
    private let session: URLSession

    init(
        configuration: URLSessionConfiguration = .ephemeral,
        requestTimeout: TimeInterval = SatelliteTileClient.requestTimeout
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
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data {
        try Task.checkCancellation()
        let (bytes, response) = try await session.bytes(for: request, delegate: RejectRedirects())
        // Discarding the iterator alone need not cancel the underlying task.
        defer { bytes.task.cancel() }
        return try await withTaskCancellationHandler {
            // A received server hold survives cancellation. Do not start reading a cancelled body.
            guard let http = response as? HTTPURLResponse, http.url == request.url else {
                throw SatelliteTileError.invalidResponse
            }
            guard http.statusCode == 200 else {
                if let retryAfter = http.value(forHTTPHeaderField: "Retry-After") {
                    throw SatelliteTileError.httpRetryAfter(
                        status: http.statusCode, value: retryAfter,
                        responseDate: http.value(forHTTPHeaderField: "Date")
                    )
                }
                throw SatelliteTileError.httpStatus(http.statusCode)
            }
            try Task.checkCancellation()
            let responseType = http.mimeType?.lowercased()
            // The upstream can label the explicit 1×1 missing tile as GIF.
            let possibleSentinel = mimeType == "image/webp" && responseType == "image/gif"
            guard responseType == mimeType || possibleSentinel else {
                throw SatelliteTileError.unexpectedContentType
            }
            guard http.expectedContentLength <= Int64(maximumBytes) else {
                throw SatelliteTileError.responseTooLarge
            }

            var data = Data()
            if http.expectedContentLength > 0 {
                data.reserveCapacity(Int(http.expectedContentLength))
            }
            for try await byte in bytes {
                try accountBytes?(1)
                guard data.count < maximumBytes else { throw SatelliteTileError.responseTooLarge }
                data.append(byte)
            }
            try Task.checkCancellation()
            if possibleSentinel {
                if SatelliteMosaicComposer.isMissingTile(data) { throw SatelliteTileError.missingTile }
                throw SatelliteTileError.unexpectedContentType
            }
            return data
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
