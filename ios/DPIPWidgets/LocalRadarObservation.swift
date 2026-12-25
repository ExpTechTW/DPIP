import CoreGraphics
import Foundation

struct LocalRadarFrame: Sendable {
    let observation: RadarObservation
    let viewport: LocalRadarViewport
    let png: Data
    let hasVisibleEchoes: Bool
}

enum LocalRadarResult: Sendable {
    case complete(LocalRadarFrame)
    case outsideCoverage
    case incomplete
    case unavailable
}

/// One list, one source node, one frame. This has no scheduling or storage
/// side effects. The caller retains the ledger, including any Retry-After.
struct LocalRadarOperation {
    let network: WeatherImageryNetwork
    private let clock: SatelliteRefreshClock
    private let deadline: TimeInterval
    private let client: RadarTileClient
    private let policy = RadarRefreshPolicy()

    init(transport: any WeatherImageryHTTPTransport, clock: SatelliteRefreshClock) {
        self.clock = clock
        let start = clock.instant()
        deadline = start + policy.operationDuration
        network = WeatherImageryNetwork(clock: clock, policy: policy, deadline: start + policy.networkDuration)
        client = RadarTileClient(transport: RadarBudgetedTransport(base: transport, network: network))
    }

    func fetch(_ viewport: LocalRadarViewport) async throws -> LocalRadarResult {
        try Task.checkCancellation()
        guard viewport.supported else { return .outsideCoverage }
        let list: [RadarObservation]
        do {
            list = try await client.fetchObservations()
        } catch {
            try network.checkDeadline()
            if error is CancellationError { throw error }
            return .unavailable
        }
        let now = await clock.now()
        try network.checkDeadline()
        guard let latest = list.last(where: { policy.accepts($0, at: now) }) else { return .unavailable }
        let grid = viewport.grid
        let tiles: [RadarTile]
        do {
            tiles = try await network.tiles(grid: grid.tiles) { [client] coordinate in
                try await client.fetchTile(for: latest, at: coordinate, grid: grid)
            }
        } catch {
            try network.checkDeadline()
            if error is CancellationError { throw error }
            return .incomplete
        }
        try network.checkDeadline()
        func checkOperation() throws {
            try Task.checkCancellation()
            guard clock.instant() < deadline else { throw RefreshError.deadline }
        }
        do {
            let frame = try RadarMosaicComposer().compose(tiles, observation: latest, viewport: viewport,
                                                          checkDeadline: checkOperation)
            let completed = await clock.now()
            try checkOperation()
            guard policy.accepts(latest, at: completed) else { return .unavailable }
            return .complete(frame)
        } catch {
            try checkOperation()
            if error is CancellationError { throw error }
            if case RefreshError.deadline = error { throw error }
            return .incomplete
        }
    }
}

extension RadarMosaicComposer {
    func compose(_ tiles: [RadarTile], observation: RadarObservation, viewport: LocalRadarViewport,
                 checkDeadline: () throws -> Void = { try Task.checkCancellation() }) throws -> LocalRadarFrame {
        try checkDeadline()
        let crop = try crop(tiles, observation: observation, viewport: viewport)
        try checkDeadline()
        let png = try RadarPNG.encodeScanlines(crop.rows, width: viewport.width, height: viewport.height)
        try checkDeadline()
        return LocalRadarFrame(observation: observation, viewport: viewport, png: png, hasVisibleEchoes: crop.visible)
    }

    /// Sample output pixel centers directly into straight RGBA PNG rows.
    /// A valid transparent marker still participates in the completeness check.
    func crop(_ tiles: [RadarTile], observation: RadarObservation,
              viewport: LocalRadarViewport) throws -> (rows: Data, visible: Bool) {
        let scale = viewport.crop.width / Double(viewport.width)
        func samples(_ origin: Double, _ count: Int) -> [Int] {
            (0..<count).map { Int((origin + (Double($0) + 0.5) * scale) * Double(WeatherImageryGrid.tileSize)) }
        }
        return try sample(tiles, observation: observation, viewport: viewport,
                          xs: samples(viewport.crop.minX, viewport.width), ys: samples(viewport.crop.minY, viewport.height))
    }

    func sample(_ tiles: [RadarTile], observation: RadarObservation, viewport: LocalRadarViewport,
                xs: [Int], ys: [Int]) throws -> (rows: Data, visible: Bool) {
        try Task.checkCancellation()
        let grid = viewport.grid
        guard viewport.supported, tiles.count == grid.x.count * grid.y.count else {
            throw RadarMosaicError.incompleteGrid
        }
        guard observation.sourceNode == RadarTileClient.sourceNode else { throw RadarMosaicError.mixedSourceNodes }
        var seen: Set<WeatherImageryTileCoordinate> = []
        for tile in tiles {
            guard grid.includes(tile.coordinate) else { throw RadarMosaicError.incompleteGrid }
            guard seen.insert(tile.coordinate).inserted else { throw RadarMosaicError.duplicateCoordinate }
            guard tile.observation.sourceNode == observation.sourceNode else { throw RadarMosaicError.mixedSourceNodes }
            guard tile.observation == observation else { throw RadarMosaicError.mixedTimestamps }
        }
        let side = WeatherImageryGrid.tileSize
        let stride = xs.count * 4 + 1
        var rows = Data(count: stride * ys.count)
        var visible = false
        try rows.withUnsafeMutableBytes { (dest: UnsafeMutableRawBufferPointer) in
            for tile in tiles {
                try Task.checkCancellation()
                guard let pixels = tile.pixels else { continue }
                let x0 = tile.coordinate.x * side
                let y0 = tile.coordinate.y * side
                guard let left = xs.firstIndex(where: { $0 >= x0 && $0 < x0 + side }) else { continue }
                let right = xs.firstIndex(where: { $0 >= x0 + side }) ?? xs.count
                try pixels.rgba.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
                    for (y, sy) in ys.enumerated() where (y0..<(y0 + side)).contains(sy) {
                        if y.isMultiple(of: 32) { try Task.checkCancellation() }
                        let row = (sy - y0) * side
                        for x in left..<right {
                            let i = (row + xs[x] - x0) * 4
                            let j = y * stride + 1 + x * 4
                            dest.storeBytes(of: src.loadUnaligned(fromByteOffset: i, as: UInt32.self),
                                            toByteOffset: j, as: UInt32.self)
                            if src[i + 3] != 0 { visible = true }
                        }
                    }
                }
            }
        }
        return (rows, visible)
    }
}

