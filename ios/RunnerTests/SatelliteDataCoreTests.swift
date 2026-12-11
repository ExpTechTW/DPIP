import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import XCTest

final class SatelliteTileClientTests: XCTestCase {
    func testDecodesAbsoluteSecondsAndIrregularDeltas() throws {
        let observations = try SatelliteTileClient.decodeObservations(
            Data(" \n [1796638800, 600, 1200, 13] \t".utf8)
        )
        XCTAssertEqual(observations.map(\.observedAtUnixSeconds),
                       [1_796_638_800, 1_796_639_400, 1_796_640_600, 1_796_640_613])
        XCTAssertEqual(observations[0].observedAt.timeIntervalSince1970, 1_796_638_800)
        XCTAssertEqual(try SatelliteTileClient.decodeObservations(Data("[  ]".utf8)), [])
    }

    func testRejectsMalformedTimestampsAndOverLimitLists() {
        let invalid = [
            "[0]", "[-1]", "[1796638800000]", "[1796638800,0]", "[1796638800,-1]",
            "[1796638800,true]", "[1796638800,\"600\"]", "[1796638800,600.0]", "[1796638800,6e2]",
            "[1796638800,null]", "[1796638800,0600]", "[1796638800 600]", "[1796638800,]",
            "[1796638800,,600]", "[1796638800] []", "[9223372036854775808]",
            "[1796638800,9223372036854775807]", "[9999999999,1]", "{\"seconds\":1}"
        ]
        for json in invalid {
            XCTAssertThrowsError(try SatelliteTileClient.decodeObservations(Data(json.utf8)), json)
        }
        let excessive = "[1796638800" + String(repeating: ",1", count: 512) + "]"
        XCTAssertThrowsError(try SatelliteTileClient.decodeObservations(Data(excessive.utf8)))
    }

    func testRequestsExactURLsUsingOriginalObservationSeconds() async throws {
        let observation = try SatelliteFixtures.observation()
        let coordinate = SatelliteTileCoordinate(z: 6, x: 54, y: 28)
        let transport = SatelliteStubTransport { request, maximumBytes, mimeType in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.timeoutInterval, 4)
            switch mimeType {
            case "application/json":
                XCTAssertEqual(maximumBytes, 64 * 1024)
                XCTAssertEqual(request.url?.absoluteString,
                               "https://api.core-tnn1.exptech.dev/api/v2/tiles/satellite/13/list")
                return Data("[1796638800]".utf8)
            case "image/webp":
                XCTAssertEqual(maximumBytes, 256 * 1024)
                XCTAssertEqual(request.url?.absoluteString,
                               "https://static.core-tnn1.exptech.dev/api/v2/tiles/satellite/13/normal/1796638800/6/54/28.webp")
                return SatelliteFixtures.webp[0]
            default:
                throw SatelliteFixtureError.unexpectedRequest
            }
        }
        let client = SatelliteTileClient(transport: transport)
        let observations = try await client.fetchObservations()
        XCTAssertEqual(observations, [observation])
        let tile = try await client.fetchTile(for: observation, at: coordinate)
        XCTAssertEqual(tile.observation, observation)
        XCTAssertEqual(tile.coordinate, coordinate)
        XCTAssertEqual(tile.webp, SatelliteFixtures.webp[0])
        do {
            _ = try await client.fetchTile(for: observation, at: .init(z: 6, x: 51, y: 28))
            XCTFail("Unexpected request outside the production grid")
        } catch {
            XCTAssertEqual(error as? SatelliteTileError, .invalidCoordinate)
        }
    }

    func testProductionTransportRejectsHTTPAndSizeViolations() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SatelliteURLProtocol.self]
        let transport = SatelliteURLSessionTransport(configuration: configuration)
        let cases: [(String, SatelliteTileError)] = [
            ("404", .httpStatus(404)), ("304", .httpStatus(304)), ("500", .httpStatus(500)),
            ("retry-after", .httpRetryAfter(status: 503, value: "7200")),
            ("mime", .unexpectedContentType), ("declared", .responseTooLarge),
            ("streamed", .responseTooLarge)
        ]
        for (path, expectedError) in cases {
            do {
                _ = try await transport.data(
                    for: request(path), maximumBytes: 8, mimeType: "application/json"
                )
                XCTFail("Accepted \(path)")
            } catch {
                XCTAssertEqual(error as? SatelliteTileError, expectedError, path)
            }
        }
        let bytes = try await transport.data(
            for: request("valid"), maximumBytes: 8, mimeType: "application/json"
        )
        XCTAssertEqual(bytes, Data(repeating: 0, count: 8))
    }

    func testProductionTransportRecognizesOnlyMissingTileGIF() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SatelliteURLProtocol.self]
        let transport = SatelliteURLSessionTransport(configuration: configuration)
        for (path, error): (String, SatelliteTileError) in [
            ("gif-tile", .missingTile), ("other-gif", .unexpectedContentType)
        ] {
            do {
                _ = try await transport.data(for: request(path), maximumBytes: 512, mimeType: "image/webp")
                XCTFail("Accepted \(path) as WebP")
            } catch let actual {
                XCTAssertEqual(actual as? SatelliteTileError, error)
            }
        }
    }

    func testProductionTransportPropagatesTimeout() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SatelliteURLProtocol.self]
        let transport = SatelliteURLSessionTransport(configuration: configuration)
        do {
            _ = try await transport.data(
                for: request("timeout"), maximumBytes: 8, mimeType: "application/json"
            )
            XCTFail("Accepted timed-out request")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        }
    }

    func testCancellationWhileRequestIsInFlight() async {
        let started = expectation(description: "Injected request started")
        let transport = SatelliteStubTransport { _, _, _ in
            started.fulfill()
            try await Task.sleep(nanoseconds: 30_000_000_000)
            return Data("[]".utf8)
        }
        let task = Task { try await SatelliteTileClient(transport: transport).fetchObservations() }
        await fulfillment(of: [started], timeout: 2)
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Returned data after cancellation")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    private func request(_ path: String) throws -> URLRequest {
        let url = try XCTUnwrap(URL(string: "https://satellite.invalid/\(path)"))
        return URLRequest(url: url, timeoutInterval: 4)
    }
}

