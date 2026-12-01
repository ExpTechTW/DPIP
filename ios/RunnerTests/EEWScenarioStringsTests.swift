import ActivityKit
import Flutter
import XCTest

@testable import Runner

/// The notification test page's scenarios, as the Dart module writes them
/// (test/fixtures/live_activity/scenario_strings.json, kept current by
/// live_activity_scenarios_test.dart), read by the production parser: a test
/// earthquake must parse like a real push and say it is a test.
@available(iOS 16.1, *)
final class EEWScenarioStringsTests: XCTestCase {
    func testEveryScenarioStringParsesAndIsMarkedAsATest() throws {
        let url = EEWLocalEstimateTests.repositoryRoot
            .appendingPathComponent("test/fixtures/live_activity/scenario_strings.json")
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let scenarios = try XCTUnwrap(file["scenarios"] as? [[String: Any]])
        XCTAssertEqual(scenarios.count, 8)
        let strings = EEWContentStateTests.catalogStrings("zh-Hant")

        for scenario in scenarios {
            let id = try XCTUnwrap(scenario["id"] as? String)
            let provider = try XCTUnwrap(scenario["provider"] as? String)
            let eventIds = try XCTUnwrap(scenario["eventIds"] as? [String])
            XCTAssertFalse(eventIds.isEmpty, id)
            for eventId in eventIds {
                XCTAssertTrue(eventId.hasPrefix(Runner.EEWScenarioActivity.eventIdPrefix), id)
            }
            let reports = try XCTUnwrap(scenario["d"] as? [String])
            XCTAssertFalse(reports.isEmpty, id)
            for d in reports {
                let payload = try XCTUnwrap(EEWPayload(d, provider: provider), "\(id): \(d)")
                let shown = strings.epicenter(payload)
                if payload.isCancelled || payload.hasNoSource {
                    // These slots show 「—」 or 無震源參數推定, never the name.
                    XCTAssertFalse(shown.contains("（測試）"), "\(id): \(d)")
                } else {
                    XCTAssertTrue(shown.hasSuffix("（測試）"), "\(id): \(d) shows \(shown)")
                }
            }
        }
    }
}

/// Several scenario activities at once (a scenario of two quakes), on a fake
/// ActivityKit: each start, update and end touches its own eventId only, and
/// the background time is held while any is up and given back after the last.
@available(iOS 16.1, *)
@MainActor
final class EEWScenarioActivityTests: XCTestCase {
    private final class FakeDriver: EEWScenarioDriver {
        var activitiesEnabled = true
        /// What the system says to the next requests; nil starts them.
        var refuse: String?
        private var next = 0
        /// Handle → what it shows; removed when ended.
        private(set) var shown: [String: String] = [:]
        private(set) var ended: [(handle: String, d: String?, keep: Bool)] = []
        private(set) var holds = 0
        private(set) var givenBack = 0
        var expire: (@MainActor () -> Void)?
        /// The other cards on the device, as the janitor's cap sees them.
        var others: [EEWLiveActivityJanitor.Card] = []
        /// What happened, in order.
        private(set) var calls: [String] = []
        /// How many cards held a slot when the system was asked for one more.
        private(set) var slotsTakenAtRequest: [Int] = []

        func makeRoom() async {
            calls.append("makeRoom")
            let gone = Set(EEWLiveActivityJanitor.overflow(others))
            others.removeAll { gone.contains($0.id) }
        }

        func request(
            provider: String, eventId: String, d: String, staleAt: Date?
        ) -> Result<String, EEWScenarioRefusal> {
            calls.append("request")
            slotsTakenAtRequest.append(others.filter { $0.state != .dismissed }.count + shown.count)
            if let refuse { return .failure(EEWScenarioRefusal(reason: refuse)) }
            next += 1
            let handle = "\(eventId)#\(next)"
            shown[handle] = d
            return .success(handle)
        }

        func update(_ handle: String, d: String, staleAt: Date?) async -> Bool {
            guard shown[handle] != nil else { return false }
            shown[handle] = d
            return true
        }

