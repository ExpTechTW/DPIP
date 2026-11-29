import ActivityKit
import Flutter
import UIKit

/// EventChannel plugin handing Dart the Live Activity push-to-start token and
/// the system's Live Activities switch, so `LiveActivityRegistration` can report
/// them to the notify backend.
///
/// Each event is `{"token": <lowercase hex or null>, "enabled": <bool>}`: one on
/// listen with the current values, and one more whenever either changes —
/// never the same pair twice in a row ([LiveActivityStreamState]). The
/// token belongs to `EEWActivityAttributes` — a push-to-start token is issued
/// per attributes type, which is why that type's name can no longer change once
/// tokens have been collected for it.
///
/// iOS 18 and later only; earlier systems get no events at all, so Dart never
/// reports. A remotely started activity is updated and ended over a broadcast
/// channel (`input-push-channel`), which needs iOS 18 — on iOS 17 it could be
/// started and then never touched again.
///
/// `pushToStartToken` can be nil on the first read and arrive a moment later
/// through `pushToStartTokenUpdates`, and the update sequence does not replay a
/// token issued before it was observed — both are read here for that reason.
///
/// The switch is also read again every time the app becomes active
/// (`UIApplication.didBecomeActiveNotification`). `activityEnablementUpdates`
/// is not something to rely on for a change made in Settings: the user makes
/// it while this app is suspended, and nothing promises the sequence delivers
/// it afterwards. Without the re-read the stream kept the old value, so the
/// backend went on being told the switch was on after the user had turned it
/// off, until the app was next launched.
///
/// Beside the stream sits a one-shot MethodChannel,
/// `com.exptech.dpip/live_activity_authorization`, whose `isEnabled` answers
/// the same switch for the permission page (`PermissionHealth`), and whose
/// `pushToStartToken` hands the Developer page the token to copy. It is a
/// channel of its own because the event stream is single-subscription and
/// already has its one listener: a second one would take it over.
public class LiveActivityTokenPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  var sink: FlutterEventSink?
  private var tasks: [Task<Void, Never>] = []
  private var becameActive: NSObjectProtocol?
  /// What the stream last sent; nil before the first event.
  private(set) var sent: LiveActivityStreamState?
  private let readEnabled: () -> Bool?
  private let readToken: () -> String?

  /// [readEnabled] and [readToken] read the system's switch and its
  /// push-to-start token; injectable so a test can flip them.
  init(
    readEnabled: @escaping () -> Bool? = LiveActivityTokenPlugin.activitiesEnabled,
    readToken: @escaping () -> String? = LiveActivityTokenPlugin.systemToken
  ) {
    self.readEnabled = readEnabled
    self.readToken = readToken
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = LiveActivityTokenPlugin()
    let channel = FlutterEventChannel(
      name: "com.exptech.dpip/live_activity_token",
      binaryMessenger: registrar.messenger())
    channel.setStreamHandler(instance)
    let authorization = FlutterMethodChannel(
      name: "com.exptech.dpip/live_activity_authorization",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: authorization)
  }

  /// `isEnabled` → `Bool` on iOS 18 and later, `nil` below it: "does not
  /// apply", not "off", the same line the event stream draws by sending
  /// nothing there. `pushToStartToken` → lowercase hex, or `nil` below iOS 18
  /// and before iOS has issued one.
  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isEnabled":
      result(LiveActivityTokenPlugin.activitiesEnabled())
    case "pushToStartToken":
      result(pushToStartToken())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The token the stream last saw — it may have come only through
  /// `pushToStartTokenUpdates` — else the one the system has now.
  private func pushToStartToken() -> String? {
    guard #available(iOS 18.0, *) else { return nil }
    return sent?.token ?? readToken()
  }

  static func activitiesEnabled() -> Bool? {
    guard #available(iOS 18.0, *) else { return nil }
    return ActivityAuthorizationInfo().areActivitiesEnabled
  }

  static func systemToken() -> String? {
    guard #available(iOS 18.0, *) else { return nil }
    return Activity<EEWActivityAttributes>.pushToStartToken.map(LiveActivityTokenPlugin.hex)
  }

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    guard #available(iOS 18.0, *) else { return nil }
    sink = events
    sent = nil
    offer(LiveActivityStreamState(token: readToken(), enabled: readEnabled() ?? false))
    observeForeground()
    // Both sequences run until cancelled; the event sink must be called on the
    // main thread, hence the main actor.
    tasks.append(
      Task { @MainActor [weak self] in
        for await data in Activity<EEWActivityAttributes>.pushToStartTokenUpdates {
          guard let self else { return }
          self.offer(LiveActivityStreamState(
            token: LiveActivityTokenPlugin.hex(data), enabled: self.sent?.enabled ?? false))
        }
      })
    tasks.append(
      Task { @MainActor [weak self] in
        for await on in ActivityAuthorizationInfo().activityEnablementUpdates {
          guard let self else { return }
          self.offer(LiveActivityStreamState(token: self.sent?.token, enabled: on))
        }
      })
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    tasks.forEach { $0.cancel() }
    tasks = []
    if let becameActive { NotificationCenter.default.removeObserver(becameActive) }
    becameActive = nil
    sink = nil
    return nil
  }

  /// Re-reads on every return to the foreground ([recheck]) until cancelled.
  /// UIKit posts `didBecomeActive` on the main thread, so with no queue the
  /// block runs there, where the event sink must be called.
  func observeForeground() {
    guard becameActive == nil else { return }
    becameActive = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil
    ) { [weak self] _ in
      self?.recheck()
    }
  }

  /// Reads the switch — and the token, which the system may only now have —
  /// again on a return to the foreground, and sends them only if either
  /// changed. A token the system no longer lists keeps the one already sent:
  /// it may have come only through `pushToStartTokenUpdates`.
  func recheck() {
    guard sink != nil, let enabled = readEnabled() else { return }
    offer(LiveActivityStreamState(token: readToken() ?? sent?.token, enabled: enabled))
  }

  /// Sends [state] unless it is what the stream last sent.
  private func offer(_ state: LiveActivityStreamState) {
    guard state != sent else { return }
    sent = state
    sink?(state.event)
  }

  /// Lowercase hex, no separators — the form APNs and the backend use.
  static func hex(_ data: Data) -> String {
    data.map { String(format: "%02x", $0) }.joined()
  }
}

/// One event of the token stream: the push-to-start token and the switch.
struct LiveActivityStreamState: Equatable {
  var token: String?
  var enabled: Bool

  /// The map Dart reads (`LiveActivityTokens`); a missing token is null.
  var event: [String: Any] {
    let value: Any
    if let token { value = token } else { value = NSNull() }
    return ["token": value, "enabled": enabled]
  }
}
