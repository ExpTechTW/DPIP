import Flutter
import UIKit

/// The notify server's daily ping: a background push with nothing in it for
/// the app — `{"aps":{"content-available":1},"type":"ping"}`.
///
/// It goes to every device at 08:00 for one reason: APNs answers a push to an
/// uninstalled app by reporting its token dead, and the server stops sending
/// to it. So the app answers it with nothing — no notification, no Live
/// Activity, no request, no Flutter engine. The Dart side keeps its own copy
/// of the check (`lib/core/notifications/push/ping_push.dart`) for Android and for
/// any path that reaches Dart.
enum PingPush {
  /// The `type` the server's ping carries. Dart holds its own copy
  /// (`pingPushType`); `PingPushTests` pins both to the same string.
  static let type = "ping"

  /// Whether a push's `userInfo` is the ping. An exact match on `type` and
  /// nothing else: a real alert never carries it, and anything looser risks
  /// dropping one.
  static func matches(_ userInfo: [AnyHashable: Any]?) -> Bool {
    (userInfo?["type"] as? String) == type
  }
}

/// Answers the ping before any plugin sees it.
///
/// A background push reaches the app as `application(_:didReceiveRemoteNotification:fetchCompletionHandler:)`,
/// which `FlutterAppDelegate` implements only by handing it to each plugin's
/// application delegate in registration order, until one claims it.
/// awesome_notifications_fcm claims every one: it starts a second Flutter
/// engine and runs the app's push entry point in it — for the ping, every
/// morning, on every phone the push wakes. This delegate is registered ahead
/// of every plugin (`AppDelegate.didInitializeImplicitFlutterEngine`), claims
/// the ping alone with `.noData`, and passes everything else down the chain
/// exactly as before.
///
/// Deliberately not an override on `AppDelegate`. `FlutterAppDelegate` has no
/// implementation of that method — it forwards the selector dynamically — and
/// GoogleUtilities' app-delegate proxy, which FirebaseMessaging installs, calls
/// the app delegate's own implementation only when the class has one. An
/// override would give it one, and every other background push would start
/// reaching the plugins by a route it does not take today. The proxy's own
/// handler runs first either way; for a push with no `gcm.message_id` it
/// records nothing, sends nothing and answers `.noData` itself.
final class PingPushGate: NSObject, FlutterPlugin {
  /// Held here because Flutter keeps application delegates weakly.
  static let shared = PingPushGate()

  static func register(with registrar: FlutterPluginRegistrar) {
    registrar.addApplicationDelegate(shared)
  }

  func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) -> Bool {
    Self.answer(userInfo, completionHandler: completionHandler)
  }

  /// `.noData` for the ping, at once, and true: nothing after this sees it.
  /// False for anything else, which goes on to the next plugin untouched.
  static func answer(
    _ userInfo: [AnyHashable: Any],
    completionHandler: (UIBackgroundFetchResult) -> Void
  ) -> Bool {
    guard PingPush.matches(userInfo) else { return false }
    completionHandler(.noData)
    return true
  }
}
