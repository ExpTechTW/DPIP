import SwiftUI
import Testing
import XCTest

@testable import Runner

@available(iOS 16.1, *)
final class EEWPresentationTests: XCTestCase {
    private let epoch = Date(timeIntervalSince1970: 1_000_000)

    func testIntensityGrades() {
        // 0 is a real level, "not felt" (「0級」); only nil and out-of-range
        // values are "not determined" (「—」).
        XCTAssertEqual(
            (0...10).map { EEWIntensity.grade($0) },
            [.level(0), .level(1), .level(2), .level(3), .level(4), .weak(5), .strong(5), .weak(6), .strong(6),
             .level(7), nil])
        XCTAssertNil(EEWIntensity.grade(nil))
        XCTAssertNil(EEWIntensity.grade(-1))
    }

    func testIslandSymbolsKeepArrivalSemantics() {
        XCTAssertEqual(EEWPresentation.islandArrivalSymbol(for: .countdown(epoch)), "clock")
        XCTAssertEqual(EEWPresentation.islandArrivalSymbol(for: .unavailable), "clock.badge.questionmark")
        XCTAssertEqual(EEWPresentation.islandArrivalSymbol(for: .arrived), "checkmark")
        XCTAssertEqual(EEWPresentation.islandArrivalSymbol(for: .cancelled), "xmark")
    }

    func testTimerEnvelopeReservesRemainingDigitsAcrossETABoundary() {
        for (seconds, sample, afterOneSecond) in [
            (0.0, "8:88", "8:88"), (9, "8:88", "8:88"), (18, "8:88", "8:88"),
            (59, "8:88", "8:88"), (60, "8:88", "8:88"), (120, "8:88", "8:88"),
            (35, "8:88", "8:88"), (125, "8:88", "8:88"),
            (599.9, "88:88", "8:88"), (599.1, "88:88", "8:88"),
            (599, "8:88", "8:88"), (600, "88:88", "8:88"), (6_000, "888:88", "88:88"),
            (5_999.9, "888:88", "88:88"),
        ] {
            let arrival = epoch.addingTimeInterval(seconds)
            for (elapsed, expected) in [(0.0, sample), (1.0, afterOneSecond), (seconds + 1, "8:88")] {
                XCTAssertEqual(
                    EEWPresentation.islandTimerSample(arrival: arrival, now: epoch.addingTimeInterval(elapsed)),
                    expected)
            }
        }
        XCTAssertEqual(EEWPresentation.islandTimerSample(arrival: nil, now: epoch), "8:88")
    }

    /// Up to 59 s left the countdown is whole seconds: the system timer with
    /// one field writes the number then 秒 in Japanese, nothing between them —
    /// what `EEWCountdownDigits` cuts down to the digits. Other languages put
    /// a word and a space after the number, which is why the digits are drawn
    /// in Japanese and the unit comes from the catalog. It rounds up.
    func testSecondsAreWholeSecondsInJapanese() throws {
        guard #available(iOS 18.0, *) else { throw XCTSkip("The seconds countdown needs iOS 18") }
        let ja = EEWCountdownFormat.digitsLocale
        for (seconds, expected) in [(9.0, "9秒"), (14.3, "15秒"), (45, "45秒"), (58.5, "59秒"), (59, "59秒")] {
            let format = EEWCountdownFormat(arrival: epoch.addingTimeInterval(seconds), now: epoch)
            XCTAssertEqual(format.secondsString(at: epoch, locale: ja), expected, "\(seconds) s")
        }
        let format = EEWCountdownFormat(arrival: epoch.addingTimeInterval(45), now: epoch)
        XCTAssertEqual(format.secondsString(at: epoch, locale: Locale(identifier: "zh_Hant_TW")), "45秒")
        XCTAssertEqual(format.secondsString(at: epoch, locale: Locale(identifier: "en_US")), "45 seconds")
    }

