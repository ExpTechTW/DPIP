import Flutter
import Foundation
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  @MainActor
  func testCopyPngPreservesPasteboardBytesAndDimensions() throws {
    let pasteboard = UIPasteboard.general
    let previous = pasteboard.items
    defer { pasteboard.items = previous }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let png = UIGraphicsImageRenderer(size: CGSize(width: 3, height: 2), format: format)
      .pngData { context in
        UIColor.red.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 3, height: 2))
      }
    let plugin = ImageSaverPlugin()
    var reply: Any?
    plugin.handle(
      FlutterMethodCall(methodName: "copyPng", arguments: FlutterStandardTypedData(bytes: png))
    ) { reply = $0 }

    XCTAssertEqual(reply as? Bool, true)
    let copied = try XCTUnwrap(pasteboard.data(forPasteboardType: UTType.png.identifier))
    XCTAssertEqual(copied, png)
    let image = try XCTUnwrap(UIImage(data: copied)?.cgImage)
    XCTAssertEqual(image.width, 3)
    XCTAssertEqual(image.height, 2)
    plugin.handle(FlutterMethodCall(methodName: "copyPng", arguments: nil)) { reply = $0 }
    XCTAssertEqual((reply as? FlutterError)?.code, "invalid_args")
    XCTAssertEqual(pasteboard.data(forPasteboardType: UTType.png.identifier), png)
  }

  func testSnapshotKindAllowlist() throws {
    let kind = try WidgetSnapshotFile.kind("weatherForecast")
    XCTAssertEqual(kind.filename, "weather-forecast.json")
    XCTAssertEqual(kind.rawValue, "weatherForecast")

    let currentWeather = try WidgetSnapshotFile.kind("currentWeather")
    XCTAssertEqual(currentWeather.filename, "current-weather.json")
    XCTAssertEqual(currentWeather.rawValue, "currentWeather")

    let locationCatalog = try WidgetSnapshotFile.kind("locationCatalog")
    XCTAssertEqual(locationCatalog.filename, "location-catalog.json")
    XCTAssertEqual(locationCatalog.rawValue, "locationCatalog")
    XCTAssertNil(locationCatalog.widgetKind)

    XCTAssertThrowsError(try WidgetSnapshotFile.kind("../other.json")) { error in
      XCTAssertEqual(error as? WidgetSnapshotError, .invalidKind)
    }
  }

  func testPayloadValidationAndSizeLimit() throws {
    XCTAssertEqual(try WidgetSnapshotFile.payload("{\"schemaVersion\":1}"), Data("{\"schemaVersion\":1}".utf8))
    XCTAssertThrowsError(try WidgetSnapshotFile.payload("{")) { error in
      XCTAssertEqual(error as? WidgetSnapshotError, .invalidPayload)
    }
    XCTAssertThrowsError(try WidgetSnapshotFile.payload("[]")) { error in
      XCTAssertEqual(error as? WidgetSnapshotError, .invalidPayload)
    }
    let oversized = "{\"data\":\"\(String(repeating: "a", count: WidgetSnapshotFile.maximumPayloadBytes))\"}"
    XCTAssertThrowsError(try WidgetSnapshotFile.payload(oversized)) { error in
      XCTAssertEqual(error as? WidgetSnapshotError, .invalidPayload)
    }
  }

  func testAtomicSnapshotReplacement() throws {
    let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: container) }
    let kind = try WidgetSnapshotFile.kind("weatherForecast")
    let first = try WidgetSnapshotFile.payload("{\"schemaVersion\":1,\"value\":\"old\"}")
    let second = try WidgetSnapshotFile.payload("{\"schemaVersion\":1,\"value\":\"new\"}")
    let target = container.appendingPathComponent("WidgetSnapshots/weather-forecast.json")

    try WidgetSnapshotFile.replace(first, kind: kind, in: container)
    XCTAssertEqual(try Data(contentsOf: target), first)
    try WidgetSnapshotFile.replace(second, kind: kind, in: container)
    XCTAssertEqual(try Data(contentsOf: target), second)
  }

  func testCurrentWeatherRequestTokenPreservesArrivalOrder() throws {
    let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: container) }
    let kind = try WidgetSnapshotFile.kind("currentWeather")
    let older = try WidgetSnapshotFile.beginCurrentWeatherWrite(
      sourceIdentifier: "current-location",
      in: container
    )
    let newer = try WidgetSnapshotFile.beginCurrentWeatherWrite(
      sourceIdentifier: "current-location",
      in: container
    )
    let olderData = try WidgetSnapshotFile.payload(
      "{\"schemaVersion\":5,\"observationTime\":100,\"regionCode\":\"407\"}"
    )
    let newerData = try WidgetSnapshotFile.payload(
      "{\"schemaVersion\":5,\"observationTime\":100,\"regionCode\":\"110\"}"
    )

    XCTAssertEqual(
      try WidgetSnapshotFile.replace(
        newerData,
        kind: kind,
        sourceIdentifier: "current-location",
        in: container,
        currentWeatherWriteToken: newer
      ),
      .written
    )
    XCTAssertEqual(
      try WidgetSnapshotFile.replace(
        olderData,
        kind: kind,
        sourceIdentifier: "current-location",
        in: container,
        currentWeatherWriteToken: older
      ),
      .rejected
    )

    let target = try WidgetSnapshotFile.snapshotURL(
      kind: kind,
      sourceIdentifier: "current-location",
      in: container
    )
    let stored = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(contentsOf: target))
        as? [String: Any]
    )
    XCTAssertEqual(stored["regionCode"] as? String, "110")
  }

  func testSnapshotClearRemovesEveryCurrentWeatherSnapshot() throws {
    let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: container) }
    let kind = try WidgetSnapshotFile.kind("currentWeather")
    let data = try WidgetSnapshotFile.payload(
      "{\"schemaVersion\":5,\"observationTime\":100,\"regionCode\":\"220\"}"
    )
    let directory = container.appendingPathComponent("WidgetSnapshots")
    let legacyTarget = directory.appendingPathComponent("current-weather.json")
    let perLocationTarget = try WidgetSnapshotFile.snapshotURL(
      kind: kind,
      sourceIdentifier: "region:220",
      in: container
    )

    XCTAssertNoThrow(try WidgetSnapshotFile.clear(kind, in: container))

    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    try data.write(to: legacyTarget, options: .atomic)
    try WidgetSnapshotFile.replace(
      data,
      kind: kind,
      sourceIdentifier: "region:220",
      in: container
    )
    XCTAssertTrue(FileManager.default.fileExists(atPath: legacyTarget.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: perLocationTarget.path))

    try WidgetSnapshotFile.clear(kind, in: container)
    XCTAssertFalse(FileManager.default.fileExists(atPath: legacyTarget.path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: perLocationTarget.path))

    // The ordering sidecars went with them. Had one survived, it would claim a
    // committed snapshot that is no longer on disk, and every write from here
    // on would fail `invalidOrderingState` — a cleared widget that can never
    // be republished.
    XCTAssertNoThrow(
      try WidgetSnapshotFile.replace(
        data,
        kind: kind,
        sourceIdentifier: "region:220",
        in: container
      )
    )
    XCTAssertTrue(FileManager.default.fileExists(atPath: perLocationTarget.path))

    try WidgetSnapshotFile.clear(kind, in: container)
    XCTAssertNoThrow(try WidgetSnapshotFile.clear(kind, in: container))
  }

  func testSnapshotClearRemovesTheWidgetsForecastCache() throws {
    let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: container) }
    let kind = try WidgetSnapshotFile.kind("weatherForecast")
    let data = try WidgetSnapshotFile.payload("{\"schemaVersion\":1}")
    let directory = container.appendingPathComponent("WidgetSnapshots")
    let legacyTarget = directory.appendingPathComponent("weather-forecast.json")

    XCTAssertNoThrow(try WidgetSnapshotFile.clear(kind, in: container))

    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    try data.write(to: legacyTarget, options: .atomic)

    // Written by ForecastWidgetSnapshotStore, in the extension. The app never
    // puts a file here, which is why clearing used to walk past it: a forecast
    // survived "clear" and the widget went on drawing it.
    let cache = ForecastSnapshotLocation.directoryURL(in: container)
    let cached = cache.appendingPathComponent("region-220.json")
    try FileManager.default.createDirectory(
      at: cache,
      withIntermediateDirectories: true
    )
    try data.write(to: cached, options: .atomic)

    try WidgetSnapshotFile.clear(kind, in: container)
    XCTAssertFalse(FileManager.default.fileExists(atPath: legacyTarget.path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: cached.path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: cache.path))

    XCTAssertNoThrow(try WidgetSnapshotFile.clear(kind, in: container))
  }
}

