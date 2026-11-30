import Flutter
import XCTest

@testable import Runner

/// Only a launch for the server's ping, still in the background, holds Dart's
/// startup — and the first sign of the foreground lets it go, for good.
final class PingLaunchTests: XCTestCase {
  private let ping: [AnyHashable: Any] = ["aps": ["content-available": 1], "type": "ping"]
  private let eew: [AnyHashable: Any] = [
    "aps": ["content-available": 1],
    "channel": "eew_alert-important-v2",
  ]

  private var center: NotificationCenter!
  private var state: UIApplication.State = .background

  override func setUp() {
    super.setUp()
    center = NotificationCenter()
    state = .background
  }

  private func makeLaunch(_ options: [UIApplication.LaunchOptionsKey: Any]?) -> PingLaunch {
    let launch = PingLaunch(center: center, applicationState: { [unowned self] in self.state })
    launch.launch(options)
    return launch
  }

  /// How many times `waitForForeground` has replied so far.
  private func wait(_ launch: PingLaunch) -> () -> Int {
    var replies = 0
    launch.waitForForeground { replies += 1 }
    return { replies }
  }

  func testOnlyALaunchCarryingThePingIsOne() {
    XCTAssertTrue(PingLaunch.isPingLaunch([.remoteNotification: ping]))

    XCTAssertFalse(PingLaunch.isPingLaunch(nil))
    XCTAssertFalse(PingLaunch.isPingLaunch([:]))
    XCTAssertFalse(PingLaunch.isPingLaunch([.remoteNotification: eew]))
    XCTAssertFalse(PingLaunch.isPingLaunch([.location: true]))
    XCTAssertFalse(PingLaunch.isPingLaunch([.remoteNotification: "ping"]))
  }

  func testEveryOtherLaunchGoesStraightThrough() {
    for options: [UIApplication.LaunchOptionsKey: Any]? in [
      nil, [.remoteNotification: eew], [.location: true],
    ] {
      let launch = makeLaunch(options)
      XCTAssertFalse(launch.holds)
      XCTAssertEqual(wait(launch)(), 1)
    }
  }

  func testThePingLaunchWaitsForTheForeground() {
    let launch = makeLaunch([.remoteNotification: ping])
    XCTAssertTrue(launch.holds)
    let replies = wait(launch)
    XCTAssertEqual(replies(), 0)

    state = .inactive
    center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
    XCTAssertEqual(replies(), 1)
    XCTAssertFalse(launch.holds)
  }

  func testAnyOfTheFourForegroundSignalsLetsItGo() {
    for name in [
      UIApplication.willEnterForegroundNotification,
      UIApplication.didBecomeActiveNotification,
      UIScene.willEnterForegroundNotification,
      UIScene.didActivateNotification,
    ] {
      center = NotificationCenter()
      state = .background
      let launch = makeLaunch([.remoteNotification: ping])
      let replies = wait(launch)
      center.post(name: name, object: nil)
      XCTAssertEqual(replies(), 1, name.rawValue)
      XCTAssertFalse(launch.holds, name.rawValue)
    }
  }

  func testNothingIsHeldOnceTheAppHasBeenForward() {
    let launch = makeLaunch([.remoteNotification: ping])
    center.post(name: UIScene.didActivateNotification, object: nil)
    // Back in the background, and Dart asks again (a hot restart): no.
    state = .background
    XCTAssertFalse(launch.holds)
    XCTAssertEqual(wait(launch)(), 1)
  }

  func testAPingLaunchAlreadyForwardIsNotHeld() {
    // The user opened the app as the ping launched it.
    for now: UIApplication.State in [.active, .inactive] {
      state = now
      let launch = makeLaunch([.remoteNotification: ping])
      XCTAssertFalse(launch.holds)
      XCTAssertEqual(wait(launch)(), 1)
    }
  }

  func testTheChannelAnswersHoldsAndTheWaitAndNothingElse() {
    let launch = makeLaunch([.remoteNotification: ping])
    var results: [String: Any?] = [:]
    for method in ["holds", "waitForForeground", "somethingElse"] {
      launch.handle(FlutterMethodCall(methodName: method, arguments: nil)) {
        results.updateValue($0, forKey: method)
      }
    }
    XCTAssertEqual(results["holds"] as? Bool, true)
    XCTAssertNil(results["waitForForeground"], "the wait answered before the foreground")
    XCTAssertTrue((results["somethingElse"] as? NSObject) === FlutterMethodNotImplemented)

    center.post(name: UIScene.didActivateNotification, object: nil)
    XCTAssertTrue(results.keys.contains("waitForForeground"))
  }

  func testTheDartSideUsesTheSameChannel() throws {
    let dart = try String(
      contentsOf: URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("lib/core/platform/ping_launch.dart"),
      encoding: .utf8)
    XCTAssertTrue(dart.contains("'\(PingLaunch.channelName)'"))
  }
}