final class SatelliteMosaicComposerTests: XCTestCase {
    func testComposesNorthUpPixelsIncludingBothSidesOfAllSeams() throws {
        let tiles = try SatelliteFixtures.tiles()
        let mosaic = try SatelliteMosaicComposer().compose(Array(tiles.reversed()))
        XCTAssertEqual(mosaic.observation, try SatelliteFixtures.observation())
        XCTAssertEqual(mosaic.png, try SatelliteMosaicComposer().compose(tiles).png)

        let source = try XCTUnwrap(CGImageSourceCreateWithData(mosaic.png as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 768)
        XCTAssertEqual(image.height, 768)
        XCTAssertEqual(image.colorSpace?.name as String?, CGColorSpace.sRGB as String)
        let pixels = try SatelliteFixtures.rgba(image)
        for row in 0..<3 {
            for column in 0..<3 {
                let index = row * 3 + column
                let top = index == 4 ? 0 : UInt8(20 + index * 20)
                let bottom = index == 4 ? 0 : top + 8
                for y in [0, 127, 128, 255] {
                    for x in [0, 127, 255] {
                        let pixel = ((row * 256 + y) * 768 + column * 256 + x) * 4
                        let opacity = y < 128 ? top : bottom
                        XCTAssertEqual(Array(pixels[pixel..<(pixel + 4)]),
                                       [opacity, opacity, opacity, opacity], "tile \(index) at \(x),\(y)")
                    }
                }
            }
        }
    }

    func testRejectsInvalidImagesAndGIFSentinel() throws {
        let tiles = try SatelliteFixtures.tiles()
        var damagedWebP = SatelliteFixtures.webp[0]
        // Keep the RIFF envelope intact while corrupting the VP8L header.
        damagedWebP[20] = 0
        let cases: [(Data, SatelliteMosaicError)] = [
            (Data("<html>missing</html>".utf8), .invalidImage),
            (Data(SatelliteFixtures.webp[0].dropLast()), .invalidImage),
            (damagedWebP, .invalidImage),
            (SatelliteFixtures.smallWebP, .invalidImage),
            (SatelliteFixtures.animatedWebP, .invalidImage),
            (SatelliteFixtures.gifSentinel, .missingTile)
        ]
        for (bytes, expected) in cases {
            var invalid = tiles
            invalid[0] = .init(observation: tiles[0].observation, coordinate: tiles[0].coordinate, webp: bytes)
            XCTAssertThrowsError(try SatelliteMosaicComposer().compose(invalid)) {
                XCTAssertEqual($0 as? SatelliteMosaicError, expected)
            }
        }
    }

    func testRejectsMissingDuplicateMixedAndOutOfGridTiles() throws {
        let tiles = try SatelliteFixtures.tiles()
        let mixed = SatelliteTile(observation: try SatelliteFixtures.observation(offset: 600),
                                  coordinate: tiles[0].coordinate, webp: tiles[0].webp)
        let outOfGrid = SatelliteTile(observation: tiles[0].observation,
                                      coordinate: .init(z: 7, x: 52, y: 26), webp: tiles[0].webp)
        let cases: [([SatelliteTile], SatelliteMosaicError)] = [
            ([], .incompleteGrid), (Array(tiles.dropFirst()), .incompleteGrid),
            ([tiles[1]] + tiles.dropFirst(), .duplicateCoordinate),
            ([mixed] + tiles.dropFirst(), .mixedObservations),
            ([outOfGrid] + tiles.dropFirst(), .invalidCoordinate)
        ]
        for (input, expected) in cases {
            XCTAssertThrowsError(try SatelliteMosaicComposer().compose(input)) {
                XCTAssertEqual($0 as? SatelliteMosaicError, expected)
            }
        }
    }
}

final class SatelliteObservationStoreTests: XCTestCase {
    private let published = Date(timeIntervalSince1970: 1_796_640_000)
    private var container: URL!
    private var directory: URL!

