import Foundation
import SwiftUI

/// Every rule that decides what the EEW Live Activity shows, kept out of the
/// views so the widget, the app and the native tests share one copy. The
/// rules are notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §3.
///
/// The layout is fixed: every value has one place and keeps it, with "—" when
/// the value is missing, because people read this during an earthquake and
/// must not have to search for anything. So these rules choose values and
/// colours, never which slots exist.
enum EEWPresentation {
    enum Kind: Equatable {
        /// alert flag: 緊急地震速報.
        case emergency
        /// 地震速報.
        case standard
        /// 取消報.
        case cancelled
    }

    /// TREM's three precision kinds; CWA has none.
    enum Precision: Equatable {
        /// 假定震源: no source-parameter estimate (M1.0, 10 km placeholders).
        case assumed
        /// 精度低: rk 1–2.
        case low
        /// 精度可用: rk 3–4.
        case usable
    }

    enum Arrival: Equatable {
        case countdown(Date)
        case arrived
        case unavailable
        case cancelled
    }

    /// The TREM note (§3.1, trem-monitor's eew-note order with this
    /// format's fields), one per report, first match wins.
    enum Note: Equatable {
        /// ⓪ — always the fixed text; the feed's comment is not sent (§8-2).
        case cancelled
        /// ① 最終報 of an alert.
        case finalAlert
        /// ② The maximum estimate is 6弱 or above.
        case strongShaking
        /// ③ The event's first alert report, and ⑧ any other alert.
        case alertIssued
        /// ④ The local nsspe is above the app's own local estimate; carries
        /// the local nsspe.
        case acceleration(Int)
        /// ⑤ an nsspe list exists, or ⑥ rk 1–2 with a maximum estimate.
        case direct
        /// ⑦ rk 1–2 and no maximum estimate.
        case lowPrecision
    }

    struct Style: Equatable {
        let background: EEWRGB
        let foreground: EEWRGB
        /// `activityBackgroundTint`.
        let tint: EEWRGB
        let lightTint: EEWRGB

        func tint(for scheme: ColorScheme) -> EEWRGB {
            scheme == .dark ? tint : lightTint
        }
    }

    static func kind(for payload: EEWPayload) -> Kind {
        if payload.isCancelled { return .cancelled }
        return payload.isAlert ? .emergency : .standard
    }

    /// nil for CWA, a cancellation, and a TREM report without rk.
    static func precision(for payload: EEWPayload) -> Precision? {
        guard payload.source == .trem, !payload.isCancelled else { return nil }
        if payload.hasNoSource { return .assumed }
        switch payload.rk {
        case 1, 2: return .low
        case 3, 4: return .usable
        default: return nil
        }
    }

    static func style(for payload: EEWPayload) -> Style {
        switch kind(for: payload) {
        case .cancelled:
            return Style(background: 0x48484A, foreground: 0xE5E5EA, tint: 0x1C1C1E, lightTint: 0xF2F2F7)
        case .emergency:
            return Style(background: 0xFF0000, foreground: .white, tint: 0x3A0808, lightTint: 0xFDE8E8)
        case .standard where payload.source == .cwa:
            return Style(background: 0xFFAA00, foreground: .black, tint: 0x211B04, lightTint: 0xFFF4D6)
        case .standard where precision(for: payload) == .usable:
            return Style(background: 0xFFC800, foreground: .black, tint: 0x211B04, lightTint: 0xFFF4D6)
        case .standard:
            // 精度低, 假定震源, and a TREM report with no rk at all.
            return Style(background: 0x003264, foreground: .white, tint: 0x07162A, lightTint: 0xE6F0FA)
        }
    }

    static func precisionDot(_ precision: Precision) -> EEWRGB {
        precision == .usable ? 0xFFC800 : 0x0064C8
    }

    /// The report has source parameters to show and estimate from.
    static func hasSource(_ payload: EEWPayload) -> Bool {
        !payload.isCancelled && !payload.hasNoSource
    }