    /// Drawn with up to 59 s left: seconds; with more, m:ss — the seconds
    /// style can only say 「1分」 above 59 s. Before iOS 18, always m:ss.
    func testFormatIsSecondsOnlyInTheLastMinute() {
        let arrival = epoch.addingTimeInterval(59)
        let later = epoch.addingTimeInterval(59.01)
        if #available(iOS 18.0, *) {
            XCTAssertEqual(EEWCountdownFormat(arrival: arrival, now: epoch), .seconds(epoch..<arrival))
        } else {
            XCTAssertEqual(EEWCountdownFormat(arrival: arrival, now: epoch), .minutes(epoch...arrival))
        }
        XCTAssertEqual(EEWCountdownFormat(arrival: later, now: epoch), .minutes(epoch...later))
        let far = epoch.addingTimeInterval(599)
        XCTAssertEqual(EEWCountdownFormat(arrival: far, now: epoch), .minutes(epoch...far))
        // A render after the arrival shows 抵達, not a countdown; the range
        // still never runs backwards.
        if #available(iOS 18.0, *) {
            XCTAssertEqual(EEWCountdownFormat(arrival: epoch, now: arrival), .seconds(epoch..<epoch))
        }
        XCTAssertEqual(EEWCountdownFormat.secondsSample, "88")
    }

    /// No format counts up past zero: the seconds stop at 「0秒」 and stay
    /// there however long nothing redraws (m:ss is pinned by
    /// `EEWCountdownInkTests`).
    func testSecondsStopAtZero() throws {
        guard #available(iOS 18.0, *) else { throw XCTSkip("The seconds countdown needs iOS 18") }
        let ja = EEWCountdownFormat.digitsLocale
        let format = EEWCountdownFormat(arrival: epoch.addingTimeInterval(59), now: epoch)
        for (after, expected) in [(58.5, "1秒"), (59, "0秒"), (60, "0秒"), (61, "0秒"), (180, "0秒"), (600, "0秒")] {
            XCTAssertEqual(format.secondsString(at: epoch.addingTimeInterval(after), locale: ja), expected, "\(after) s")
        }
    }

    func testIntensityPaletteAndFixedTextColours() {
        // trem-monitor's palette; black text on 4, 5弱 and 5強, white on the
        // rest — including 6弱's red, which a contrast rule would make black.
        let expected: [(Int?, UInt32, UInt32)] = [
            (1, 0x003264, 0xFFFFFF), (2, 0x0064C8, 0xFFFFFF), (3, 0x1E9632, 0xFFFFFF),
            (4, 0xFFC800, 0x000000), (5, 0xFF9600, 0x000000), (6, 0xFF6400, 0x000000),
            (7, 0xFF0000, 0xFFFFFF), (8, 0xC00000, 0xFFFFFF), (9, 0x9600C8, 0xFFFFFF),
            (0, 0x48484A, 0xFFFFFF), (nil, 0x48484A, 0xFFFFFF), (-1, 0x48484A, 0xFFFFFF), (10, 0x48484A, 0xFFFFFF),
        ]
        for (ordinal, background, foreground) in expected {
            XCTAssertEqual(EEWIntensityColor.background(for: ordinal).hex, background, "\(String(describing: ordinal))")
            XCTAssertEqual(EEWIntensityColor.foreground(for: ordinal).hex, foreground, "\(String(describing: ordinal))")
            let rgb = components(EEWIntensityColor.color(for: ordinal))
            XCTAssertEqual(rgb[0], Double((background >> 16) & 255) / 255, accuracy: 0.001)
            XCTAssertEqual(rgb[1], Double((background >> 8) & 255) / 255, accuracy: 0.001)
            XCTAssertEqual(rgb[2], Double(background & 255) / 255, accuracy: 0.001)
            XCTAssertEqual(rgb[3], 1, accuracy: 0.001)
        }
    }

    /// Every eew.* key carries every language the widget catalog ships. A key
    /// missing one of them rendered as the key itself under that language
    /// (all of them did under Japanese); languages the catalog has no entry
    /// for at all fall back to English, the development region.
    func testEveryLiveActivityStringHasEveryCatalogLanguage() throws {
        let catalogURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DPIPWidgets/Localizable.xcstrings")
        let catalog = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL)) as? [String: Any])
        XCTAssertEqual(catalog["sourceLanguage"] as? String, "en")
        let strings = try XCTUnwrap(catalog["strings"] as? [String: [String: Any]])
        let languages = Set(strings.values.flatMap { (($0["localizations"] as? [String: Any]) ?? [:]).keys })
        XCTAssertEqual(languages, ["en", "ja", "ko", "zh-Hans", "zh-Hant"])

        let keys = strings.keys.filter { $0.hasPrefix("eew.") }
        XCTAssertFalse(keys.isEmpty)
        for key in keys {
            let localizations = try XCTUnwrap(strings[key]?["localizations"] as? [String: Any], key)
            XCTAssertEqual(Set(localizations.keys), languages, key)
            var specifiers: Set<[String]> = []
            for (language, localization) in localizations {
                let unit = try XCTUnwrap(
                    (localization as? [String: Any])?["stringUnit"] as? [String: Any], "\(key) \(language)")
                XCTAssertEqual(unit["state"] as? String, "translated", "\(key) \(language)")
                let value = try XCTUnwrap(unit["value"] as? String, "\(key) \(language)")
                XCTAssertFalse(value.isEmpty, "\(key) \(language)")
                specifiers.insert(Self.formatSpecifiers(value))
            }
            // String(format:) with a mismatched translation reads garbage.
            XCTAssertEqual(specifiers.count, 1, "Format specifiers differ across languages: \(key)")
        }
    }

    private static func formatSpecifiers(_ format: String) -> [String] {
        let pattern = try! NSRegularExpression(pattern: "%(?:\\d+\\$)?[-+ 0#]*\\d*(?:\\.\\d+)?(?:l{0,2}|h{0,2})[@dDiuUxXoOfFeEgGcCsSp%]")
        let range = NSRange(format.startIndex..., in: format)
        return pattern.matches(in: format, range: range).map { (format as NSString).substring(with: $0.range) }
    }

    @MainActor
    func testLargeTypeStillDegradesWithoutOverflow() {
        for size in [DynamicTypeSize.xxxLarge, .accessibility3] {
            for limited in [false, true] {
                for live in [false, true] {
                    let content = EEWIslandIntensityPresentation(intensity: 8, live: live, limitedInWidth: limited) {
                        Text(verbatim: "6強")
                    } source: {
                        Text(verbatim: "氣象署").font(.system(size: 10, weight: .heavy))
                    }
                    .dynamicTypeSize(size)
                    for width in [4.0, 12, 24, 32, 40, 60, 100] {
                        let measuredSize = measured(content, width: width)
                        XCTAssertLessThanOrEqual(measuredSize.width, width + 0.5)
                        XCTAssertLessThanOrEqual(measuredSize.height, 36.5)
                    }
                }
            }
        }
    }

    @MainActor
    func testBadgeCandidatesKeepWholeClassificationsAtEveryWidth() {
        for (ordinal, label) in [
            (1, "1"), (2, "2"), (3, "3"), (4, "4"),
            (5, "5弱"), (6, "5強"), (7, "6弱"), (8, "6強"), (9, "7"),
            (5, "5−"), (6, "5+"), (7, "6−"), (8, "6+"), (0, "—"),
        ] {
            for limited in [false, true] {
                let content = EEWIslandIntensityPresentation(intensity: ordinal, limitedInWidth: limited) {
                    Text(verbatim: label)
                } source: {
                    Text(verbatim: "TREM").font(.system(size: 10, weight: .heavy))
                }
                let badge = EEWIslandIntensityBadge(intensity: ordinal) { Text(verbatim: label) }
                let dense = EEWIslandIntensityBadge(intensity: ordinal, dense: true) { Text(verbatim: label) }
                let badgeSize = measured(badge, width: 200)
                let standardWidth = (5...8).contains(ordinal) ? max(badgeSize.width, 29) : badgeSize.width
                let denseSize = measured(dense, width: 200)
                XCTAssertLessThan(denseSize.width, badgeSize.width)
                XCTAssertLessThan(denseSize.height, badgeSize.height)
                let normal = measured(content, width: 200)
                if limited {
                    XCTAssertEqual(normal.width, standardWidth, accuracy: 0.5)
                } else {
                    // Block and source, then the block alone once the source
                    // no longer fits.
                    XCTAssertGreaterThan(normal.width, badgeSize.width)
                    XCTAssertEqual(measured(content, width: normal.width - 1).width, standardWidth, accuracy: 0.5)
                }
                let narrow = measured(content, width: denseSize.width + 0.5)
                XCTAssertEqual(narrow.width, denseSize.width, accuracy: 0.5)
                let textWidth = measured(
                    Text(verbatim: label).font(.caption2.bold()).monospacedDigit(), width: 200
                ).width
                if textWidth < denseSize.width - 0.5 {
                    XCTAssertEqual(measured(content, width: textWidth + 0.25).width, textWidth, accuracy: 0.5)
                }
                for width in [4.0, 8, 12, 16, 24, 32, 40, 60, 100] {
                    let size = measured(content, width: width)
                    XCTAssertLessThanOrEqual(size.width, width + 0.5, "\(label), limited=\(limited)")
                    XCTAssertLessThanOrEqual(size.height, 36.5)
                }
            }
        }
    }

    /// The shared ring still overlays the Lock Screen, Expanded and Minimal
    /// tiles. Compact leading opts into measuring it separately.
    @MainActor
    func testLiveRingDoesNotMoveTheLayout() {
        for metrics in [EEWIntensityBlock.Metrics.lockScreen, .expanded] {
            for ordinal in [nil, 3, 5, 9] as [Int?] {
                let plain = EEWIntensityBlock(ordinal: ordinal, live: false, metrics: metrics, strings: .main)
                let live = EEWIntensityBlock(ordinal: ordinal, live: true, metrics: metrics, strings: .main)
                XCTAssertEqual(measured(plain, width: 200), measured(live, width: 200))
                XCTAssertEqual(measured(plain, width: 200).width, metrics.side, accuracy: 0.5)
            }
        }
        let badge = EEWIslandIntensityBadge(intensity: 5) { Text(verbatim: "5弱") }
        let liveBadge = EEWIslandIntensityBadge(intensity: 5, live: true) { Text(verbatim: "5弱") }
        XCTAssertEqual(measured(badge, width: 200), measured(liveBadge, width: 200))
    }

    @MainActor
    func testCompactBadgeInkFitsPortraitAndRestrictedRegions() throws {
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = EEWContentStateTests.catalogStrings(language)
            for intensity in [nil] + (0...9).map(Optional.some) {
                for live in [false, true] {
                    let label = strings.compactIntensity(intensity)
                    let candidate = EEWIslandIntensityPresentation(
                        intensity: intensity, live: live, limitedInWidth: false
                    ) {
                        Text(verbatim: label)
                    } source: {
                        Text(verbatim: strings.source(.cwa)).font(.system(size: 10, weight: .heavy))
                    }
                    .environment(\.locale, Locale(identifier: language))
                    let message = "\(language), \(label), live=\(live)"

                    // The surround exposes overflow that rendering directly
                    // into the region's bitmap would conceal.
                    for width in [52.33, 62.33] {
                        let portrait = candidate.frame(width: width, height: 36.67, alignment: .leading)
                        let full = try XCTUnwrap(EEWInk.of(portrait.padding(4)), message)
                        let clipped = try XCTUnwrap(EEWInk.of(portrait.clipped().padding(4)), message)
                        XCTAssertEqual(clipped.pixels, full.pixels, "\(width) pt, \(message)")
                        XCTAssertEqual(CGFloat(full.height) / EEWInk.scale, live ? 28 : 22, accuracy: 0.2, message)
                    }

                    let restricted = candidate.frame(width: 28, height: 28)
                    let full = try XCTUnwrap(EEWInk.of(restricted.padding(4)), message)
                    let masked = try XCTUnwrap(EEWInk.of(restricted.clipShape(Circle()).padding(4)), message)
                    XCTAssertEqual(masked.pixels, full.pixels, "28 pt circle, \(message)")
                    if live {
                        // Along the center row, the full badge has white
                        // stroke, clear gap, tile, clear gap, white stroke.
                        // A bare label or symbol cannot satisfy this check.
                        let row = (masked.height / 2) * masked.width
                        let center = masked.mask[row..<(row + masked.width)]
                        let inkRuns = zip(center, center.dropFirst()).count { $0 <= 128 && $1 > 128 }
                        XCTAssertGreaterThan(center.first ?? 0, 128, message)
                        XCTAssertGreaterThan(center.last ?? 0, 128, message)
                        XCTAssertEqual(inkRuns, 2, message)
                        XCTAssertEqual(CGFloat(masked.height) / EEWInk.scale, 22, accuracy: 0.2, message)
                    }
                }
            }
        }
    }

    @MainActor
    func testCompactLiveBadgeDropsTheSourceBeforeSwitchingToDense() {
        for language in ["zh-Hant", "en", "ja", "ko", "zh-Hans"] {
            let strings = EEWContentStateTests.catalogStrings(language)
            let label = Text(verbatim: strings.compactIntensity(8))
            for source in [strings.source(.trem), strings.source(.cwa)] {
                let presentation = EEWIslandIntensityPresentation(intensity: 8, live: true, limitedInWidth: false) {
                    label
                } source: {
                    Text(verbatim: source).font(.system(size: 10, weight: .heavy))
                }
                let full = measured(presentation, width: 100)
                let standard = measured(presentation, width: full.width - 0.5)
                let dense = measured(presentation, width: standard.width - 0.5)
                let message = "\(language), \(source)"
                XCTAssertGreaterThan(full.width, standard.width, message)
                XCTAssertEqual(full.height, standard.height, accuracy: 0.5, message)
                XCTAssertEqual(standard.height, 28, accuracy: 0.5, message)
                XCTAssertEqual(dense.height, 22, accuracy: 0.5, message)
            }
        }
    }

    @MainActor
    func testUnknownIntensityMarkIsCenteredInEveryBadge() throws {
        func check<V: View>(_ view: V, name: String) throws {
            let width: CGFloat = 80
            let height: CGFloat = 80
            // The unknown tile is dark gray and its mark is white. Convert
            // luminance to opacity so the ink reader isolates the mark.
            let ink = try XCTUnwrap(EEWInk.of(view.frame(width: width, height: height).luminanceToAlpha()))
            let centerY = CGFloat(ink.top + ink.bottom + 1) / (2 * EEWInk.scale)
            XCTAssertEqual(centerY, height / 2, accuracy: 0.25, "\(name): center y = \(centerY)")
        }
        let strings = EEWContentStateTests.catalogStrings("zh-Hant")
        for (name, metrics) in [
            ("Lock Screen", EEWIntensityBlock.Metrics.lockScreen), ("Expanded", .expanded), ("Small Family", .watch),
        ] {
            try check(EEWIntensityBlock(ordinal: nil, live: false, metrics: metrics, strings: strings), name: name)
        }
        for dense in [false, true] {
            try check(EEWIslandIntensityBadge(intensity: nil, dense: dense) { Text(verbatim: EEWStrings.placeholder) },
                      name: dense ? "Minimal and dense Compact" : "Compact")
        }
        let mark = EEWUnknownIntensityMark(size: 32).foregroundStyle(.white)
        let size = measured(mark, width: 80)
        let ink = try XCTUnwrap(EEWInk.of(mark))
        XCTAssertEqual(size.width, 32, accuracy: 0.25)
        XCTAssertEqual(size.height, 4.8, accuracy: 0.25)
        XCTAssertEqual(CGFloat(ink.width) / EEWInk.scale, 25.6, accuracy: 0.5)
    }

    @MainActor
    func testTimerEnvelopeCentersItsOverlayWithoutChangingDigitProtection() throws {
        // Pixel measurement of the shared overlay region, not a claim about
        // ActivityKit's autonomous timer or the system-managed Island position.
        for sample in ["8:88", "88:88", "888:88"] {
            let content = EEWIslandTimerEnvelope(sample: sample) {
                Color.white.frame(width: 6, height: 4)
            }
            .font(.caption.bold())
            let renderer = ImageRenderer(content: content)
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.cgImage)
            let bytes = try XCTUnwrap(image.dataProvider?.data)
            let data = try XCTUnwrap(CFDataGetBytePtr(bytes))
            var columns: [Int] = []
            for x in 0..<image.width {
                for y in 0..<image.height {
                    let offset = y * image.bytesPerRow + x * (image.bitsPerPixel / 8)
                    if data[offset + 3] > 128 {
                        columns.append(x)
                        break
                    }
                }
            }
            let left = try XCTUnwrap(columns.min())
            let right = try XCTUnwrap(columns.max())
            XCTAssertEqual(Double(left + right) / 2, Double(image.width - 1) / 2, accuracy: 1)
        }
    }

    private func components(_ color: Color) -> [Double] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        XCTAssertTrue(UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        return [red, green, blue, alpha].map(Double.init)
    }

    @MainActor
    func testFittingMeasuresWholeIntensityInsteadOfAcceptingTruncatedText() {
        // Real SwiftUI text measurement, not character-count width estimates.
        // The same fitting container is used by both compact Island regions.
        for (fullLabel, label) in [
            ("5弱", "5弱"), ("6強", "6強"), ("5−", "5−"),
            ("6+", "6+"), ("7級", "7"), ("4級", "4"),
        ] {
            for limited in [false, true] {
                let content = EEWIslandFittingView(limitedInWidth: limited) {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform.path.ecg")
                        Text(verbatim: fullLabel)
                        Text(verbatim: "TEST")
                    }
                } compact: {
                    Text(verbatim: label)
                } fallback: {
                    Color.red.frame(width: 4, height: 4)
                }
                .font(.caption.bold())
                let labelWidth = measured(Text(verbatim: label).font(.caption.bold()), width: 200).width
                let normal = measured(content, width: 200)
                XCTAssertGreaterThanOrEqual(normal.width, labelWidth)
                if limited { XCTAssertEqual(normal.width, labelWidth, accuracy: 0.5) }
                let abbreviated = measured(content, width: labelWidth + 1)
                XCTAssertEqual(abbreviated.width, labelWidth, accuracy: 0.5)
                let tooNarrow = measured(content, width: labelWidth - 1)
                XCTAssertEqual(
                    tooNarrow.width, 4, accuracy: 0.5,
                    "A partial intensity must never win: \(label), limited=\(limited)")
                XCTAssertLessThanOrEqual(tooNarrow.height, 20)
            }
        }
    }

    @MainActor
    func testTerminalSymbolsRespectTinyProposedWidths() {
        for symbol in ["waveform.path.ecg", "clock", "clock.badge.questionmark", "checkmark"] {
            let content = EEWIslandFittingView(limitedInWidth: false) {
                Text(verbatim: "Full candidate")
            } compact: {
                Text(verbatim: "5弱")
            } fallback: {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 14, maxHeight: 14)
            }
            for width in [4.0, 8, 12] {
                let size = measured(content, width: width)
                XCTAssertLessThanOrEqual(size.width, width + 0.5)
                XCTAssertLessThanOrEqual(size.height, 14.5)
            }
        }
    }

    @MainActor
    func testMinimalKeepsTimerEnvelopeWhenItFitsEvenWithLimitedWidthHint() {
        for sample in ["8:88", "88:88", "888:88"] {
            for limited in [false, true] {
                let envelope = EEWIslandTimerEnvelope(sample: sample) {
                    // A greedy overlay models timer Text's layout behavior. The
                    // real timer's autonomous rendering still needs system QA.
                    Color.green
                }
                .font(.caption2.bold())
                let width = measured(envelope, width: 200).width
                let content = EEWIslandFittingView(limitedInWidth: limited) {
                    envelope
                } compact: {
                    envelope
                } fallback: {
                    Color.red.frame(width: 8, height: 8)
                }
                XCTAssertEqual(measured(content, width: width + 1).width, width, accuracy: 0.5)
                XCTAssertEqual(measured(content, width: width - 1).width, 8, accuracy: 0.5)
            }
        }
    }

    @MainActor
    func testWidthReaderHasWorkingCompatibleContent() {
        let content = EEWIslandWidthReader { _ in Text(verbatim: "EEW") }
        XCTAssertGreaterThan(measured(content, width: 200).width, 0)
    }

    @MainActor
    func testWidthReaderUsesCompatibleFittingPath() {
        // Every SDK uses false; narrow proposals still select smaller candidates
        // through ViewThatFits, as exercised by the fitting tests above.
        let content = EEWIslandWidthReader { limited in
            Color.red.frame(width: limited ? 8 : 40, height: 8)
        }
        XCTAssertEqual(measured(content, width: 100).width, 40, accuracy: 0.5)
    }

    @MainActor
    private func measured<Content: View>(_ content: Content, width: CGFloat) -> CGSize {
        autoreleasepool {
            let host = UIHostingController(rootView: content)
            return host.sizeThatFits(in: CGSize(width: width, height: 36))
        }
    }
}