    override func setUpWithError() throws {
        container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        directory = container.appendingPathComponent("Library/Caches/SatelliteWidget/v1")
        try FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: container)
    }

    func testReplacesOlderSlotAndPreservesOpenedRecordAndNewestData() throws {
        let store = SatelliteObservationStore(containerURL: container)
        let first = try SatelliteFixtures.mosaic()
        let second = try SatelliteFixtures.mosaic(offset: 600)
        let third = try SatelliteFixtures.mosaic(offset: 1_200)
        XCTAssertNil(try store.loadLatest())
        XCTAssertTrue(try save(first, with: store))
        let firstSlot = directory.appendingPathComponent("observation-a.record")
        let original = try Data(contentsOf: firstSlot)
        let openReader = try FileHandle(forReadingFrom: firstSlot)
        defer { try? openReader.close() }
        XCTAssertTrue(try save(second, with: store))
        XCTAssertTrue(try save(third, with: store))
        XCTAssertNotEqual(try Data(contentsOf: firstSlot), original)
        XCTAssertEqual(try openReader.readToEnd(), original)
        XCTAssertFalse(try save(first, with: store))
        XCTAssertFalse(try save(third, with: store))
        let latest = try XCTUnwrap(store.loadLatest())
        XCTAssertEqual(latest.observation, third.observation)
        XCTAssertEqual(latest.downloadCompletedAt, published)
        XCTAssertEqual(latest.committedAt, published.addingTimeInterval(1))
        XCTAssertEqual(latest.png, third.png)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted(),
                       ["observation-a.record", "observation-b.record"])
    }

    func testCorruptOrIncompatibleNewestFallsBackAndCanBeReplaced() throws {
        let store = SatelliteObservationStore(containerURL: container)
        let first = try SatelliteFixtures.mosaic()
        let second = try SatelliteFixtures.mosaic(offset: 600)
        XCTAssertTrue(try save(first, with: store))
        XCTAssertTrue(try save(second, with: store))
        let newest = directory.appendingPathComponent("observation-b.record")
        let original = try Data(contentsOf: newest)
        var invalidDigest = original
        invalidDigest[invalidDigest.count - 1] ^= 1
        let cases = [
            Data(original.dropLast()), invalidDigest,
            try editingMetadata(in: original) { $0["schemaVersion"] = 2 },
            try editingMetadata(in: original) { $0["tileGridRevision"] = 2 },
            try editingMetadata(in: original) { $0["pngByteCount"] = 0 },
            try editingMetadata(in: original) { $0["observedAtUnixSeconds"] = 1_796_638_800_000 as Int64 },
            try replacingPNG(in: original, with: SatelliteFixtures.smallWebP),
            try replacingPNG(in: original, with: SatelliteFixtures.smallPNG)
        ]
        for corrupt in cases {
            try corrupt.write(to: newest)
            XCTAssertEqual(try store.loadLatest()?.observation, first.observation)
            XCTAssertTrue(try save(second, with: store))
            XCTAssertEqual(try store.loadLatest()?.observation, second.observation)
        }
    }

    func testOversizedSlotAndInterruptedWriteDoNotReplaceGoodObservation() throws {
        let store = SatelliteObservationStore(containerURL: container)
        let first = try SatelliteFixtures.mosaic()
        let second = try SatelliteFixtures.mosaic(offset: 600)
        XCTAssertTrue(try save(first, with: store))
        let invalidSlot = directory.appendingPathComponent("observation-b.record")
        let pending = directory.appendingPathComponent("observation.pending")
        try Data(repeating: 0, count: 4 * 1024 * 1024 + 1).write(to: invalidSlot)
        try Data([0]).write(to: pending)
        XCTAssertEqual(try store.loadLatest()?.observation, first.observation)
        XCTAssertTrue(try save(second, with: store))
        XCTAssertEqual(try store.loadLatest()?.observation, second.observation)
        let contents = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileSizeKey]
        )
        let sizes = try contents.map { try XCTUnwrap($0.resourceValues(forKeys: [.fileSizeKey]).fileSize) }
        XCTAssertEqual(contents.count, 2)
        XCTAssertTrue(sizes.allSatisfy { $0 <= 1024 * 1024 })
        XCTAssertLessThanOrEqual(sizes.reduce(0, +), 4 * 1024 * 1024)
    }

    func testFailedRefreshAndUnwritableDestinationPreserveLastKnownGood() throws {
        let store = SatelliteObservationStore(containerURL: container)
        let first = try SatelliteFixtures.mosaic()
        let second = try SatelliteFixtures.mosaic(offset: 600)
        XCTAssertTrue(try save(first, with: store))
        let partial = try SatelliteFixtures.tiles(offset: 600).dropLast()
        XCTAssertThrowsError(try SatelliteMosaicComposer().compose(Array(partial)))
        XCTAssertEqual(try store.loadLatest()?.observation, first.observation)

        let destination = directory.appendingPathComponent("observation-b.record")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
        XCTAssertThrowsError(try save(second, with: store))
        XCTAssertEqual(try store.loadLatest()?.observation, first.observation)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: directory.appendingPathComponent("observation.pending").path
        ))
    }

    private func save(_ mosaic: SatelliteMosaic, with store: SatelliteObservationStore) throws -> Bool {
        try store.save(mosaic, downloadCompletedAt: published, committedAt: published.addingTimeInterval(1))
    }

    private func editingMetadata(
        in record: Data,
        png: Data? = nil,
        edit: (inout [String: Any]) -> Void
    ) throws -> Data {
        let length = record[4..<8].reduce(0) { ($0 << 8) | Int($1) }
        let start = 8 + length
        var metadata = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(record[8..<start])) as? [String: Any]
        )
        edit(&metadata)
        let json = try JSONSerialization.data(withJSONObject: metadata)
        var newLength = UInt32(json.count).bigEndian
        var updated = Data(record.prefix(4))
        withUnsafeBytes(of: &newLength) { updated.append(contentsOf: $0) }
        updated.append(json)
        updated.append(png ?? record[start...])
        return updated
    }

    private func replacingPNG(in record: Data, with png: Data) throws -> Data {
        try editingMetadata(in: record, png: png) {
            $0["pngByteCount"] = png.count
            $0["pngSHA256"] = Data(SHA256.hash(data: png)).base64EncodedString()
        }
    }
}