    /// `estimateLocalShaking` for the observer, or nil when it cannot be made:
    /// a cancellation, no source parameters, no epicentre, no observer, or no
    /// table in the App Group (the app has not run since it was installed).
    static func localEstimate(
        for payload: EEWPayload, observer: EEWLocalShaking.Point?, table: EEWSWaveTable?
    ) -> EEWLocalShaking.Estimate? {
        guard hasSource(payload), let epicenter = payload.epicenterCoordinate,
              let magnitude = payload.magnitude, let depth = payload.depthKm,
              let observer, let table else { return nil }
        return EEWLocalShaking.estimate(
            magnitude: magnitude, depth: depth,
            epicenter: .init(latitude: epicenter.latitude, longitude: epicenter.longitude),
            observer: observer, table: table)
    }

    /// When the S wave reaches the observer.
    static func arrivalDate(for payload: EEWPayload, estimate: EEWLocalShaking.Estimate?) -> Date? {
        guard let origin = payload.origin, let estimate else { return nil }
        return origin.addingTimeInterval(TimeInterval(estimate.sArrivalMs) / 1000)
    }

    /// The local intensity, nil while not determined (「—」); 0 is "not felt".
    ///
    /// CWA: the estimate. TREM: max(estimate, local nsspe); without source
    /// parameters the local nsspe alone. A local nsspe of 0 means the township
    /// is not listed, never "0級".
    static func localIntensity(for payload: EEWPayload, estimate: EEWLocalShaking.Estimate?) -> Int? {
        guard !payload.isCancelled else { return nil }
        let nsspe = payload.localNsspe.flatMap { $0 > 0 ? $0 : nil }
        if payload.hasNoSource { return EEWIntensity.determined(nsspe) }
        return EEWIntensity.determined([estimate?.scale, nsspe].compactMap { $0 }.max())
    }

    /// The township is in the nsspe list: the block gets its white ring and
    /// the label becomes 所在地・即時, with or without a magnitude.
    static func localIsLive(for payload: EEWPayload) -> Bool {
        payload.source == .trem && !payload.isCancelled && (payload.localNsspe ?? 0) > 0
    }

    /// 最大預估: the report's own field, as is; empty is 「—」, 0 is 「0級」.
    static func maxIntensity(for payload: EEWPayload) -> Int? {
        guard !payload.isCancelled else { return nil }
        return EEWIntensity.determined(payload.maxIntensity)
    }

    /// What the countdown slot shows.
    ///
    /// The widget cannot redraw itself at an arbitrary moment: it is drawn
    /// when content arrives, when the system marks it stale, and when it
    /// ends. So the sender sends the current content again at the township
    /// centre's arrival + 2 s and after any 30 s with nothing sent, until the
    /// event ends (§9.8), and a render after the widget's own computed arrival
    /// shows 抵達. The push's stale-date (that same arrival + 2 s), which
    /// ActivityKit reports as `isStale`, shows 抵達 too, but the system marks
    /// it no sooner than about 120 s after the last content (§9.6): a
    /// backstop. Neither applies to a report with no epicentre or no source
    /// parameters: there is no arrival to compute, and a stale-date then only
    /// stands in for a missed end.
    ///
    /// A TREM final report counts down like any other: the sender keeps the
    /// activity up after it until the event ends. One that still ends the
    /// activity with the final report leaves the count stopped at zero, never
    /// drawn again.
    static func arrival(
        for payload: EEWPayload, estimate: EEWLocalShaking.Estimate?, isStale: Bool, now: Date
    ) -> Arrival {
        if payload.isCancelled { return .cancelled }
        guard hasSource(payload), payload.epicenterCoordinate != nil else { return .unavailable }
        if isStale { return .arrived }
        guard let arrival = arrivalDate(for: payload, estimate: estimate) else { return .unavailable }
        if now >= arrival { return .arrived }
        return .countdown(arrival)
    }

