import Flutter
import UIKit

/// Holds the Dart startup of a process iOS launched only for the server's
/// daily ping, until the app first comes to the foreground.
///
/// The ping is a background push, and iOS launches an app that is not running
/// (unless the user force-quit it) in the background to deliver it. When that
/// launch connects the scene, the storyboard's view controller brings up the
/// Flutter engine, and `bootstrap` runs exactly as for a launch the user
/// made: SNTP, Firebase, the EEW/RTS stream and its fallback poll, the
/// status page, the launch's location report and registrations, the home tab's
/// weather — every morning, on tens of thousands of phones in the same few
/// minutes, for a push that needs nothing at all. Nothing the app shows needs
/// any of it before someone opens it, so `bootstrap` asks here first
/// (`lib/core/platform/ping_launch.dart`) and waits.
///
/// Narrow by construction. Only a launch whose `launchOptions` carry the ping
/// itself is held — never a launch for a location event, an app refresh, a
/// Live Activity or any other push — and only while the app has not once been
/// in the foreground. Everything that has to work in the background is native
/// and starts before Dart: `LocationReportSender`, `ReportHeartbeat`,
/// `EEWArrivalUpdater`, the background-location plugin, and the Live
/// Activities themselves; alerts are drawn by iOS from `aps`.
final class PingLaunch: NSObject, FlutterPlugin {
  static let shared = PingLaunch()

  static let channelName = "com.exptech.dpip/ping_launch"

  /// Whether this process was launched for the ping.
  private(set) var launchedForPing = false

  /// Whether the app has been in the foreground since launch. Once true it
  /// stays true: nothing is held after that.
  private(set) var foregrounded = false

  /// The Dart startups waiting for the foreground — one, in practice.
  private var waiting: [() -> Void] = []
  private var observers: [NSObjectProtocol] = []
  private let center: NotificationCenter
  private let applicationState: () -> UIApplication.State

  init(
    center: NotificationCenter = .default,
    applicationState: @escaping () -> UIApplication.State = { UIApplication.shared.applicationState }
  ) {
    self.center = center
    self.applicationState = applicationState
    super.init()
  }

  /// Whether `launchOptions` are those of a launch for the ping.
  static func isPingLaunch(_ launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    PingPush.matches(launchOptions?[.remoteNotification] as? [AnyHashable: Any])
  }

  /// From `application(_:didFinishLaunchingWithOptions:)`, before any scene
  /// can come forward, so no foreground transition is missed.
  func launch(_ launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
    guard Self.isPingLaunch(launchOptions), !launchedForPing else { return }
    launchedForPing = true
    // All four: under the scene lifecycle which of the application's own
    // notifications still arrives is not something to depend on (the same
    // reason LocationReportSender observes two). The first to arrive wins.
    let names: [Notification.Name] = [
      UIApplication.willEnterForegroundNotification,
      UIApplication.didBecomeActiveNotification,
      UIScene.willEnterForegroundNotification,
      UIScene.didActivateNotification,
    ]
    observers = names.map { name in
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        self?.cameForward()
      }
    }
  }

  /// Whether Dart's startup should wait: a launch for the ping, in the
  /// background, never yet in the foreground. Asked once, before the wait, so
  /// an ordinary launch is told no without anything being held.
  var holds: Bool {
    launchedForPing && !foregrounded && applicationState() == .background
  }

  /// Replies once the app has come to the foreground — at once if it has, or
  /// if this launch holds nothing. Dart bounds the wait itself.
  func waitForForeground(_ reply: @escaping () -> Void) {
    guard launchedForPing, !foregrounded, applicationState() == .background else {
      reply()
      return
    }
    waiting.append(reply)
  }

  private func cameForward() {
    foregrounded = true
    for observer in observers { center.removeObserver(observer) }
    observers = []
    let replies = waiting
    waiting = []
    for reply in replies { reply() }
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(shared, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "holds":
      result(holds)
    case "waitForForeground":
      waitForForeground { result(nil) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