@MainActor
struct EEWCountdownInkTests {
    @Test
    func completeSystemTimerFitsItsMeasuredEnvelope() throws {
        guard #available(iOS 16.1, *) else { return }
        // Pause only this rendering fixture, so both images contain the same
        // real timer glyphs. ImageRenderer does not prove background ticking or
        // SpringBoard's multi-activity mask; those require separate manual QA.
        // Keep the interval in the future instead of racing the rendering
        // host's current clock. Pin both integral and fractional timestamps;
        // the explicit m:ss reference below also proves the fixture is paused
        // at the intended duration rather than silently rendering zero.
        for fraction in [0.0, 0.1, 0.5, 0.9] {
            let now = Date(timeIntervalSince1970: 5_000_000_000 + fraction)
            for seconds in [600.0, 599.9, 599.1, 599, 120, 60, 59, 18, 9, 0] {
                let arrival = now.addingTimeInterval(seconds)
                let timer = Text(timerInterval: now...arrival, pauseTime: now, countsDown: true, showsHours: false)
                    .monospacedDigit()
                    .foregroundStyle(.white)
                for font in [Font.caption.bold(), .caption2.bold()] {
                    for locale in [Locale(identifier: "zh_TW"), Locale(identifier: "en_US")] {
                        let envelope = EEWIslandTimerEnvelope(
                            sample: EEWPresentation.islandTimerSample(arrival: arrival, now: now)
                        ) { timer }
                            .font(font)
                            .environment(\.locale, locale)
                            .fixedSize()
                        let reference = timer.font(font)
                            .environment(\.locale, locale)
                            .frame(width: 200)
                        let actual = try inkBounds(envelope)
                        let complete = try inkBounds(reference)
                        let remaining = Int(ceil(seconds))
                        let expectedText = String(format: "%d:%02d", remaining / 60, remaining % 60)
                        let expected = try inkBounds(
                            Text(verbatim: expectedText).monospacedDigit().foregroundStyle(.white)
                                .font(font).environment(\.locale, locale).frame(width: 200))
                        #expect(
                            abs(complete.inkWidth - expected.inkWidth) <= 2,
                            "Paused timer must show \(expectedText), fraction=\(fraction), locale=\(locale.identifier)")
                        #expect(
                            abs(actual.inkWidth - complete.inkWidth) <= 2,
                            "seconds=\(seconds), fraction=\(fraction), font=\(font), locale=\(locale.identifier), actual=\(actual), complete=\(complete)")
                        #expect(actual.left >= 3)
                        #expect(actual.right < actual.imageWidth - 3)
                        #expect(abs(actual.left + actual.right - (actual.imageWidth - 1)) <= 4)
                    }
                }
            }
        }
    }

    /// The comparison the countdown checks rest on tells one value from
    /// another, not only a truncated one from a whole one.
    @Test
    func inkTellsDigitsApart() throws {
        guard #available(iOS 16.1, *) else { return }
        for metrics in [EEWCountdown.Metrics.lockScreen, .compact.scaled(0.8), .minimal] {
            func ink(_ text: String, _ unit: String?) throws -> EEWInk {
                try #require(try EEWInk.of(EEWCountdownReference(text: text, unit: unit, metrics: metrics)))
            }
            #expect(try ink("0:00", nil).matches(ink("0:00", nil)))
            for (a, b) in [("0:00", "2:00"), ("0:00", "9:59"), ("1:23", "1:28"), ("1:01", "1:07")] {
                let (x, y) = (try ink(a, nil), try ink(b, nil))
                #expect(!x.matches(y), "\(a) vs \(b) at \(metrics.digits) pt: difference \(x.difference(y))")
            }
            for (a, b) in [("0", "8"), ("45", "46"), ("59", "58")] {
                let (x, y) = (try ink(a, "秒"), try ink(b, "秒"))
                #expect(!x.matches(y), "\(a) vs \(b) at \(metrics.digits) pt: difference \(x.difference(y))")
            }
        }
    }

    /// The countdown draws exactly what plain text of its value draws — every
    /// digit, no 秒 from the system text, no ellipsis: m:ss at 61, 83, 120 and
    /// 599 s, seconds and the unit at 9, 45 and 59 s, at every size it is used
    /// at, in three languages. Past the arrival both read zero, never more.
    @Test
    func countdownDrawsItsWholeValueAndStopsAtZero() throws {
        guard #available(iOS 18.0, *) else { return }
        // The seconds are drawn at the frozen instant. m:ss is the system
        // timer, which the test host draws against the real clock: a countdown
        // in the future shows its whole duration, one in the past what it
        // reads once over.
        let future = Date(timeIntervalSince1970: 5_000_000_000)
        let past = Date(timeIntervalSince1970: 1_000_000_000)
        for seconds in [9, 45, 59, 61, 83, 120, 599] {
            for language in ["zh-Hant", "ja", "en"] {
                let strings = EEWContentStateTests.catalogStrings(language)
                for metrics in [
                    EEWCountdown.Metrics.lockScreen, .expanded, .watch, .compact, .compact.scaled(0.8), .minimal,
                ] {
                    let after = past.addingTimeInterval(TimeInterval(seconds))
                    for (now, frozen, shown) in [(future, future, seconds), (past, after.addingTimeInterval(30), 0)] {
                        let arrival = now.addingTimeInterval(TimeInterval(seconds))
                        let countdown = EEWCountdown(arrival: arrival, now: now, metrics: metrics, strings: strings)
                            .foregroundStyle(.white)
                            .environment(\.eewCountdownFrozenAt, frozen)
                            .environment(\.locale, Locale(identifier: language))
                        let reference = EEWCountdownReference(
                            text: seconds > 59 ? EEWCountdownReference.minutes(shown) : "\(shown)",
                            unit: seconds > 59 ? nil : strings.secondsUnit, metrics: metrics
                        )
                        .environment(\.locale, Locale(identifier: language))
                        let actual = try #require(try EEWInk.of(countdown))
                        let expected = try #require(try EEWInk.of(reference))
                        #expect(
                            actual.matches(expected),
                            "\(seconds) s showing \(shown), \(language), \(metrics.digits) pt: \(actual) vs \(expected), difference \(actual.difference(expected))")
                    }
                }
            }
        }
    }

    @available(iOS 16.0, *)
    private func inkBounds<Content: View>(_ content: Content) throws -> (
        left: Int, right: Int, inkWidth: Int, imageWidth: Int
    ) {
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        let image = try #require(renderer.cgImage)
        let bytes = try #require(image.dataProvider?.data)
        let data = try #require(CFDataGetBytePtr(bytes))
        var columns: [Int] = []
        for x in 0..<image.width {
            for y in 0..<image.height {
                let offset = y * image.bytesPerRow + x * (image.bitsPerPixel / 8)
                if data[offset + 3] > 128 {
                    columns.append(x)
                    break
                }
            }
        }
        let left = try #require(columns.min())
        let right = try #require(columns.max())
        return (left, right, right - left + 1, image.width)
    }
}