        func end(_ handle: String, d: String?, keep: Bool) async {
            shown[handle] = nil
            ended.append((handle, d, keep))
        }

        func holdBackgroundTime(expired: @escaping @MainActor () -> Void) -> () -> Void {
            holds += 1
            expire = expired
            return { [weak self] in self?.givenBack += 1 }
        }
    }

    func testEachQuakeIsItsOwnActivity() async {
        let driver = FakeDriver()
        let scenarios = EEWScenarioActivity(driver: driver)
        let started = await scenarios.start(provider: "trem", eventId: "test-two-a", d: "a 1/1", staleAt: nil)
        XCTAssertEqual(started, .started)
        let startedSecond = await scenarios.start(provider: "trem", eventId: "test-two-b", d: "b 2/2", staleAt: nil)
        XCTAssertEqual(startedSecond, .started)
        let updated = await scenarios.update(eventId: "test-two-a", d: "a 1/2", staleAt: nil)
        XCTAssertTrue(updated)
        XCTAssertEqual(Set(driver.shown.values), ["a 1/2", "b 2/2"])
        XCTAssertEqual(scenarios.eventIds, ["test-two-a", "test-two-b"])

        await scenarios.end(eventId: "test-two-a", d: "a 1/2", keep: true)
        XCTAssertEqual(driver.ended.map(\.d), ["a 1/2"])
        // Kept, as a real end keeps it.
        XCTAssertEqual(driver.ended.map(\.keep), [true])
        let updatedOther = await scenarios.update(eventId: "test-two-b", d: "b 1/1", staleAt: nil)
        XCTAssertTrue(updatedOther)
        let updatedEnded = await scenarios.update(eventId: "test-two-a", d: "a again", staleAt: nil)
        XCTAssertFalse(updatedEnded)
        XCTAssertEqual(Array(driver.shown.values), ["b 1/1"])
        // One hold for both, still held while the second is up.
        XCTAssertEqual(driver.holds, 1)
        XCTAssertEqual(driver.givenBack, 0)

        await scenarios.end(eventId: "test-two-b", d: "b 1/1", keep: true)
        XCTAssertEqual(driver.givenBack, 1)
        XCTAssertTrue(scenarios.eventIds.isEmpty)
    }

    func testRunningOutOfBackgroundTimeEndsEveryOne() async {
        let driver = FakeDriver()
        let scenarios = EEWScenarioActivity(driver: driver)
        _ = await scenarios.start(provider: "trem", eventId: "test-two-a", d: "a", staleAt: nil)
        _ = await scenarios.start(provider: "trem", eventId: "test-two-b", d: "b", staleAt: nil)
        driver.expire?()
        for _ in 0..<10 { await Task.yield() }
        XCTAssertTrue(driver.shown.isEmpty)
        XCTAssertEqual(driver.ended.count, 2)
        XCTAssertTrue(driver.ended.allSatisfy { !$0.keep })
        XCTAssertTrue(scenarios.eventIds.isEmpty)
        XCTAssertEqual(driver.givenBack, 1)
        let updated = await scenarios.update(eventId: "test-two-b", d: "b", staleAt: nil)
        XCTAssertFalse(updated)
    }

    /// A scenario card takes a slot like any other: before asking the system
    /// for it, the oldest ended cards go until four remain, so it fits.
    func testAScenarioMakesRoomBeforeItsRequest() async {
        let driver = FakeDriver()
        let origin = Date(timeIntervalSince1970: 1_795_888_105)
        driver.others = (1...6).map {
            EEWLiveActivityJanitor.Card(
                id: "ended\($0)", state: .ended, origin: origin.addingTimeInterval(TimeInterval($0) * 60))
        }
        let scenarios = EEWScenarioActivity(driver: driver)

        let started = await scenarios.start(provider: "trem", eventId: "test-a", d: "a", staleAt: nil)
        XCTAssertEqual(started, .started)
        XCTAssertEqual(driver.calls, ["makeRoom", "request"])
        XCTAssertEqual(driver.slotsTakenAtRequest, [4])
        XCTAssertEqual(driver.others.map(\.id), ["ended3", "ended4", "ended5", "ended6"])
    }

