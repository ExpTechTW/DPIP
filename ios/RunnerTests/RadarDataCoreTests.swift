import CoreGraphics
import CryptoKit
import Foundation
import UniformTypeIdentifiers
import XCTest

final class RadarTileClientTests: XCTestCase {
    func testListCapacityAndExactUnixSeconds() throws {
        func json(_ count: Int) -> Data {
            Data(("[1796638801" + String(repeating: ",601", count: count - 1) + "]").utf8)
        }
        for count in [513, 1_003, 2_048] {
            let records = try RadarTileClient.decodeObservations(json(count))
            XCTAssertEqual(records.count, count)
            XCTAssertEqual(records.last?.observedAtUnixSeconds, 1_796_638_801 + Int64(count - 1) * 601)
            XCTAssertTrue(records.allSatisfy { $0.sourceNode == .tnn1 })
        }
        XCTAssertThrowsError(try RadarTileClient.decodeObservations(json(2_049)))
        XCTAssertEqual(try SatelliteTileClient.decodeObservations(json(512)).count, 512)
        XCTAssertThrowsError(try SatelliteTileClient.decodeObservations(json(513)))
    }

    func testEmptyMalformedOversizedAndOverflowingLists() throws {
        let limit = 64 * 1024
        let empty = Data(("[\t" + String(repeating: " ", count: limit - 3) + "]").utf8)
        XCTAssertEqual(try RadarTileClient.decodeObservations(empty), [])
        XCTAssertThrowsError(try RadarTileClient.decodeObservations(empty + Data(" ".utf8))) {
            XCTAssertEqual($0 as? WeatherImageryTileError, .responseTooLarge)
        }
        for json in [
            "", "[] []", "{}", "[,]", "[1,]", "[,1]", "[1,,2]", "[1 2]", "[01]", "[1,0]",
            "[1,-1]", "[+1]", "[1,1.0]", "[1,1e3]", "[1,true]", "[1,\"2\"]", "[1,null]",
            "[9223372036854775808]", "[1,9223372036854775807]", "[9999999999,1]", "[1796638800000]"
        ] {
            XCTAssertThrowsError(try RadarTileClient.decodeObservations(Data(json.utf8)), json) {
                XCTAssertEqual($0 as? WeatherImageryTileError, .invalidObservationList, json)
            }
        }
        XCTAssertEqual(
            try RadarTileClient.decodeObservations(Data(" [9999999999] ".utf8)).first?.observedAtUnixSeconds,
            9_999_999_999
        )
    }

    func testRequestsExactEndpointsAndAcceptsBothMarkerMIMETypes() async throws {
        let client = RadarFixture.client()
        let observations = try await client.fetchObservations()
        XCTAssertEqual(observations, [RadarFixture.observation, RadarFixture.frame(1_796_638_814)])
        for coordinate in WeatherImageryGrid.coordinates.prefix(3) {
            let tile = try await client.fetchTile(for: observations[0], at: coordinate)
            XCTAssertEqual(tile.observation, RadarFixture.observation)
            XCTAssertEqual(tile.coordinate, coordinate)
            XCTAssertEqual(tile.pixels == nil, coordinate.x != 54)
        }
        do {
            _ = try await client.fetchTile(for: RadarFixture.frame(node: .tyo1), at: RadarFixture.coordinate)
            XCTFail("Accepted an observation from a different source node")
        } catch {
            XCTAssertEqual(error as? RadarTileError, .foreignSourceNode)
        }
    }

    func testPreservesHTTPStatusRetryAfterAndSizeFailures() async throws {
        let client = RadarFixture.client()
        let cases: [(Int64, WeatherImageryTileError)] = [
            (1, .httpStatus(500)),
            (2, .httpRetryAfter(status: 429, value: "10", responseDate: "Sat, 12 Dec 2026 00:00:00 GMT")),
            (3, .responseTooLarge),
            (4, .responseTooLarge),
            (5, .httpStatus(302)),
            (6, .unexpectedContentType)
        ]
        for (timestamp, expected) in cases {
            do {
                _ = try await client.fetchTile(for: RadarFixture.frame(timestamp), at: RadarFixture.coordinate)
                XCTFail("Accepted invalid response for \(timestamp)")
            } catch {
                XCTAssertEqual(error as? WeatherImageryTileError, expected)
            }
        }
    }