    /// The §3.1 note, in trem-monitor's order. CWA reports carry no note.
    ///
    /// An empty maximum estimate counts as 0. ④ compares the township's own
    /// nsspe with the app's own estimate for it — the same pair the ring and
    /// the local intensity show — and counts a missing estimate (no source
    /// parameters, or nothing in the App Group) as 0.
    static func note(for payload: EEWPayload, estimate: EEWLocalShaking.Estimate?) -> Note? {
        guard payload.source == .trem else { return nil }
        if payload.isCancelled { return .cancelled }
        if payload.isFinal && payload.isAlert { return .finalAlert }
        let maximum = payload.maxIntensity ?? 0
        if maximum >= 7 { return .strongShaking }
        if let serial = payload.serial, serial == payload.firstAlertSerial { return .alertIssued }
        let localNsspe = payload.localNsspe ?? 0
        let appEstimate = payload.hasNoSource ? 0 : (estimate?.scale ?? 0)
        if localNsspe > appEstimate { return .acceleration(localNsspe) }
        if payload.flags.contains(.hasNsspe) { return .direct }
        if payload.rk == 1 || payload.rk == 2 { return maximum > 0 ? .direct : .lowPrecision }
        return payload.isAlert ? .alertIssued : nil
    }

    /// Only the TREM cards carry 最終結果應以氣象署發布之內容為準.
    static func showsDisclaimer(_ payload: EEWPayload) -> Bool {
        payload.source == .trem
    }

    static func islandArrivalSymbol(for arrival: Arrival) -> String {
        switch arrival {
        case .arrived: return "checkmark"
        case .countdown: return "clock"
        case .unavailable: return "clock.badge.questionmark"
        case .cancelled: return "xmark"
        }
    }

    static func islandTimerSample(arrival: Date?, now: Date) -> String {
        guard let arrival else { return "8:88" }
        // Reserve the maximum remaining digit count at this render. A countdown
        // can only lose digits while the extension sleeps; an update renders a
        // new envelope. This is not displayed ETA data.
        let duration = max(0, arrival.timeIntervalSince(now))
        // The system countdown rounds a fractional remaining second up: 599.9s
        // still displays 10:00. Floor division would reserve only 8:88 and clip
        // the first second of the wider value in an archived widget layout.
        let minutes = Int(ceil(duration) / 60)
        return String(repeating: "8", count: max(1, String(minutes).count)) + ":88"
    }
}

/// How the countdown counts, chosen when the activity is drawn. Both are the
/// system's own timers, so they keep going while the extension sleeps, and
/// both **stop at zero**: a count that went on past the arrival would read as
/// time left while the shaking arrives, and the next redraw is the sender's
/// (§9.8) — timed for the township centre, which can be seconds after the
/// arrival here, or a keepalive up to 30 s away.
///
/// - `.seconds`: up to 59 s left, on iOS 18 and later, whole seconds
///   (「45 秒」): `SystemFormatStyle.Timer` with one field, which rounds up and
///   stops at 「0秒」. Above 59 s that style can only say 「1分」.
/// - `.minutes`: otherwise, m:ss (「1:23」): `Text(timerInterval:)`, which
///   stops at 0:00.
///
/// `SystemFormatStyle.DateOffset` would give whole seconds above a minute too,
/// but counts back up past its date, so it is not used. Only system styles
/// keep counting in a Live Activity: a custom `DiscreteFormatStyle` or a
/// static string does not, and `dateRange` + `ComponentsFormatStyle` stalls.
@available(iOS 16.1, *)
enum EEWCountdownFormat: Equatable {
    case seconds(Range<Date>)
    case minutes(ClosedRange<Date>)

    /// The longest countdown the seconds style can still write in seconds.
    static let secondsLimit: TimeInterval = 59

    /// The digits the seconds slot holds: two, since seconds only run from
    /// [secondsLimit] down. The slot is the wider of this and m:ss
    /// (「8:88」), so a redraw that switches formats never moves it. A third
    /// digit would widen every slot by one for a value never drawn, and that
    /// is what pushed the watch layout past the Smart Stack's width.
    static let secondsSample = "88"

