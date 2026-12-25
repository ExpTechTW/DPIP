import Flutter
import Foundation
import WidgetKit

/// The native allowlist provides storage and WidgetKit identities.
enum WidgetSnapshotKind: String {
  case weatherForecast
  case currentWeather
  case locationCatalog

  var filename: String {
    switch self {
    case .weatherForecast:
      return "weather-forecast.json"
    case .currentWeather:
      return "current-weather.json"
    case .locationCatalog:
      return "location-catalog.json"
    }
  }

  var widgetKind: String? {
    switch self {
    case .weatherForecast:
      return "DPIPWidgets"
    case .currentWeather:
      return "DPIPWidgets"
    case .locationCatalog:
      return nil
    }
  }
}

enum WidgetSnapshotError: Error, Equatable {
  case invalidKind
  case invalidPayload
  case appGroupUnavailable
  case writeFailed

  var flutterCode: String {
    switch self {
    case .invalidKind: return "invalid_kind"
    case .invalidPayload: return "invalid_payload"
    case .appGroupUnavailable: return "app_group_unavailable"
    case .writeFailed: return "write_failed"
    }
  }
}

/// File operations are separate so RunnerTests can exercise them in a sandbox.
enum WidgetSnapshotFile {
  static let maximumPayloadBytes = 128 * 1024

  static func kind(_ rawValue: String) throws -> WidgetSnapshotKind {
    guard let kind = WidgetSnapshotKind(rawValue: rawValue) else {
      throw WidgetSnapshotError.invalidKind
    }
    return kind
  }

  static func payload(_ json: String) throws -> Data {
    let data = Data(json.utf8)
    guard !data.isEmpty, data.count <= maximumPayloadBytes,
      let object = try? JSONSerialization.jsonObject(with: data),
      object is [String: Any]
    else {
      throw WidgetSnapshotError.invalidPayload
    }
    return data
  }

  @discardableResult
  static func replace(
    _ data: Data,
    kind: WidgetSnapshotKind,
    sourceIdentifier: String? = nil,
    in container: URL,
    currentWeatherWriteToken: CurrentWeatherSnapshotWriteToken? = nil,
    onInvalidation: () -> Void = {}
  ) throws -> CurrentWeatherSnapshotWriteResult {
    do {
      if kind == .currentWeather {
        guard
          let sourceIdentifier,
          let address = CurrentWeatherSnapshotAddress(
            sourceIdentifier: sourceIdentifier
          )
        else {
          throw WidgetSnapshotError.invalidPayload
        }

        let storage = CurrentWeatherSnapshotStorage(
          containerURL: container
        )
        let token = try currentWeatherWriteToken
          ?? beginCurrentWeatherWrite(sourceIdentifier: sourceIdentifier, in: container)
        guard token.address == address else {
          throw WidgetSnapshotError.invalidPayload
        }
        return try storage.replace(
          data,
          using: token
        ) {
          guard case .saved(let code) = address else { return true }
          let catalog = WidgetLocationCatalogStore(containerURL: container).load()
          return catalog?.locations.contains { $0.regionCode == code } ?? (token.targetEpoch == nil)
        }
      }

      if kind == .locationCatalog {
        guard let catalog = WidgetLocationCatalog.decode(data) else {
          throw WidgetSnapshotError.invalidPayload
        }
        if try replaceLocationCatalog(data, locations: catalog.locations, in: container) { onInvalidation() }
        return .written
      }

      let destination = try snapshotURL(
        kind: kind,
        sourceIdentifier: sourceIdentifier,
        in: container
      )

      try FileManager.default.createDirectory(
        at: destination.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )

      try data.write(
        to: destination,
        options: .atomic
      )
      return .written
    } catch let error as WidgetSnapshotError {
      throw error
    } catch {
      throw WidgetSnapshotError.writeFailed
    }
  }

