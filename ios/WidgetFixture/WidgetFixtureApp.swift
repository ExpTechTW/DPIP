import SwiftUI
import WidgetKit

@main
struct WidgetFixtureApp: App {
    private let scenario = WeatherScenario(environment: ProcessInfo.processInfo.environment)
    private let margin: CGFloat = 16

    private let isDark = ProcessInfo.processInfo.environment["DPIP_FIXTURE_DARK"] == "1"

    init() {
        NSTimeZone.default = WeatherScenario.timeZone
    }

    var body: some Scene {
        WindowGroup {
            fixture
        }
    }

    @ViewBuilder
    private var fixture: some View {
        #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            let selection = environment["DPIP_FIXTURE_EEW_EPICENTER"]
            if let state = environment["DPIP_FIXTURE_EEW_STATE"], let report = eewReport(state) {
                EEWSurfaceFixture(
                    scenario: state, report: report, showsIslandSizes: true,
                    showsCarPlaySizes: environment["DPIP_FIXTURE_EEW_CARPLAY"] == "1",
                    lockScreenWidth: environment["DPIP_FIXTURE_EEW_WIDE"] == "1" ? 390 : 320)
                    .environment(\.locale, scenario.locale)
                    .preferredColorScheme(isDark ? .dark : .light)
            } else if selection == "1" {
                epicenterAccessibilityFixture
            } else if selection == "widths", let report = EEWEpicenterPreview.directionalOffshore.report {
                epicenterWidths(report)
            } else if let selection, let scenario = EEWEpicenterPreview.allCases.first(where: {
                String(describing: $0) == selection
            }), let report = scenario.report {
                EEWSurfaceFixture(scenario: selection, report: report)
            } else {
                weatherFixture
            }
        #else
            weatherFixture
        #endif
    }

    #if DEBUG
    private func eewReport(_ state: String) -> EEWActivityReport? {
        let sample: EEWActivityReport?
        switch state {
        case "cancelled": sample = EEWEpicenterPreview.cancelled.report
        case "unavailable": sample = EEWEpicenterPreview.unavailable.report
        case "countdown": sample = EEWCountdownPreview.nineSeconds.report
        case "arrived": sample = EEWCountdownPreview.arrived.report
        case "unknown", "zero":
            // A report without origin time can still provide a source for the
            // local estimate. Neither fixture has an arrival time.
            sample = fixtureEEWReport(
                "1|123|0||23.85|121.62|花蓮縣壽豐鄉東南方外海|6.1|15|0",
                provider: "cwa", scale: state == "zero" ? 0 : nil)
        case "estimated", "live":
            let localNsspe = state == "live" ? 4 : 0
            sample = fixtureEEWReport(
                "1|123|8|1800000000|23.85|121.62|花蓮縣壽豐鄉東南方外海|6.1|15|4|6|2|\(localNsspe)",
                provider: "trem", scale: 4)
        case "no-source":
            sample = fixtureEEWReport(
                "1|123|8|1800000000|23.85|121.62|花蓮縣壽豐鄉近海|1.0|10|2|6|2|5",
                provider: "trem")
        case "missing-magnitude":
            sample = fixtureEEWReport(
                "1|123|0|1800000000|23.85|121.62|花蓮縣壽豐鄉近海||0|4", provider: "cwa")
        case "missing-depth":
            sample = fixtureEEWReport(
                "1|123|0|1800000000|23.85|121.62|花蓮縣壽豐鄉近海|6.1||4", provider: "cwa")
        case "long-countdown": sample = EEWCountdownPreview.tenMinutes.report
        case "epicenter": sample = EEWEpicenterPreview.directionalOffshore.report
        case "low-confidence", "low-confidence-shorter-serial", "assumed-source", "usable-confidence":
            let origin = Int(EEWCountdownPreview.now.timeIntervalSince1970)
            let magnitude = state == "assumed-source" ? "1.0" : "6.1"
            let rank = state == "usable-confidence" ? 4 : 2
            let serial = state == "low-confidence-shorter-serial" ? 1234567 : 1234567890
            sample = fixtureEEWReport(
                "1|\(serial)|11|\(origin)|23.85|121.62|花蓮縣壽豐鄉東南方外海|\(magnitude)|10|\(rank)|6|2|5|2|2",
                provider: "trem", scale: 4)
        case "normal", "emergency", "final":
            let flags = ["normal": 0, "emergency": 1, "final": 3][state]!
            let now = EEWCountdownPreview.now
            let origin = Int(now.timeIntervalSince1970)
            let provider = state == "final" ? "trem" : "cwa"
            let data = "1|123|\(flags)|\(origin)|23.85|121.62|花蓮縣壽豐鄉東南方外海|6.1|15|4|9"
            sample = EEWPayload(data, provider: provider).map {
                EEWActivityReport(
                    payload: $0, estimate: .init(scale: 4, intensity: 4, sArrivalMs: 83_000), isStale: false, now: now)
            }
        default: sample = nil
        }
        guard let sample else { return nil }
        return EEWActivityReport(
            payload: sample.payload, estimate: sample.estimate, isStale: sample.isStale, now: sample.now,
            strings: EEWStrings { EEWText.string($0, bundle: scenario.bundle) })
    }

