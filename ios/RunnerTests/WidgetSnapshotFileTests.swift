import XCTest
@testable import Runner

final class WidgetSnapshotFileTests: XCTestCase {
    func testCurrentHandoffConfirmsLocationWithoutReplacingNewerWeather() throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        let storage = Runner.CurrentWeatherSnapshotStorage(containerURL: container)
        let source = "current-location"
        let first = Data(#"{"sourceIdentifier":"current-location","regionCode":"407","observationTime":200}"#.utf8)
        let older = Data(#"{"sourceIdentifier":"current-location","regionCode":"407","observationTime":100}"#.utf8)
        let moved = Data(#"{"sourceIdentifier":"current-location","regionCode":"100","observationTime":150}"#.utf8)
        var reservations = HomeWeatherReservations()
        try WidgetSnapshotFile.replace(first, kind: .currentWeather, sourceIdentifier: source, in: container)
        let early = try storage.beginWrite(for: .currentLocation)
        let original = try reservations.reserve(source: source, replacing: nil, in: container)
        let later = try storage.beginWrite(for: .currentLocation)
        let handle = try reservations.reserve(source: source, replacing: original, in: container)
        reservations.release(original)
        let token = try reservations.take(handle, source: source)
        XCTAssertEqual(token.generation, early.generation + 1)
        XCTAssertEqual(token.observationEpoch, early.observationEpoch)
        XCTAssertLessThan(token.generation, later.generation)
        XCTAssertEqual(try WidgetSnapshotFile.replace(older, kind: .currentWeather, sourceIdentifier: source,
            in: container, currentWeatherWriteToken: token), .rejected)
        XCTAssertEqual(try storage.observationForForecast(at: .currentLocation)?.0.locationGeneration, token.generation)
        XCTAssertEqual(try storage.replace(moved, using: early), .rejected)
        XCTAssertEqual(try storage.loadObservation(for: .currentLocation), first)
        XCTAssertEqual(try storage.replace(moved, using: later), .written)
        XCTAssertEqual(try storage.loadObservation(for: .currentLocation), moved)
        let unused = try reservations.reserve(source: source, replacing: nil, in: container)
        reservations.release(unused)
        XCTAssertThrowsError(try reservations.take(unused, source: source))
    }

    func testHomeHandoffKeepsNativeAcquisitionOrderAndRotatesHandle() throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        var reservations = HomeWeatherReservations()
        let storage = Runner.CurrentWeatherSnapshotStorage(containerURL: container)
        let source = "current-location"
        let a = Data(#"{"sourceIdentifier":"current-location","regionCode":"407","observationTime":10}"#.utf8)
        let update = Data(#"{"sourceIdentifier":"current-location","regionCode":"407","observationTime":20}"#.utf8)
        let moved = Data(#"{"sourceIdentifier":"current-location","regionCode":"100","observationTime":15}"#.utf8)
        XCTAssertEqual(try WidgetSnapshotFile.replace(a, kind: .currentWeather,
            sourceIdentifier: source, in: container), .written)
        let original = try reservations.reserve(source: source, replacing: nil, in: container)
        let fresh = try reservations.reserve(source: source, replacing: original, in: container)
        XCTAssertThrowsError(try reservations.take(original, source: source))
        XCTAssertThrowsError(try reservations.take(fresh, source: "region:407"))
        let ticket = try reservations.take(fresh, source: source)
        XCTAssertEqual(try storage.replace(update, using: ticket), .written)
        XCTAssertEqual(try storage.loadObservation(for: .currentLocation), update)
        XCTAssertThrowsError(try reservations.take(fresh, source: source))

        let pending = try reservations.reserve(source: source, replacing: nil, in: container)
        let worker = try storage.beginWrite(for: .currentLocation)
        XCTAssertEqual(try storage.replace(moved, using: worker), .written)
        let handoff = try reservations.reserve(source: source, replacing: pending, in: container)
        let late = try reservations.take(handoff, source: source)
        XCTAssertLessThan(late.generation, worker.generation)
        XCTAssertEqual(try storage.replace(update, using: late), .rejected)
        XCTAssertEqual(try storage.loadObservation(for: .currentLocation), moved)
    }

    func testCatalogChurnKeepsTheOldestStillSelectableReservation() throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        func catalog(_ codes: [String]) throws {
            let locations = codes.map { code in
                ["regionCode": code, "displayName": "A", "administrativeAreaName": "B",
                 "latitude": 25.0, "longitude": 121.0] as [String: Any]
            }
            let data = try JSONSerialization.data(withJSONObject: ["schemaVersion": 1, "locations": locations])
            try WidgetSnapshotFile.replace(data, kind: .locationCatalog, in: container)
        }
        var reservations = HomeWeatherReservations()
        try catalog(["407", "242", "100"])
        let a = try reservations.reserve(source: "region:407", replacing: nil, in: container)
        let b = try reservations.reserve(source: "region:242", replacing: nil, in: container)
        _ = try reservations.reserve(source: "region:100", replacing: nil, in: container)
        _ = try reservations.reserve(source: "current-location", replacing: nil, in: container)
        try catalog(["407", "433", "100"])
        _ = try reservations.reserve(source: "region:433", replacing: nil, in: container)
        XCTAssertThrowsError(try reservations.take(b, source: "region:242"))
        _ = try reservations.reserve(source: "region:407", replacing: a, in: container)
    }

    func testHomeHandoffCannotBypassClearOrAReplacement() throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        let source = "region:407"
        var reservations = HomeWeatherReservations()
        let old = try reservations.reserve(source: source, replacing: nil, in: container)
        let next = try reservations.reserve(source: source, replacing: nil, in: container)
        XCTAssertThrowsError(try reservations.reserve(source: source, replacing: old, in: container))
        try WidgetSnapshotFile.clear(.currentWeather, in: container)
        let handoff = try reservations.reserve(source: source, replacing: next, in: container)
        let token = try reservations.take(handoff, source: source)
        let data = Data(#"{"sourceIdentifier":"region:407","regionCode":"407","observationTime":20}"#.utf8)
        XCTAssertThrowsError(try WidgetSnapshotFile.replace(data, kind: .currentWeather,
            sourceIdentifier: source, in: container, currentWeatherWriteToken: token))
    }

    func testCatalogRecoveryInvalidatesOrphanTokenOnceAndNotifiesAfterCommit() throws {
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: container) }
        let source = "region:242"
        let token = try WidgetSnapshotFile.beginCurrentWeatherWrite(sourceIdentifier: source, in: container)
        let payload = Data(#"{"sourceIdentifier":"region:242","regionCode":"242","observationTime":100}"#.utf8)
        let empty = Data(#"{"schemaVersion":1,"locations":[]}"#.utf8)
        let saved = Data(#"{"schemaVersion":1,"locations":[{"regionCode":"242","displayName":"A","administrativeAreaName":"B","latitude":25,"longitude":121}]}"#.utf8)
        var reloads = 0
        func write(_ data: Data) throws {
            try WidgetSnapshotFile.replace(data, kind: .locationCatalog, in: container) { reloads += 1 }
        }
        try write(empty)
        try write(empty)
        XCTAssertEqual(reloads, 1)
        try write(saved)
        XCTAssertThrowsError(try WidgetSnapshotFile.replace(payload, kind: .currentWeather,
            sourceIdentifier: source, in: container, currentWeatherWriteToken: token))
        try WidgetSnapshotFile.replace(payload, kind: .currentWeather, sourceIdentifier: source, in: container)
        try write(saved)
        XCTAssertEqual(reloads, 1)
        try WidgetSnapshotFile.clear(.locationCatalog, in: container) { reloads += 1 }
        XCTAssertEqual(reloads, 2)
        XCTAssertThrowsError(try WidgetSnapshotFile.beginCurrentWeatherWrite(sourceIdentifier: source, in: container))
    }

    func testLocationCatalogDoesNotRequireSourceIdentifier() throws {
        let container = URL(
            fileURLWithPath: "/tmp/widget-test",
            isDirectory: true
        )

        let url = try WidgetSnapshotFile.snapshotURL(
            kind: .locationCatalog,
            sourceIdentifier: nil,
            in: container
        )

        XCTAssertEqual(
            url.path,
            "/tmp/widget-test/WidgetSnapshots/location-catalog.json"
        )
    }

    func testCurrentLocationSnapshotURL() throws {
        let container = URL(
            fileURLWithPath: "/tmp/widget-test",
            isDirectory: true
        )

        let url = try WidgetSnapshotFile.snapshotURL(
            kind: .currentWeather,
            sourceIdentifier: "current-location",
            in: container
        )

        XCTAssertEqual(
            url.path,
            "/tmp/widget-test/WidgetSnapshots/current-weather/current-location.json"
        )
    }

    func testSavedRegionSnapshotURL() throws {
        let container = URL(
            fileURLWithPath: "/tmp/widget-test",
            isDirectory: true
        )

        let url = try WidgetSnapshotFile.snapshotURL(
            kind: .currentWeather,
            sourceIdentifier: "region:220",
            in: container
        )

        XCTAssertEqual(
            url.path,
            "/tmp/widget-test/WidgetSnapshots/current-weather/region-220.json"
        )
    }

    func testCurrentWeatherRejectsMissingSourceIdentifier() {
        let container = URL(
            fileURLWithPath: "/tmp/widget-test",
            isDirectory: true
        )

        XCTAssertThrowsError(
            try WidgetSnapshotFile.snapshotURL(
                kind: .currentWeather,
                sourceIdentifier: nil,
                in: container
            )
        ) { error in
            XCTAssertEqual(
                error as? WidgetSnapshotError,
                .invalidPayload
            )
        }
    }

    func testCurrentWeatherRejectsInvalidSourceIdentifier() {
        let container = URL(
            fileURLWithPath: "/tmp/widget-test",
            isDirectory: true
        )

        XCTAssertThrowsError(
            try WidgetSnapshotFile.snapshotURL(
                kind: .currentWeather,
                sourceIdentifier: "region:../../secret",
                in: container
            )
        )
    }
}