    func testValidatesTransparentSinglePixelGIFContent() throws {
        for mimeType in ["image/webp", "image/gif"] {
            for bytes in [RadarFixture.marker, RadarFixture.standardGIF, RadarFixture.localPaletteGIF] {
                XCTAssertNil(try RadarFixture.tile(bytes, mimeType: mimeType).pixels)
            }
        }
        let gif = RadarFixture.standardGIF
        var nontransparent = gif
        nontransparent[22] = 0
        var wrongCanvas = gif
        wrongCanvas[6] = 2
        var wrongFrame = gif
        wrongFrame[32] = 2
        var corruptPixel = gif
        corruptPixel[39] = 0x4C
        var unknownMarker = RadarFixture.marker
        unknownMarker[17] = 1
        let animated = gif.dropLast() + gif[27...]
        for bytes in [nontransparent, wrongCanvas, wrongFrame, corruptPixel, unknownMarker, Data(animated),
                      Data(gif.dropLast()), gif + Data([0]), gif + Data(repeating: 0, count: 4_096),
                      Data("GIF89a".utf8), RadarFixture.webp] {
            XCTAssertThrowsError(try RadarFixture.tile(bytes, mimeType: "image/gif")) {
                XCTAssertEqual($0 as? RadarTileError, .invalidImage)
            }
        }
        let oversized = gif + Data(repeating: 0, count: WeatherImageryGrid.maximumTileBytes)
        XCTAssertThrowsError(try RadarFixture.tile(oversized, mimeType: "image/gif")) {
            XCTAssertEqual($0 as? WeatherImageryTileError, .responseTooLarge)
        }
    }
}

final class RadarMosaicComposerTests: XCTestCase {
    func testPreservesExactNorthUpRGBAInMemoryAndPNG() throws {
        let coordinate = WeatherImageryTileCoordinate(z: 6, x: 54, y: 26)
        let tiles = try RadarFixture.tiles(nonemptyAt: coordinate)
        let mosaic = try RadarMosaicComposer().compose(Array(tiles.reversed()))
        XCTAssertEqual(mosaic.observation, RadarFixture.observation)
        XCTAssertFalse(mosaic.imagery.isEmpty)
        XCTAssertEqual(mosaic.imagery.image.width, 768)
        XCTAssertEqual(mosaic.imagery.image.height, 768)
        let decoded = try XCTUnwrap(RadarPNG.decode(mosaic.png))
        let memory = try XCTUnwrap(RadarPixels(mosaic.imagery.image))
        XCTAssertEqual(decoded, memory.rgba)
        let pattern: [UInt8] = [17, 71, 219, 27, 197, 23, 51, 0, 13, 201, 7, 128, 20, 80, 240, 255]
        var expected = Data()
        for y in 0..<768 {
            expected.append(Data(repeating: 0, count: (y < 256 ? 512 : 768) * 4))
            if y < 256 {
                for _ in 0..<64 { expected.append(contentsOf: pattern) }
            }
        }
        XCTAssertEqual(decoded, expected)
        let standardPNG = try XCTUnwrap(WeatherImageryImageCodec.decodeImage(mosaic.png, type: .png, size: 768))
        XCTAssertEqual(standardPNG.width, 768)
    }

    func testAcceptsAllEmptyTilesAsCompleteObservation() throws {
        let mosaic = try RadarFixture.mosaic()
        XCTAssertTrue(mosaic.imagery.isEmpty)
        let rgba = try XCTUnwrap(RadarPNG.decode(mosaic.png))
        XCTAssertEqual(rgba, Data(count: 768 * 768 * 4))
    }