    private func fixtureEEWReport(_ data: String, provider: String, scale: Int? = nil) -> EEWActivityReport? {
        EEWPayload(data, provider: provider).map { payload in
            EEWActivityReport(
                payload: payload,
                estimate: scale.map { .init(scale: $0, intensity: Double($0), sArrivalMs: 20_000) },
                isStale: false, now: EEWCountdownPreview.now)
        }
    }

    @ViewBuilder
    private var epicenterAccessibilityFixture: some View {
        if let report = EEWEpicenterPreview.directionalOffshore.report {
            VStack(alignment: .leading, spacing: 16) {
                EEWLockScreenView(report: report).frame(width: 320)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("eew-lock-screen")
                EEWIslandExpandedCenter(report: report).frame(width: 96)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("eew-island-expanded")
                HStack(spacing: 8) {
                    EEWWatchView(report: report).frame(width: 152, height: 69.5)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("eew-small-family")
                    EEWWatchView(report: report).frame(width: 170, height: 78)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("eew-carplay-reference")
                }
                EEWEpicenterView(report: report)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 50, alignment: .leading)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("eew-epicenter-truncated")
            }
            .environment(\.eewCountdownFrozenAt, report.now)
        }
    }
    #endif

    private var weatherFixture: some View {
        ZStack {
            Color.gray.opacity(0.25).ignoresSafeArea()

            // A sibling of the widget: its accessibility frame cannot grow
            // when the widget's descendants overflow the clipped card.
            Rectangle()
                .fill(isDark ? .black : .white)
                .frame(width: scenario.card.width, height: scenario.card.height)
                .accessibilityLabel("Fixture presentation boundary")
                .accessibilityIdentifier("widget-presentation-boundary")

            weatherView
                .environment(\.locale, scenario.locale)
                .environment(\.timeZone, WeatherScenario.timeZone)
                .environment(\.dynamicTypeSize, scenario.dynamicTypeSize)
                .environment(\.colorScheme, isDark ? .dark : .light)
                .frame(width: scenario.card.width - 2 * margin, height: scenario.card.height - 2 * margin,
                       alignment: .topLeading)
                .padding(margin)
                .clipped()
        }
    }

    @ViewBuilder
    private var weatherView: some View {
        if scenario.family == .small {
            SmallCurrentWeatherView(entry: scenario.entry, localizationBundle: scenario.bundle)
        } else if scenario.family == .large {
            LargeCurrentWeatherView(entry: scenario.entry, localizationBundle: scenario.bundle)
        } else {
            MediumCurrentWeatherView(entry: scenario.entry, localizationBundle: scenario.bundle)
        }
    }
}

