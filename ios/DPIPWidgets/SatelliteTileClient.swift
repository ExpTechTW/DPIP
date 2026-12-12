import Foundation

struct SatelliteObservation: Equatable, Sendable {
    static let node = "tnn1"
    static let channel = 13
    static let style = "normal"

    /// The API's Unix-second identifier and the start of the observation interval.
    let observedAtUnixSeconds: Int64

    init?(observedAtUnixSeconds: Int64) {
        guard WeatherImageryObservationList.validUnixSeconds.contains(observedAtUnixSeconds) else { return nil }
        self.observedAtUnixSeconds = observedAtUnixSeconds
    }

    var observedAt: Date { Date(timeIntervalSince1970: TimeInterval(observedAtUnixSeconds)) }
}

typealias SatelliteTileCoordinate = WeatherImageryTileCoordinate
typealias SatelliteTileGrid = WeatherImageryGrid

struct SatelliteTile: Sendable {
    let observation: SatelliteObservation
    let coordinate: SatelliteTileCoordinate
    let webp: Data
}

typealias SatelliteTileError = WeatherImageryTileError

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
    static let maximumListBytes = WeatherImageryObservationList.maximumListBytes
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
        try WeatherImageryObservationList.decode(data, maximumObservations: maximumObservations)
            .compactMap { SatelliteObservation(observedAtUnixSeconds: $0) }
    }
}

struct SatelliteURLSessionTransport: SatelliteHTTPTransport {
    private let transport: WeatherImageryURLSessionTransport

    init(
        configuration: URLSessionConfiguration = .ephemeral,
        requestTimeout: TimeInterval = SatelliteTileClient.requestTimeout
    ) {
        transport = WeatherImageryURLSessionTransport(configuration: configuration, requestTimeout: requestTimeout)
    }

    func data(
        for request: URLRequest,
        maximumBytes: Int,
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data {
        let accepted: Set<String> = mimeType == "image/webp" ? [mimeType, "image/gif"] : [mimeType]
        let response = try await transport.data(
            for: request, maximumBytes: maximumBytes, acceptedMIMETypes: accepted, accountBytes: accountBytes
        )
        if response.mimeType == "image/gif", mimeType != "image/gif" {
            if SatelliteMosaicComposer.isMissingTile(response.data) { throw SatelliteTileError.missingTile }
            throw SatelliteTileError.unexpectedContentType
        }
        return response.data
    }
}
