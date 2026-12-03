import ActivityKit
import SwiftUI
import XCTest

@testable import Runner

/// The EEW Live Activity's content state — the §2 string in `d` — and every
/// display rule (notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §2–§3.1),
/// against the catalog's own text.
@available(iOS 16.1, *)
final class EEWContentStateTests: XCTestCase {
    private let origin = Date(timeIntervalSince1970: 1_795_888_105)

    // MARK: - Contract

    func testEpicenterCandidatesPreserveGeographyAndOrder() throws {
        let cases: [[String]] = [
            ["花蓮縣"],
            ["花蓮縣近海", "花蓮近海"],
            ["花蓮縣壽豐鄉近海", "花蓮壽豐近海", "花蓮近海"],
            ["花蓮縣壽豐鄉東南方外海", "花蓮壽豐東南方外海", "花蓮外海"],
            ["花蓮縣東南方外海", "花蓮東南方外海", "花蓮外海"],
            ["臺東縣池上鄉", "臺東池上", "臺東縣"],
            ["台東縣池上鄉", "台東池上", "台東縣"],
            ["臺東縣成功鎮東方近海", "臺東成功東方近海", "臺東近海"],
            ["臺東縣蘭嶼鄉近海", "臺東蘭嶼近海"],
            ["新竹縣五峰鄉", "新竹縣五峰", "新竹縣"],
            ["新竹市東區", "新竹市"],
            ["嘉義縣阿里山鄉", "嘉義縣阿里山", "嘉義縣"],
            ["嘉義市西區", "嘉義市"],
            ["花蓮縣花蓮市", "花蓮縣"],
        ]
        for expected in cases {
            let name = try XCTUnwrap(expected.first)
            let payload = try epicenterPayload(name)
            let candidates = strings.epicenterCandidates(payload)
            XCTAssertEqual(candidates, expected, name)
            XCTAssertEqual(Set(candidates).count, candidates.count, name)
            XCTAssertEqual(strings.epicenter(payload), name)
        }
    }

    func testEpicenterCandidatesPreserveUnsupportedFormatsAndSourceStates() throws {
        let unsupported = [
            "花蓮縣大安區近海", "池上鄉", "花蓮縣秀林鄉東南方 30 公里外海",
            "花蓮縣政府南方 64.9 公里（臺灣東部海域）",
            "花蓮縣壽豐鄉東南方外海（臺灣東部海域）", "南投縣西方外海",
            "臺灣東部海域", "沖繩海槽", "花蓮縣東部外海",
            "花莲县寿丰乡东南方向外海", "Offshore southeast of Shoufeng Township, Hualien County",
            "花蓮県寿豊郷の南東沖", "화롄현 서우펑향 남동쪽 해상",
        ]
        for language in ["zh-Hant", "zh-Hans", "en", "ja", "ko"] {
            let strings = Self.catalogStrings(language)
            for name in unsupported {
                XCTAssertEqual(strings.epicenterCandidates(try epicenterPayload(name)), [name], language)
            }
            let name = "花蓮縣壽豐鄉近海"
            XCTAssertEqual(
                strings.epicenterCandidates(try epicenterPayload(name)),
                [name, "花蓮壽豐近海", "花蓮近海"], language)
            XCTAssertEqual(strings.epicenterCandidates(try epicenterPayload("")), ["—"])
            XCTAssertEqual(strings.epicenterCandidates(try epicenterPayload(name, flags: 4)), ["—"])
            XCTAssertEqual(
                strings.epicenterCandidates(try epicenterPayload(name, magnitude: 1)),
                [strings.lookup("eew.noSource")])
        }
    }

    @MainActor
    func testEpicenterDrawsFirstWholeCandidateAtActualTextWidths() throws {
        let full = "花蓮縣壽豐鄉東南方外海"
        let concise = "花蓮壽豐東南方外海"
        let regional = "花蓮外海"
        let report = EEWActivityReport(
            payload: try epicenterPayload(full), estimate: nil, isStale: false, strings: strings)
        let font = Font.system(size: 15, weight: .semibold)
        func text(_ name: String) -> some View {
            Text(verbatim: name).font(font).lineLimit(1).truncationMode(.tail)
        }
        func ideal(_ name: String) -> CGFloat {
            measured(text(name).fixedSize(), width: 1_000).width
        }

        for (width, expected) in [
            (ideal(full) + 1, full),
            ((ideal(full) + ideal(concise)) / 2, concise),
            ((ideal(concise) + ideal(regional)) / 2, regional),
            (ideal(regional) - 10, regional),
            (200, full), (150, concise), (96, regional), (50, regional),
        ] {
            let actual = try XCTUnwrap(EEWInk.of(EEWEpicenterView(report: report).font(font), width: width))
            let expectedInk = try XCTUnwrap(EEWInk.of(text(expected), width: width))
            XCTAssertTrue(actual.matches(expectedInk), "\(expected) at \(width) pt: \(actual) vs \(expectedInk)")
            XCTAssertLessThanOrEqual(CGFloat(actual.width) / EEWInk.scale, width + 1)
        }
        XCTAssertEqual(report.epicenter, full)
    }

    @MainActor
    func testNoSourceStatusStaysReadableInTheNarrowLockScreenColumn() throws {
        let report = EEWActivityReport(
            payload: try epicenterPayload("花蓮縣壽豐鄉近海", magnitude: 1),
            estimate: nil, isStale: false, strings: strings)
        let width = 320 - 28 - EEWLockScreenView.localColumn - EEWLockScreenView.arrivalColumn
            - 2 * EEWLockScreenView.tableSpacing
        let font = Font.system(size: 15, weight: .semibold)
        let status = Text(verbatim: "無震源參數推定").font(font).lineLimit(1)
        let actual = try XCTUnwrap(EEWInk.of(EEWEpicenterView(report: report).font(font), width: width))
        let whole = try XCTUnwrap(EEWInk.of(status.minimumScaleFactor(0.85), width: width))
        let truncated = try XCTUnwrap(EEWInk.of(status.truncationMode(.tail), width: width))

        XCTAssertFalse(whole.matches(truncated))
        XCTAssertTrue(actual.matches(whole))
    }