    func testRejectsOversizedPNGAndCorruptedChunks() throws {
        var noise = Data(count: 768 * 768 * 4)
        var random: UInt32 = 1
        for index in noise.indices {
            random ^= random << 13
            random ^= random >> 17
            random ^= random << 5
            noise[index] = UInt8(truncatingIfNeeded: random)
        }
        XCTAssertThrowsError(try RadarPNG.encode(noise)) {
            XCTAssertEqual($0 as? RadarMosaicError, .imageTooLarge)
        }
        let valid = try RadarFixture.mosaic().png
        var damaged = valid
        damaged[damaged.count / 2] ^= 1
        XCTAssertNil(RadarPNG.decode(damaged))
        XCTAssertNil(RadarPNG.decode(valid + Data([0])))
        XCTAssertNil(RadarPNG.decode(Data(valid.dropLast())))
    }

    func testRejectsIncompleteDuplicateInvalidAndMixedGrids() throws {
        let tiles = try RadarFixture.tiles()
        let composer = RadarMosaicComposer()
        for (replacement, expected): (RadarTile?, RadarMosaicError) in [
            (nil, .incompleteGrid),
            (tiles[1], .duplicateCoordinate),
            (try RadarFixture.tile(observation: RadarFixture.frame(2)), .mixedTimestamps),
            (try RadarFixture.tile(observation: RadarFixture.frame(node: .tyo1)), .mixedSourceNodes)
        ] {
            XCTAssertThrowsError(try composer.compose(Array(tiles.dropFirst()) + (replacement.map { [$0] } ?? []))) {
                XCTAssertEqual($0 as? RadarMosaicError, expected)
            }
        }
        XCTAssertThrowsError(try RadarFixture.tile(at: .init(z: 6, x: 52, y: 29))) {
            XCTAssertEqual($0 as? WeatherImageryTileError, .invalidCoordinate)
        }
        XCTAssertThrowsError(try RadarFixture.tile(Data(RadarFixture.webp.dropLast()), mimeType: "image/webp"))
    }
}