    /// The language the seconds are drawn in: its 「45秒」 is the number and
    /// one glyph, which `EEWCountdownDigits` cuts down to the number.
    static let digitsLocale = Locale(identifier: "ja_JP")

    init(arrival: Date, now: Date) {
        let start = min(now, arrival)
        if #available(iOS 18.0, *), arrival.timeIntervalSince(now) <= Self.secondsLimit {
            self = .seconds(start..<arrival)
        } else {
            self = .minutes(start...arrival)
        }
    }

    /// The system timer, or a fixed reading at [frozenAt] in previews and tests.
    func text(locale: Locale, frozenAt: Date?) -> Text {
        switch self {
        case .seconds(let range):
            if #available(iOS 18.0, *) {
                let style = Self.secondsStyle(range).locale(locale)
                if let frozenAt { return Text(style.format(frozenAt)) }
                return Text(.currentDate, format: style)
            }
            return Text(timerInterval: range.lowerBound...range.upperBound, countsDown: true, showsHours: false)
        case .minutes(let range):
            if let frozenAt {
                let remaining = range.upperBound.timeIntervalSince(max(range.lowerBound, frozenAt))
                let seconds = Int(ceil(max(0, remaining)))
                return Text(verbatim: Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond).locale(locale)))
            }
            return Text(timerInterval: range, countsDown: true, showsHours: false)
        }
    }

    /// What the seconds style reads at [date], as plain text (tests).
    @available(iOS 18.0, *)
    func secondsString(at date: Date, locale: Locale) -> String? {
        guard case .seconds(let range) = self else { return nil }
        return String(Self.secondsStyle(range).locale(locale).format(date).characters)
    }

    @available(iOS 18.0, *)
    private static func secondsStyle(_ range: Range<Date>) -> SystemFormatStyle.Timer {
        SystemFormatStyle.Timer(countingDownIn: range, showsHours: false, maxFieldCount: 1)
    }
}

/// DPIP's 0–9 intensity ordinal (CWA's scale: 5 = 5弱 … 9 = 7).
enum EEWIntensity {
    enum Grade: Equatable {
        case level(Int)
        case weak(Int)
        case strong(Int)
    }

    /// 0–9, or nil for "not determined" (missing, or out of range). 0 is a
    /// real value — "not felt", 「0級」 — and is not the same as nil (§2.3).
    static func determined(_ ordinal: Int?) -> Int? {
        guard let ordinal, (0...9).contains(ordinal) else { return nil }
        return ordinal
    }

    static func grade(_ ordinal: Int?) -> Grade? {
        switch determined(ordinal) {
        case 5: return .weak(5)
        case 6: return .strong(5)
        case 7: return .weak(6)
        case 8: return .strong(6)
        case 9: return .level(7)
        case let level?: return .level(level)
        case nil: return nil
        }
    }
}

/// An opaque sRGB colour as 0xRRGGBB, so tests can pin the exact palette.
struct EEWRGB: Hashable, ExpressibleByIntegerLiteral {
    let hex: UInt32

    init(integerLiteral hex: UInt32) {
        self.hex = hex
    }

    static let white: EEWRGB = 0xFFFFFF
    static let black: EEWRGB = 0x000000