  static func beginCurrentWeatherWrite(
    sourceIdentifier: String?,
    in container: URL
  ) throws -> CurrentWeatherSnapshotWriteToken {
    do {
      guard
        let sourceIdentifier,
        let address = CurrentWeatherSnapshotAddress(
          sourceIdentifier: sourceIdentifier
        )
      else {
        throw WidgetSnapshotError.invalidPayload
      }
      return try CurrentWeatherSnapshotStorage(
        containerURL: container
      ).beginWrite(for: address) { previouslyInvalidated in
        guard case .saved(let code) = address else { return true }
        let catalog = WidgetLocationCatalogStore(containerURL: container).load()
        return catalog?.locations.contains { $0.regionCode == code } ?? !previouslyInvalidated
      }
    } catch let error as WidgetSnapshotError {
      throw error
    } catch {
      throw WidgetSnapshotError.writeFailed
    }
  }

  /// Removes everything that could be on disk for this kind — which is more
  /// than `write` puts there, because the widget extension caches too.
  ///
  /// Current weather and hourly forecast both stopped being one file per kind
  /// when they became one file per target, and for a while only the write paths
  /// knew it: this removed the single legacy file, found nothing, reported
  /// success, and left every per-target snapshot on disk for the widget to keep
  /// drawing. Neither per-target layout is named here; each is owned by the
  /// type that writes it, and this only asks that type to empty itself.
  static func clear(_ kind: WidgetSnapshotKind, in container: URL, onInvalidation: () -> Void = {}) throws {
    do {
      switch kind {
      case .currentWeather:
        try CurrentWeatherSnapshotStorage(containerURL: container).removeAll()
      case .weatherForecast:
        try ForecastSnapshotLocation.removeAll(in: container)
      case .locationCatalog:
        if try replaceLocationCatalog(nil, locations: [], in: container) { onInvalidation() }
      }
    } catch {
      throw WidgetSnapshotError.writeFailed
    }
  }

  private static func replaceLocationCatalog(
    _ data: Data?, locations: [WidgetLocationCatalogLocation], in container: URL
  ) throws -> Bool {
    let fence = WeatherPublicationFence(containerURL: container)
    return try fence.withState { state in
      let previous = WidgetLocationCatalogStore(containerURL: container).load()?.locations ?? []
      let current = Dictionary(uniqueKeysWithValues: locations.map { ($0.regionCode, $0) })
      var invalidated = Set(previous.compactMap { location in
        current[location.regionCode] == location ? nil : "region:\(location.regionCode)"
      })

      // A lost or incomplete previous catalog is not proof that no saved
      // locations exist. Include issued tokens as well as committed files.
      func include(_ source: String) {
        guard let address = CurrentWeatherSnapshotAddress(sourceIdentifier: source),
          case .saved(let code) = address, current[code] == nil else { return }
        invalidated.insert(source)
      }
      for directory in [fence.observationDirectory, fence.orderingDirectory,
                        ForecastSnapshotLocation.directoryURL(in: container)] {
        let suffix = directory == fence.orderingDirectory ? ".json.json" : ".json"
        do {
          for name in try FileManager.default.contentsOfDirectory(atPath: directory.path)
            where name.hasPrefix("region-") && name.hasSuffix(suffix) {
            include("region:" + name.dropFirst(7).dropLast(suffix.count))
          }
        } catch let error as CocoaError
          where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile { continue }
      }
      let legacy = fence.directory.appendingPathComponent(WidgetSnapshotKind.currentWeather.filename)
      if let size = try? legacy.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 131_072,
        let data = try? Data(contentsOf: legacy), data.count <= 131_072,
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let source = object["sourceIdentifier"] as? String, state.invalidatedTargets[source] == nil {
        include(source)
      }
      if invalidated.isEmpty {
        try fence.replaceCatalog(data)
        return false
      }
      try fence.invalidate(.init(targets: invalidated.sorted(), catalog: .init(data: data)), state: &state)
      return true
    }
  }