/// Store every intersecting native XYZ pixel once, including the
/// fractional edge pixels. No family raster is ever resampled.
struct LocalRadarSource: Codable, Equatable, Sendable {
    let revision: Int
    private(set) var longitude, latitude: Double

    // The pixel envelope identifies the complete shared raster. The fresh
    // fix supplies the fractional center when sampling. Never persist it.
    func storageIdentity(privateLocation: Bool) -> Self {
        var copy = self
        if privateLocation { copy.longitude = 0; copy.latitude = 0 }
        return copy
    }
    let zoom, x, y, width, height: Int

    init(_ view: LocalRadarViewport) {
        revision = WeatherImageryGrid.revision
        longitude = view.center.longitude
        latitude = view.center.latitude
        zoom = view.grid.z
        let side = Double(WeatherImageryGrid.tileSize)
        x = Int(floor(view.sourceWindow.minX * side))
        y = Int(floor(view.sourceWindow.minY * side))
        width = Int(ceil(view.sourceWindow.maxX * side)) - x
        height = Int(ceil(view.sourceWindow.maxY * side)) - y
    }
}

struct LocalRadarObservation: Sendable {
    let source: LocalRadarSource
    let observation: RadarObservation
    let png: Data

    init(tiles: [RadarTile], observation: RadarObservation, viewport: LocalRadarViewport,
         check: () throws -> Void = { try Task.checkCancellation() }) throws {
        let source = LocalRadarSource(viewport)
        try check()
        let crop = try RadarMosaicComposer().sample(
            tiles, observation: observation, viewport: viewport,
            xs: Array(source.x..<(source.x + source.width)), ys: Array(source.y..<(source.y + source.height))
        )
        try check()
        png = try RadarPNG.encodeScanlines(crop.rows, width: source.width, height: source.height)
        try check()
        self.source = source
        self.observation = observation
    }

    init?(source: LocalRadarSource, observation: RadarObservation, png: Data) {
        guard RadarPNG.decode(png, width: source.width, height: source.height) != nil else { return nil }
        self.source = source
        self.observation = observation
        self.png = png
    }

    func render(_ view: LocalRadarViewport) throws -> LocalRadarFrame {
        let crop = try Self.crop(png, source: source, for: view)
        return LocalRadarFrame(observation: observation, viewport: view, png: crop.png, hasVisibleEchoes: crop.visible)
    }

    // A Gallery raster uses this same pixel grid without becoming a
    // timestamped observation or a candidate for publication.
    static func crop(_ png: Data, source: LocalRadarSource, for view: LocalRadarViewport) throws
        -> (png: Data, visible: Bool) {
        try Task.checkCancellation()
        guard view.supported, LocalRadarSource(view) == source, view.sourceWindow.contains(view.crop),
              let rgba = RadarPNG.decode(png, width: source.width, height: source.height) else {
            throw RadarMosaicError.incompleteGrid
        }
        let scale = view.crop.width / Double(view.width)
        func samples(_ origin: Double, _ count: Int, _ offset: Int) -> [Int] {
            (0..<count).map { Int((origin + (Double($0) + 0.5) * scale) * Double(WeatherImageryGrid.tileSize)) - offset }
        }
        let xs = samples(view.crop.minX, view.width, source.x)
        let ys = samples(view.crop.minY, view.height, source.y)
        guard xs.allSatisfy((0..<source.width).contains), ys.allSatisfy((0..<source.height).contains) else {
            throw RadarMosaicError.incompleteGrid
        }
        let stride = view.width * 4 + 1
        var rows = Data(count: stride * view.height)
        var visible = false
        try rows.withUnsafeMutableBytes { (dest: UnsafeMutableRawBufferPointer) in
            try rgba.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
                for (y, sy) in ys.enumerated() {
                    if y.isMultiple(of: 32) { try Task.checkCancellation() }
                    for (x, sx) in xs.enumerated() {
                        let i = (sy * source.width + sx) * 4
                        let j = y * stride + 1 + x * 4
                        dest.storeBytes(of: src.loadUnaligned(fromByteOffset: i, as: UInt32.self),
                                        toByteOffset: j, as: UInt32.self)
                        if src[i + 3] != 0 { visible = true }
                    }
                }
            }
        }
        try Task.checkCancellation()
        let png = try RadarPNG.encodeScanlines(rows, width: view.width, height: view.height)
        try Task.checkCancellation()
        return (png, visible)
    }
}
