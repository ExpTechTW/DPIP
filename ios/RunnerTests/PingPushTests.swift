import Flutter
import XCTest

@testable import Runner

/// The server's daily ping is answered `.noData` ahead of every plugin, and
/// every other background push still reaches the plugins exactly as before.
final class PingPushTests: XCTestCase {
  private let ping: [AnyHashable: Any] = ["aps": ["content-available": 1], "type": "ping"]
  /// A background push that is not the ping: it must reach the plugins.
  private let other: [AnyHashable: Any] = [
    "aps": ["content-available": 1],
    "channel": "eew_alert-important-v2",
    "title": "緊急地震速報",
    "body": "花蓮縣近海",
  ]

  /// The repository root, from this file's own path.
  private var root: URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
  }

  // MARK: - The check

  func testTheTypeIsTheOneDartChecksFor() throws {
    XCTAssertEqual(PingPush.type, "ping")
    let dart = try String(
      contentsOf: root.appendingPathComponent("lib/core/notifications/push/ping_push.dart"),
      encoding: .utf8)
    XCTAssertTrue(
      dart.contains("const String pingPushType = '\(PingPush.type)';"),
      "the Dart and Swift copies of the ping's type differ")
  }

  func testMatchesTheExactTypeOnly() {
    XCTAssertTrue(PingPush.matches(ping))
    XCTAssertTrue(PingPush.matches(["type": "ping"]))

    XCTAssertFalse(PingPush.matches(nil))
    XCTAssertFalse(PingPush.matches([:]))
    XCTAssertFalse(PingPush.matches(other))
    XCTAssertFalse(PingPush.matches(["type": "Ping"]))
    XCTAssertFalse(PingPush.matches(["type": "ping "]))
    XCTAssertFalse(PingPush.matches(["type": 1]))
    XCTAssertFalse(PingPush.matches(["aps": ["type": "ping"]]))
  }

  // MARK: - The gate

  func testThePingIsAnsweredNoDataAndClaimed() {
    var answers: [UIBackgroundFetchResult] = []
    XCTAssertTrue(PingPushGate.answer(ping) { answers.append($0) })
    XCTAssertEqual(answers, [.noData])
  }

  func testAnythingElseIsLeftUnanswered() {
    var answers: [UIBackgroundFetchResult] = []
    XCTAssertFalse(PingPushGate.answer(other) { answers.append($0) })
    XCTAssertTrue(answers.isEmpty)
  }

  /// Through Flutter's own dispatcher, which hands a background push to each
  /// plugin in registration order until one claims it — the gate first, as
  /// `AppDelegate` registers it, and a plugin that claims everything after it,
  /// as awesome_notifications_fcm does.
  func testThePingStopsAtTheGateAndEverythingElseGoesOn() {
    let chain = FlutterPluginAppLifeCycleDelegate()
    let next = ClaimingPlugin()
    chain.add(PingPushGate.shared)
    chain.add(next)

    var answers: [UIBackgroundFetchResult] = []
    chain.application(
      UIApplication.shared, didReceiveRemoteNotification: ping,
      fetchCompletionHandler: { answers.append($0) })
    XCTAssertEqual(answers, [.noData])
    XCTAssertTrue(next.received.isEmpty, "a plugin after the gate saw the ping")

    answers = []
    chain.application(
      UIApplication.shared, didReceiveRemoteNotification: other,
      fetchCompletionHandler: { answers.append($0) })
    XCTAssertEqual(next.received.count, 1)
    XCTAssertEqual(next.received.first?["channel"] as? String, "eew_alert-important-v2")
    XCTAssertEqual(answers, [.newData], "the next plugin's answer did not come back")
  }

  /// Order is the whole mechanism: a pub plugin registered ahead of the gate
  /// would see the ping first and start a Flutter engine for it.
  func testAppDelegateRegistersTheGateBeforeEveryPubPlugin() throws {
    let source = try String(
      contentsOf: root.appendingPathComponent("ios/Runner/AppDelegate.swift"), encoding: .utf8)
    let gate = try XCTUnwrap(source.range(of: "PingPushGate.register(with:"))
    let pub = try XCTUnwrap(source.range(of: "GeneratedPluginRegistrant.register(with:"))
    XCTAssertLessThan(gate.lowerBound, pub.lowerBound)
  }
}

/// A plugin that claims every background push, as awesome_notifications_fcm
/// does, and answers `.newData`.
private final class ClaimingPlugin: NSObject, FlutterPlugin {
  var received: [[AnyHashable: Any]] = []

  static func register(with registrar: FlutterPluginRegistrar) {}

  func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) -> Bool {
    received.append(userInfo)
    completionHandler(.newData)
    return true
  }
}
