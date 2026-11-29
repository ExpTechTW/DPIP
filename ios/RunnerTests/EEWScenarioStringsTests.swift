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
        XCTAssertEqual(scenarios.count, 7)
        let strings = EEWContentStateTests.catalogStrings("zh-Hant")

        for scenario in scenarios {
            let id = try XCTUnwrap(scenario["id"] as? String)
            let provider = try XCTUnwrap(scenario["provider"] as? String)
            let eventId = try XCTUnwrap(scenario["eventId"] as? String)
            XCTAssertTrue(eventId.hasPrefix(Runner.EEWScenarioActivity.eventIdPrefix), id)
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