/// Plain text of a countdown: what `EEWCountdown` must look like.
@available(iOS 16.1, *)
struct EEWCountdownReference: View {
    let text: String
    /// The small unit after whole seconds; none after m:ss.
    let unit: String?
    let metrics: EEWCountdown.Metrics

    /// m:ss, as the system timer writes it.
    static func minutes(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: metrics.spacing) {
            Text(verbatim: text)
                .font(.system(size: metrics.digits, weight: .heavy, design: .rounded))
                .monospacedDigit()
            if let unit {
                Text(verbatim: unit)
                    .font(.system(size: metrics.unit, weight: .bold))
            }
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(.white)
    }
}

/// The ink of a rendered view at 6×: its bounds, how many pixels, how many
/// runs of inked columns (about one per glyph), and the ink itself. Two
/// renders of the same text match even a fraction of a point apart; a missing
/// digit, another digit, a sliver of another glyph or an ellipsis does not.
struct EEWInk: CustomStringConvertible {
    /// Fine enough that a glyph's anti-aliased edge is a small part of it.
    static let scale: CGFloat = 6

    let left: Int
    let right: Int
    let top: Int
    let bottom: Int
    let pixels: Int
    let runs: Int
    /// Alpha inside the bounds, row by row.
    let mask: [UInt8]

