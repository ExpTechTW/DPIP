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