/// The Live Activities switch is changed in Settings while the app is
/// suspended. The plugin reads it again each time the app becomes active, and
/// the stream — what `LiveActivityRegistration` reports from — carries only a
/// change, never the same pair twice.
final class LiveActivityTokenPluginTests: XCTestCase {
  private var enabled: Bool? = true
  private var token: String? = "aa"
  private var events: [[String: Any]] = []
  private var plugin: LiveActivityTokenPlugin!

  override func setUp() {
    super.setUp()
    enabled = true
    token = "aa"
    events = []
    plugin = LiveActivityTokenPlugin(
      readEnabled: { [unowned self] in self.enabled },
      readToken: { [unowned self] in self.token })
    plugin.sink = { [unowned self] event in
      if let event = event as? [String: Any] { self.events.append(event) }
    }
    plugin.observeForeground()
  }

  override func tearDown() {
    _ = plugin.onCancel(withArguments: nil)
    plugin = nil
    super.tearDown()
  }

  private func becomeActive() {
    NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  func testReturningSendsTheSwitchOnlyWhenItChanged() {
    becomeActive()
    XCTAssertEqual(events.count, 1)
    XCTAssertEqual(events.last?["enabled"] as? Bool, true)
    XCTAssertEqual(events.last?["token"] as? String, "aa")

    // Back with nothing changed: nothing to report.
    becomeActive()
    becomeActive()
    XCTAssertEqual(events.count, 1)

    // Turned off in Settings while the app was away.
    enabled = false
    becomeActive()
    XCTAssertEqual(events.count, 2)
    XCTAssertEqual(events.last?["enabled"] as? Bool, false)
    XCTAssertEqual(events.last?["token"] as? String, "aa")
    becomeActive()
    XCTAssertEqual(events.count, 2)

    // And on again.
    enabled = true
    becomeActive()
    XCTAssertEqual(events.count, 3)
    XCTAssertEqual(events.last?["enabled"] as? Bool, true)
  }

  func testATokenTheSystemNoLongerListsIsKept() {
    becomeActive()
    token = nil
    becomeActive()
    XCTAssertEqual(events.count, 1)

    token = "bb"
    becomeActive()
    XCTAssertEqual(events.count, 2)
    XCTAssertEqual(events.last?["token"] as? String, "bb")
  }

  func testNothingWhereTheSwitchCannotBeReadOrAfterCancel() {
    // Below iOS 18 the read answers nil: "does not apply", never "off".
    enabled = nil
    becomeActive()
    XCTAssertTrue(events.isEmpty)

    enabled = true
    _ = plugin.onCancel(withArguments: nil)
    becomeActive()
    XCTAssertTrue(events.isEmpty)
  }
}

final class LocationTrackStoreTests: XCTestCase {
  func testMergeChronologicallyDeduplicatesAndPreservesAnchors() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let dbPath = dir.appendingPathComponent("location_track.db").path
    let store = LocationTrackStore(pathOverride: dbPath)