    var width: Int { right - left + 1 }
    var height: Int { bottom - top + 1 }
    var description: String { "ink(\(width)×\(height) px, \(pixels) px, \(runs) runs)" }

    func matches(_ other: EEWInk) -> Bool {
        let point = Int(Self.scale)
        return runs == other.runs && abs(width - other.width) <= point && abs(height - other.height) <= point
            && difference(other) <= Self.sameText
    }

    /// The most two renders of the same text differ by (`difference`).
    /// Measured at 6×: the same text up to about 0.03, one digit changed
    /// (5 and 6 at 11 pt, the closest) about 0.2.
    static let sameText = 0.1

    /// How much the two inks differ, 0 (the same) to 1 (nothing in common):
    /// glyph by glyph — each run of inked columns against the other's run in
    /// the same place — at the best alignment within a pixel, the worst glyph.
    /// One digit changed among several is a large difference in its glyph.
    func difference(_ other: EEWInk) -> Double {
        let mine = columnRuns
        let theirs = other.columnRuns
        guard mine.count == theirs.count else { return 1 }
        var worst = 0.0
        for (a, b) in zip(mine, theirs) {
            var best = 1.0
            for dy in -1...1 {
                for dx in -1...1 {
                    var differing = 0.0
                    var total = 0.0
                    for y in 0..<max(height, other.height) {
                        for x in 0..<max(a.count, b.count) {
                            let p = Double(alpha(a.lowerBound + x, y, within: a))
                            let q = Double(other.alpha(b.lowerBound + x + dx, y + dy, within: b))
                            differing += abs(p - q)
                            total += max(p, q)
                        }
                    }
                    if total > 0 { best = min(best, differing / total) }
                }
            }
            worst = max(worst, best)
        }
        return worst
    }

