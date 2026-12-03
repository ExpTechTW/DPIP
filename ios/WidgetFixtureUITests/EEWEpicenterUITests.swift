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
    func testLockScreenKeepsCriticalConfidenceAsTextInEveryLanguage() {
        let descriptions = [
            "en": ("Low precision", "Assumed source"),
            "ja": ("精度低", "仮定震源"),
            "ko": ("정밀도 낮음", "가정 진원"),
            "zh-Hans": ("精度低", "假定震源"),
            "zh-Hant": ("精度低", "假定震源"),
        ]
        for (language, (low, assumed)) in descriptions.sorted(by: { $0.key < $1.key }) {
            for (state, description) in [("low-confidence", low), ("assumed-source", assumed)] {
                let app = launch(state, language: language)
                let card = app.otherElements["eew-state-lock"]
                XCTAssertTrue(card.waitForExistence(timeout: 5), "\(language) \(state)")
                XCTAssertEqual(card.staticTexts.matching(NSPredicate(format: "label == %@", description)).count, 1,
                               "\(language) \(state)")
                app.terminate()
            }
        }
    }

    @MainActor
    func testLockScreenPreservesSpokenOriginWhenConfidenceDisplacesVisibleTime() {
        let origin = NSPredicate(format: "label BEGINSWITH %@", "Earthquake origin time")
        let cases = [
            ("low-confidence", 1234567890, false),
            ("low-confidence-shorter-serial", 1234567, false),
            ("low-confidence-shorter-serial", 1234567, true),
        ]
        for (state, serial, wide) in cases {
            let app = launch(state, wideLockScreen: wide)
            let final = NSPredicate(format: "label == %@", "Final early warning report number \(serial)")
            let card = app.otherElements["eew-state-lock"]
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(card.staticTexts["EEW Alert 2/2"].exists)
            XCTAssertTrue(card.staticTexts["Low precision"].exists)
            let number = card.staticTexts.matching(final).firstMatch
            XCTAssertTrue(number.exists)
            let time = card.staticTexts.matching(origin).firstMatch
            if wide {
                XCTAssertTrue(time.exists)
                XCTAssertFalse((number.value as? String)?.contains("Earthquake origin time") == true)
            } else {
                XCTAssertFalse(time.exists)
                XCTAssertTrue((number.value as? String)?.contains("Earthquake origin time") == true)
            }
            app.terminate()
        }
    }

    @MainActor
    func testLiveAndMaximumIntensityAreDistinctInEveryLanguage() {
        let phrases = [
            "en": ("Local intensity informed by real-time observations", "Level 4", "Maximum estimated intensity: Level 5 strong"),
            "ja": ("リアルタイムの観測データを反映した現在地の震度", "震度4", "最大予想震度：震度5強"),
            "ko": ("실시간 관측 데이터를 반영한 현재 위치 진도", "진도 4", "최대 예상 진도: 진도 5강"),
            "zh-Hans": ("所在地震度（参考实时观测）", "4级", "最大预估震度：5强"),
            "zh-Hant": ("所在地震度（參考即時觀測）", "4級", "最大預估震度：5強"),
        ]
        for (language, (local, value, maximum)) in phrases.sorted(by: { $0.key < $1.key }) {
            let app = launch("live", language: language)
            for id in localSurfaces {
                assertValue(value, named: local, in: id, app: app)
            }
            for id in ["lock", "expanded"] {
                XCTAssertEqual(labels(in: id, app: app).filter { $0 == maximum }.count, 1, "\(language) \(id)")
            }
            app.terminate()
        }
    }

    @MainActor
    func testEstimateZeroAndMissingAreAnnouncedWithoutDuplicateArrival() {
        for (state, intensity) in [("unknown", "Not determined"), ("zero", "Level 0"), ("estimated", "Level 4")] {
            let app = launch(state)
            for id in localSurfaces {
                assertValue(intensity, named: "Estimated intensity at your location", in: id, app: app)
            }
            if state == "estimated" {
                for id in arrivalSurfaces {
                    assertValue("20", named: "S-wave arrival", in: id, app: app)
                }
            } else {
                for id in arrivalSurfaces {
                    assertValue("Unavailable", named: "S-wave arrival", in: id, app: app)
                }
                XCTAssertTrue(labels(in: "lock", app: app).contains { $0.contains("Maximum estimated intensity: Level 0") })
            }
            app.terminate()
        }
    }

    @MainActor
    func testUnavailableSourceMetricsDoNotDisplaceValidValues() {
        let app = launch("no-source")
        for id in localSurfaces {
            assertValue("Level 5 weak", named: "Local intensity informed by real-time observations", in: id, app: app)
        }
        for id in ["lock", "expanded", "watch", "carplay"] {
            let spoken = labels(in: id, app: app)
            XCTAssertTrue(spoken.contains { $0.contains("No source data") }, id)
            XCTAssertFalse(spoken.contains { $0.contains("M—") || $0.contains("— km") }, id)
            if id == "lock" || id == "expanded" {
                XCTAssertTrue(spoken.contains { $0.contains("Maximum estimated intensity: Level 5 strong") }, id)
                XCTAssertTrue(spoken.contains { $0.contains("CWA's official report") }, id)
            }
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
    func testArrivalAndFinalReportHaveCompleteAnnouncements() {
        let arrived = launch("arrived")
        for id in arrivalSurfaces {
            assertValue("Arrived", named: "S-wave", in: id, app: arrived)
        }
        arrived.terminate()

        let final = launch("final")
        for id in ["lock", "expanded", "watch", "carplay"] {
            // The expanded center combines the report metadata with the full
            // epicenter for VoiceOver. XCUI also exposes the combined view's children.
            XCTAssertTrue(
                labels(in: id, app: final).contains { $0.contains("Final early warning report number 123") }, id)
        }
    }

    private let localSurfaces = ["lock", "expanded", "watch", "carplay", "compact", "compact-narrow"]
    private let arrivalSurfaces = ["lock", "expanded", "watch", "carplay", "compact", "compact-narrow", "minimal"]

    @MainActor
    private func launch(_ state: String, language: String = "en", wideLockScreen: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["DPIP_FIXTURE_EEW_STATE"] = state
        app.launchEnvironment["DPIP_FIXTURE_LANGUAGE"] = language
        if wideLockScreen { app.launchEnvironment["DPIP_FIXTURE_EEW_WIDE"] = "1" }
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

    @MainActor
    private func assertValue(_ value: String, named label: String, in id: String, app: XCUIApplication) {
        let elements = elements(in: id, app: app)
        let matches = elements.filter { $0.label == label && ($0.value as? String)?.contains(value) == true }
        XCTAssertEqual(matches.count, 1, "\(id): expected \(label), \(value), got \(elements.map(\.label))")
    }
}
