import Foundation

enum RadarSourceNode: String, Codable, Sendable {
    case tnn1, tyo1
}

struct RadarObservation: Equatable, Sendable {
    let observedAtUnixSeconds: Int64
    let sourceNode: RadarSourceNode

    init?(observedAtUnixSeconds: Int64, sourceNode: RadarSourceNode) {
        guard WeatherImageryObservationList.validUnixSeconds.contains(observedAtUnixSeconds) else { return nil }
        self.observedAtUnixSeconds = observedAtUnixSeconds
        self.sourceNode = sourceNode
    }

    var observedAt: Date { Date(timeIntervalSince1970: TimeInterval(observedAtUnixSeconds)) }
}

struct RadarTile: Sendable {
    let observation: RadarObservation
    let coordinate: WeatherImageryTileCoordinate
    let pixels: RadarPixels?

    init(
        observation: RadarObservation, coordinate: WeatherImageryTileCoordinate, data: Data, mimeType: String,
        grid: WeatherImageryGrid = .nationwide
    ) throws {
        guard grid.includes(coordinate) else { throw WeatherImageryTileError.invalidCoordinate }
        guard data.count <= WeatherImageryGrid.maximumTileBytes else { throw WeatherImageryTileError.responseTooLarge }
        guard mimeType == "image/webp" || mimeType == "image/gif" else {
            throw WeatherImageryTileError.unexpectedContentType
        }
        if mimeType == "image/gif" || data.starts(with: "GIF".utf8) {
            guard RadarEmptyTileGIF.isTransparentPixel(data) else { throw RadarTileError.invalidImage }
            pixels = nil
        } else {
            guard let image = WeatherImageryImageCodec.decodeWebP(data),
                  let decoded = RadarPixels(image) else { throw RadarTileError.invalidImage }
            pixels = decoded
        }
        self.observation = observation
        self.coordinate = coordinate
    }
}

enum RadarTileError: Error, Equatable {
    case foreignSourceNode
    case invalidImage
}

struct RadarTileClient: Sendable {
    static let sourceNode: RadarSourceNode = .tnn1
    static let maximumObservations = 2_048
    static let timeout: TimeInterval = 4
    private static let path = "/api/v2/tiles/radar"

    private let transport: any WeatherImageryHTTPTransport

    init(configuration: URLSessionConfiguration = .ephemeral) {
        transport = WeatherImageryURLSessionTransport(configuration: configuration, requestTimeout: Self.timeout)
    }

    init(transport: any WeatherImageryHTTPTransport) {
        self.transport = transport
    }

    func fetchObservations(
        accountBytes: (@Sendable (Int) throws -> Void)? = nil
    ) async throws -> [RadarObservation] {
        let response = try await fetch(
            tier: "api", path: "/list", maximumBytes: WeatherImageryObservationList.maximumListBytes,
            accept: "application/json", acceptedMIMETypes: ["application/json"], accountBytes: accountBytes
        )
        return try Self.decodeObservations(response.data)
    }

    func fetchTile(
        for observation: RadarObservation,
        at coordinate: WeatherImageryTileCoordinate,
        grid: WeatherImageryGrid = .nationwide,
        accountBytes: (@Sendable (Int) throws -> Void)? = nil
    ) async throws -> RadarTile {
        guard observation.sourceNode == Self.sourceNode else { throw RadarTileError.foreignSourceNode }
        guard grid.includes(coordinate) else { throw WeatherImageryTileError.invalidCoordinate }
        let path = "/\(observation.observedAtUnixSeconds)/\(coordinate.z)/\(coordinate.x)/\(coordinate.y).webp"
        let response = try await fetch(
            tier: "static", path: path, maximumBytes: WeatherImageryGrid.maximumTileBytes,
            accept: "image/webp, image/gif", acceptedMIMETypes: ["image/webp", "image/gif"], accountBytes: accountBytes
        )
        let tile = try RadarTile(
            observation: observation, coordinate: coordinate, data: response.data, mimeType: response.mimeType, grid: grid
        )
        try Task.checkCancellation()
        return tile
    }

    static func decodeObservations(_ data: Data) throws -> [RadarObservation] {
        try WeatherImageryObservationList.decode(data, maximumObservations: maximumObservations)
            .compactMap { RadarObservation(observedAtUnixSeconds: $0, sourceNode: sourceNode) }
    }

    private func fetch(
        tier: String, path: String, maximumBytes: Int, accept: String, acceptedMIMETypes: Set<String>,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> WeatherImageryHTTPBody {
        guard let url = URL(string: "https://\(tier).core-\(Self.sourceNode.rawValue).exptech.dev\(Self.path)\(path)") else {
            throw WeatherImageryTileError.invalidResponse
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.timeout)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        return try await transport.data(
            for: request, maximumBytes: maximumBytes, acceptedMIMETypes: acceptedMIMETypes, accountBytes: accountBytes
        )
    }
}