    // Record 2 initial fixes (t=2000, t=3000).
    store.record(latitude: 25.0330, longitude: 121.5654, at: Date(timeIntervalSince1970: 2000))
    store.record(latitude: 25.0340, longitude: 121.5660, at: Date(timeIntervalSince1970: 3000))

    // Prepare a batch with 70 fixes spanning before, duplicating, and after existing rows.
    let batchURL = dir.appendingPathComponent("batch.bin")
    var batch = Data()
    func appendFix(_ t: Int64, _ latE4: Int64, _ lngE4: Int64) {
      var values = [t.littleEndian, latE4.littleEndian, lngE4.littleEndian]
      withUnsafeBytes(of: &values[0]) { batch.append(contentsOf: $0) }
      withUnsafeBytes(of: &values[1]) { batch.append(contentsOf: $0) }
      withUnsafeBytes(of: &values[2]) { batch.append(contentsOf: $0) }
    }
    // Older fix (t=1000)
    appendFix(1000, 250300, 1215600)
    // Duplicate of existing t=2000
    appendFix(2000, 250330, 1215654)
    // 68 newer fixes (crosses the 64-row anchor boundary!)
    for i in 1...68 {
      appendFix(3000 + Int64(i * 60), 250340 + Int64(i), 1215660 + Int64(i))
    }
    try batch.write(to: batchURL)

    let exp1 = expectation(description: "first merge")
    var firstResult: (Int, Int) = (-1, -1)
    store.merge(batchFilePath: batchURL.path) { added, total in
      firstResult = (added, total)
      exp1.fulfill()
    }
    wait(for: [exp1], timeout: 5)
    XCTAssertEqual(firstResult.0, 69)
    XCTAssertEqual(firstResult.1, 71)

    // Merging the exact same batch a second time adds 0 rows (idempotent).
    let exp2 = expectation(description: "idempotent merge")
    var secondResult: (Int, Int) = (-1, -1)
    store.merge(batchFilePath: batchURL.path) { added, total in
      secondResult = (added, total)
      exp2.fulfill()
    }
    wait(for: [exp2], timeout: 5)
    XCTAssertEqual(secondResult.0, 0)
    XCTAssertEqual(secondResult.1, 71)
  }
}
