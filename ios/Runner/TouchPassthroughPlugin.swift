import Flutter
import MapLibre
import UIKit

/// Takes display-only maps out of UIKit's hit-testing, so the Flutter UI drawn
/// over them gets its touches straight from `FlutterView`.
///
/// A platform view sits inside a `FlutterTouchInterceptingView`. On Flutter
/// 3.50.3 that interceptor claims every touch inside its frame — even one the
/// framework says belongs to a Flutter widget — and hands it on through its
/// `ForwardingGestureRecognizer`. The Home map fills the screen under the
/// weather sheet, so every sheet drag took that route, and on iOS 26 it loses
/// releases: a drag to the top edge, a two-finger drag, a Control Centre pull.
/// The lost pointer stays down in Flutter and the sheet stops snapping.
///
/// A map with scrolling, zooming and rotating all off takes no touches of its
/// own (the Home backdrop: `BaseMap(interactive: false)` under `IgnorePointer`).
/// Turning off user interaction on its interceptor and clipping view makes
/// UIKit skip both, and the touch lands on `FlutterView`, the path an app with
/// no platform view uses. Interactive maps are left alone.
///
/// Flutter's fix for the interceptor is flutter/flutter#198037 (master,
/// 2026-12-10); this can go once the app is on a release that has it.
public class TouchPassthroughPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/touch_passthrough",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(TouchPassthroughPlugin(), channel: channel)
  }

  public func handle(
    _ call: FlutterMethodCall, result: @escaping FlutterResult
  ) {
    switch call.method {
    case "releaseStaticMaps":
      // UIKit is main-thread only.
      DispatchQueue.main.async {
        result(Self.releaseStaticMaps())
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Walks every window for display-only maps and takes their platform-view
  /// containers out of hit-testing. Returns how many display-only maps are now
  /// released, counting ones an earlier call already released, so 0 means the
  /// map was not found (not in a window yet) and the caller should try again.
  private static func releaseStaticMaps() -> Int {
    var released = 0
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      for window in windowScene.windows {
        released += release(in: window)
      }
    }
    return released
  }

  private static func release(in view: UIView) -> Int {
    if let map = view as? MLNMapView {
      guard !map.isScrollEnabled, !map.isZoomEnabled, !map.isRotateEnabled else {
        return 0
      }
      // The interceptor is the map's direct superview, and the engine's
      // clipping view holds the interceptor. Both have to go: a clipping view
      // left interactive would take the touch itself and Flutter would only
      // see it through the responder chain.
      var released = 0
      var container = map.superview
      for _ in 0..<2 {
        // FlutterView is not public API; never touch it by name either.
        guard let current = container, NSStringFromClass(type(of: current)) != "FlutterView"
        else { break }
        current.isUserInteractionEnabled = false
        released = 1
        container = current.superview
      }
      return released
    }
    return view.subviews.reduce(0) { $0 + release(in: $1) }
  }
}