private struct SatelliteStubTransport: SatelliteHTTPTransport {
    let send: @Sendable (URLRequest, Int, String) async throws -> Data

    func data(
        for request: URLRequest,
        maximumBytes: Int,
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data {
        let data = try await send(request, maximumBytes, mimeType)
        try accountBytes?(data.count)
        return data
    }
}

private final class SatelliteURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let path = url.lastPathComponent
        if path == "timeout" {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        var headers = ["Content-Type": path == "mime" ? "text/html" : "application/json; charset=utf-8"]
        if path == "declared" { headers["Content-Length"] = "9" }
        if path == "retry-after" { headers["Retry-After"] = "7200" }
        let isGIF = path.hasSuffix("gif") || path == "gif-tile"
        if isGIF { headers["Content-Type"] = "image/gif" }
        let status = path == "retry-after" ? 503 : Int(path) ?? 200
        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: nil, headerFields: headers
        ) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        let data = path == "gif-tile" ? SatelliteFixtures.gifSentinel : Data(repeating: 0, count: 8)
        client?.urlProtocol(self, didLoad: data)
        if path == "streamed" { client?.urlProtocol(self, didLoad: Data([0])) }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private enum SatelliteFixtureError: Error {
    case unexpectedRequest
}

enum SatelliteFixtures {
    static func observation(offset: Int64 = 0) throws -> SatelliteObservation {
        try XCTUnwrap(SatelliteObservation(observedAtUnixSeconds: 1_796_638_800 + offset))
    }