    var color: Color {
        Color(
            .sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// trem-monitor's intensity palette, which the app's own matches
/// (lib/shared/seismic/intensity_colors.dart). Text is black on 4, 5弱 and 5強
/// and white on the rest — a fixed rule, not a contrast computation, so the
/// same level always looks the same everywhere.
enum EEWIntensityColor {
    static func background(for ordinal: Int?) -> EEWRGB {
        switch EEWIntensity.determined(ordinal) {
        case 1: return 0x003264
        case 2: return 0x0064C8
        case 3: return 0x1E9632
        case 4: return 0xFFC800
        case 5: return 0xFF9600
        case 6: return 0xFF6400
        case 7: return 0xFF0000
        case 8: return 0xC00000
        case 9: return 0x9600C8
        default: return 0x48484A
        }
    }

    static func foreground(for ordinal: Int?) -> EEWRGB {
        switch EEWIntensity.determined(ordinal) {
        case 4, 5, 6: return .black
        default: return .white
        }
    }

    static func color(for ordinal: Int?) -> Color { background(for: ordinal).color }
}

/// Live Activity text, looked up so that a missing translation shows English
/// rather than the key itself.
///
/// Foundation does not fall back per key: once it picks a language for the
/// bundle (ja, because the weather strings have ja), a key with no ja entry
/// comes back as the key. That is how every eew.* string rendered as
/// `eew.title`-style keys under Japanese. A language the catalog has no entry
/// for at all (th, vi, id, …) already falls back to English through the
/// development region; this covers the other case.
@available(iOS 16.1, *)
enum EEWText {
    static func string(_ key: String, bundle: Bundle = .main) -> String {
        let value = bundle.localizedString(forKey: key, value: nil, table: nil)
        guard value == key,
              let path = bundle.path(forResource: "en", ofType: "lproj"),
              let english = Bundle(path: path) else { return value }
        return english.localizedString(forKey: key, value: nil, table: nil)
    }
}

/// Every string the Live Activity shows, formatted. The lookup is injectable so
/// tests can render with the catalog's own zh-Hant text.
@available(iOS 16.1, *)
struct EEWStrings {
    let lookup: (String) -> String

    static let main = EEWStrings { EEWText.string($0) }

    static let placeholder = "—"

    private func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: lookup(key), arguments: arguments)
    }

    func kind(_ kind: EEWPresentation.Kind) -> String {
        switch kind {
        case .emergency: return lookup("eew.kind.emergency")
        case .standard: return lookup("eew.kind.standard")
        case .cancelled: return lookup("eew.kind.cancelled")
        }
    }

    /// #3, #6(最終), #2(取消); #— without a serial.
    func reportNumber(_ payload: EEWPayload) -> String {
        guard let serial = payload.serial else { return "#" + Self.placeholder }
        if payload.isCancelled { return format("eew.report.cancelled.format", serial) }
        if payload.isFinal { return format("eew.report.final.format", serial) }
        return "#\(serial)"
    }

    func spokenReportNumber(_ payload: EEWPayload) -> String {
        guard payload.isFinal, !payload.isCancelled else { return reportNumber(payload) }
        guard let serial = payload.serial else { return lookup("eew.report.spoken.final") }
        return format("eew.report.spoken.final.format", serial)
    }

    func source(_ source: EEWPayload.Source) -> String {
        source == .trem ? "TREM" : lookup("eew.source.cwa")
    }

    func precision(_ precision: EEWPresentation.Precision) -> String {
        switch precision {
        case .assumed: return lookup("eew.precision.assumed")
        case .low: return lookup("eew.precision.low")
        case .usable: return lookup("eew.precision.usable")
        }
    }

    /// Origin time as HH:mm:ss in Taiwan, as the app shows earthquake times.
    static func originTime(_ date: Date?) -> String {
        date.map(timeFormatter.string(from:)) ?? placeholder
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Taipei")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    func localLabel(live: Bool) -> String {
        lookup(live ? "eew.label.local.live" : "eew.label.local")
    }

    func spokenLocalLabel(live: Bool) -> String {
        lookup(live ? "eew.local.spoken.live" : "eew.local.spoken.estimate")
    }

    var sourceLabel: String { lookup("eew.label.source") }

    var cancelledTitle: String { lookup("eew.cancelled.title") }

    func spokenOriginTime(_ time: String) -> String {
        format("eew.origin.spoken.format", time)
    }

    /// The small unit after the countdown's digits: 秒, s.
    var secondsUnit: String { lookup("eew.unit.seconds") }

    var estimatedArrivalLabel: String { lookup("eew.label.arrival") }

    func arrivalLabel(_ arrival: EEWPresentation.Arrival) -> String {
        arrival == .arrived ? lookup("eew.label.arrived") : estimatedArrivalLabel
    }

    /// 抵達, 未提供 or 取消; nil while counting down.
    func slot(_ arrival: EEWPresentation.Arrival) -> String? {
        switch arrival {
        case .countdown: return nil
        case .arrived: return lookup("eew.arrived")
        case .unavailable: return lookup("eew.unavailable")
        case .cancelled: return lookup("eew.cancelled")
        }
    }

    func spokenArrivalStatus(_ arrival: EEWPresentation.Arrival) -> String {
        arrival == .unavailable ? lookup("eew.arrival.spoken.unavailable") : slot(arrival) ?? ""
    }

    /// The epicentre's name; 無震源參數推定 when TREM sent placeholders (its
    /// `eq.loc` is still sent, and ignored).
    func epicenter(_ payload: EEWPayload) -> String {
        if payload.isCancelled { return Self.placeholder }
        if payload.hasNoSource { return lookup("eew.noSource") }
        return payload.epicenter ?? Self.placeholder
    }

    /// Source names are verbatim in every UI language. Only the Taiwan directory's
    /// county/township names (including 台/臺 spellings) and the marine forms below
    /// have display variants. Distances, named sea areas, qualifiers and other
    /// writing systems keep the original, including their punctuation.
    func epicenterCandidates(_ payload: EEWPayload) -> [String] {
        let full = epicenter(payload)
        guard EEWPresentation.hasSource(payload), payload.epicenter != nil else { return [full] }
        return EEWEpicenterNames.candidates(for: full)
    }

    func magnitude(_ payload: EEWPayload) -> String? {
        guard EEWPresentation.hasSource(payload), let magnitude = payload.magnitude else { return nil }
        return String(format: "M%.1f", magnitude)
    }

    func depth(_ payload: EEWPayload) -> String? {
        guard EEWPresentation.hasSource(payload), let depth = payload.depthKm else { return nil }
        return String(format: "%.0f km", depth)
    }

    /// 0級, 4級, 5弱, or "—" while not determined.
    func intensity(_ ordinal: Int?) -> String {
        switch EEWIntensity.grade(ordinal) {
        case .level(let level): return format("eew.intensity.level.format", level)
        case .weak(let level): return format("eew.intensity.weak.format", level)
        case .strong(let level): return format("eew.intensity.strong.format", level)
        case nil: return Self.placeholder
        }
    }

    /// The Island's compact label: the plain levels lose their 級, 5弱 stays.
    func compactIntensity(_ ordinal: Int?) -> String {
        if case .level(let level) = EEWIntensity.grade(ordinal) { return String(level) }
        return intensity(ordinal)
    }

    func spokenIntensity(_ ordinal: Int?) -> String {
        switch EEWIntensity.grade(ordinal) {
        case .level(let level): return format("eew.intensity.spoken.level", level)
        case .weak(let level): return format("eew.intensity.spoken.weak", level)
        case .strong(let level): return format("eew.intensity.spoken.strong", level)
        case nil: return lookup("eew.intensity.spoken.none")
        }
    }

    /// 最大預估 5弱.
    func maxEstimate(_ ordinal: Int?) -> String {
        format("eew.maxEstimate.format", intensity(ordinal))
    }

    func spokenMaxEstimate(_ ordinal: Int?) -> String {
        format("eew.maxEstimate.spoken.format", spokenIntensity(ordinal))
    }

    func note(_ note: EEWPresentation.Note) -> String {
        switch note {
        case .cancelled: return lookup("eew.note.cancelled")
        case .finalAlert: return lookup("eew.note.final")
        case .strongShaking: return lookup("eew.note.strongShaking")
        case .alertIssued: return lookup("eew.note.alertIssued")
        case .acceleration(let ordinal): return format("eew.note.acceleration.format", intensity(ordinal))
        case .direct: return lookup("eew.note.direct")
        case .lowPrecision: return lookup("eew.note.lowPrecision")
        }
    }

    var disclaimer: String { lookup("eew.disclaimer") }
}

/// Matches source names against the widget's bundled township directory.
private enum EEWEpicenterNames {
    private final class ResourceBundle: NSObject {}

