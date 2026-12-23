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
        let scale = viewport.crop.width / Double(viewport.width)
        func samples(_ origin: Double, _ count: Int) -> [Int] {
            (0..<count).map { Int((origin + (Double($0) + 0.5) * scale) * Double(side)) }
        }
        let xs = samples(viewport.crop.minX, viewport.width)
        let ys = samples(viewport.crop.minY, viewport.height)
        let stride = viewport.width * 4 + 1
        var rows = Data(count: stride * viewport.height)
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