  static func snapshotURL(
    kind: WidgetSnapshotKind,
    sourceIdentifier: String?,
    in container: URL
  ) throws -> URL {
    let directory = container.appendingPathComponent(
      "WidgetSnapshots",
      isDirectory: true
    )

    switch kind {
    case .currentWeather:
      guard
        let sourceIdentifier,
        let address = CurrentWeatherSnapshotAddress(
          sourceIdentifier: sourceIdentifier
        )
      else {
        throw WidgetSnapshotError.invalidPayload
      }

      return CurrentWeatherSnapshotStorage(
        containerURL: container
      ).snapshotURL(for: address)

    case .weatherForecast:
      return directory.appendingPathComponent(
        kind.filename
      )

    case .locationCatalog:
      return directory.appendingPathComponent(
        kind.filename
      )
    }
  }
}

/// Accessed only on the platform channel thread. A handoff rotates the
/// single-use handle, never the native acquisition order or cache epochs.
/// Keep at most one per selectable source (Current plus three saved towns).
struct HomeWeatherReservations {
  private var active: [(id: String, token: CurrentWeatherSnapshotWriteToken)] = []

  mutating func reserve(source: String, replacing: String?, in container: URL) throws -> String {
    let token: CurrentWeatherSnapshotWriteToken
    if let replacing {
      token = try take(replacing, source: source)
    } else {
      token = try WidgetSnapshotFile.beginCurrentWeatherWrite(
        sourceIdentifier: source, in: container
      )
      active.removeAll { $0.token.address.sourceIdentifier == source }
    }
    let id = UUID().uuidString
    // A removed saved town can leave an unused handle behind. FIFO would
    // evict a still-pending request for a town that remains selectable.
    if active.count >= 4 {
      if let catalog = WidgetLocationCatalogStore(containerURL: container).load() {
        let saved = Set(catalog.locations.map(\.regionCode))
        active.removeAll { entry in
          guard case .saved(let code) = entry.token.address else { return false }
          return !saved.contains(code)
        }
      }
      guard active.count < 4 else { throw WidgetSnapshotError.writeFailed }
    }
    active.append((id, token))
    return id
  }

  mutating func release(_ id: String) {
    // A delayed cancellation must never revoke a newer handle for this source.
    active.removeAll { $0.id == id }
  }

  mutating func take(_ id: String, source: String) throws -> CurrentWeatherSnapshotWriteToken {
    guard let index = active.firstIndex(where: {
      $0.id == id && $0.token.address.sourceIdentifier == source
    }) else { throw WidgetSnapshotError.writeFailed }
    return active.remove(at: index).token
  }
}