final class RadarObservationStoreTests: XCTestCase {
    func testKeepsTwoLatestValidRecordsAndRejectsOutOfOrderPublication() throws {
        try withStore { store, directory, _ in
            for timestamp in [100, 200, 300] as [Int64] {
                XCTAssertTrue(try save(RadarFixture.mosaic(timestamp), to: store))
            }
            XCTAssertFalse(try save(RadarFixture.mosaic(300), to: store))
            XCTAssertFalse(try save(RadarFixture.mosaic(250), to: store))
            let recent = try store.loadRecent()
            XCTAssertEqual(recent.map(\.observation.observedAtUnixSeconds), [300, 200])
            XCTAssertTrue(recent.allSatisfy { $0.imagery.isEmpty && $0.observation.sourceNode == .tnn1 })
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted(),
                           ["observation-a.record", "observation-b.record"])
        }
    }

    func testInvalidRecordsFallBackAndOversizedSlotsAreRecovered() throws {
        try withStore { store, directory, _ in
            XCTAssertTrue(try save(RadarFixture.mosaic(100), to: store))
            XCTAssertTrue(try save(RadarFixture.mosaic(200), to: store))
            let latest = directory.appendingPathComponent("observation-b.record")
            let original = try Data(contentsOf: latest)
            let jsonSize = original[4..<8].reduce(0) { ($0 << 8) | Int($1) }
            let metadata = try XCTUnwrap(JSONSerialization.jsonObject(with: original[8..<(8 + jsonSize)]) as? [String: Any])
            let png = Data(original[(8 + jsonSize)..<(original.count - 32)])
            var damaged = original
            damaged[damaged.count - 33] ^= 1
            var invalidRecords = [Data(original.dropLast()), damaged, Data(repeating: 0, count: 12),
                                  Data(repeating: 0, count: RadarObservationStore.maximumRecordBytes + 1)]
            for (field, value): (String, Any) in [
                ("schemaVersion", 2), ("product", "satellite"), ("node", "unknown"), ("gridRevision", 0),
                ("observedAtUnixSeconds", 0), ("isEmpty", false), ("pngByteCount", png.count + 1),
                ("downloadCompletedAt", "tomorrow"), ("padding", String(repeating: "x", count: 4_096))
            ] {
                var invalid = metadata
                invalid[field] = value
                invalidRecords.append(try record(metadata: invalid, png: png))
            }
            let badPNG = Data(repeating: 0, count: png.count)
            invalidRecords.append(try record(metadata: metadata, png: badPNG))
            for bytes in invalidRecords {
                try bytes.write(to: latest)
                XCTAssertEqual(try store.loadRecent().map(\.observation.observedAtUnixSeconds), [100])
            }
            try Data(repeating: 0, count: RadarObservationStore.maximumStorageBytes).write(to: latest)
            XCTAssertTrue(try save(RadarFixture.mosaic(300), to: store))
            XCTAssertEqual(try store.loadRecent().map(\.observation.observedAtUnixSeconds), [300, 100])
            let size = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])
                .reduce(0) { try $0 + ($1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
            XCTAssertLessThanOrEqual(size, RadarObservationStore.maximumStorageBytes)
        }
    }

    func testPublicationFailureKeepsGoodRecordAndRecoveryClearsPending() throws {
        try withStore { store, directory, _ in
            let good = try RadarFixture.mosaic(100, nonemptyAt: RadarFixture.coordinate)
            let next = try RadarFixture.mosaic(200)
            XCTAssertTrue(try save(good, to: store))
            let writer = try XCTUnwrap(store.tryAcquireWriter())
            XCTAssertNil(try store.tryAcquireWriter())
            let now = Date()
            let pending = directory.appendingPathComponent("observation.pending")
            XCTAssertThrowsError(try writer.save(next, downloadCompletedAt: now, committedAt: now, publish: { _ in
                XCTAssertTrue(FileManager.default.fileExists(atPath: pending.path))
                XCTAssertEqual(try store.loadLatest()?.png, good.png)
                throw POSIXError(.EIO)
            }))
            XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
            XCTAssertEqual(try store.loadLatest()?.png, good.png)
            XCTAssertThrowsError(try writer.save(next, downloadCompletedAt: Date(timeIntervalSince1970: .infinity),
                                                 committedAt: now))
            try Data([1, 2, 3]).write(to: pending)
            try writer.recoverAbandonedWrites()
            XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
            XCTAssertTrue(try writer.save(next, downloadCompletedAt: now, committedAt: now))
            let records = try store.loadRecent()
            XCTAssertEqual(records.map(\.imagery.isEmpty), [true, false])
            XCTAssertEqual(records.last?.imagery.revision, good.imagery.revision)
            let reloaded = try XCTUnwrap(records.last.flatMap { RadarPixels($0.imagery.image) })
            XCTAssertEqual(reloaded.rgba, try XCTUnwrap(RadarPixels(good.imagery.image)).rgba)
        }
    }

    func testRecordWriterEnforcesLimitBeforeReplacingSlot() throws {
        try withStore { store, _, container in
            XCTAssertTrue(try save(RadarFixture.mosaic(100), to: store))
            let files = WeatherImageryObservationFiles(containerURL: container, namespace: "RadarWidget")
            let lock = try XCTUnwrap(files.tryAcquireWriter())
            try withExtendedLifetime(lock) {
                let bytes = Data(repeating: 0, count: RadarObservationStore.maximumRecordBytes + 1)
                XCTAssertThrowsError(try files.publish(bytes, to: files.slots[0], publish: { try $0() })) {
                    XCTAssertEqual($0 as? WeatherImageryObservationStoreError, .recordTooLarge)
                }
            }
            XCTAssertEqual(try store.loadLatest()?.observation.observedAtUnixSeconds, 100)
        }
    }

    func testReadsExistingSatelliteV1BytesAndKeepsNamespacesIndependent() throws {
        try withStore { radar, _, container in
            let satellite = SatelliteObservationStore(containerURL: container)
            let observation = try XCTUnwrap(SatelliteObservation(observedAtUnixSeconds: 100))
            let webp = RadarFixture.webp
            let mosaic = try SatelliteMosaicComposer().compose(SatelliteTileGrid.coordinates.map {
                SatelliteTile(observation: observation, coordinate: $0, webp: webp)
            })
            let directory = container.appendingPathComponent("Library/Caches/SatelliteWidget/v1")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let files = (0...1).map { directory.appendingPathComponent("observation-\($0 == 0 ? "a" : "b").record") }
            let records = try [100, 200].map { timestamp in
                let json = try JSONSerialization.data(withJSONObject: [
                    "schemaVersion": 1, "tileGridRevision": 1, "node": "tnn1", "channel": 13, "style": "normal",
                    "observedAtUnixSeconds": timestamp, "downloadCompletedAt": 42, "committedAt": 43,
                    "width": 768, "height": 768, "pngByteCount": mosaic.png.count,
                    "pngSHA256": Data(SHA256.hash(data: mosaic.png)).base64EncodedString()
                ])
                return framed(magic: "DPSO", json: json, png: mosaic.png)
            }
            for (bytes, url) in zip(records, files) { try bytes.write(to: url) }
            let satelliteWriter = try XCTUnwrap(satellite.tryAcquireWriter())
            let attempt = Data(#"{"attempt":42}"#.utf8)
            try satelliteWriter.writeAttemptState(attempt)
            XCTAssertNil(try radar.loadLatest())
            try withExtendedLifetime(satelliteWriter) {
                XCTAssertTrue(try save(RadarFixture.mosaic(200), to: radar))
                XCTAssertNil(try satellite.tryAcquireWriter())
            }
            XCTAssertEqual(try satellite.loadLatest()?.observation.observedAtUnixSeconds, 200)
            XCTAssertEqual(try satellite.loadRecent().map(\.observation.observedAtUnixSeconds), [200, 100])
            XCTAssertEqual(try files.map { try Data(contentsOf: $0) }, records)
            XCTAssertEqual(try satellite.loadAttemptState(), attempt)
            XCTAssertEqual(try radar.loadLatest()?.observation.observedAtUnixSeconds, 200)
        }
    }

    private func save(_ mosaic: RadarMosaic, to store: RadarObservationStore) throws -> Bool {
        let now = Date()
        return try store.save(mosaic, downloadCompletedAt: now, committedAt: now)
    }

    private func withStore(_ test: (RadarObservationStore, URL, URL) throws -> Void) throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        try test(RadarObservationStore(containerURL: container),
                 container.appendingPathComponent("Library/Caches/RadarWidget/v1"), container)
    }

    private func record(metadata: [String: Any], png: Data) throws -> Data {
        let body = framed(magic: "DPRO", json: try JSONSerialization.data(withJSONObject: metadata), png: png)
        return body + Data(SHA256.hash(data: body))
    }

    private func framed(magic: String, json: Data, png: Data) -> Data {
        var length = UInt32(json.count).bigEndian
        return Data(magic.utf8) + withUnsafeBytes(of: &length) { Data($0) } + json + png
    }
}