    /// The column ranges of the runs, within the bounds.
    private var columnRuns: [Range<Int>] {
        var runs: [Range<Int>] = []
        var start: Int?
        for x in 0...width {
            let inked = x < width && (0..<height).contains { mask[$0 * width + x] > 128 }
            if inked, start == nil { start = x }
            if !inked, let first = start {
                runs.append(first..<x)
                start = nil
            }
        }
        return runs
    }

    private func alpha(_ x: Int, _ y: Int, within columns: Range<Int>) -> UInt8 {
        columns.contains(x) ? alpha(x, y) : 0
    }

    private func alpha(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return mask[y * width + x]
    }

    /// The ink of [content] laid out in [width] (its own width when nil),
    /// within [crop] (in points) when given; nil when nothing is drawn.
    @MainActor
    static func of<Content: View>(_ content: Content, width: CGFloat? = nil, crop: CGRect? = nil) throws -> EEWInk? {
        guard #available(iOS 16.0, *) else { return nil }
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        if let width { renderer.proposedSize = ProposedViewSize(width: width, height: nil) }
        guard let image = renderer.cgImage, let bytes = image.dataProvider?.data,
              let data = CFDataGetBytePtr(bytes) else { return nil }
        // The byte pointer borrows from CFData. Keep it alive through the mask scan.
        defer { withExtendedLifetime(bytes) {} }
        let channel = [.premultipliedFirst, .first, .noneSkipFirst].contains(image.alphaInfo) ? 0 : 3
        func alpha(_ x: Int, _ y: Int) -> UInt8 { data[y * image.bytesPerRow + x * (image.bitsPerPixel / 8) + channel] }
        let area = crop.map {
            CGRect(x: $0.minX * scale, y: $0.minY * scale, width: $0.width * scale, height: $0.height * scale)
                .integral
                .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        } ?? CGRect(x: 0, y: 0, width: image.width, height: image.height)
        var left = Int.max, right = Int.min, top = Int.max, bottom = Int.min, pixels = 0, runs = 0
        var previousInked = false
        for x in Int(area.minX)..<Int(area.maxX) {
            var inked = false
            for y in Int(area.minY)..<Int(area.maxY) where alpha(x, y) > 128 {
                inked = true
                pixels += 1
                top = min(top, y)
                bottom = max(bottom, y)
            }
            if inked {
                left = min(left, x)
                right = max(right, x)
                if !previousInked { runs += 1 }
            }
            previousInked = inked
        }
        guard pixels > 0 else { return nil }
        var mask: [UInt8] = []
        for y in top...bottom {
            for x in left...right { mask.append(alpha(x, y)) }
        }
        return EEWInk(left: left, right: right, top: top, bottom: bottom, pixels: pixels, runs: runs, mask: mask)
    }
}

