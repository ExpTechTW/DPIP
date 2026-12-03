import XCTest

final class EEWEpicenterUITests: XCTestCase {
    @MainActor
    func testFullSourceNameSurvivesAdaptiveEpicenterPresentation() {
        let app = XCUIApplication()
        app.launchEnvironment["DPIP_FIXTURE_EEW_EPICENTER"] = "1"
        app.launch()

        let source = "花蓮縣壽豐鄉東南方外海"
        let elements = app.descendants(matching: .any)
        let fullName = NSPredicate(format: "label CONTAINS %@", source)
        let presentations = [
            "eew-lock-screen", "eew-island-expanded", "eew-small-family", "eew-carplay-reference",
            "eew-epicenter-truncated",
        ]
        for id in presentations {
            let presentation = elements.matching(identifier: id).firstMatch
            XCTAssertTrue(presentation.waitForExistence(timeout: 5), id)
            XCTAssertTrue(
                presentation.label.contains(source)
                    || presentation.descendants(matching: .any).matching(fullName).firstMatch.exists,
                id)
        }
        for shortened in ["花蓮壽豐東南方外海", "花蓮外海"] {
            let alternative = elements.matching(NSPredicate(format: "label CONTAINS %@", shortened))
            XCTAssertFalse(alternative.firstMatch.exists, shortened)
        }
    }
}

final class EEWCancellationUITests: XCTestCase {
    @MainActor
    func testCancellationHasOneAnnouncementPerSurfaceInEveryLanguage() {
        let titles = [
            "en": "Earthquake warning cancelled",
            "ja": "緊急地震速報は取り消されました",
            "ko": "지진 조기경보가 취소되었습니다",
            "zh-Hans": "地震预警已取消",
            "zh-Hant": "地震速報已取消",
        ]
        let originLabels = [
            "en": "Earthquake origin time", "ja": "地震発生時刻", "ko": "지진 발생 시각",
            "zh-Hans": "地震发生时间", "zh-Hant": "地震發生時間",
        ]
        let disclaimers = [
            "en": "Final results per CWA's official report",
            "ja": "最終結果は気象署の発表を基準としてください",
            "ko": "최종 결과는 기상서 발표를 기준으로 하십시오",
            "zh-Hans": "最终结果应以气象署发布之内容为准",
            "zh-Hant": "最終結果應以氣象署發布之內容為準",
        ]
        for (language, title) in titles.sorted(by: { $0.key < $1.key }) {
            let app = XCUIApplication()
            app.launchEnvironment["DPIP_FIXTURE_EEW_STATE"] = "cancelled"
            app.launchEnvironment["DPIP_FIXTURE_LANGUAGE"] = language
            app.launch()
            let elements = app.descendants(matching: .any)
            for id in ["lock", "expanded", "watch", "carplay", "compact", "compact-narrow", "minimal"] {
                let surface = elements.matching(identifier: "eew-state-\(id)").firstMatch
                XCTAssertTrue(surface.waitForExistence(timeout: 5), "\(language) \(id)")
                let labels = [surface.label] + surface.descendants(matching: .any).allElementsBoundByIndex.map(\.label)
                XCTAssertEqual(labels.filter { $0 == title }.count, 1, "\(language) \(id): \(labels)")
                XCTAssertFalse(labels.contains { $0.contains("—") }, "\(language) \(id): \(labels)")
                if ["lock", "expanded", "watch", "carplay"].contains(id) {
                    XCTAssertTrue(labels.contains { $0.contains("TREM") && $0.contains("#12353") }, "\(language) \(id)")
                }
                let includesOriginAndDisclaimer = id == "lock" || id == "expanded"
                let originLabel = (originLabels[language] ?? "") + " 16:00:00"
                XCTAssertEqual(labels.filter { $0.contains(originLabel) }.count, includesOriginAndDisclaimer ? 1 : 0,
                               "\(language) \(id): \(labels)")
                XCTAssertEqual(labels.filter { $0 == disclaimers[language] }.count, includesOriginAndDisclaimer ? 1 : 0,
                               "\(language) \(id): \(labels)")
            }
            app.terminate()
        }
    }
}

final class EEWInformationUITests: XCTestCase {
    @MainActor
    func testUnavailableSourceMetricsDoNotDisplaceValidValues() {
        let app = launch("no-source")
        for id in ["lock", "expanded", "watch", "carplay"] {
            let spoken = labels(in: id, app: app)
            XCTAssertTrue(spoken.contains { $0.contains("No source data") }, id)
            XCTAssertFalse(spoken.contains { $0.contains("M—") || $0.contains("— km") }, id)
        }
        app.terminate()

        for (state, present) in [("missing-magnitude", "0 km"), ("missing-depth", "M6.1")] {
            let partial = launch(state)
            for id in ["lock", "expanded"] {
                let spoken = labels(in: id, app: partial)
                XCTAssertTrue(spoken.contains { $0.contains(present) }, "\(state) \(id)")
                XCTAssertFalse(spoken.contains { $0.contains("M—") || $0.contains("— km") }, "\(state) \(id)")
            }
            partial.terminate()
        }
    }

    @MainActor
    private func launch(_ state: String, language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["DPIP_FIXTURE_EEW_STATE"] = state
        app.launchEnvironment["DPIP_FIXTURE_LANGUAGE"] = language
        app.launch()
        return app
    }

    @MainActor
    private func elements(in id: String, app: XCUIApplication) -> [XCUIElement] {
        let surface = app.descendants(matching: .any).matching(identifier: "eew-state-\(id)").firstMatch
        XCTAssertTrue(surface.waitForExistence(timeout: 5), id)
        return [surface] + surface.descendants(matching: .any).allElementsBoundByIndex
    }

    @MainActor
    private func labels(in id: String, app: XCUIApplication) -> [String] {
        elements(in: id, app: app).map(\.label)
    }
}