    static func tiles(offset: Int64 = 0) throws -> [SatelliteTile] {
        let observation = try observation(offset: offset)
        return SatelliteTileGrid.coordinates.enumerated().map {
            SatelliteTile(observation: observation, coordinate: $0.element, webp: webp[$0.offset])
        }
    }

    static func mosaic(offset: Int64 = 0) throws -> SatelliteMosaic {
        try SatelliteMosaicComposer().compose(tiles(offset: offset))
    }

    static func rgba(_ image: CGImage) throws -> Data {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Data(bytes: try XCTUnwrap(context.data), count: context.bytesPerRow * image.height)
    }

    // Synthetic lossless WebP. Each 256px square has two horizontal bands
    // of known opacity, except the center tile which is entirely transparent.
    static let webp = [
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0egiAcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0dAiQcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0fgiQcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0eAigcIBJL9pccoov8Z/+c/",
        "UklGRiIAAABXRUJQVlA4TBUAAAAv/8A/EAcQEREAUKT//ymi/6n//QcA",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0fAiwcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0dgjAcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0cAjQcIBJL9pccoov8Z/+c/",
        "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0egjQcIBJL9pccoov8Z/+c/",
    ].map { Data(base64Encoded: $0)! }

    static let smallPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAABMUlEQVR4nO3SMREAIBDAMCQiAv8WnkMFQzNk79A1M5uu9TsAA2AADIABMAAGwAAYAANgAAyAATAABsAAGAADYAAMgAEwAAbAABgAA2AADIABMAAGwAAYAANgAAyAATAABsAAGAADYAAMEGeAOAPEGSDOAHEGiDNAnAHiDBBngDgDxBkgzgBxBogzQJwB4gwQZ4A4A8QZIO4NcOgyQJwB4gwQZ4A4A8QZIM4AcQaIM0CcAeIMEGeAOAPEGSDOAHEGiDNAnAHiDBBngDgDxBkgzgBxBogzQJwB4gwQZ4A4A8QZIM4AcQaIM0CcAeIMEGeAOAPEGSDOAHEGiDNAnAHiDBBngDgDxBkgzgBxBogzQJwB4gwQZ4A4A8QZIM4AcQaIM0CcAeIMEGeAOAPEGSDOAHEXHqTMfAj+5NgAAAAASUVORK5CYII=")!
    static let smallWebP = Data(base64Encoded: "UklGRioAAABXRUJQVlA4TB0AAAAvf8AfEA8w//M//6eAigeIBZP8pYPYE9H/jP/8AQA=")!
    static let animatedWebP = Data(base64Encoded: "UklGRpwAAABXRUJQVlA4WAoAAAASAAAA/wAA/wAAQU5JTQYAAAD/////AABBTk1GNAAAAAAAAAAAAP8AAP8AADIAAABWUDhMHAAAAC//wD8QDzD/8z//R6CIBwgEkv2lxyii/xn/5z9BTk1GNAAAAAAAAAAAAP8AAP8AADIAAABWUDhMHAAAAC//wD8QDzD/8z//R0CJBwgEkv2lxyii/xn/5z8=")!
    static let gifSentinel = Data(base64Encoded: "R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7")!
}