#if DEBUG
    private func epicenterWidths(_ report: EEWActivityReport) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Epicenter fitting")
                .font(.headline)
            ForEach([200, 150, 96, 50], id: \.self) { width in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(width) pt").font(.caption).foregroundStyle(.secondary)
                    EEWEpicenterView(report: report)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: CGFloat(width), alignment: .leading)
                        .padding(.vertical, 6)
                        .background(.secondary.opacity(0.12))
                }
            }
        }
        .padding()
    }

    private struct EEWSurfaceFixture: View {
        let scenario: String
        let report: EEWActivityReport
        var showsIslandSizes = false
        var showsCarPlaySizes = false
        var lockScreenWidth: CGFloat = 320
        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            Group {
                if showsCarPlaySizes {
                    carPlayCards
                } else {
                    surfaces
                }
            }
            .environment(\.eewCountdownFrozenAt, report.now)
            .padding(.vertical, 8)
        }

        private var surfaces: some View {
            VStack(alignment: .leading, spacing: 16) {
                Text(verbatim: scenario)
                    .font(.headline)
                section("Lock Screen · \(Int(lockScreenWidth)) pt") {
                    EEWLockScreenView(report: report)
                        .frame(width: lockScreenWidth)
                        .background(report.style.tint(for: colorScheme).color, in: .rect(cornerRadius: 24))
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("eew-state-lock")
                }
                section("Dynamic Island Expanded · 350 pt") {
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            EEWIslandExpandedLeading(report: report)
                            EEWIslandExpandedCenter(report: report)
                            EEWIslandExpandedArrival(report: report)
                        }
                        EEWIslandExpandedBottom(report: report)
                    }
                    .padding(EEWIslandExpandedLayout.margin)
                    .frame(width: 350)
                    .environment(\.colorScheme, .dark)
                    .background(.black, in: .rect(cornerRadius: 38))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("eew-state-expanded")
                }
                HStack(alignment: .top, spacing: 8) {
                    section("Small Family · 152 × 69.5") {
                        smallCard(width: 152, height: 69.5)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("eew-state-watch")
                    }
                    section("CarPlay · 170 × 78") {
                        smallCard(width: 170, height: 78)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("eew-state-carplay")
                    }
                }
                if showsIslandSizes {
                    HStack(alignment: .top, spacing: 10) {
                        section("Compact") {
                            compact(width: 62.33, height: 36.67)
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("eew-state-compact")
                        }
                        section("Compact · 28 pt") {
                            compact(width: 28, height: 28, limitedInWidth: true)
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("eew-state-compact-narrow")
                        }
                        section("Minimal · 28 pt") {
                            EEWIslandMinimal(report: report).presentation(limitedInWidth: true)
                                .environment(\.colorScheme, .dark)
                                .frame(width: 28, height: 28)
                                .background(.black, in: Circle())
                                .clipShape(Circle())
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("eew-state-minimal")
                        }
                    }
                }
            }
        }

        private var carPlayCards: some View {
            VStack(alignment: .leading, spacing: 16) {
                Text(verbatim: scenario).font(.headline)
                section("CarPlay · 170 × 78") { smallCard(width: 170, height: 78) }
                section("CarPlay · 240 × 78") { smallCard(width: 240, height: 78) }
                section("CarPlay · 240 × 100") { smallCard(width: 240, height: 100) }
            }
        }

        private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: title).font(.caption).foregroundStyle(.secondary)
                content()
            }
        }

        private func smallCard(width: CGFloat, height: CGFloat) -> some View {
            EEWWatchView(report: report)
                .frame(width: width, height: height)
                .background(report.style.tint(for: colorScheme).color, in: .rect(cornerRadius: 12))
        }

        private func compact(width: CGFloat, height: CGFloat, limitedInWidth: Bool = false) -> some View {
            HStack(spacing: 4) {
                EEWIslandCompactLeading(report: report)
                    .frame(width: width, height: height)
                    .background(.black, in: Capsule())
                    .clipShape(Capsule())
                let trailing = EEWIslandCompactTrailing(report: report)
                if limitedInWidth, report.kind == .cancelled {
                    trailing.presentation(limitedInWidth: true)
                } else {
                    trailing
                        .frame(width: width, height: height)
                        .background(.black, in: Capsule())
                        .clipShape(Capsule())
                }
            }
            .environment(\.colorScheme, .dark)
        }
    }

    @available(iOS 17.0, *)
    #Preview("Adaptive Epicenter — Small Family (152 × 69.5 / 170 × 78 pt)", traits: .sizeThatFitsLayout) {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(EEWEpicenterPreview.allCases) { scenario in
                if let report = scenario.report {
                    HStack(spacing: 8) {
                        EEWWatchView(report: report).frame(width: 152, height: 69.5)
                        EEWWatchView(report: report).frame(width: 170, height: 78)
                    }
                }
            }
        }
        .environment(\.eewCountdownFrozenAt, EEWEpicenterPreview.now)
        .preferredColorScheme(.dark)
        .padding(8)
    }

    @available(iOS 17.0, *)
    #Preview("Adaptive Epicenter — Full, Concise, Regional, Truncated", traits: .sizeThatFitsLayout) {
        if let report = EEWEpicenterPreview.directionalOffshore.report {
            epicenterWidths(report)
        }
    }