    /// Only a test eventId plays; a refused start keeps nothing; a start for
    /// an eventId already up replaces it.
    func testOnlyTestEventsAndOneActivityPerEvent() async {
        let driver = FakeDriver()
        let scenarios = EEWScenarioActivity(driver: driver)
        let real = await scenarios.start(provider: "trem", eventId: "1150000123", d: "x", staleAt: nil)
        XCTAssertEqual(real, .refused("not a test event"))
        driver.refuse = "denied"
        let refused = await scenarios.start(provider: "trem", eventId: "test-a", d: "x", staleAt: nil)
        XCTAssertEqual(refused, .refused("denied"))
        XCTAssertEqual(driver.holds, 0)
        driver.refuse = nil
        driver.activitiesEnabled = false
        let off = await scenarios.start(provider: "trem", eventId: "test-a", d: "x", staleAt: nil)
        XCTAssertEqual(off, .refused("switched off"))
        driver.activitiesEnabled = true
        _ = await scenarios.start(provider: "trem", eventId: "test-a", d: "first", staleAt: nil)
        _ = await scenarios.start(provider: "trem", eventId: "test-a", d: "again", staleAt: nil)
        XCTAssertEqual(Array(driver.shown.values), ["again"])
        XCTAssertEqual(driver.ended.count, 1)
        XCTAssertEqual(driver.holds, 1)
    }

    /// The second quake's start refused because the app has gone to the
    /// background (the bug: it then took the first one down too): the first
    /// stays up, keeps taking updates and keeps the background time.
    func testARefusedStartLeavesTheOthersAlone() async {
        let driver = FakeDriver()
        let scenarios = EEWScenarioActivity(driver: driver)
        _ = await scenarios.start(provider: "trem", eventId: "test-two-a", d: "a 1/1", staleAt: nil)
        driver.refuse = "visibility"
        let second = await scenarios.start(provider: "trem", eventId: "test-two-b", d: "b 2/2", staleAt: nil)
        XCTAssertEqual(second, .refused("visibility"))
        XCTAssertEqual(scenarios.eventIds, ["test-two-a"])
        XCTAssertTrue(driver.ended.isEmpty)
        XCTAssertEqual(driver.givenBack, 0)
        let updated = await scenarios.update(eventId: "test-two-a", d: "a 1/2", staleAt: nil)
        XCTAssertTrue(updated)
        let refusedUpdate = await scenarios.update(eventId: "test-two-b", d: "b 1/1", staleAt: nil)
        XCTAssertFalse(refusedUpdate)
        XCTAssertEqual(Array(driver.shown.values), ["a 1/2"])
    }

    /// Dart hears `visibility` apart from every other refusal, which names
    /// its reason; the reason is the ActivityKit error's case.
    func testRefusalsReachDartByCode() throws {
        XCTAssertEqual(EEWLiveActivityScenarioPlugin.response(to: .started) as? Bool, true)
        let visibility = try XCTUnwrap(EEWLiveActivityScenarioPlugin.response(to: .refused("visibility")) as? FlutterError)
        XCTAssertEqual(visibility.code, "visibility")
        let denied = try XCTUnwrap(EEWLiveActivityScenarioPlugin.response(to: .refused("denied")) as? FlutterError)
        XCTAssertEqual(denied.code, "refused")
        XCTAssertEqual(denied.message, "denied")

        XCTAssertEqual(EEWScenarioActivityKit.reason(ActivityAuthorizationError.visibility), "visibility")
        XCTAssertEqual(EEWScenarioActivityKit.reason(ActivityAuthorizationError.denied), "denied")
        XCTAssertEqual(EEWScenarioActivityKit.reason(CocoaError(.fileNoSuchFile)), "other")
    }
}