    @MainActor
    func testEpicenterKeepsTheSmallFamilyTextBaselineWhenItFits() throws {
        let name = "花蓮縣"
        let report = EEWActivityReport(
            payload: try epicenterPayload(name), estimate: nil, isStale: false, strings: strings)
        let magnitude = try XCTUnwrap(report.magnitude)
        func row<Label: View>(_ label: Label) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                label.font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 0)
                Text(verbatim: magnitude)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .layoutPriority(1)
            }
            .lineLimit(1)
        }
        let reference = try XCTUnwrap(EEWInk.of(row(Text(verbatim: name)), width: 136))
        let actual = try XCTUnwrap(EEWInk.of(row(EEWEpicenterView(report: report)), width: 136))
        XCTAssertTrue(actual.matches(reference), "\(actual) vs \(reference)")
    }

    @MainActor
    func testLongLocalizedEpicentersDrawTheTruncatedSource() throws {
        let cases = [
            ("zh-Hant", "位於花蓮縣政府南方六十四點九公里的臺灣東部海域"),
            ("zh-Hans", "位于花莲县政府南方六十四点九公里的台湾东部海域"),
            ("en", "64.9 km south of Hualien County Government in eastern Taiwan waters"),
            ("ja", "花蓮県庁の南方六十四キロメートルにある台湾東部海域"),
            ("ko", "화롄현청에서 남쪽으로 육십사 킬로미터 떨어진 대만 동부 해역"),
        ]
        let width: CGFloat = 96
        let font = Font.system(size: 12, weight: .semibold)
        for (language, name) in cases {
            let report = EEWActivityReport(
                payload: try epicenterPayload(name), estimate: nil, isStale: false,
                strings: Self.catalogStrings(language))
            let locale = Locale(identifier: language)
            let reference = Text(verbatim: name).font(font).lineLimit(1).truncationMode(.tail)
                .environment(\.locale, locale)
            let actual = try XCTUnwrap(EEWInk.of(
                EEWEpicenterView(report: report).font(font).environment(\.locale, locale), width: width))
            let truncated = try XCTUnwrap(EEWInk.of(reference, width: width))
            let whole = try XCTUnwrap(EEWInk.of(reference.fixedSize()))
            XCTAssertTrue(actual.matches(truncated), language)
            XCTAssertFalse(actual.matches(whole), language)
            XCTAssertEqual(report.epicenter, name, language)
        }
    }

    private func epicenterPayload(_ name: String, flags: Int = 9, magnitude: Int = 6) throws -> EEWPayload {
        try XCTUnwrap(EEWPayload(
            "1|12345|\(flags)|1795888105|23.85|121.62|\(name)|\(magnitude)|15|4|8|2|9", provider: "trem"))
    }

    #if DEBUG
        func testActivityPreviewStatesResolveWithoutTheAppGroup() throws {
            let now = EEWCountdownPreview.now
            let expected: [EEWPresentation.Arrival] = [
                .countdown(now.addingTimeInterval(9)), .countdown(now.addingTimeInterval(59)),
                .countdown(now.addingTimeInterval(60)), .countdown(now.addingTimeInterval(600)),
                .arrived, .unavailable, .cancelled,
            ]
            let states = EEWCountdownPreview.allCases.map(\.state)
            XCTAssertEqual(Set(states).count, expected.count)
            let reports = try states.map { try XCTUnwrap(EEWCountdownPreview.report(for: $0)) }
            XCTAssertEqual(reports.map(\.arrival), expected)
            XCTAssertEqual(reports.map(\.localIsLive), [true, true, true, true, true, false, false])
        }

        func testEpicenterPreviewStatesResolveWithoutTheAppGroup() throws {
            let states = EEWEpicenterPreview.allCases.map(\.state)
            XCTAssertEqual(Set(states).count, states.count)
            let reports = try states.map { try XCTUnwrap(EEWEpicenterPreview.report(for: $0)) }
            let stress = reports[EEWEpicenterPreview.directionalOffshore.rawValue]
            XCTAssertEqual(stress.kind, .emergency)
            XCTAssertTrue(stress.localIsLive)
            XCTAssertEqual(stress.plainReportNumber, "#12347")
            XCTAssertEqual(stress.arrival, .countdown(EEWEpicenterPreview.now.addingTimeInterval(125)))
            XCTAssertEqual(stress.epicenterCandidates, ["花蓮縣壽豐鄉東南方外海", "花蓮壽豐東南方外海", "花蓮外海"])
            XCTAssertTrue(reports[EEWEpicenterPreview.noSource.rawValue].payload.hasNoSource)
            XCTAssertEqual(reports[EEWEpicenterPreview.cancelled.rawValue].arrival, .cancelled)
            XCTAssertNil(reports[EEWEpicenterPreview.missing.rawValue].payload.epicenter)
            let unavailable = reports[EEWEpicenterPreview.unavailable.rawValue]
            XCTAssertEqual(unavailable.arrival, .unavailable)
            XCTAssertEqual(unavailable.epicenter, stress.epicenter)
        }
    #endif

    /// The content state is `{"d": "…"}` and nothing else.
    func testContentStateIsTheStringAlone() throws {
        let state = try JSONDecoder().decode(
            EEWActivityAttributes.ContentState.self, from: Data(#"{"d":"1|3|0|1795888105"}"#.utf8))
        XCTAssertEqual(state.d, "1|3|0|1795888105")
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["d"])
        XCTAssertThrowsError(try JSONDecoder().decode(EEWActivityAttributes.ContentState.self, from: Data("{}".utf8)))
    }

    func testParsesEveryTremField() throws {
        let payload = try XCTUnwrap(EEWPayload("1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5", provider: "trem"))
        XCTAssertEqual(
            payload,
            EEWPayload(
                source: .trem, serial: 3, flags: [.alert, .hasNsspe], origin: origin, latitude: 22.78,
                longitude: 121.38, epicenter: "臺東縣近海", magnitude: 6.2, depthKm: 20, rk: 4, maxIntensity: 5,
                firstAlertSerial: 2, localNsspe: 5))
        XCTAssertTrue(payload.isAlert)
        XCTAssertFalse(payload.isFinal)
        XCTAssertFalse(payload.isCancelled)
    }

    func testParsesEveryCwaField() throws {
        let payload = try XCTUnwrap(EEWPayload("1|2|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|6.4|15|6", provider: "CWA"))
        XCTAssertEqual(
            payload,
            EEWPayload(
                source: .cwa, serial: 2, flags: [.alert, .finalReport], origin: origin, latitude: 23.85,
                longitude: 121.62, epicenter: "花蓮縣壽豐鄉近海", magnitude: 6.4, depthKm: 15, maxIntensity: 6))
        // CWA has no TREM fields, even if a sender appended some.
        let extended = try XCTUnwrap(EEWPayload("1|2|0|1795888105|23.85|121.62|x|6.4|15|6|4|2|5", provider: "cwa"))
        XCTAssertNil(extended.rk)
        XCTAssertNil(extended.firstAlertSerial)
        XCTAssertNil(extended.localNsspe)
    }

    /// Fields 14–15 (TREM) and 11–12 (CWA), 序號 and 同時數 (§2, §9.5): with
    /// two or more quakes at once, 「序號/同時數」 follows the kind (§3, as
    /// trem-monitor does); with one, or none sent, nothing does.
    func testQuakePositionFollowsTheKind() throws {
        func report(_ d: String, _ provider: String = "trem") throws -> EEWActivityReport {
            EEWActivityReport(
                payload: try XCTUnwrap(EEWPayload(d, provider: provider)), estimate: nil, isStale: false, now: origin,
                strings: strings)
        }
        let first = try report("1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5|1|2")
        XCTAssertEqual(first.payload.quakeIndex, 1)
        XCTAssertEqual(first.payload.quakeCount, 2)
        XCTAssertEqual(first.kindLabel, "緊急地震速報 1/2")
        XCTAssertEqual(try report("1|1|0|1795888105|23.95|121.71|x|4.6|10|1|||0|2|2").kindLabel, "地震速報 2/2")
        XCTAssertEqual(try report("1|2|4|1795888105|||||||||0|2|2").kindLabel, "取消報 2/2")
        let cwa = try report("1|2|1|1795888105|23.95|121.71|x|6.6|10|5|2|2", "cwa")
        XCTAssertEqual(cwa.payload.quakeIndex, 2)
        XCTAssertEqual(cwa.kindLabel, "緊急地震速報 2/2")
        XCTAssertNil(cwa.payload.localNsspe)

        // One quake, none sent, or nonsense: the kind alone.
        for d in [
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5|1|1",
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5",
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5||2",
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5|1|",
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5|3|2",
            "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5|0|2",
        ] {
            XCTAssertEqual(try report(d).kindLabel, "緊急地震速報", d)
        }
        XCTAssertEqual(try report("1|2|1|1795888105|23.95|121.71|x|6.6|10|5", "cwa").kindLabel, "緊急地震速報")
        XCTAssertEqual(try report("1|2|1|1795888105|23.95|121.71|x|6.6|10|5|1|1", "cwa").kindLabel, "緊急地震速報")
    }

    /// Empty is "no value", which for an intensity is "not determined" and
    /// never 0; a short string reads its missing fields as empty; extra
    /// fields are ignored; an unknown version is not shown at all.
    func testEmptyMissingAndExtraFields() throws {
        let cancelled = try XCTUnwrap(EEWPayload("1|2|4|1795888105|||||||||0", provider: "trem"))
        XCTAssertNil(cancelled.latitude)
        XCTAssertNil(cancelled.longitude)
        XCTAssertNil(cancelled.epicenter)
        XCTAssertNil(cancelled.magnitude)
        XCTAssertNil(cancelled.depthKm)
        XCTAssertNil(cancelled.rk)
        XCTAssertNil(cancelled.maxIntensity)
        XCTAssertNil(cancelled.firstAlertSerial)
        XCTAssertEqual(cancelled.localNsspe, 0)

        let short = try XCTUnwrap(EEWPayload("1|5", provider: "trem"))
        XCTAssertEqual(short.serial, 5)
        XCTAssertEqual(short.flags, [])
        XCTAssertNil(short.origin)
        XCTAssertNil(short.localNsspe)

        let longer = try XCTUnwrap(EEWPayload("1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0|9|x", provider: "trem"))
        XCTAssertEqual(longer.localNsspe, 0)

        XCTAssertNil(EEWPayload("2|3|0|1795888105", provider: "trem"))
        XCTAssertNil(EEWPayload("", provider: "trem"))
        XCTAssertNil(EEWPayload("|1|0", provider: "cwa"))

        // A field that is not a number is no value, not a crash.
        let garbled = try XCTUnwrap(EEWPayload("1|x|0|y|23.9|nan|e|M|20|a|b", provider: "trem"))
        XCTAssertNil(garbled.serial)
        XCTAssertNil(garbled.origin)
        XCTAssertNil(garbled.longitude)
        XCTAssertNil(garbled.magnitude)
        XCTAssertNil(garbled.rk)
        XCTAssertNil(garbled.maxIntensity)
    }

    func testProviderIsCaseInsensitiveAndDefaultsToCWA() {
        XCTAssertEqual(EEWPayload.Source(provider: "trem"), .trem)
        XCTAssertEqual(EEWPayload.Source(provider: "TREM"), .trem)
        XCTAssertEqual(EEWPayload.Source(provider: "cwa"), .cwa)
        XCTAssertEqual(EEWPayload.Source(provider: ""), .cwa)
        XCTAssertEqual(strings.source(.cwa), "氣象署")
        XCTAssertEqual(strings.source(.trem), "TREM")
    }

    // MARK: - Kind, colour, precision

    func testKindColoursAndTints() throws {
        let cases: [(String, String, UInt32, UInt32, UInt32, String)] = [
            ("trem", "1|3|1|1795888105|1|1|x|5|10|1|4||0", 0xFF0000, 0xFFFFFF, 0x3A0808, "緊急地震速報"),
            ("cwa", "1|3|1|1795888105|1|1|x|5|10|4", 0xFF0000, 0xFFFFFF, 0x3A0808, "緊急地震速報"),
            ("cwa", "1|3|0|1795888105|1|1|x|5|10|4", 0xFFAA00, 0x000000, 0x211B04, "地震速報"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|3|4||0", 0xFFC800, 0x000000, 0x211B04, "地震速報"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|4|4||0", 0xFFC800, 0x000000, 0x211B04, "地震速報"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|2|4||0", 0x003264, 0xFFFFFF, 0x07162A, "地震速報"),
            ("trem", "1|3|0|1795888105|1|1|x|1.0|10|4|4||0", 0x003264, 0xFFFFFF, 0x07162A, "地震速報"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10||4||0", 0x003264, 0xFFFFFF, 0x07162A, "地震速報"),
            ("trem", "1|3|5|1795888105|||||||||0", 0x48484A, 0xE5E5EA, 0x1C1C1E, "取消報"),
            ("cwa", "1|3|4|1795888105||||||", 0x48484A, 0xE5E5EA, 0x1C1C1E, "取消報"),
        ]
        for (provider, d, background, foreground, tint, kind) in cases {
            let payload = try XCTUnwrap(EEWPayload(d, provider: provider))
            let style = EEWPresentation.style(for: payload)
            XCTAssertEqual(style.background.hex, background, d)
            XCTAssertEqual(style.foreground.hex, foreground, d)
            XCTAssertEqual(style.tint(for: .dark).hex, tint, d)
            let lightTints: [UInt32: UInt32] = [
                0x3A0808: 0xFDE8E8, 0x211B04: 0xFFF4D6,
                0x07162A: 0xE6F0FA, 0x1C1C1E: 0xF2F2F7,
            ]
            XCTAssertEqual(style.tint(for: .light).hex, lightTints[tint], d)
            XCTAssertEqual(strings.kind(EEWPresentation.kind(for: payload)), kind, d)
        }
    }

    func testPrecisionHasExactlyThreeKinds() throws {
        let cases: [(String, EEWPresentation.Precision?)] = [
            ("1|1|0|1795888105|1|1|x|5|10|1|4||0", .low),
            ("1|1|0|1795888105|1|1|x|5|10|2|4||0", .low),
            ("1|1|0|1795888105|1|1|x|5|10|3|4||0", .usable),
            ("1|1|0|1795888105|1|1|x|5|10|4|4||0", .usable),
            ("1|1|0|1795888105|1|1|x|1.0|10|4|4||0", .assumed),
            ("1|1|0|1795888105|1|1|x|5|10||4||0", nil),
            ("1|1|0|1795888105|1|1|x|5|10|0|4||0", nil),
            ("1|1|4|1795888105|||||||||0", nil),
        ]
        for (d, expected) in cases {
            XCTAssertEqual(EEWPresentation.precision(for: try XCTUnwrap(EEWPayload(d, provider: "trem"))), expected, d)
        }
        XCTAssertNil(EEWPresentation.precision(for: try XCTUnwrap(EEWPayload("1|1|0|1795888105|1|1|x|5|10|4", provider: "cwa"))))
        XCTAssertEqual(strings.precision(.assumed), "假定震源")
        XCTAssertEqual(strings.precision(.low), "精度低")
        XCTAssertEqual(strings.precision(.usable), "精度可用")
        XCTAssertEqual(EEWPresentation.precisionDot(.usable).hex, 0xFFC800)
        XCTAssertEqual(EEWPresentation.precisionDot(.low).hex, 0x0064C8)
    }

    // MARK: - Intensities

    /// §3: the report's own maximum, as is: empty is 「—」, and 0 is "not
    /// felt", 「0級」 — not the same thing.
    func testMaximumEstimate() throws {
        let cases: [(String, String, String)] = [
            ("trem", "1|3|0|1795888105|1|1|x|5|10|4|4||0", "最大預估 4級"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|4|6||0", "最大預估 5強"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|4|||0", "最大預估 —"),
            ("trem", "1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0", "最大預估 0級"),
            ("trem", "1|3|0|1795888105|1|1|x|5|10|4", "最大預估 —"),
            ("trem", "1|3|4|1795888105|||||||||0", "最大預估 —"),
            ("cwa", "1|3|0|1795888105|1|1|x|5|10|0", "最大預估 0級"),
            ("cwa", "1|3|0|1795888105|1|1|x|5|10|9", "最大預估 7級"),
            ("cwa", "1|3|0|1795888105|1|1|x|5|10|", "最大預估 —"),
        ]
        for (provider, d, expected) in cases {
            let payload = try XCTUnwrap(EEWPayload(d, provider: provider))
            XCTAssertEqual(strings.maxEstimate(EEWPresentation.maxIntensity(for: payload)), expected, d)
        }
    }

    func testLocalIntensityAndRing() throws {
        func local(_ d: String, _ provider: String = "trem", estimate scale: Int?) throws -> (String, Bool) {
            let payload = try XCTUnwrap(EEWPayload(d, provider: provider))
            let estimate = scale.map { EEWLocalShaking.Estimate(scale: $0, intensity: Double($0), sArrivalMs: 5000) }
            return (
                strings.intensity(EEWPresentation.localIntensity(for: payload, estimate: estimate)),
                EEWPresentation.localIsLive(for: payload))
        }
        // TREM: max(estimate, local nsspe); the ring whenever nsspe lists us.
        XCTAssertTrue(try local("1|3|9|1795888105|22.78|121.38|x|6.2|20|4|4|2|5", estimate: 3) == ("5弱", true))
        XCTAssertTrue(try local("1|3|9|1795888105|22.78|121.38|x|6.2|20|4|4|2|2", estimate: 6) == ("5強", true))
        XCTAssertTrue(try local("1|3|0|1795888105|22.78|121.38|x|6.2|20|4|4||0", estimate: 0) == ("0級", false))
        XCTAssertTrue(try local("1|3|0|1795888105|22.78|121.38|x|6.2|20|4|4||0", estimate: nil) == ("—", false))
        XCTAssertTrue(try local("1|3|8|1795888105|22.78|121.38|x|6.2|20|4|4||3", estimate: nil) == ("3級", true))
        // No source parameters: local nsspe alone, and its 0 is "not listed".
        XCTAssertTrue(try local("1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|||3", estimate: 6) == ("3級", true))
        XCTAssertTrue(try local("1|1|0|1795888105|23.99|121.60|花蓮縣|1.0|10|2|||0", estimate: 6) == ("—", false))
        // CWA: the estimate; never a ring.
        XCTAssertTrue(try local("1|2|1|1795888105|23.85|121.62|x|6.4|15|6", "cwa", estimate: 6) == ("5強", false))
        // A cancellation has none.
        XCTAssertTrue(try local("1|2|4|1795888105|||||||||5", estimate: 4) == ("—", false))
        XCTAssertEqual(strings.localLabel(live: true), "所在地・即時")
        XCTAssertEqual(strings.localLabel(live: false), "所在地預估")
    }

    // MARK: - Notes

    /// §3.1: trem-monitor's order, this format's fields, texts verbatim.
    /// "Model" is the app's own estimate for the township (none, or no
    /// source parameters, counts as 0); an empty maximum counts as 0.
    func testNotesFollowTheSpecOrderAndText() throws {
        let cases: [(String, Int?, String?)] = [
            ("1|2|7|1795888105|||||||||0", nil, "剛剛的緊急地震速報已被取消"),
            ("1|6|3|1795888105|1|1|x|7.1|15|4|8|2|0", 7, "請注意今後的資訊。"),
            ("1|4|1|1795888105|1|1|x|7.1|15|4|8|2|0", 7, "緊急地震速報的特別警報，請注意自身安全。"),
            ("1|4|2|1795888105|1|1|x|5|15|4|7||0", 3, "緊急地震速報的特別警報，請注意自身安全。"),
            ("1|2|9|1795888105|1|1|x|6.2|20|4|6|2|5", 3, "緊急地震速報已發布，請警惕強烈震動。"),
            // ④: the township's nsspe above the app's estimate for it.
            ("1|3|9|1795888105|1|1|x|6.2|20|4|5|2|5", 3, "因檢測到較大的加速度，故預估震度 5弱。"),
            ("1|3|9|1795888105|1|1|x|6.2|20|4|5|2|5", nil, "因檢測到較大的加速度，故預估震度 5弱。"),
            ("1|1|8|1795888105|1|1|x|1.0|10|2|3||3", 6, "因檢測到較大的加速度，故預估震度 3級。"),
            // ⑤ once the estimate reaches the nsspe level.
            ("1|3|9|1795888105|1|1|x|6.2|20|4|5|2|5", 5, "根據即時數據，直接估算的預估震度。"),
            ("1|3|8|1795888105|1|1|x|5|20|4|5||0", 3, "根據即時數據，直接估算的預估震度。"),
            ("1|3|0|1795888105|1|1|x|5|20|1|3||0", 3, "根據即時數據，直接估算的預估震度。"),
            ("1|1|0|1795888105|1|1|x|4.6|10|1|||0", 3, "僅使用了有限數量的觀測點，地震震央的精度可能較低。"),
            ("1|1|0|1795888105|1|1|x|4.6|10|2|0||0", 3, "僅使用了有限數量的觀測點，地震震央的精度可能較低。"),
            ("1|3|1|1795888105|1|1|x|5|20|4|5|2|0", 4, "緊急地震速報已發布，請警惕強烈震動。"),
            ("1|3|1|1795888105|1|1|x|5|20|4|5||0", 4, "緊急地震速報已發布，請警惕強烈震動。"),
            ("1|3|0|1795888105|1|1|x|5|20|4|5||0", 4, nil),
            ("1|3|2|1795888105|1|1|x|5|20|4|5||0", 4, nil),
            // ③ needs the serial itself: no serial, no match.
            ("1||1|1795888105|1|1|x|5|20|4|5||0", 4, "緊急地震速報已發布，請警惕強烈震動。"),
            ("1||0|1795888105|1|1|x|5|20|4|5||0", 4, nil),
        ]
        for (d, scale, expected) in cases {
            let payload = try XCTUnwrap(EEWPayload(d, provider: "trem"))
            let estimate = scale.map { EEWLocalShaking.Estimate(scale: $0, intensity: Double($0), sArrivalMs: 5000) }
            XCTAssertEqual(
                EEWPresentation.note(for: payload, estimate: estimate).map(strings.note), expected,
                "\(d) estimate \(String(describing: scale))")
        }
    }

    func testCwaHasNoNoteAndNoDisclaimer() throws {
        let cwa = try XCTUnwrap(EEWPayload("1|2|5|1795888105|1|1|x|7.1|15|9", provider: "cwa"))
        XCTAssertNil(EEWPresentation.note(for: cwa, estimate: nil))
        XCTAssertFalse(EEWPresentation.showsDisclaimer(cwa))
        XCTAssertTrue(EEWPresentation.showsDisclaimer(try XCTUnwrap(EEWPayload("1|1", provider: "trem"))))
        XCTAssertEqual(strings.disclaimer, "最終結果應以氣象署發布之內容為準")
    }

    // MARK: - Text

    func testReportNumbersAndPlaceholders() throws {
        func text(_ d: String) throws -> [String?] {
            let payload = try XCTUnwrap(EEWPayload(d, provider: "trem"))
            return [
                strings.reportNumber(payload), strings.epicenter(payload), strings.magnitude(payload),
                strings.depth(payload), EEWStrings.originTime(payload.origin),
            ]
        }
        XCTAssertEqual(try text("1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0"),
                       ["#3", "花蓮縣近海", "M5.8", "20 km", "01:48:25"])
        XCTAssertEqual(try text("1|6|3|1795888105|23.85|121.62|x|7.1|15|4|8|2|0")[0], "#6(最終)")
        XCTAssertEqual(try text("1|2|6|1795888105|||||||||0"), ["#2(取消)", "—", nil, nil, "01:48:25"])
        // TREM's placeholder magnitude, depth and epicenter do not describe a source.
        XCTAssertEqual(try text("1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|||3"),
                       ["#1", "無震源參數推定", nil, nil, "01:48:25"])
        XCTAssertEqual(try text("1"), ["#—", "—", nil, nil, "—"])
        XCTAssertEqual(try text("1|3|0|1795888105|23.95|121.71|花蓮縣近海||0|4|4||0"),
                       ["#3", "花蓮縣近海", nil, "0 km", "01:48:25"])
        XCTAssertEqual(try text("1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8||4|4||0"),
                       ["#3", "花蓮縣近海", "M5.8", nil, "01:48:25"])
    }

    func testIntensityText() {
        XCTAssertEqual((0...9).map { strings.intensity($0) }, ["0級", "1級", "2級", "3級", "4級", "5弱", "5強", "6弱", "6強", "7級"])
        XCTAssertEqual(strings.intensity(nil), "—")
        XCTAssertEqual(
            (0...9).map { strings.compactIntensity($0) }, ["0", "1", "2", "3", "4", "5弱", "5強", "6弱", "6強", "7"])
        let english = Self.catalogStrings("en")
        XCTAssertEqual((0...9).map { english.intensity($0) }, ["0", "1", "2", "3", "4", "5−", "5+", "6−", "6+", "7"])
        XCTAssertEqual(english.spokenIntensity(5), "Level 5 weak")
        XCTAssertEqual(english.spokenIntensity(nil), "Not determined")
        XCTAssertTrue(EEWIntensityBlock.split("5弱") == ("", "5", "弱"))
        XCTAssertTrue(EEWIntensityBlock.split("Level 5") == ("Level ", "5", ""))
        XCTAssertTrue(EEWIntensityBlock.split("—") == ("", "—", ""))
    }

    // MARK: - Arrival

    /// 抵達 on the server's stale-date or once the widget's own arrival has
    /// passed; 未提供 without an epicentre or source parameters, stale or not;
    /// 取消 for a cancellation.
    func testArrival() throws {
        let estimate = EEWLocalShaking.Estimate(scale: 4, intensity: 4, sArrivalMs: 6581)
        let arrival = origin.addingTimeInterval(6.581)
        func slot(_ d: String, estimate: EEWLocalShaking.Estimate?, stale: Bool, at now: Date) throws
            -> EEWPresentation.Arrival {
            EEWPresentation.arrival(
                for: try XCTUnwrap(EEWPayload(d, provider: "trem")), estimate: estimate, isStale: stale, now: now)
        }
        let usable = "1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0"
        XCTAssertEqual(try slot(usable, estimate: estimate, stale: false, at: origin), .countdown(arrival))
        XCTAssertEqual(try slot(usable, estimate: estimate, stale: false, at: arrival.addingTimeInterval(-0.001)),
                       .countdown(arrival))
        XCTAssertEqual(try slot(usable, estimate: estimate, stale: false, at: arrival), .arrived)
        XCTAssertEqual(try slot(usable, estimate: estimate, stale: true, at: origin), .arrived)
        // No table or observer: nothing to count down to, but the server's
        // stale-date still means the wave has reached this township.
        XCTAssertEqual(try slot(usable, estimate: nil, stale: false, at: origin), .unavailable)
        XCTAssertEqual(try slot(usable, estimate: nil, stale: true, at: origin), .arrived)
        // No epicentre, or no source parameters: 未提供 whatever the stale-date.
        for d in ["1|3|0|1795888105|||x|5.8|20|4|4||0", "1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|||3"] {
            XCTAssertEqual(try slot(d, estimate: estimate, stale: true, at: arrival), .unavailable, d)
        }
        XCTAssertEqual(try slot("1|2|4|1795888105|||||||||0", estimate: nil, stale: true, at: origin), .cancelled)
        // A final report counts down like any other: the sender keeps the
        // activity up after it and redraws it at the arrival (§9.8).
        let final = "1|6|2|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0"
        XCTAssertEqual(try slot(final, estimate: estimate, stale: false, at: origin), .countdown(arrival))
        XCTAssertEqual(try slot(final, estimate: estimate, stale: false, at: arrival), .arrived)
        XCTAssertEqual(try slot(final, estimate: estimate, stale: true, at: origin), .arrived)
        XCTAssertEqual(strings.slot(.arrived), "抵達")
        XCTAssertEqual(strings.slot(.unavailable), "未提供")
        XCTAssertEqual(strings.slot(.cancelled), "取消")
        XCTAssertNil(strings.slot(.countdown(arrival)))
        XCTAssertEqual(strings.arrivalLabel(.arrived), "震波")
        XCTAssertEqual(strings.arrivalLabel(.countdown(arrival)), "震波預計抵達")
    }

    /// The safety net for a missed `end`: only a readable report long past
    /// its origin is ended.
    func testJanitorEndsOnlyLongPastReports() {
        let state = Runner.EEWActivityAttributes.ContentState(d: "1|3|0|1795888105|23.95|121.71|x|5.8|20|4|4||0")
        let lifetime = Runner.EEWLiveActivityJanitor.lifetime
        XCTAssertFalse(Runner.EEWLiveActivityJanitor.isExpired(state, provider: "trem", now: origin.addingTimeInterval(lifetime)))
        XCTAssertTrue(Runner.EEWLiveActivityJanitor.isExpired(state, provider: "trem", now: origin.addingTimeInterval(lifetime + 1)))
        XCTAssertFalse(Runner.EEWLiveActivityJanitor.isExpired(.init(d: "2|3|0|1"), provider: "trem", now: .distantFuture))
        XCTAssertFalse(Runner.EEWLiveActivityJanitor.isExpired(.init(d: "1|3|0|"), provider: "trem", now: .distantFuture))
    }

    /// Only a card still live — the server's `end` never came — is the
    /// janitor's. One that has ended is the user's to see and to clear, so a
    /// long-past report on an ended or dismissed card is left exactly as it is.
    func testJanitorEndsOnlyLiveCardsLongPastTheirReport() {
        let state = Runner.EEWActivityAttributes.ContentState(d: "1|3|0|1795888105|23.95|121.71|x|5.8|20|4|4||0")
        let janitor = Runner.EEWLiveActivityJanitor.self
        let late = origin.addingTimeInterval(janitor.lifetime + 60)

        XCTAssertEqual(
            janitor.verdict(.active, content: state, provider: "trem", now: late),
            .end(age: janitor.lifetime + 60))
        if #available(iOS 16.2, *) {
            XCTAssertEqual(
                janitor.verdict(.stale, content: state, provider: "trem", now: late),
                .end(age: janitor.lifetime + 60))
        }
        XCTAssertEqual(janitor.verdict(.ended, content: state, provider: "trem", now: late), .leave)
        XCTAssertEqual(janitor.verdict(.dismissed, content: state, provider: "trem", now: late), .leave)
        if #available(iOS 26.0, *) {
            XCTAssertEqual(janitor.verdict(.pending, content: state, provider: "trem", now: late), .leave)
        }

        // Live but within its lifetime: the event may still be going.
        XCTAssertEqual(
            janitor.verdict(.active, content: state, provider: "trem", now: origin.addingTimeInterval(janitor.lifetime)),
            .leave)
        // Live with a report this build cannot read: logged, left alone.
        XCTAssertEqual(
            janitor.verdict(.active, content: .init(d: "1|3|0|"), provider: "trem", now: .distantFuture),
            .unreadable)
        // An ended card is not even read.
        XCTAssertEqual(
            janitor.verdict(.ended, content: .init(d: "1|3|0|"), provider: "trem", now: .distantFuture),
            .leave)
    }

    /// A card the janitor ends stays on the Lock Screen until the user clears
    /// it — the system's default, four hours at most — like one the server
    /// ends. Never taken away at once.
    func testJanitorEndsWithTheDefaultDismissal() {
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.dismissal, .default)
        XCTAssertNotEqual(Runner.EEWLiveActivityJanitor.dismissal, .immediate)
    }

    // MARK: - Janitor: the card cap

    private typealias Card = Runner.EEWLiveActivityJanitor.Card

    private func card(_ id: String, _ state: ActivityState, minute: Int?) -> Card {
        Card(id: id, state: state, origin: minute.map { origin.addingTimeInterval(TimeInterval($0) * 60) })
    }

    /// Six ended cards: the two oldest go, the newest four stay.
    func testCapKeepsTheNewestFourEndedCards() {
        let cards = [5, 1, 6, 2, 4, 3].map { (minute: Int) in card("e\(minute)", .ended, minute: minute) }
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.maxCards, 4)
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(cards), ["e1", "e2"])
    }

    /// Live cards count toward the cap, so they push the oldest ended out.
    func testCapCountsLiveCardsButRemovesOnlyEndedOnes() {
        let cards = [
            card("a1", .active, minute: 1), card("a2", .active, minute: 2), card("a3", .active, minute: 3),
            card("e7", .ended, minute: 7), card("e5", .ended, minute: 5), card("e6", .ended, minute: 6),
        ]
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(cards), ["e5", "e6"])
    }

    /// Never a live card, however many: those are the leftover rule's alone.
    func testCapNeverRemovesALiveCard() {
        let active = (1...5).map { (minute: Int) in card("a\(minute)", .active, minute: minute) }
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(active), [])

        var mixed = [card("a1", .active, minute: 1), card("a2", .active, minute: 2),
                     card("a3", .active, minute: 3), card("e9", .ended, minute: 9)]
        if #available(iOS 16.2, *) {
            mixed += [card("s1", .stale, minute: 0), card("s2", .stale, minute: 0)]
            // Six counted, one ended: only that one can go.
            XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(mixed), ["e9"])
        }
    }

    /// An ended card whose `d` cannot be read is the first to go.
    func testCapRemovesAnUnreadableEndedCardFirst() {
        let cards = [1, 2, 3, 4].map { (minute: Int) in card("e\(minute)", .ended, minute: minute) } + [card("bad", .ended, minute: nil)]
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(cards), ["bad"])
    }

    /// A plain launch runs only the leftover rule, which never touches an
    /// ended card: however many there are, none is removed.
    func testAPlainLaunchRemovesNoEndedCard() {
        let janitor = Runner.EEWLiveActivityJanitor.self
        let late = origin.addingTimeInterval(janitor.lifetime + 3600)
        for minute in 0..<8 {
            let state = Runner.EEWActivityAttributes.ContentState(
                d: "1|3|0|\(1_795_888_105 + minute * 60)|23.95|121.71|x|5.8|20|4|4||0")
            XCTAssertEqual(janitor.verdict(.ended, content: state, provider: "trem", now: late), .leave)
        }
    }

    /// Room is made for a card push-to-start created, not for one that was
    /// already there when the app started watching, nor for a scenario the
    /// app requested itself (it made room before asking).
    func testOnlyAPushStartedCardMakesRoom() {
        let janitor = Runner.EEWLiveActivityJanitor.self
        XCTAssertTrue(janitor.isPushStarted(id: "new", eventId: "1150000123", known: ["old"]))
        XCTAssertFalse(janitor.isPushStarted(id: "old", eventId: "1150000123", known: ["old"]))
        XCTAssertFalse(janitor.isPushStarted(id: "new", eventId: "test-tremFinal-1", known: []))
    }

    /// A dismissed card holds no slot and is not counted.
    func testCapDoesNotCountDismissedCards() {
        let cards = (1...4).map { (minute: Int) in card("e\(minute)", .ended, minute: minute) }
            + [card("d1", .dismissed, minute: 0), card("d2", .dismissed, minute: 0)]
        XCTAssertEqual(Runner.EEWLiveActivityJanitor.overflow(cards), [])
    }

    /// The age the janitor logs is the one it decided by: seconds since the
    /// report's origin, or nil for a report it leaves alone.
    func testJanitorAgeIsSecondsSinceTheOrigin() throws {
        let state = Runner.EEWActivityAttributes.ContentState(d: "1|3|0|1795888105|23.95|121.71|x|5.8|20|4|4||0")
        let age = try XCTUnwrap(Runner.EEWLiveActivityJanitor.age(state, provider: "trem", now: origin.addingTimeInterval(35)))
        XCTAssertEqual(age, 35, accuracy: 0.001)
        XCTAssertNil(Runner.EEWLiveActivityJanitor.age(.init(d: "1|3|0|"), provider: "trem", now: origin))
    }

    // MARK: - Layout

    /// Every kind of report the layouts must hold, at its widest.
    private var layoutScenarios: [(String, String, Int?)] {
        [
            ("cwa", "1|2|0|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5", 4),
            ("cwa", "1|123|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|9", 9),
            ("trem", "1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0", 4),
            ("trem", "1|1|0|1795888105|23.95|121.71|花蓮縣近海|4.6|10|1|||0", 3),
            ("trem", "1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|||3", nil),
            ("trem", "1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|4|2|5", 3),
            ("trem", "1|6|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0", 7),
            ("trem", "1|2|4|1795888105|||||||||0", nil),
            ("trem", "1|123|11|1795888105|23.85|121.62|\(String(repeating: "花蓮縣壽豐鄉東南方外海", count: 3))|7.1|120|4|9|2|9", 9),
            ("trem", "1|12345|9|1795888105|23.85|121.62|花蓮縣壽豐鄉東南方外海|7.1|120|4|9|2|9", 9),
            // Two quakes at once: 「1/2」, 「2/2」 after the kind.
            ("trem", "1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5|1|2", 3),
            ("trem", "1|12|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0|2|2", 7),
            ("trem", "1|123|11|1795888105|23.85|121.62|\(String(repeating: "花蓮縣壽豐鄉東南方外海", count: 3))|7.1|120|2|9|2|9|2|2", 9),
            ("cwa", "1|12|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5|2|2", 4),
            ("trem", "1|2|4|1795888105|||||||||0|1|2", nil),
        ]
    }

    private func reports(_ strings: EEWStrings, stale: Bool) throws -> [EEWActivityReport] {
        try layoutScenarios.map { provider, d, scale in
            let payload = try XCTUnwrap(EEWPayload(d, provider: provider))
            // 9:59, the widest countdown the slot is sized for.
            let estimate = scale.map { EEWLocalShaking.Estimate(scale: $0, intensity: Double($0), sArrivalMs: 599_000) }
            return EEWActivityReport(payload: payload, estimate: estimate, isStale: stale, now: origin, strings: strings)
        }
    }

    /// iOS cuts a Lock Screen Live Activity off at 160 pt. Every scenario, in
    /// every language, at the narrowest and widest phones.
    @MainActor
    func testLockScreenStaysWithinTheSystemHeight() throws {
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            for stale in [false, true] {
                for report in try reports(Self.catalogStrings(language), stale: stale) {
                    for width in [320.0, 375, 430] {
                        let size = measured(EEWLockScreenView(report: report), width: width)
                        XCTAssertLessThanOrEqual(size.height, 160, "\(language) \(report.payload) width=\(width)")
                        XCTAssertLessThanOrEqual(size.width, width + 0.5, "\(language) width=\(width)")
                    }
                }
            }
        }
    }

    @MainActor
    func testCancellationTitleFitsNarrowLockScreenInEveryLanguage() {
        let titleWidth: CGFloat = 320 - 2 * 14
        // The one-line cancellation headline starts at 22 pt and can shrink to 85%.
        // Compare its whole text to the available width so an ellipsis cannot pass.
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let title = Self.catalogStrings(language).cancelledTitle
            let whole = Text(verbatim: title).font(.system(size: 22 * 0.85, weight: .bold)).fixedSize()
            XCTAssertLessThanOrEqual(measured(whole, width: 2_000).width, titleWidth, "\(language): \(title)")
        }
    }

    /// A TREM card keeps its note line even without a note, so the disclaimer
    /// never moves; a CWA card has neither line.
    @MainActor
    func testTremCardHeightDoesNotDependOnTheNote() throws {
        func report(_ provider: String, _ d: String) throws -> EEWActivityReport {
            EEWActivityReport(
                payload: try XCTUnwrap(EEWPayload(d, provider: provider)), estimate: nil, isStale: false, now: origin,
                strings: strings)
        }
        let withNote = try report("trem", "1|1|0|1795888105|23.95|121.71|x|4.6|10|1|||0")
        let withoutNote = try report("trem", "1|3|0|1795888105|23.95|121.71|x|5.8|20|4|4||0")
        XCTAssertNotNil(withNote.noteText)
        XCTAssertNil(withoutNote.noteText)
        XCTAssertEqual(
            measured(EEWLockScreenView(report: withNote), width: 375).height,
            measured(EEWLockScreenView(report: withoutNote), width: 375).height, accuracy: 0.5)
        let cwa = try report("cwa", "1|3|0|1795888105|23.95|121.71|x|5.8|20|4")
        XCTAssertLessThan(
            measured(EEWLockScreenView(report: cwa), width: 375).height,
            measured(EEWLockScreenView(report: withNote), width: 375).height)
    }

    /// No active report's title row is ever cut, 「1/2」 included. Each row's last fallback
    /// fits whole, with room to spare — the Lock Screen's at the narrowest
    /// card, the watch's in the Smart Stack, the expanded Island's bottom row
    /// at the narrowest Island — so the fitting never has to truncate. Every
    /// scenario, in every language.
    @MainActor
    func testTitleRowsAreNeverCut() throws {
        func ideal<V: View>(_ view: V) -> CGFloat { measured(view.fixedSize(), width: 2_000).width }
        // Text is wider on some runtimes than others (CJK is ~0.7 pt wider
        // on iOS 26.5 than on 27 in this row) and on real devices: the
        // fallbacks keep this much spare.
        let spare: CGFloat = 4
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            for report in try reports(Self.catalogStrings(language), stale: false) where report.kind != .cancelled {
                let label = "\(language) \(report.kindLabel) \(report.reportNumber)"
                // The Lock Screen card is 14 pt in from each side.
                let lockFallback: EEWLockScreenTitle.Variant =
                    report.precision == .low || report.precision == .assumed ? .confidenceText : .precisionDot
                let lockScreen = ideal(EEWLockScreenTitle(report: report, variant: lockFallback))
                XCTAssertLessThanOrEqual(lockScreen, 320 - 28 - spare, label)
                // The 152 pt watch card is 8 pt in from each side; the report
                // number, at least without its (最終), stays.
                XCTAssertLessThanOrEqual(ideal(EEWWatchTitle(report: report, variant: .plainNumber)), 136 - spare, label)
                // The expanded Island's bottom row, inset from the Island's
                // margin on both sides by the view itself.
                let bottom = ideal(EEWIslandExpandedBottom(report: report, variant: .withoutSource))
                for width in [350.0, 371, 390] {
                    XCTAssertLessThanOrEqual(
                        bottom, width - 2 * EEWIslandExpandedLayout.margin - spare, "\(label) width=\(width)")
                }
            }
        }
        // 「1/2」 itself is shown wherever the kind is: it survives every
        // fallback.
        let report = try XCTUnwrap(reports(strings, stale: false).first { $0.payload.quakePosition != nil })
        XCTAssertTrue(report.kindLabel.hasSuffix(" 1/2"))
    }

    @MainActor
    func testLockScreenFitsEmergencyFinalAndCriticalConfidenceAtReferenceWidth() throws {
        let width: CGFloat = 320
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            for magnitude in ["1.0", "6.1"] {
                let payload = try XCTUnwrap(EEWPayload(
                    "1|1234567890|11|1795888105|23.85|121.62|花蓮縣近海|\(magnitude)|10|2|6|2|5|2|2",
                    provider: "trem"))
                let report = EEWActivityReport(
                    payload: payload, estimate: nil, isStale: false, now: origin, strings: Self.catalogStrings(language))
                let card = measured(EEWLockScreenView(report: report), width: width)
                let label = "\(language), magnitude \(magnitude)"
                XCTAssertLessThanOrEqual(card.width, width + 0.5, label)
                XCTAssertLessThanOrEqual(card.height, 160, label)
            }
        }
    }

    /// Apple's Live Activities HIG lists 152 × 69.5 pt for the 40 mm Smart
    /// Stack and three CarPlay sizes. Include the largest Smart Stack too.
    /// Draw into a larger canvas so the live ring can actually cross the card
    /// boundary and be detected if the view does not reserve room for it.
    @MainActor
    func testSmallFamilyFitsSmartStackAndCarPlay() throws {
        let surround: CGFloat = 8
        let scale: CGFloat = 2
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = Self.catalogStrings(language)
            for report in try reports(strings, stale: false) + reports(strings, stale: true) {
                for (width, height) in [(152.0, 69.5), (198.0, 81.5), (170, 78), (240, 78), (240, 100)] {
                    let label = "\(width) pt, \(language), \(report.arrival), live=\(report.localIsLive)"
                    try autoreleasepool {
                        let card = EEWWatchView(report: report)
                            .environment(\.locale, Locale(identifier: language))
                            .environment(\.colorScheme, .dark)
                        let size = measured(card, width: width)
                        XCTAssertLessThanOrEqual(size.width, width + 0.5, label)
                        XCTAssertLessThanOrEqual(size.height, height, label)

                        let renderer = ImageRenderer(
                            content: card.frame(width: width, height: height).padding(surround))
                        renderer.scale = scale
                        let image = try XCTUnwrap(renderer.cgImage, label)
                        let outside = try Self.pixelsOutside(
                            image, scale: scale, inset: surround + 1, radius: 8, tolerance: 0.5)
                        XCTAssertTrue(outside.isEmpty, "\(label): \(outside.count) px outside the card's margin")
                    }
                }
            }
        }
    }

    /// Compare the ink in the actual watch card to complete countdown text.
    /// At the fractional rollover the timer rounds 599.9 seconds up to 10:00.
    @MainActor
    func testWatchKeepsWholeCountdownDigits() throws {
        guard #available(iOS 18.0, *) else { throw XCTSkip("The seconds countdown needs iOS 18") }
        let origin = Date(timeIntervalSince1970: 5_000_000_000)
        let payload = try XCTUnwrap(EEWPayload(
            "1|123|11|5000000000|22.78|121.38|花蓮縣壽豐鄉東南方外海（臺灣東部海域）|6.2|20|4|5|2|8", provider: "trem"))
        let width: CGFloat = 152
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = Self.catalogStrings(language)
            let locale = Locale(identifier: language)
            for (milliseconds, text, unit) in [
                (9_000, "9", strings.secondsUnit), (59_000, "59", strings.secondsUnit),
                (60_000, "1:00", nil), (599_900, "10:00", nil), (600_000, "10:00", nil),
            ] {
                let report = EEWActivityReport(
                    payload: payload, estimate: .init(scale: 4, intensity: 4, sArrivalMs: milliseconds),
                    isStale: false, now: origin, strings: strings)
                let card = EEWWatchView(report: report)
                    .environment(\.locale, locale)
                    .environment(\.eewCountdownFrozenAt, milliseconds < 60_000 ? origin : nil)
                    .frame(width: width)
                let tile = EEWIntensityBlock.Metrics.watch
                let rowHeight = tile.side + 2 * (tile.ringGap + tile.ringWidth)
                let cardHeight = measured(card, width: width).height
                let matches = try [EEWCountdown.Metrics.watch, .watch.scaled(0.85)].contains { metrics in
                    let expected = try XCTUnwrap(EEWInk.of(
                        EEWCountdownReference(text: text, unit: unit, metrics: metrics)
                            .environment(\.locale, locale)))
                    // Only the trailing value. Leave room for the last glyph's
                    // bearing while excluding the caption and the magnitude.
                    let inkWidth = CGFloat(expected.width) / EEWInk.scale
                    let crop = CGRect(
                        x: width - 8 - inkWidth - 2.5, y: cardHeight - rowHeight - 1,
                        width: inkWidth + 3, height: rowHeight)
                    return try EEWInk.of(card, crop: crop)?.matches(expected) == true
                }
                XCTAssertTrue(matches, "\(language): the full countdown \(text) must fit")
            }
        }
    }

    /// HIG: content in the expanded Island stays inside a margin concentric
    /// with its outer edge, so nothing pokes into the rounded corners. Every
    /// scenario, rendered as the expanded regions lay out, at Island widths
    /// from the smallest Dynamic Island phone to the largest, in the Island's
    /// own corner radius: no drawn pixel outside the concentric inner shape.
    @MainActor
    func testExpandedIslandKeepsClearOfItsCorners() throws {
        let margin = EEWIslandExpandedLayout.margin
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            for report in try reports(Self.catalogStrings(language), stale: false)
                + reports(Self.catalogStrings(language), stale: true) {
                for width in [350.0, 371, 390] {
                    let island = Self.expandedIsland(report, width: width)
                    let renderer = ImageRenderer(content: island)
                    renderer.scale = 3
                    let image = try XCTUnwrap(renderer.cgImage)
                    let size = CGSize(width: CGFloat(image.width) / 3, height: CGFloat(image.height) / 3)
                    XCTAssertEqual(size.width, width, accuracy: 0.5)
                    let poking = try Self.pixelsOutside(
                        image, scale: 3, inset: margin, radius: Self.islandRadius - margin, tolerance: 1)
                    XCTAssertTrue(
                        poking.isEmpty,
                        "\(language) \(report.payload) width=\(width): \(poking.count) px outside, first \(poking.prefix(3))")
                }
            }
        }
    }

    @MainActor
    func testCompactArrivalStatesRenderWithinTheRegion() throws {
        let now = Date(timeIntervalSince1970: 5_000_000_000)
        let live = try XCTUnwrap(EEWPayload(
            "1|3|9|5000000000|22.78|121.38|臺東縣近海|6.2|20|4|5|2|8", provider: "trem"))
        let cancelled = try XCTUnwrap(EEWPayload("1|2|4|5000000000|||||||||0", provider: "trem"))
        let estimate = EEWLocalShaking.Estimate(scale: 4, intensity: 4, sArrivalMs: 83_000)
        let scenarios: [(EEWPayload, EEWLocalShaking.Estimate?, Bool, EEWPresentation.Arrival)] = [
            (live, estimate, false, .countdown(now.addingTimeInterval(83))),
            (live, estimate, true, .arrived),
            (live, nil, false, .unavailable),
            (cancelled, nil, false, .cancelled),
        ]
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = Self.catalogStrings(language)
            for (payload, estimate, stale, arrival) in scenarios {
                let report = EEWActivityReport(
                    payload: payload, estimate: estimate, isStale: stale, now: now, strings: strings)
                XCTAssertEqual(report.arrival, arrival)
                let leading = EEWIslandCompactLeading(report: report)
                let trailing = EEWIslandCompactTrailing(report: report)
                for (width, height) in [(52.33, 36.67), (62.33, 36.67), (28, 28)] {
                    let limited = width == 28
                    let message = "\(language), \(arrival), \(width) pt"
                    func renderedInk<V: View>(_ view: V) throws -> EEWInk? {
                        if arrival == .cancelled {
                            // Paint every frame before measuring an empty candidate. ImageRenderer can
                            // otherwise return pixels from the previous draw when this view draws nothing.
                            return try EEWInk.of(view.background(.black).luminanceToAlpha())
                        }
                        return try EEWInk.of(view)
                    }
                    func checkedInk<V: View>(_ view: V) throws -> EEWInk? {
                        let region = view
                            .frame(width: width, height: height)
                            .environment(\.locale, Locale(identifier: language))
                            .environment(\.colorScheme, .dark)
                            .environment(\.eewCountdownFrozenAt, now)
                        let full = try renderedInk(region.padding(4))
                        let clipped = limited
                            ? try renderedInk(region.clipShape(Circle()).padding(4))
                            : try renderedInk(region.clipped().padding(4))
                        XCTAssertEqual(clipped?.pixels, full?.pixels, message)
                        return full
                    }
                    let leadingInk = try checkedInk(leading)
                    let trailingInk = try checkedInk(trailing)
                    if arrival == .cancelled {
                        let symbol = try XCTUnwrap(checkedInk(EEWIslandArrivalSymbol(report: report)), message)
                        XCTAssertTrue(leadingInk?.matches(symbol) == true, message)
                        let label = try XCTUnwrap(strings.slot(.cancelled))
                        if limited && language == "en" {
                            XCTAssertNil(trailingInk, message)
                        } else {
                            let matches = try [13.0, 10.4, 10].contains { size in
                                let text = Text(verbatim: label).font(.system(size: size, weight: .bold)).fixedSize()
                                let reference = try XCTUnwrap(renderedInk(text
                                    .frame(width: width, height: height)
                                    .environment(\.locale, Locale(identifier: language))
                                    .environment(\.colorScheme, .dark)
                                    .padding(4)), message)
                                return trailingInk?.matches(reference) == true
                            }
                            XCTAssertTrue(matches, "\(message): \(String(describing: trailingInk))")
                        }
                        if limited {
                            XCTAssertNil(try checkedInk(trailing.presentation(limitedInWidth: true)), message)
                        }
                    } else {
                        XCTAssertNotNil(leadingInk, message)
                        XCTAssertNotNil(trailingInk, message)
                    }
                }
            }
        }
    }

    @MainActor
    func testMinimalArrivalStatesFitTheCircle() throws {
        let now = Date(timeIntervalSince1970: 5_000_000_000)
        let live = try XCTUnwrap(EEWPayload(
            "1|123|11|5000000000|22.78|121.38|臺東縣近海|6.2|20|4|5|2|8", provider: "trem"))
        let cwa = try XCTUnwrap(EEWPayload("1|3|0|5000000000|22.78|121.38|臺東縣近海|6.2|20|4", provider: "cwa"))
        let cancelled = try XCTUnwrap(EEWPayload("1|2|4|5000000000|||||||||0", provider: "trem"))
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = Self.catalogStrings(language)
            let locale = Locale(identifier: language)
            let reports = [9, 59, 60, 600].map { seconds in
                EEWActivityReport(
                    payload: live, estimate: .init(scale: 4, intensity: 4, sArrivalMs: seconds * 1000),
                    isStale: false, now: now, strings: strings)
            } + [
                EEWActivityReport(payload: cwa, estimate: .init(scale: 4, intensity: 4, sArrivalMs: 9_000),
                                  isStale: false, now: now, strings: strings),
                EEWActivityReport(payload: live, estimate: .init(scale: 4, intensity: 4, sArrivalMs: 9_000),
                                  isStale: true, now: now, strings: strings),
                EEWActivityReport(payload: live, estimate: nil, isStale: false, now: now, strings: strings),
                EEWActivityReport(payload: cwa, estimate: nil, isStale: false, now: now, strings: strings),
                EEWActivityReport(payload: cancelled, estimate: nil, isStale: false, now: now, strings: strings),
            ]
            for report in reports {
                for (width, height, limited) in [
                    (28.0, 28.0, true), (28, 28, false), (36.67, 36.67, false), (45, 36.67, false),
                ] {
                    let message = "\(language), \(report.arrival), \(width) × \(height) pt, limited=\(limited)"
                    let region = EEWIslandMinimal(report: report).presentation(limitedInWidth: limited)
                        .environment(\.colorScheme, .dark)
                        .environment(\.locale, locale)
                        .environment(\.eewCountdownFrozenAt, now)
                        .frame(width: width, height: height)
                    let full = try XCTUnwrap(EEWInk.of(region.padding(4)), message)
                    let clipped = try XCTUnwrap(EEWInk.of(region.clipShape(Capsule()).padding(4)), message)
                    XCTAssertEqual(full.left, clipped.left, message)
                    XCTAssertEqual(full.top, clipped.top, message)
                    XCTAssertEqual(full.width, clipped.width, message)
                    XCTAssertEqual(full.height, clipped.height, message)
                    XCTAssertTrue(full.mask.map { $0 > 128 } == clipped.mask.map { $0 > 128 }, message)
                    if report.arrival == .cancelled {
                        let symbol = try XCTUnwrap(EEWInk.of(
                            EEWIslandArrivalSymbol(report: report).frame(width: width, height: height).padding(4)))
                        XCTAssertTrue(full.matches(symbol), message)
                    }
                }
            }
        }
    }

    @MainActor
    func testMinimalUsesTheFullCountdownWhenItFits() throws {
        let now = Date(timeIntervalSince1970: 5_000_000_000)
        let strings = Self.catalogStrings("zh-Hant")
        let payload = try XCTUnwrap(EEWPayload(
            "1|3|0|5000000000|22.78|121.38|臺東縣近海|6.2|20|4", provider: "cwa"))
        let report = EEWActivityReport(
            payload: payload, estimate: .init(scale: 4, intensity: 4, sArrivalMs: 600_000),
            isStale: false, now: now, strings: strings)
        let view = EEWIslandMinimal(report: report)
        let wide = try XCTUnwrap(EEWInk.of(view.presentation(limitedInWidth: false)
            .environment(\.eewCountdownFrozenAt, now).frame(width: 36.67, height: 36.67)))
        let showsAllDigits = try [EEWCountdown.Metrics.minimal, .minimal.scaled(0.9)].contains { metrics in
            let expected = try XCTUnwrap(EEWInk.of(EEWCountdownReference(text: "10:00", unit: nil, metrics: metrics)))
            return wide.matches(expected)
        }
        XCTAssertTrue(showsAllDigits, "\(wide)")

        let narrow = try XCTUnwrap(EEWInk.of(view.presentation(limitedInWidth: true)
            .environment(\.eewCountdownFrozenAt, now).frame(width: 28, height: 28)))
        let clock = try XCTUnwrap(EEWInk.of(EEWIslandArrivalSymbol(report: report).frame(width: 28, height: 28)))
        XCTAssertTrue(narrow.matches(clock))
    }

    /// The countdown is never cut. At 60, 61, 83, 120, 599 and 600 s (m:ss) and 9, 45
    /// and 59 s (seconds), in three languages, the Lock Screen's arrival
    /// column, the expanded Island's trailing region and the compact trailing
    /// region each draw exactly what plain text of the value draws; a compact
    /// region too narrow for it gets the clock symbol, never part of the
    /// value. The report is the one the truncated 「1:…」 was seen on.
    @MainActor
    func testCountdownIsNeverTruncated() throws {
        guard #available(iOS 18.0, *) else { throw XCTSkip("The seconds countdown needs iOS 18") }
        // m:ss is the system timer, which the test host draws against the real
        // clock: an origin in the future shows its whole duration.
        let origin = Date(timeIntervalSince1970: 5_000_000_000)
        let payload = try XCTUnwrap(EEWPayload("1|3|9|5000000000|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5", provider: "trem"))
        let margin = EEWIslandExpandedLayout.margin
        for seconds in [9, 45, 59, 60, 61, 83, 120, 599, 600] {
            for language in ["zh-Hant", "ja", "en"] {
                let strings = Self.catalogStrings(language)
                let report = EEWActivityReport(
                    payload: payload, estimate: .init(scale: 4, intensity: 4, sArrivalMs: seconds * 1000),
                    isStale: false, now: origin, strings: strings)
                XCTAssertEqual(report.arrival, .countdown(origin.addingTimeInterval(TimeInterval(seconds))))
                let locale = Locale(identifier: language)
                func reference(_ metrics: EEWCountdown.Metrics) throws -> EEWInk {
                    let minutes = seconds > 59
                    return try XCTUnwrap(EEWInk.of(
                        EEWCountdownReference(
                            text: minutes ? EEWCountdownReference.minutes(seconds) : "\(seconds)",
                            unit: minutes ? nil : strings.secondsUnit, metrics: metrics
                        )
                        .environment(\.locale, locale)))
                }
                let label = "\(seconds) s, \(language)"

                // Lock Screen: the arrival column, below its label.
                let lockScreen = try reference(seconds >= 600 ? .lockScreen.scaled(0.85) : .lockScreen)
                for width in [320.0, 375, 430] {
                    let column = CGRect(
                        x: width - 14 - EEWLockScreenView.arrivalColumn, y: 49,
                        width: EEWLockScreenView.arrivalColumn, height: 64)
                    let card = EEWLockScreenView(report: report)
                        .environment(\.eewCountdownFrozenAt, origin)
                        .environment(\.locale, locale)
                    let ink = try XCTUnwrap(EEWInk.of(card, width: width, crop: column), label)
                    XCTAssertTrue(ink.matches(lockScreen), "Lock Screen \(label), width=\(width): \(ink) vs \(lockScreen)")
                }

                // Expanded: the trailing region, at every Island width, and
                // still clear of the corners.
                let expanded = try reference(.expanded)
                let trailing = measured(
                    EEWIslandExpandedArrival(report: report).environment(\.locale, locale), width: 400
                ).width
                for width in [350.0, 371, 390] {
                    let island = Self.expandedIsland(report, width: width).environment(\.locale, locale)
                    let region = CGRect(x: width - margin - trailing - 3, y: margin, width: trailing + 3, height: 56)
                    let ink = try XCTUnwrap(EEWInk.of(island, crop: region), label)
                    XCTAssertTrue(ink.matches(expanded), "expanded \(label), width=\(width): \(ink) vs \(expanded)")
                    let renderer = ImageRenderer(content: island)
                    renderer.scale = 3
                    let poking = try Self.pixelsOutside(
                        try XCTUnwrap(renderer.cgImage), scale: 3, inset: margin,
                        radius: Self.islandRadius - margin, tolerance: 1)
                    XCTAssertTrue(poking.isEmpty, "expanded \(label), width=\(width): \(poking.count) px outside")
                }

                // Compact trailing: the full size, then the smaller one, then
                // the symbol.
                let compact = EEWIslandCompactTrailing(report: report)
                    .environment(\.eewCountdownFrozenAt, origin)
                    .environment(\.locale, locale)
                let regular = measured(compact, width: 200).width
                let smaller = measured(compact, width: regular - 1).width
                XCTAssertLessThan(smaller, regular, label)
                let candidates: [(CGFloat, EEWCountdown.Metrics)] = [
                    (200, .compact), (regular - 1, EEWCountdown.Metrics.compact.scaled(0.8)),
                ]
                for (width, metrics) in candidates {
                    let ink = try XCTUnwrap(EEWInk.of(compact, width: width), label)
                    let expected = try reference(metrics)
                    XCTAssertTrue(ink.matches(expected), "compact \(label), width=\(width): \(ink) vs \(expected)")
                }
                let symbol = try XCTUnwrap(EEWInk.of(compact, width: smaller - 1), label)
                XCTAssertLessThanOrEqual(symbol.width, 14 * Int(EEWInk.scale) + 1, "compact \(label): \(symbol)")
            }
        }
    }

    /// A TREM final report counts down like any other report. The sender
    /// keeps the activity up after it and sends its content again at the
    /// arrival (§9.8), so the count is live until then and that redraw shows
    /// 抵達 — where a final report once showed a still clock time
    /// (「主要動到達予想 08:10:01」, read as eight hours away).
    @MainActor
    func testFinalReportCountsDownToArrival() throws {
        let estimate = EEWLocalShaking.Estimate(scale: 4, intensity: 4, sArrivalMs: 40_000)
        let arrival = origin.addingTimeInterval(40)
        func report(_ d: String, at now: Date) throws -> EEWActivityReport {
            EEWActivityReport(
                payload: try XCTUnwrap(EEWPayload(d, provider: "trem")), estimate: estimate, isStale: false, now: now,
                strings: strings)
        }
        let final = "1|6|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0"
        let ongoing = "1|5|1|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0"
        XCTAssertEqual(try report(final, at: origin).arrival, .countdown(arrival))
        XCTAssertEqual(try report(final, at: arrival).arrival, .arrived)
        XCTAssertEqual(try report(ongoing, at: origin).arrival, .countdown(arrival))
        XCTAssertEqual(strings.slot(try report(final, at: arrival).arrival), "抵達")

        func pictures(_ d: String) throws -> [Data] {
            let card = try report(d, at: origin)
            return try [origin, origin.addingTimeInterval(20)].map { clock in
                let renderer = ImageRenderer(
                    content: EEWLockScreenView(report: card).environment(\.eewCountdownFrozenAt, clock))
                renderer.scale = 2
                renderer.proposedSize = ProposedViewSize(width: 375, height: nil)
                return try XCTUnwrap(renderer.uiImage?.pngData())
            }
        }
        let counting = try pictures(final)
        XCTAssertNotEqual(counting[0], counting[1], "a final report's count must move")
    }

    /// The expanded Island's corner radius (the design's; Apple does not
    /// publish one) and how its regions sit: leading, centre and trailing in
    /// a row, the bottom under them, one even margin all round.
    static let islandRadius: CGFloat = 44

    @MainActor
    static func expandedIsland(_ report: EEWActivityReport, width: CGFloat) -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                EEWIslandExpandedLeading(report: report)
                EEWIslandExpandedCenter(report: report)
                EEWIslandExpandedArrival(report: report)
            }
            EEWIslandExpandedBottom(report: report)
        }
        .padding(EEWIslandExpandedLayout.margin)
        .frame(width: width)
        .containerShape(RoundedRectangle(cornerRadius: islandRadius, style: .continuous))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .environment(\.eewCountdownFrozenAt, report.now)
    }

    /// Drawn pixels (in points) outside the rounded rectangle inset by
    /// [inset] with corner [radius].
    static func pixelsOutside(
        _ image: CGImage, scale: CGFloat, inset: CGFloat, radius: CGFloat, tolerance: CGFloat
    ) throws -> [CGPoint] {
        let bytes = try XCTUnwrap(image.dataProvider?.data)
        let data = try XCTUnwrap(CFDataGetBytePtr(bytes))
        let alphaFirst = [.premultipliedFirst, .first, .noneSkipFirst].contains(image.alphaInfo)
        let width = CGFloat(image.width) / scale
        let height = CGFloat(image.height) / scale
        var outside: [CGPoint] = []
        for py in 0..<image.height {
            for px in 0..<image.width {
                let offset = py * image.bytesPerRow + px * (image.bitsPerPixel / 8)
                guard data[offset + (alphaFirst ? 0 : 3)] > 64 else { continue }
                let x = (CGFloat(px) + 0.5) / scale
                let y = (CGFloat(py) + 0.5) / scale
                let dx = max(inset + radius - x, 0, x - (width - inset - radius))
                let dy = max(inset + radius - y, 0, y - (height - inset - radius))
                let beyondEdge = x < inset - tolerance || x > width - inset + tolerance
                    || y < inset - tolerance || y > height - inset + tolerance
                if beyondEdge || (dx * dx + dy * dy).squareRoot() > radius + tolerance {
                    outside.append(CGPoint(x: x, y: y))
                }
            }
        }
        return outside
    }

    // MARK: - Helpers

    private lazy var strings = Self.catalogStrings("zh-Hant")

    /// The widget catalog's own text for one language, so the tests read what
    /// users read instead of keys (the test host bundle has no catalog).
    static func catalogStrings(_ language: String) -> EEWStrings {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DPIPWidgets/Localizable.xcstrings")
        let catalog = (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any]
        let entries = catalog?["strings"] as? [String: [String: Any]] ?? [:]
        var table: [String: String] = [:]
        for (key, entry) in entries {
            let localizations = entry["localizations"] as? [String: [String: Any]]
            if let value = (localizations?[language]?["stringUnit"] as? [String: Any])?["value"] as? String {
                table[key] = value
            }
        }
        return EEWStrings { table[$0] ?? $0 }
    }

    @MainActor
    private func measured<Content: View>(_ content: Content, width: CGFloat) -> CGSize {
        autoreleasepool {
            let host = UIHostingController(rootView: content)
            return host.sizeThatFits(in: CGSize(width: width, height: 1_000))
        }
    }
}