    private struct Directory: Decodable {
        struct Township: Decodable {
            let administrativeAreaName: String
            let displayName: String
        }

        let schemaVersion: Int
        let townships: [Township]
    }

    private static let townshipsByCounty: [String: [String]] = {
        let bundle = Bundle(for: ResourceBundle.self)
        guard let url = bundle.url(forResource: "WidgetTownshipDirectory", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let directory = try? JSONDecoder().decode(Directory.self, from: data),
              directory.schemaVersion == 1 else { return [:] }
        return Dictionary(grouping: directory.townships, by: \.administrativeAreaName)
            .mapValues { $0.map(\.displayName) }
    }()

    private static let sharedCountyStems = Set(
        Dictionary(grouping: townshipsByCounty.keys, by: { $0.dropLast() })
            .filter { $0.value.count > 1 }.keys
    )

    private static let marineSuffixes = ["東南方", "東北方", "西南方", "西北方", "東方", "西方", "南方", "北方", ""]
        .flatMap { [$0 + "近海", $0 + "外海"] }
    private static let inlandCounties: Set<String> = ["臺北市", "南投縣", "嘉義市"]

    // A township's administrative parent does not establish that it shares
    // the county's coast (e.g. 蘭嶼). The national coastal plan confirms these
    // townships share their county's mainland Pacific coast. Else keep the
    // township name. https://www.nlma.gov.tw/uploads/files/a390222a0b62d20b69188afe04a261fb.pdf
    private static let mainlandCoastalTownships: [String: Set<String>] = [
        "花蓮縣": ["秀林鄉", "新城鄉", "花蓮市", "吉安鄉", "壽豐鄉", "豐濱鄉"],
        "臺東縣": ["長濱鄉", "成功鎮", "東河鄉", "卑南鄉", "臺東市", "太麻里鄉", "大武鄉", "達仁鄉"],
    ]

    static func candidates(for full: String) -> [String] {
        let normalized = full.replacingOccurrences(of: "台", with: "臺")
        guard let county = townshipsByCounty.keys.first(where: { normalized.hasPrefix($0) }),
              let townships = townshipsByCounty[county] else { return [full] }

        let remainder = normalized.dropFirst(county.count)
        guard !remainder.isEmpty else { return [full] }
        let marine = marineSuffixes.first { remainder.hasSuffix($0) } ?? ""
        let township = String(remainder.dropLast(marine.count))
        guard township.isEmpty || townships.contains(township),
              marine.isEmpty || !inlandCounties.contains(county) else { return [full] }

        let countyStem = county.dropLast()
        let sourceCounty = full.prefix(county.count)
        let shortCounty = sharedCountyStems.contains(countyStem) ? sourceCounty : sourceCounty.dropLast()
        let townshipStem = township.dropLast()
        // 東區 needs its suffix to read as a place name instead of a bearing.
        let dropsTownshipSuffix = townshipStem.count > 1
            && townships.filter { $0.dropLast() == townshipStem }.count == 1
        let sourceTownship = full.dropFirst(county.count).prefix(township.count)
        let shortTownship = dropsTownshipSuffix ? sourceTownship.dropLast() : sourceTownship
        var candidates = [full]
        if townshipStem != countyStem {
            candidates.append(String(shortCounty) + shortTownship + marine)
        }

        if marine.isEmpty {
            candidates.append(String(sourceCounty))
        } else if township.isEmpty || mainlandCoastalTownships[county]?.contains(township) == true {
            // Omitting the direction generalizes the area. Moving the
            // direction from a township to its county would change its origin.
            candidates.append(String(shortCounty) + marine.suffix(2))
        }

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }
}