/// Infrastructure-only Flutter bridge. It never interprets domain JSON.
public final class WidgetSnapshotPlugin: NSObject, FlutterPlugin {
  private var reservations = HomeWeatherReservations()
  private let writeQueue = DispatchQueue(label: "com.exptech.dpip.widget-snapshot.write")

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/widget_snapshot",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(WidgetSnapshotPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "clear" {
      handleClear(call, result: result)
      return
    }

    if call.method == "releaseCurrentWeather" {
      guard let arguments = call.arguments as? [String: Any],
        let id = arguments["reservation"] as? String
      else {
        result(flutterError(.invalidPayload))
        return
      }
      reservations.release(id)
      result(nil)
      return
    }

    if call.method == "reserveCurrentWeather" {
      guard let arguments = call.arguments as? [String: Any],
        let source = arguments["sourceIdentifier"] as? String,
        arguments["handoff"] == nil || arguments["handoff"] is String
      else {
        result(flutterError(.invalidPayload))
        return
      }
      guard let group = Bundle.main.object(forInfoDictionaryKey: "DPIPWidgetAppGroupIdentifier") as? String,
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
      else {
        result(flutterError(.appGroupUnavailable))
        return
      }
      do {
        result(try reservations.reserve(source: source, replacing: arguments["handoff"] as? String, in: container))
      } catch {
        result(flutterError(.writeFailed))
      }
      return
    }

    guard call.method == "write" else {
      result(FlutterMethodNotImplemented)
      return
    }

    guard let arguments = call.arguments as? [String: Any],
      let rawKind = arguments["kind"] as? String,
      let json = arguments["json"] as? String
    else {
      result(flutterError(.invalidPayload))
      return
    }

    let sourceIdentifier = arguments["sourceIdentifier"] as? String

    let kind: WidgetSnapshotKind
    let data: Data
    do {
      kind = try WidgetSnapshotFile.kind(rawKind)
      data = try WidgetSnapshotFile.payload(json)
    } catch let error as WidgetSnapshotError {
      result(flutterError(error))
      return
    } catch {
      result(flutterError(.invalidPayload))
      return
    }

    // Home already reserved before HTTP. Legacy writers still reserve at
    // channel entry, before the Runner queue can delay the write.
    guard let group = Bundle.main.object(
      forInfoDictionaryKey: "DPIPWidgetAppGroupIdentifier"
    ) as? String,
      let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: group)
    else {
      result(flutterError(.appGroupUnavailable))
      return
    }

    let currentWeatherWriteToken: CurrentWeatherSnapshotWriteToken?
    do {
      if let handle = arguments["reservation"] {
        guard kind == .currentWeather, let id = handle as? String, let sourceIdentifier
        else { throw WidgetSnapshotError.invalidPayload }
        currentWeatherWriteToken = try reservations.take(id, source: sourceIdentifier)
      } else {
        currentWeatherWriteToken = kind == .currentWeather
          ? try WidgetSnapshotFile.beginCurrentWeatherWrite(
              sourceIdentifier: sourceIdentifier,
              in: container
            )
          : nil
      }
    } catch let error as WidgetSnapshotError {
      result(flutterError(error))
      return
    } catch {
      result(flutterError(.writeFailed))
      return
    }

    writeQueue.async {
      do {
        let writeResult = try WidgetSnapshotFile.replace(
          data,
          kind: kind,
          sourceIdentifier: sourceIdentifier,
          in: container,
          currentWeatherWriteToken: currentWeatherWriteToken
        ) {
          if let widgetKind = WidgetSnapshotKind.currentWeather.widgetKind {
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
          }
        }
        if kind == .locationCatalog && writeResult == .written {
          WidgetCenter.shared.reloadTimelines(ofKind: "LocalRadar")
        }
        if writeResult == .written, let widgetKind = kind.widgetKind {
          WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        }
        DispatchQueue.main.async { result(nil) }
      } catch let error as WidgetSnapshotError {
        DispatchQueue.main.async { result(self.flutterError(error)) }
      } catch {
        DispatchQueue.main.async { result(self.flutterError(.writeFailed)) }
      }
    }
  }

  private func handleClear(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let arguments = call.arguments as? [String: Any],
      let rawKind = arguments["kind"] as? String
    else {
      result(flutterError(.invalidKind))
      return
    }

    let kind: WidgetSnapshotKind
    do {
      kind = try WidgetSnapshotFile.kind(rawKind)
    } catch let error as WidgetSnapshotError {
      result(flutterError(error))
      return
    } catch {
      result(flutterError(.invalidKind))
      return
    }

    writeQueue.async {
      guard let group = Bundle.main.object(forInfoDictionaryKey: "DPIPWidgetAppGroupIdentifier") as? String,
        let container = FileManager.default.containerURL(
          forSecurityApplicationGroupIdentifier: group)
      else {
        DispatchQueue.main.async { result(self.flutterError(.appGroupUnavailable)) }
        return
      }

      do {
        try WidgetSnapshotFile.clear(kind, in: container) {
          if let widgetKind = WidgetSnapshotKind.currentWeather.widgetKind {
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
          }
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "LocalRadar")
        if let widgetKind = kind.widgetKind {
          WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        }
        DispatchQueue.main.async { result(nil) }
      } catch {
        DispatchQueue.main.async { result(self.flutterError(.writeFailed)) }
      }
    }
  }

  private func flutterError(_ error: WidgetSnapshotError) -> FlutterError {
    FlutterError(code: error.flutterCode, message: error.flutterCode, details: nil)
  }
}