#endif

private struct WeatherScenario {
    enum Family: String {
        case small, medium, large
    }

    private enum Card: String {
        case narrow, wide

        func size(for family: Family) -> CGSize {
            switch (family, self) {
            case (.small, .narrow): CGSize(width: 158, height: 158)
            case (.small, .wide): CGSize(width: 170, height: 170)
            case (.medium, .narrow): CGSize(width: 338, height: 158)
            case (.medium, .wide): CGSize(width: 364, height: 170)
            case (.large, .narrow): CGSize(width: 319, height: 318)
            case (.large, .wide): CGSize(width: 350, height: 365)
            }
        }
    }

    private enum Forecast: String {
        case fresh, stale, expired, unavailable

        var publicationAge: TimeInterval? {
            switch self {
            case .fresh: 15 * 60
            case .stale: 45 * 60
            case .expired: 135 * 60
            case .unavailable: nil
            }
        }
    }

    private enum Language: String {
        case en, traditionalChinese = "zh-Hant", simplifiedChinese = "zh-Hans", ja, ko

        var locale: Locale {
            switch self {
            case .en: Locale(identifier: "en_US")
            case .traditionalChinese: Locale(identifier: "zh_Hant_TW")
            case .simplifiedChinese: Locale(identifier: "zh_Hans_CN")
            case .ja: Locale(identifier: "ja_JP")
            case .ko: Locale(identifier: "ko_KR")
            }
        }

        var bundle: Bundle {
            Bundle(url: Bundle.main.url(forResource: rawValue, withExtension: "lproj")!)!
        }
    }

    private enum TextSize: String {
        case xSmall, small, medium, normal, larger, xxLarge, xxxLarge
        case accessibility, accessibility2, accessibility3, accessibility4, accessibility5

        var dynamicTypeSize: DynamicTypeSize {
            switch self {
            case .xSmall: .xSmall
            case .small: .small
            case .medium: .medium
            case .normal: .large
            case .larger: .xLarge
            case .xxLarge: .xxLarge
            case .xxxLarge: .xxxLarge
            case .accessibility: .accessibility1
            case .accessibility2: .accessibility2
            case .accessibility3: .accessibility3
            case .accessibility4: .accessibility4
            case .accessibility5: .accessibility5
            }
        }
    }

    private enum Location: String {
        case short, long, compact, xitun, longChinese, longJapanese, shortJapanese, shortKorean

        var name: String {
            switch self {
            case .short: "Taichung Xitun"
            case .compact: "Xitun"
            case .long: "Taichung City Xitun District Shuinan Central Park"
            case .xitun: "西屯"
            case .longChinese: "臺中市西屯區臺灣大道三段"
            case .longJapanese: "東京都千代田区丸の内一丁目"
            case .shortJapanese: "丸の内"
            case .shortKorean: "시툰"
            }
        }
    }

