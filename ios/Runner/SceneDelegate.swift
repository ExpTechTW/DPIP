import CoreLocation
import Flutter
import UIKit
import WidgetKit

class SceneDelegate: FlutterSceneDelegate {

}

/// Flutter's default iOS delivery drops a launch URL when the first frame
/// takes over three seconds. Keep the imagery widget's launch URL until
/// Dart can use it as the first route, and claim only that scene connection.
final class ImageryWidgetLaunchLink: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate, CLLocationManagerDelegate {
  private let manager = CLLocationManager()

  private var allowed: Bool {
    (manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse)
      && manager.isAuthorizedForWidgetUpdates
  }

  private var fence: WeatherPublicationFence? {
    guard let group = Bundle.main.object(forInfoDictionaryKey: "DPIPWidgetAppGroupIdentifier") as? String,
          let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    else { return nil }
    return WeatherPublicationFence(containerURL: container)
  }

  @objc private func refreshPermission() {
    guard let fence else { return }
    let changed = try? fence.updateRadarAuthorization(
      allowed: allowed, precise: manager.accuracyAuthorization == .fullAccuracy)
    if changed != false { WidgetCenter.shared.reloadTimelines(ofKind: "LocalRadar") }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { refreshPermission() }

  @objc private func recheckInstalled() {
    refreshPermission()
    let ticket = try? fence?.withState { $0.radarInventoryQuery }
    WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
      guard case .success(let installed) = result else { return }
      if installed.contains(where: { $0.kind == "LocalRadar" }) {
        if #available(iOS 17.0, *), let ticket,
           let places = LocalRadarIntent.installedPlaces(installed), !places.contains("current-location") {
          DispatchQueue.main.async { try? self?.fence?.retireRadarLocation(ifUnchanged: ticket) }
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "LocalRadar")
      } else {
        DispatchQueue.main.async {
          guard let ticket else { return }
          try? self?.fence?.retireRadarInventory(ifUnchanged: ticket)
        }
      }
    }
  }

  // A URL cannot grant access. Even a previously valid current-location
  // widget may have been removed while other saved widgets are still active.
  @available(iOS 17.0, *)
  @MainActor private func currentGrant() async -> UUID? {
    guard let fence, allowed,
          let ticket = try? fence.withState({ $0.navigationGrant }) else { return nil }
    let installed = await withCheckedContinuation { continuation in
      WidgetCenter.shared.getCurrentConfigurations { result in
        let places = (try? result.get()).flatMap(LocalRadarIntent.installedPlaces)
        continuation.resume(returning: places?.contains("current-location") == true)
      }
    }
    guard installed, allowed, UIApplication.shared.applicationState == .active,
          (try? fence.withState { $0.navigationGrant == ticket }) == true
    else { return nil }
    return ticket
  }

  @available(iOS 17.0, *)
  @MainActor private func currentCenter() async -> [String: Any]? {
    let start = Date.now
    guard let ticket = await currentGrant(),
          let plugIns = Bundle.main.builtInPlugInsURL,
          let bundle = Bundle(url: plugIns.appendingPathComponent("DPIPWidgetsExtension.appex")),
          Date.now.timeIntervalSince(start) < 1 else { return nil }
    let client = WidgetCurrentLocationClient(timeout: 4, desiredAccuracy: kCLLocationAccuracyHundredMeters)
    let requested = Date.now
    guard case .acquired(let location) = await client.acquireLocation(), let sample = location.sample else { return nil }
    let position = await Task.detached(priority: .userInitiated) { () -> RadarPosition? in
      guard let resolver = try? WidgetTownshipResourceLoader().load(bundle: bundle),
            let geography = try? LocalRadarGeography.load(bundle: bundle) else { return nil }
      return RadarPosition.qualify(sample, now: .now, started: requested, resolver: resolver, geography: geography)
    }.value
    guard let position, await currentGrant() == ticket, Date.now.timeIntervalSince(start) < 6 else { return nil }
    switch position {
    case .gps(let point):
      guard manager.accuracyAuthorization == .fullAccuracy else { return nil }
      return ["lat": point.latitude, "lng": point.longitude]
    case .township(let town):
      return ["town": town.regionCode]
    }
  }

  private static let supportedURLs: Set<String> = [
    "dpip:///map?layer=satellite",
    "dpip:///map?layer=radar",
  ]
  static func supports(_ value: String) -> Bool {
    if supportedURLs.contains(value) { return true }
    let prefix = "dpip:///map?layer=radar&widgetLocation="
    guard value.hasPrefix(prefix) else { return false }
    let target = String(value.dropFirst(prefix.count))
    if target == "current-location" { return true }
    return target.hasPrefix("region%3A") && target.utf8.count == 12
      && target.utf8.suffix(3).allSatisfy { (48...57).contains($0) }
  }

  private var pending: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let link = ImageryWidgetLaunchLink()
    link.manager.delegate = link
    NotificationCenter.default.addObserver(link, selector: #selector(recheckInstalled),
                                           name: UIApplication.didBecomeActiveNotification, object: nil)
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/satellite_widget_launch",
      binaryMessenger: registrar.messenger())
    registrar.addSceneDelegate(link)
    registrar.addMethodCallDelegate(link, channel: channel)
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard
      let contexts = connectionOptions?.urlContexts, contexts.count == 1,
      let url = contexts.first?.url.absoluteString,
      Self.supports(url)
    else { return false }
    pending = url
    return true
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "currentRadarCenter" {
      guard #available(iOS 17.0, *) else { result(nil); return }
      Task { @MainActor in result(await currentCenter()) }
      return
    }
    guard call.method == "take" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let url = pending
    pending = nil
    result(url)
  }
}
