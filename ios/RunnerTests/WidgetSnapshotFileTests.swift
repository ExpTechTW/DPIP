import XCTest
@testable import Runner

final class WidgetSnapshotFileTests: XCTestCase {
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
