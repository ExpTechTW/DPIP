import CoreGraphics
import Foundation
import XCTest

final class LocalRadarTests: XCTestCase {
    private let observation = RadarObservation(observedAtUnixSeconds: 1_796_638_801, sourceNode: .tnn1)!

    private func resolver() throws -> WidgetTownshipResolver {
        try WidgetTownshipResourceLoader().load(bundle: Bundle(for: Self.self))
    }

    private func view(_ code: String = "209", zoom: Int = 9) throws -> LocalRadarViewport {
        let town = try XCTUnwrap(resolver().directory.township(regionCode: code))
        return try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: .medium,
                                                 width: 676, height: 316, zoom: zoom))
    }

    func testEveryTownshipFitsOneSharedSourceAtBothZoomLevels() throws {
        let towns = try resolver().directory.townships
        XCTAssertEqual(towns.count, 368)
        let sizes: [(LocalRadarViewport.Family, Int, Int)] = [
            (.small, 316, 316), (.medium, 676, 316), (.large, 700, 730), (.large, 676, 708), (.extraLarge, 1050, 500)
        ]
        for z in [8, 9] {
            var counts: [Int: Int] = [:]
            for town in towns {
                var source: WeatherImageryGrid?
                for (family, width, height) in sizes {
                    let v = try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: family,
                                                             width: width, height: height, zoom: z))
                    XCTAssertTrue(v.supported, town.regionCode)
                    XCTAssertTrue(v.sourceWindow.contains(v.crop))
                    XCTAssertEqual(v.crop.width / v.crop.height, Double(width) / Double(height), accuracy: 1e-12)
                    let mid = v.pixel(longitude: town.longitude, latitude: town.latitude)
                    XCTAssertEqual(mid.x, Double(width) / 2, accuracy: 1e-8)
                    XCTAssertEqual(mid.y, Double(height) / 2, accuracy: 1e-8)
                    let center = try XCTUnwrap(RadarCenter.unproject(CGPoint(x: v.crop.midX, y: v.crop.midY), world: v.world))
                    XCTAssertEqual(center.longitude, town.longitude, accuracy: 1e-10)
                    XCTAssertEqual(center.latitude, town.latitude, accuracy: 1e-10)
                    XCTAssertEqual(source ?? v.grid, v.grid)
                    source = v.grid
                    let policy = RadarRefreshPolicy()
                    XCTAssertLessThanOrEqual(v.grid.tiles.count + 1 + policy.transientRetries, policy.maximumRequests)
                    XCTAssertLessThanOrEqual((v.grid.tiles.count + 1) * policy.tileBytes + policy.listBytes, policy.totalBytes)
                }
                counts[try XCTUnwrap(source).tiles.count, default: 0] += 1
            }
            XCTAssertEqual(counts, z == 9 ? [6: 58, 8: 19, 9: 210, 12: 81] : [2: 44, 3: 9, 4: 254, 6: 61])
        }
    }

    func testHalfOpenTileEdgesAndInvalidGeometry() throws {
        let rect = CGRect(x: 428, y: 219, width: 2, height: 1)
        let exact = try XCTUnwrap(WeatherImageryGrid(covering: rect, zoom: 9))
        XCTAssertEqual(exact.x, 428...429)
        XCTAssertEqual(exact.y, 219...219)
        let fractional = try XCTUnwrap(WeatherImageryGrid(covering: rect.insetBy(dx: -0.01, dy: -0.01), zoom: 9))
        XCTAssertEqual(fractional.x, 427...430)
        XCTAssertEqual(fractional.y, 218...220)
        XCTAssertNil(WeatherImageryGrid(covering: rect, zoom: 10))
        XCTAssertNil(WeatherImageryGrid(covering: .zero, zoom: 9))
        XCTAssertNil(WeatherImageryGrid(covering: CGRect(x: 0, y: 0, width: 5, height: 4), zoom: 9))
        XCTAssertNil(WeatherImageryGrid(covering: CGRect(x: 511, y: 0, width: 2, height: 1), zoom: 9))
        for value in [Double.nan, .infinity, -.infinity, 181, -181] {
            XCTAssertNil(RadarCenter(longitude: value, latitude: 23))
            XCTAssertNil(RadarCenter(longitude: 120, latitude: value))
        }
        XCTAssertNil(RadarCenter(longitude: 120, latitude: 86))
        let center = try view().center
        XCTAssertNil(LocalRadarViewport(gps: center, family: .large, width: 0, height: 730))
        XCTAssertNil(LocalRadarViewport(gps: center, family: .medium, width: 316, height: 676))
        XCTAssertNil(LocalRadarViewport(gps: center, family: .small, width: 1301, height: 1301))
        XCTAssertNil(LocalRadarViewport(gps: center, family: .medium, width: 676, height: 316, zoom: 6))
    }

    func testSourceAndRasterIdentityDoNotSnapOffshoreCoordinates() throws {
        let saved = try view("424")
        let town = try XCTUnwrap(resolver().directory.township(regionCode: "424"))
        let fallback = try XCTUnwrap(LocalRadarViewport(township: town, fallback: true, family: .medium, width: 676, height: 316))
        let gps = try XCTUnwrap(LocalRadarViewport(gps: saved.center, family: .medium, width: 676, height: 316))
        XCTAssertNotEqual(saved, fallback)
        XCTAssertNotEqual(gps, fallback)
        XCTAssertNotEqual(RadarViewportIdentity.nationwide, .local(saved))
        XCTAssertNotEqual(saved, try view("424", zoom: 8))
        let offshore = try XCTUnwrap(RadarCenter(longitude: 120.1, latitude: 23.5))
        let raw = try XCTUnwrap(LocalRadarViewport(gps: offshore, family: .medium, width: 676, height: 316))
        XCTAssertEqual(raw.center, offshore)
        XCTAssertEqual(raw.source, .gps)
        XCTAssertTrue(raw.supported)
    }

    func testBasemapSeparatesMarineAdministrationFromLandAndShowsNearbyMainland() throws {
        let data = try LocalRadarGeography.load(bundle: Bundle(for: Self.self))
        let resources = try resolver()
        for (code, lon, lat, land) in [("653", 120.1, 23.5, false), ("209", 119.6, 26.0, true),
                                       ("100", 121.518, 25.03, true), ("209", 119.96, 26.15, false)] {
            let v = try view(code)
            let map = try LocalRadarBasemap(viewport: v, resolver: resources, geography: data)
            let point = v.pixel(longitude: lon, latitude: lat)
            XCTAssertTrue(CGRect(x: 0, y: 0, width: v.width, height: v.height).contains(point))
            XCTAssertEqual(map.isLand(at: point), land)
        }
    }

    private func tile(_ c: WeatherImageryTileCoordinate, in v: LocalRadarViewport, data: Data,
                      frame: RadarObservation? = nil) throws -> RadarTile {
        try RadarTile(observation: frame ?? observation, coordinate: c, data: data, mimeType: "image/webp", grid: v.grid)
    }

    func testSyntheticWebPUsesNearestOriginalRGBAAcrossFractionalSeams() throws {
        for z in [8, 9] {
            let v = try view("970", zoom: z)
            let tiles = try v.grid.tiles.reversed().map { try tile($0, in: v, data: LocalRadarTestData.webp) }
            let frame = try RadarMosaicComposer().compose(tiles, observation: observation, viewport: v)
            let source = try LocalRadarObservation(tiles: tiles, observation: observation, viewport: v)
            let town = try XCTUnwrap(resolver().directory.township(regionCode: "970"))
            for (family, w, h) in [(LocalRadarViewport.Family.small, 316, 316), (.medium, 676, 316),
                                   (.large, 700, 730), (.extraLarge, 1298, 618)] {
                let target = try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: family,
                                                             width: w, height: h, zoom: z))
                let direct = try RadarMosaicComposer().compose(tiles, observation: observation, viewport: target)
                let rendered = try source.render(target)
                XCTAssertEqual(rendered.png, direct.png)
                XCTAssertEqual(rendered.hasVisibleEchoes, direct.hasVisibleEchoes)
            }
            XCTAssertTrue(frame.hasVisibleEchoes)
            XCTAssertEqual(frame.viewport, v)
            XCTAssertLessThanOrEqual(frame.png.count, RadarPNG.maximumBytes)
            XCTAssertNil(RadarPNG.decode(frame.png))
            let rgba = try XCTUnwrap(RadarPNG.decode(frame.png, width: v.width, height: v.height))
            let pattern: [UInt8] = [17, 71, 219, 27, 197, 23, 51, 0, 13, 201, 7, 128, 20, 80, 240, 255]
            for x in 0..<v.width {
                let px = Int((v.crop.minX + (Double(x) + 0.5) * v.crop.width / Double(v.width)) * 256)
                let i = (px % 4) * 4
                XCTAssertEqual(Array(rgba[x * 4..<(x * 4 + 4)]), Array(pattern[i..<(i + 4)]))
            }
        }
    }

    func testSyntheticNanganEchoOutsideCropAndEmptyGIFs() throws {
        let v = try view()
        let first = try XCTUnwrap(v.grid.tiles.first { Double($0.y + 1) <= v.crop.minY || Double($0.y) >= v.crop.maxY })
        var tiles = try v.grid.tiles.map { try tile($0, in: v, data: LocalRadarTestData.marker) }
        let composer = RadarMosaicComposer()
        XCTAssertFalse(try composer.compose(tiles, observation: observation, viewport: v).hasVisibleEchoes)
        let index = try XCTUnwrap(v.grid.tiles.firstIndex(of: first))
        tiles[index] = try tile(first, in: v, data: LocalRadarTestData.webp)
        XCTAssertFalse(try XCTUnwrap(tiles[index].pixels).isEmpty)
        let frame = try composer.compose(tiles, observation: observation, viewport: v)
        let source = try LocalRadarObservation(tiles: tiles, observation: observation, viewport: v)
        XCTAssertFalse(try source.render(v).hasVisibleEchoes)
        XCTAssertThrowsError(try source.render(view("100")))
        XCTAssertFalse(frame.hasVisibleEchoes)
        XCTAssertEqual(RadarPNG.decode(frame.png, width: v.width, height: v.height), Data(count: v.width * v.height * 4))
        XCTAssertThrowsError(try composer.compose(tiles))
        var checks = 0
        XCTAssertThrowsError(try composer.compose(tiles, observation: observation, viewport: v) {
            checks += 1
            if checks == 2 { throw RefreshError.deadline }
        })
        XCTAssertEqual(checks, 2)
    }

    func testSyntheticMixedOrInvalidTilesCannotComplete() throws {
        let v = try view("100")
        let small = try view("100", zoom: 8)
        let marker = LocalRadarTestData.marker
        let tiles = try v.grid.tiles.map { try tile($0, in: v, data: marker) }
        let first = tiles[0].coordinate
        let composer = RadarMosaicComposer()
        let foreign = RadarObservation(observedAtUnixSeconds: observation.observedAtUnixSeconds, sourceNode: .tyo1)!
        let other = RadarObservation(observedAtUnixSeconds: observation.observedAtUnixSeconds + 600, sourceNode: .tnn1)!
        for replacement: RadarTile? in [nil, tiles[1], try tile(first, in: v, data: marker, frame: foreign),
                                       try tile(first, in: v, data: marker, frame: other),
                                       try tile(small.grid.tiles[0], in: small, data: marker)] {
            let invalid = Array(tiles.dropFirst()) + (replacement.map { [$0] } ?? [])
            XCTAssertThrowsError(try LocalRadarObservation(tiles: invalid, observation: observation, viewport: v))
            XCTAssertThrowsError(try composer.compose(invalid, observation: observation, viewport: v))
        }
        XCTAssertThrowsError(try tile(.init(z: 9, x: first.x - 1, y: first.y), in: v, data: marker))
        for malformed in [Data(marker.dropLast()), Data(LocalRadarTestData.webp.dropLast()), Data([1, 2]),
                          Data(base64Encoded: "UklGRhwAAABXRUJQVlA4TA8AAAAvAAAAAAcQ0f/+ByKi/wEA")!] {
            XCTAssertThrowsError(try tile(first, in: v, data: malformed))
        }
    }

    private actor Transport: WeatherImageryHTTPTransport {
        enum Mode { case retryOnce, corrupt, overBudget, expired, empty }
        let mode: Mode
        var paths: [String] = []
        init(_ mode: Mode) { self.mode = mode }

        func data(for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
                  accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> WeatherImageryHTTPBody {
            let url = try XCTUnwrap(request.url)
            XCTAssertEqual(url.host, url.pathExtension == "webp" ? "static.core-tnn1.exptech.dev" : "api.core-tnn1.exptech.dev")
            XCTAssertLessThanOrEqual(request.timeoutInterval, 4)
            paths.append(url.path)
            let list = acceptedMIMETypes.contains("application/json")
            if mode == .retryOnce && paths.count == 2 { throw WeatherImageryTileError.httpStatus(503) }
            if !list && mode == .overBudget { try accountBytes?(5 * 1024 * 1024 + 1) }
            let times = mode == .empty ? "[]" : mode == .expired ? "[1796635201]" : "[1796638201,600]"
            let bytes = list ? Data(times.utf8) : mode == .corrupt ? Data([0]) : LocalRadarTestData.marker
            try accountBytes?(bytes.count)
            return .init(data: bytes, mimeType: list ? "application/json" : "image/gif")
        }
    }

    private var clock: SatelliteRefreshClock {
        SatelliteRefreshClock(now: { Date(timeIntervalSince1970: 1_796_638_801) }, instant: { 0 })
    }

    func testSyntheticFetchUsesOneLatestObservationAndOneRetry() async throws {
        let viewport = try view("970")
        let transport = Transport(.retryOnce)
        let op = LocalRadarOperation(transport: transport, clock: clock)
        guard case .complete(let frame) = try await op.fetch(viewport) else { return XCTFail("missing frame") }
        XCTAssertEqual(frame.observation, observation)
        XCTAssertFalse(frame.hasVisibleEchoes)
        let paths = await transport.paths
        XCTAssertEqual(paths.count, viewport.grid.tiles.count + 2)
        XCTAssertEqual(op.network.counts.retries, 1)
        XCTAssertEqual(op.network.counts.tiles, viewport.grid.tiles.count)
        for c in viewport.grid.tiles {
            XCTAssertTrue(paths.contains { $0.hasSuffix("/1796638801/9/\(c.x)/\(c.y).webp") })
        }
    }

    func testSyntheticInvalidUnavailableAndOutsideCoverageRemainDistinct() async throws {
        let v = try view()
        for mode in [Transport.Mode.corrupt, .overBudget, .expired, .empty] {
            let op = LocalRadarOperation(transport: Transport(mode), clock: clock)
            switch (mode, try await op.fetch(v)) {
            case (.overBudget, .incomplete): XCTAssertEqual(op.network.counts.bytes, 5 * 1024 * 1024)
            case (.corrupt, .incomplete): XCTAssertEqual(op.network.counts.retries, 0)
            case (.expired, .unavailable), (.empty, .unavailable): XCTAssertEqual(op.network.counts.requests, 1)
            default: XCTFail("unexpected classification for \(mode)")
            }
        }
        let overseas = try XCTUnwrap(RadarCenter(longitude: 139.76, latitude: 35.68))
        let outside = try XCTUnwrap(LocalRadarViewport(gps: overseas, family: .medium, width: 676, height: 316))
        let op = LocalRadarOperation(transport: Transport(.empty), clock: clock)
        guard case .outsideCoverage = try await op.fetch(outside) else { return XCTFail("unsupported location") }
        XCTAssertEqual(op.network.counts.requests, 0)
    }

    func testSyntheticCancellationAndRequestLimit() async throws {
        let v = try view()
        let op = LocalRadarOperation(transport: Transport(.empty), clock: clock)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await op.fetch(v)
        }
        do {
            _ = try await task.value
            XCTFail("cancellation ignored")
        } catch is CancellationError {}
        XCTAssertEqual(op.network.counts.requests, 0)
        for _ in 0..<20 { _ = try await op.fetch(v) }
        _ = try await op.fetch(v)
        XCTAssertEqual(op.network.counts.requests, 20)
    }

    private final class Timer: @unchecked Sendable {
        private let lock = NSLock()
        private var elapsed: TimeInterval = 0
        var now: TimeInterval { lock.withLock { elapsed } }
        func advance() { lock.withLock { elapsed = 10 } }
        func sample() -> Date {
            lock.withLock {
                elapsed = elapsed == 0 ? 1 : 12
                return Date(timeIntervalSince1970: 1_796_638_801)
            }
        }
    }

    func testSyntheticOperationRejectsCompletedFrameAtDeadline() async throws {
        let timer = Timer()
        let time = SatelliteRefreshClock(now: { timer.sample() }, instant: { timer.now })
        let op = LocalRadarOperation(transport: Transport(.retryOnce), clock: time)
        let v = try view()
        do {
            _ = try await op.fetch(v)
            XCTFail("late frame returned")
        } catch RefreshError.deadline {}
        XCTAssertEqual(op.network.counts.tiles, v.grid.tiles.count)
        XCTAssertEqual(timer.now, 12)
    }

    func testSyntheticExpiredNetworkDeadlinePreventsRequest() async throws {
        let timer = Timer()
        let time = SatelliteRefreshClock(now: { Date(timeIntervalSince1970: 1_796_638_801) }, instant: { timer.now })
        let op = LocalRadarOperation(transport: Transport(.empty), clock: time)
        timer.advance()
        do {
            _ = try await op.fetch(view())
            XCTFail("deadline ignored")
        } catch RefreshError.deadline {}
        XCTAssertEqual(op.network.counts.requests, 0)
    }
}