enum LocalRadarTestData {
    static let marker = RadarFixture.marker
    static let webp = RadarFixture.webp
}

private enum RadarFixture {
    static let coordinate = WeatherImageryGrid.coordinates[0]
    static let observation = frame()
    static let marker = Data([
        71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0, 0, 0, 33, 249, 4, 1, 0,
        0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 1, 0, 59
    ])
    static let standardGIF = Data([
        71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0x80, 0, 0, 200, 20, 80, 0, 0, 0,
        33, 249, 4, 1, 0, 0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 0x44, 1, 0, 59
    ])
    // A local palette, a comment, and transparent palette index 1.
    static let localPaletteGIF = Data([
        71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0, 0, 0,
        33, 254, 2, 65, 66, 0, 33, 249, 4, 1, 0, 0, 1, 0,
        44, 0, 0, 0, 0, 1, 0, 1, 0, 0x80, 0, 0, 0, 20, 50, 70, 2, 2, 0x4C, 1, 0, 59
    ])
    // Generated via lossless cwebp -exact from four repeating synthetic RGBA pixels.
    static let webp = Data(base64Encoded:
        "UklGRkgAAABXRUJQVlA4TDsAAAAv/8A/EB8gJCDm26Z544qQBIkm/x/xniCmIU4V9f9MCYEAMeKVWR+hBPlTDoAgDv2fieh/6n//+99/AAA="
    )!