    private enum SmallObservation: String {
        case regular, heavyRain, dry, missingValues, noSnapshot

        var values: (temperature: Double?, humidity: Int?, rain: Double?) {
            switch self {
            case .regular: (32, 100, 123.4)
            case .heavyRain: (32, 100, 1234.5)
            case .dry: (32, 0, 0)
            case .missingValues, .noSnapshot: (nil, nil, nil)
            }
        }
    }

    static let timeZone = TimeZone(identifier: "Asia/Taipei")!
    private let forecast: Forecast
    private let language: Language
    private let textSize: TextSize
    private let location: Location
    private let smallObservation: SmallObservation
    let family: Family
    let card: CGSize

    init(environment: [String: String]) {
        family = Self.option("DPIP_FIXTURE_FAMILY", default: .medium, environment: environment)
        forecast = Self.option("DPIP_FIXTURE_FORECAST", default: .stale, environment: environment)
        language = Self.option("DPIP_FIXTURE_LANGUAGE", default: .en, environment: environment)
        textSize = Self.option("DPIP_FIXTURE_TEXT_SIZE", default: .normal, environment: environment)
        location = Self.option("DPIP_FIXTURE_LOCATION", default: .short, environment: environment)
        smallObservation = Self.option("DPIP_FIXTURE_SMALL_OBSERVATION", default: .regular, environment: environment)
        card = Self.option("DPIP_FIXTURE_CARD", default: Card.narrow, environment: environment).size(for: family)
    }

    private static func option<Value: RawRepresentable>(
        _ key: String, default defaultValue: Value, environment: [String: String]
    ) -> Value where Value.RawValue == String {
        guard let rawValue = environment[key] else { return defaultValue }
        guard let value = Value(rawValue: rawValue) else {
            preconditionFailure("Unsupported WidgetFixture option \(key)=\(rawValue)")
        }
        return value
    }

    var locale: Locale { language.locale }
    var bundle: Bundle { language.bundle }
    var dynamicTypeSize: DynamicTypeSize { textSize.dynamicTypeSize }

    var entry: DPIPWidgetEntry {
        // 15:21 entry date and 14:21 observation, both in Taipei.
        let date = ISO8601DateFormatter().date(from: "2026-09-25T07:21:00Z")!
        let observationDate = date.addingTimeInterval(-3600)
        let observation = family == .small ? smallObservation : .regular
        if observation == .noSnapshot {
            return DPIPWidgetEntry(date: date, snapshot: nil, isStale: false, isNight: false)
        }
        let values = observation.values
        let snapshot = CurrentWeatherWidgetSnapshot(
            schemaVersion: 7, sourceIdentifier: "current-location", regionCode: "407",
            regionName: location.name, observationTime: Int(observationDate.timeIntervalSince1970),
            stationName: "Taichung", weather: "雷雨", weatherCode: 319, condition: .thunderstorm,
            isNight: false, nextDayNightTransitionTime: Int(date.addingTimeInterval(3600).timeIntervalSince1970),
            calibratedTimeOffsetMilliseconds: 0, temperature: values.temperature, humidity: values.humidity,
            rain: values.rain,
            windDirection: "NE", windSpeed: 12.3, apparentTemperature: 38
        )
        let forecastSnapshot = forecast.publicationAge.map { age in
            ForecastWidgetSnapshot(
                sourceIdentifier: "current-location", regionCode: "407",
                updateTime: Int64(date.addingTimeInterval(-age).timeIntervalSince1970 * 1000),
                receivedAt: Int64(date.timeIntervalSince1970 * 1000),
                points: (16...20).map { hour in
                    ForecastWidgetPoint(
                        time: "\(hour):00", temperature: Double(hour + 6),
                        weather: "晴", weatherCode: 100, pop: (hour - 14) * 10
                    )!
                }
            )!
        }
        return DPIPWidgetEntry(date: date, snapshot: snapshot, isStale: false, isNight: false, forecast: forecastSnapshot)
    }
}