    static func frame(_ seconds: Int64 = 1_796_638_801, node: RadarSourceNode = .tnn1) -> RadarObservation {
        RadarObservation(observedAtUnixSeconds: seconds, sourceNode: node)!
    }

    static func tile(
        _ data: Data = marker, mimeType: String = "image/gif", observation: RadarObservation = observation,
        at coordinate: WeatherImageryTileCoordinate = coordinate
    ) throws -> RadarTile {
        try RadarTile(observation: observation, coordinate: coordinate, data: data, mimeType: mimeType)
    }

    static func tiles(
        _ timestamp: Int64 = observation.observedAtUnixSeconds, nonemptyAt: WeatherImageryTileCoordinate? = nil
    ) throws -> [RadarTile] {
        try WeatherImageryGrid.coordinates.map { coordinate in
            try tile(coordinate == nonemptyAt ? webp : marker, mimeType: "image/webp",
                     observation: frame(timestamp), at: coordinate)
        }
    }

    static func mosaic(
        _ timestamp: Int64 = observation.observedAtUnixSeconds, nonemptyAt: WeatherImageryTileCoordinate? = nil
    ) throws -> RadarMosaic {
        try RadarMosaicComposer().compose(tiles(timestamp, nonemptyAt: nonemptyAt))
    }

    static func client() -> RadarTileClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RadarURLProtocol.self]
        return RadarTileClient(configuration: configuration)
    }
}

private final class RadarURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        var headers = ["Content-Type": "image/webp"]
        var status = 200
        var data = RadarFixture.marker
        let parts = url.pathComponents
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(request.httpMethod, "GET")
        if parts.last == "list" {
            XCTAssertEqual(url.absoluteString, "https://api.core-tnn1.exptech.dev/api/v2/tiles/radar/list")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
            headers["Content-Type"] = "application/json"
            data = Data("[1796638801,13]".utf8)
        } else {
            XCTAssertEqual(url.host, "static.core-tnn1.exptech.dev")
            XCTAssertEqual(parts.prefix(5), ["/", "api", "v2", "tiles", "radar"])
            XCTAssertEqual(parts.count, 9)
            XCTAssertEqual(parts.dropFirst(6).first, "6")
            XCTAssertEqual(parts.last, "26.webp")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "image/webp, image/gif")
            switch parts.dropFirst(5).first {
            case "1796638801":
                if parts.contains("53") { headers["Content-Type"] = "image/gif" }
                if parts.contains("54") { data = RadarFixture.webp }
            case "1": status = 500
            case "2":
                status = 429
                headers["Retry-After"] = "10"
                headers["Date"] = "Sat, 12 Dec 2026 00:00:00 GMT"
            case "3": headers["Content-Length"] = String(WeatherImageryGrid.maximumTileBytes + 1)
            case "4": data = Data(repeating: 0, count: WeatherImageryGrid.maximumTileBytes + 1)
            case "5":
                status = 302
                headers["Location"] = "https://example.invalid/unapproved"
            case "6": headers["Content-Type"] = "text/html"
            default: XCTFail("Unexpected radar request \(url)")
            }
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
