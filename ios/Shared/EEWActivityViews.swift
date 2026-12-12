import SwiftUI
import WidgetKit

/// One report, resolved for display: what every EEW Live Activity view reads.
/// Shared with the app so the native tests can lay the views out.
@available(iOS 16.1, *)
struct EEWActivityReport {
    let payload: EEWPayload
    let estimate: EEWLocalShaking.Estimate?
    let isStale: Bool
    let now: Date
    let strings: EEWStrings

    init(
        payload: EEWPayload, estimate: EEWLocalShaking.Estimate?, isStale: Bool, now: Date = .now,
        strings: EEWStrings = .main
    ) {
        self.payload = payload
        self.estimate = estimate
        self.isStale = isStale
        self.now = now
        self.strings = strings
    }

    /// Parses `d` and estimates for [observer] with [table]; nil when `d` is
    /// a format version this build does not understand, which is not shown.
    init?(
        provider: String, d: String, observer: EEWLocalShaking.Point?, table: EEWSWaveTable?,
        isStale: Bool, now: Date = .now, strings: EEWStrings = .main
    ) {
        guard let payload = EEWPayload(d, provider: provider) else { return nil }
        self.init(
            payload: payload,
            estimate: EEWPresentation.localEstimate(for: payload, observer: observer, table: table),
            isStale: isStale, now: now, strings: strings)
    }

    var source: EEWPayload.Source { payload.source }
    var kind: EEWPresentation.Kind { EEWPresentation.kind(for: payload) }
    var style: EEWPresentation.Style { EEWPresentation.style(for: payload) }
    var precision: EEWPresentation.Precision? { EEWPresentation.precision(for: payload) }
    var localIntensity: Int? { EEWPresentation.localIntensity(for: payload, estimate: estimate) }
    var localIsLive: Bool { EEWPresentation.localIsLive(for: payload) }
    var maxIntensity: Int? { EEWPresentation.maxIntensity(for: payload) }
    var arrival: EEWPresentation.Arrival {
        EEWPresentation.arrival(for: payload, estimate: estimate, isStale: isStale, now: now)
    }
    var note: EEWPresentation.Note? { EEWPresentation.note(for: payload, estimate: estimate) }
    var showsDisclaimer: Bool { EEWPresentation.showsDisclaimer(payload) }

    var kindText: String { strings.kind(kind) }
    /// The kind, and 「1/2」 after it when this township shows two quakes
    /// from this source at once (§3, as trem-monitor does).
    var kindLabel: String { payload.quakePosition.map { "\(kindText) \($0)" } ?? kindText }
    var reportNumber: String { strings.reportNumber(payload) }
    /// #12, without (最終) or (取消): where only the number fits.
    var plainReportNumber: String { payload.serial.map { "#\($0)" } ?? "#" + EEWStrings.placeholder }
    var sourceText: String { strings.source(source) }
    var originTime: String { EEWStrings.originTime(payload.origin) }
    var epicenter: String { strings.epicenter(payload) }
    var epicenterCandidates: [String] { strings.epicenterCandidates(payload) }
    var magnitude: String? { strings.magnitude(payload) }
    var depth: String? { strings.depth(payload) }
    var localLabel: String { strings.localLabel(live: localIsLive) }
    var spokenLocalLabel: String { strings.spokenLocalLabel(live: localIsLive) }
    var spokenLocalIntensity: String { strings.spokenIntensity(localIntensity) }
    var arrivalLabel: String { strings.arrivalLabel(arrival) }
    var maxEstimate: String { strings.maxEstimate(maxIntensity) }
    var noteText: String? { note.map(strings.note) }
}

// MARK: - Pieces

/// Keep the unknown marker centered in its existing fitting envelope.
struct EEWUnknownIntensityMark: View {
    let size: CGFloat

    var body: some View {
        Capsule()
            .frame(width: size * 0.8, height: size * 0.12)
            .frame(width: size, height: size * 0.15)
            .accessibilityHidden(true)
    }
}

@available(iOS 16.1, *)
struct EEWEpicenterView: View {
    let report: EEWActivityReport

    var body: some View {
        let candidates = report.epicenterCandidates
        ViewThatFits(in: .horizontal) {
            ForEach(candidates, id: \.self) { name in
                Text(verbatim: name)
                    .lineLimit(1)
                    // Make the ideal width the whole line, even when its
                    // parent would normally compress one-line text.
                    .fixedSize(horizontal: true, vertical: false)
            }

            Text(verbatim: candidates.last ?? report.epicenter)
                .lineLimit(1)
                // Keep the full status readable in the narrow source column.
                .minimumScaleFactor(report.payload.hasNoSource ? 0.85 : 1)
                .truncationMode(.tail)
        }
        .accessibilityRepresentation {
            Text(verbatim: report.epicenter)
        }
    }
}

/// The intensity block: a fixed square in the intensity colour, the level
/// large and 級/弱/強 small. A township in the nsspe list gets a ring,
/// separated from the block by a gap of whatever lies behind it. It never
/// flashes — a Live Activity cannot animate continuously, and a ring is
/// readable at a glance.
@available(iOS 16.1, *)
struct EEWIntensityBlock: View {
    struct Metrics {
        let side: CGFloat
        /// nil: concentric with the container (`ContainerRelativeShape`).
        let radius: CGFloat?
        let digit: CGFloat
        let unit: CGFloat
        let ringGap: CGFloat
        let ringWidth: CGFloat

        static let lockScreen = Metrics(side: 56, radius: 14, digit: 32, unit: 13, ringGap: 2, ringWidth: 2.5)
        /// In the expanded Island the corner is not a number: the block uses
        /// `ContainerRelativeShape`, concentric with the Island's own corner
        /// (HIG: match a nearby container's radius instead of hard-coding one).
        static let expanded = Metrics(
            side: 48, radius: nil, digit: 28, unit: 12, ringGap: 2, ringWidth: 2)
        static let watch = Metrics(side: 30, radius: 9, digit: 22, unit: 9, ringGap: 1, ringWidth: 2)
    }

    let ordinal: Int?
    let live: Bool
    let metrics: Metrics
    let strings: EEWStrings
    var ringColor: Color = .white

    var body: some View {
        Group {
            if EEWIntensity.determined(ordinal) == nil {
                EEWUnknownIntensityMark(size: metrics.digit)
            } else {
                intensityLabel
            }
        }
        .foregroundStyle(EEWIntensityColor.foreground(for: ordinal).color)
        .frame(width: metrics.side, height: metrics.side)
        .background {
            if let radius = metrics.radius {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(EEWIntensityColor.color(for: ordinal))
            } else {
                ContainerRelativeShape().fill(EEWIntensityColor.color(for: ordinal))
            }
        }
        .modifier(EEWLiveRing(live: live, radius: metrics.radius, gap: metrics.ringGap, width: metrics.ringWidth, color: ringColor))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: strings.spokenIntensity(ordinal)))
    }

    private var intensityLabel: some View {
        let parts = Self.split(strings.intensity(ordinal))
        // 級/弱/強 are drawn small; English's −/+ would sink to a dot at that
        // size, so a symbol suffix keeps the number's size.
        let symbolSuffix = !parts.suffix.isEmpty && parts.suffix.allSatisfy(\.isMathSymbol)
        return HStack(alignment: .lastTextBaseline, spacing: 1) {
            if !parts.prefix.isEmpty { Text(verbatim: parts.prefix).font(.system(size: metrics.unit, weight: .bold)) }
            Text(verbatim: symbolSuffix ? parts.number + parts.suffix : parts.number)
                .font(.system(size: metrics.digit, weight: .heavy, design: .rounded))
            if !parts.suffix.isEmpty && !symbolSuffix {
                Text(verbatim: parts.suffix).font(.system(size: metrics.unit, weight: .bold))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    /// "5弱" → ("", "5", "弱"); "Level 5" would be ("Level ", "5", ""). The
    /// number is drawn large whatever the language puts around it.
    static func split(_ label: String) -> (prefix: String, number: String, suffix: String) {
        guard let start = label.firstIndex(where: \.isNumber) else { return ("", label, "") }
        let end = label[start...].firstIndex(where: { !$0.isNumber }) ?? label.endIndex
        return (String(label[..<start]), String(label[start..<end]), String(label[end...]))
    }
}

/// The nsspe ring, drawn outside the block so it never moves the layout.
@available(iOS 16.1, *)
struct EEWLiveRing: ViewModifier {
    let live: Bool
    /// nil: the block is concentric with its container, and so is the ring.
    let radius: CGFloat?
    let gap: CGFloat
    let width: CGFloat
    var color: Color = .white

    func body(content: Content) -> some View {
        content.overlay {
            if live {
                let outset = gap + width / 2
                Group {
                    if let radius {
                        RoundedRectangle(cornerRadius: radius + outset, style: .continuous)
                            .stroke(color, lineWidth: width)
                    } else {
                        ContainerRelativeShape().stroke(color, lineWidth: width)
                    }
                }
                .padding(-outset)
                .accessibilityHidden(true)
            }
        }
    }
}

@available(iOS 16.1, *)
struct EEWKindBadge: View {
    let report: EEWActivityReport
    var size: CGFloat = 11

    var body: some View {
        let style = report.style
        Text(verbatim: report.kindLabel)
            .font(.system(size: size, weight: .heavy))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .frame(height: size + 5)
            .foregroundStyle(style.foreground.color)
            .background(style.background.color, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

/// ■ 最大預估 5弱 — a small square, not a second intensity block, so it is
/// never mistaken for the user's own intensity.
@available(iOS 16.1, *)
struct EEWMaxEstimate: View {
    let report: EEWActivityReport
    var square: CGFloat = 8

    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(EEWIntensityColor.color(for: report.maxIntensity))
                .frame(width: square, height: square)
                .accessibilityHidden(true)
            Text(verbatim: report.maxEstimate)
                .lineLimit(1)
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: report.strings.spokenMaxEstimate(report.maxIntensity)))
    }
}

/// The countdown to the ETA: m:ss (「1:23」) when drawn with more than 59 s
/// left, whole seconds with a small unit (「45 秒」, 「45 s」) when drawn with
/// less (iOS 18 and later; m:ss before). Both are system timers that stop at
/// zero (`EEWCountdownFormat`); reaching zero is not arrival (see
/// `EEWPresentation.arrival`).
///
/// Never truncated: the slot is as wide as the wider of 「8:88」 and
/// 「88 秒」, whichever format it holds, and fixed-size — a region too narrow
/// for it must give it room or choose something else, never cut it.
@available(iOS 16.1, *)
struct EEWCountdown: View {
    struct Metrics {
        let digits: CGFloat
        let unit: CGFloat

        static let lockScreen = Metrics(digits: 34, unit: 15)
        static let expanded = Metrics(digits: 30, unit: 14)
        static let watch = Metrics(digits: 28, unit: 13)
        static let compact = Metrics(digits: 14, unit: 10)
        static let minimal = Metrics(digits: 11, unit: 8)

        func scaled(_ scale: CGFloat) -> Metrics { Metrics(digits: digits * scale, unit: unit * scale) }

        var spacing: CGFloat { digits * 0.06 }
    }

    let arrival: Date
    /// The render's own now: where the count starts.
    let now: Date
    let metrics: Metrics
    let strings: EEWStrings
    var reservesBothFormats = true

    @Environment(\.eewCountdownFrozenAt) private var frozenAt
    @Environment(\.locale) private var locale

    var body: some View {
        let format = EEWCountdownFormat(arrival: arrival, now: now)
        let countdownLocale = frozenAt == nil ? Locale.autoupdatingCurrent : locale
        ZStack {
            if reservesBothFormats {
                secondsSample
                minutesSample
            } else {
                switch format {
                case .seconds: secondsSample
                case .minutes: minutesSample
                }
            }
        }
        .hidden()
        .overlay(alignment: .trailing) {
            switch format {
            case .seconds:
                if #available(iOS 18.0, *) {
                    withUnit(
                        EEWCountdownDigits(
                            text: format.text(locale: EEWCountdownFormat.digitsLocale, frozenAt: frozenAt),
                            sample: EEWCountdownFormat.secondsSample))
                }
            case .minutes:
                // Live time text takes all the width it is offered in a widget
                // host; give it exactly the slot and align it to the right.
                GeometryReader { geometry in
                    let timer = format.text(locale: countdownLocale, frozenAt: frozenAt)
                        .font(.system(size: metrics.digits, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                    if #available(iOS 27.2, *), frozenAt == nil {
                        // The system can briefly mix old minutes with new seconds during a rollover.
                        timer.contentTransition(.identity)
                    } else {
                        timer
                    }
                }
            }
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: strings.estimatedArrivalLabel))
        .accessibilityValue(format.text(locale: countdownLocale, frozenAt: frozenAt))
    }

    private var secondsSample: some View {
        withUnit(Text(verbatim: EEWCountdownFormat.secondsSample).monospacedDigit())
    }

    private var minutesSample: some View {
        Text(verbatim: EEWPresentation.islandTimerSample(arrival: arrival, now: now))
            .font(.system(size: metrics.digits, weight: .heavy, design: .rounded))
            .monospacedDigit()
    }

    /// Big digits, then the small unit.
    private func withUnit(_ digits: some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: metrics.spacing) {
            digits
                .font(.system(size: metrics.digits, weight: .heavy, design: .rounded))
            Text(verbatim: strings.secondsUnit)
                .font(.system(size: metrics.unit, weight: .bold))
        }
        .fixedSize()
    }
}

/// The digits of the system's 「45秒」, without its 秒.
///
/// No system style gives bare live digits (`EEWCountdownFormat`), so the
/// whole Japanese text is drawn right-aligned in a box as wide as
/// 「88秒」 and cut off at the width of 「88」: what is left is the number,
/// right-aligned. Japanese is fixed for this text alone because its unit is
/// one glyph with no space before it; the unit the reader sees is the
/// catalog's, drawn small next to it.
@available(iOS 18.0, *)
struct EEWCountdownDigits: View {
    static let unit = "秒"

    let text: Text
    let sample: String

    var body: some View {
        Text(verbatim: sample)
            .monospacedDigit()
            .hidden()
            .overlay(alignment: .leading) {
                Text(verbatim: sample + Self.unit)
                    .monospacedDigit()
                    .hidden()
                    .overlay {
                        // Live time text takes all the width it is offered in
                        // a widget host; give it exactly the box and align
                        // its glyphs to the right edge.
                        GeometryReader { geometry in
                            text
                                .monospacedDigit()
                                .multilineTextAlignment(.trailing)
                                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
                        }
                    }
                    .fixedSize()
            }
            .clipShape(EEWHorizontalClip())
            .environment(\.locale, EEWCountdownFormat.digitsLocale)
            .accessibilityHidden(true)
    }
}

/// Clips at the left and right edges only: glyphs may overhang their line box
/// vertically.
struct EEWHorizontalClip: Shape {
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: 0, dy: -rect.height))
    }
}

private struct EEWCountdownFrozenAtKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// Draws the countdown as it reads at this instant. Previews and tests
    /// only; a running Live Activity uses the system timers.
    var eewCountdownFrozenAt: Date? {
        get { self[EEWCountdownFrozenAtKey.self] }
        set { self[EEWCountdownFrozenAtKey.self] = newValue }
    }
}

@available(iOS 16.1, *)
private struct EEWArrivalStatusAccessibility: ViewModifier {
    let report: EEWActivityReport

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: report.arrivalLabel))
            .accessibilityValue(Text(verbatim: report.strings.spokenArrivalStatus(report.arrival)))
    }
}

/// What sits under 震波預計抵達: the countdown, 抵達, 未提供 or 取消.
@available(iOS 16.1, *)
struct EEWArrivalSlot: View {
    struct Metrics {
        let countdown: EEWCountdown.Metrics
        let arrived: CGFloat
        let text: CGFloat

        var smallerCountdown: EEWCountdown.Metrics? = nil

        static let lockScreen = Metrics(
            countdown: .lockScreen, arrived: 24, text: 20, smallerCountdown: .lockScreen.scaled(0.85))
        static let expanded = Metrics(countdown: .expanded, arrived: 20, text: 15)
        static let watch = Metrics(countdown: .watch, arrived: 20, text: 18)
    }

    let report: EEWActivityReport
    let metrics: Metrics

    var body: some View {
        switch report.arrival {
        case .countdown(let arrival):
            if let smallerCountdown = metrics.smallerCountdown {
                ViewThatFits(in: .horizontal) {
                    countdown(arrival, metrics: metrics.countdown)
                    countdown(arrival, metrics: smallerCountdown)
                }
            } else {
                countdown(arrival, metrics: metrics.countdown)
            }
        case .arrived:
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.system(size: metrics.arrived * 0.75, weight: .heavy))
                    .accessibilityHidden(true)
                Text(verbatim: report.strings.slot(.arrived) ?? "")
                    .font(.system(size: metrics.arrived, weight: .heavy))
            }
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .modifier(EEWArrivalStatusAccessibility(report: report))
        case .unavailable, .cancelled:
            Text(verbatim: report.strings.slot(report.arrival) ?? "")
                .font(.system(size: metrics.text, weight: .bold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(Text(verbatim: report.arrivalLabel))
                .accessibilityValue(Text(verbatim: report.strings.spokenArrivalStatus(report.arrival)))
        }
    }

    private func countdown(_ arrival: Date, metrics: EEWCountdown.Metrics) -> some View {
        EEWCountdown(arrival: arrival, now: report.now, metrics: metrics, strings: report.strings)
            .foregroundStyle(.primary)
    }
}

// MARK: - Lock Screen

@available(iOS 16.1, *)
private struct EEWCancellationContent: View {
    enum Surface {
        case lockScreen, expanded, small

        var titleSize: CGFloat {
            switch self {
            case .lockScreen: 22
            case .expanded: 18
            case .small: 15
            }
        }
    }

    let report: EEWActivityReport
    let surface: Surface

    var body: some View {
        let isSmall = surface == .small
        let isCentered = surface == .expanded
        VStack(alignment: isCentered ? .center : .leading, spacing: isSmall ? 4 : 6) {
            Text(verbatim: report.strings.cancelledTitle)
                .font(.system(size: surface.titleSize, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .lineLimit(isSmall ? 2 : 1)
                .minimumScaleFactor(0.85)

            Text(verbatim: metadata())
                .font(.system(size: isSmall ? 10 : 12))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityLabel(Text(verbatim: metadata(spoken: true)))

            if !isSmall, report.showsDisclaimer {
                Text(verbatim: report.strings.disclaimer)
                    .font(.system(size: surface == .expanded ? 10 : 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .multilineTextAlignment(isCentered ? .center : .leading)
        .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
    }

    private func metadata(spoken: Bool = false) -> String {
        var fields = [report.sourceText]
        if report.payload.serial != nil { fields.append(report.plainReportNumber) }
        if let position = report.payload.quakePosition { fields.append(position) }
        if surface != .small, report.payload.origin != nil {
            // This is the earthquake's origin, even on the cancellation report.
            fields.append(spoken ? report.strings.spokenOriginTime(report.originTime) : report.originTime)
        }
        return fields.joined(separator: " · ")
    }
}

/// The Lock Screen (and StandBy) card. In active reports everything has a fixed place:
///
///     [kind] #3 01:48:25                    ● 精度可用 | 氣象署
///     所在地預估 │ 震源               │ 震波預計抵達
///     [ 5弱 ]   │ 花蓮縣近海          │       21 秒
///               │ M5.8 20 km         │
///               │ ■ 最大預估 5弱      │
///     note (TREM)
///     TREM · 最終結果應以氣象署發布之內容為準
///
/// It stays under the system's 160 pt height limit, so the sizes are fixed
/// rather than Dynamic Type: a card that grew would be cut off instead.
@available(iOS 16.1, *)
struct EEWLockScreenView: View {
    let report: EEWActivityReport

    static let tableSpacing: CGFloat = 12
    static let localColumn: CGFloat = 72
    static let arrivalColumn: CGFloat = 92

    var body: some View {
        Group {
            if report.kind == .cancelled {
                EEWCancellationContent(report: report, surface: .lockScreen)
            } else {
                earthquakeContent
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .foregroundStyle(.primary)
    }

    private var earthquakeContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            EEWLockScreenTitle(report: report)
            table
            if report.showsDisclaimer {
                VStack(alignment: .leading, spacing: 2) {
                    // The line is kept even without a note, so the disclaimer
                    // never moves.
                    Text(verbatim: report.noteText ?? " ")
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(height: 16)
                        .accessibilityHidden(report.noteText == nil)
                    Text(verbatim: "TREM · " + report.strings.disclaimer)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(height: 14)
                }
            }
        }
    }

    private var table: some View {
        let magnitude = report.magnitude
        let depth = report.depth
        let showsSourceMetrics = magnitude != nil || depth != nil
        return HStack(alignment: .top, spacing: Self.tableSpacing) {
            VStack(spacing: 6) {
                label(report.localLabel, live: report.localIsLive)
                    .frame(maxWidth: .infinity, alignment: .center)
                EEWIntensityBlock(
                    ordinal: report.localIntensity, live: report.localIsLive, metrics: .lockScreen,
                    strings: report.strings, ringColor: .primary)
            }
            .frame(width: Self.localColumn)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: report.spokenLocalLabel))
            .accessibilityValue(Text(verbatim: report.spokenLocalIntensity))

            VStack(alignment: .leading, spacing: 6) {
                label(report.strings.sourceLabel, live: false)
                VStack(alignment: .leading, spacing: showsSourceMetrics ? 0 : 4) {
                    EEWEpicenterView(report: report)
                        .font(.system(size: 15, weight: .semibold))
                    if showsSourceMetrics {
                        Spacer(minLength: 0)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if let magnitude {
                                Text(verbatim: magnitude)
                                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                            }
                            if let depth {
                                Text(verbatim: depth)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .monospacedDigit()
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    EEWMaxEstimate(report: report)
                }
                .frame(height: EEWIntensityBlock.Metrics.lockScreen.side, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            VStack(alignment: .trailing, spacing: 6) {
                label(report.arrivalLabel, live: false)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
                EEWArrivalSlot(report: report, metrics: .lockScreen)
                    .frame(
                        width: Self.arrivalColumn, height: EEWIntensityBlock.Metrics.lockScreen.side,
                        alignment: .trailing)
            }
            .frame(width: Self.arrivalColumn)
            .accessibilityRepresentation {
                EEWArrivalSlot(report: report, metrics: .lockScreen)
            }
        }
    }

    private func label(_ text: String, live: Bool) -> some View {
        Text(verbatim: text)
            .font(.system(size: 11, weight: live ? .bold : .regular))
            .foregroundStyle(live ? .primary : .secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(height: 13)
    }
}

/// The Lock Screen's title row: kind (and 「1/2」), report number, origin
/// time, and the precision or the source on the right.
///
/// Low precision and assumed sources share a dot color. Keep their text
/// when the row gets crowded by dropping the visible origin time first.
/// Usable precision keeps its existing dot fallback.
@available(iOS 16.1, *)
struct EEWLockScreenTitle: View {
    enum Variant {
        case full
        case precisionDot
        case withoutTime
        case confidenceText

        var showsTime: Bool { self == .full || self == .precisionDot }
    }

    let report: EEWActivityReport
    /// One variant, for tests; nil picks the first that fits.
    var variant: Variant?

    var body: some View {
        Group {
            if let variant {
                row(variant)
            } else {
                ViewThatFits(in: .horizontal) {
                    row(.full)
                    if report.precision == .low || report.precision == .assumed {
                        row(.withoutTime)
                        row(.confidenceText)
                    } else {
                        row(.precisionDot)
                    }
                }
            }
        }
        .frame(height: 16)
    }

    private func row(_ variant: Variant) -> some View {
        HStack(spacing: variant == .confidenceText ? 4 : 6) {
            EEWKindBadge(report: report)
            reportNumber(variant)
            if variant.showsTime {
                Text(verbatim: report.originTime)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .accessibilityLabel(Text(verbatim: report.strings.spokenOriginTime(report.originTime)))
                    .accessibilityHidden(report.payload.origin == nil)
            }
            Spacer(minLength: variant == .confidenceText ? 0 : 4)
            EEWHeaderTrailing(
                report: report, showsPrecisionText: variant != .precisionDot,
                showsPrecisionDot: variant != .confidenceText)
                .fixedSize()
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private func reportNumber(_ variant: Variant) -> some View {
        let number = Text(verbatim: report.reportNumber)
            .font(.system(size: 12, weight: .bold))
            .fontWidth(variant == .confidenceText ? .condensed : nil)
            .monospacedDigit()
            // Squeeze only the report number after dropping the time and dot.
            // An extreme serial still keeps its final suffix and spoken value.
            .minimumScaleFactor(variant == .confidenceText ? 0.84 : 1)
            .truncationMode(.middle)
            .fixedSize(horizontal: variant != .confidenceText, vertical: true)
            .accessibilityLabel(Text(verbatim: report.strings.spokenReportNumber(report.payload)))
        if !variant.showsTime, report.payload.origin != nil {
            number.accessibilityValue(Text(verbatim: report.strings.spokenOriginTime(report.originTime)))
        } else {
            number
        }
    }
}

/// Right of the title: 氣象署 for CWA, the precision dot and text for TREM.
@available(iOS 16.1, *)
struct EEWHeaderTrailing: View {
    let report: EEWActivityReport
    /// False: the precision's dot alone, its words left to VoiceOver.
    var showsPrecisionText = true
    var showsPrecisionDot = true

    var body: some View {
        HStack(spacing: 5) {
            if let precision = report.precision {
                let text = report.strings.precision(precision)
                if showsPrecisionDot {
                    Circle()
                        .fill(EEWPresentation.precisionDot(precision).color)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(showsPrecisionText)
                        .accessibilityLabel(Text(verbatim: text))
                }
                if showsPrecisionText { Text(verbatim: text) }
            } else if report.source == .cwa {
                Text(verbatim: report.sourceText)
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

// MARK: - Dynamic Island

/// The expanded Island's geometry, shared by the widget and the corner check
/// in the tests.
enum EEWIslandExpandedLayout {
    /// The even content margin on every side of the expanded Island.
    static let margin: CGFloat = 20
    /// Space around the intensity block for the nsspe ring drawn outside it.
    static let ringRoom: CGFloat = 4
    /// The leading block's row: the block and its ring room.
    static let blockRow: CGFloat = 48 + 2 * ringRoom
}

/// Expanded, leading: the intensity block, its corner concentric with the
/// Island's, with room around it for the nsspe ring.
@available(iOS 16.1, *)
struct EEWIslandExpandedLeading: View {
    let report: EEWActivityReport

    var body: some View {
        if report.kind != .cancelled {
            EEWIntensityBlock(
                ordinal: report.localIntensity, live: report.localIsLive, metrics: .expanded, strings: report.strings)
                // Room for the nsspe ring, which is drawn outside.
                .padding(EEWIslandExpandedLayout.ringRoom)
                .accessibilityLabel(Text(verbatim: report.spokenLocalLabel))
                .accessibilityValue(Text(verbatim: report.spokenLocalIntensity))
        }
    }
}

/// Expanded, centre: the epicentre over `M6.6 · 10 km · #3`.
@available(iOS 16.1, *)
struct EEWIslandExpandedCenter: View {
    let report: EEWActivityReport

    var body: some View {
        if report.kind != .cancelled {
            VStack(alignment: .leading, spacing: 2) {
                EEWEpicenterView(report: report)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                sourceDetails
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text(verbatim: [
                        report.magnitude, report.depth, report.strings.spokenReportNumber(report.payload),
                    ].compactMap { $0 }.joined(separator: ", ")))
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private var sourceDetails: Text {
        let trailing = [report.depth, report.reportNumber].compactMap { $0 }.joined(separator: " · ")
        guard let magnitude = report.magnitude else { return Text(verbatim: trailing) }
        let magnitudeText = Text(verbatim: magnitude).fontWeight(.bold).foregroundColor(.white)
        return Text("\(magnitudeText)\(Text(verbatim: " · \(trailing)"))")
    }
}

/// Expanded, bottom: kind · source · time · ■ 最大預估, and the TREM
/// disclaimer, both centred and inset.
///
/// The expanded Island's bottom corners are its largest curve. A row pushed
/// flush to either side runs into it, so the row sits in the middle with an
/// extra inset on both sides (HIG: content snug inside a margin concentric
/// with the outer edge, even margins on both sides).
///
/// When the row does not fit the narrowest Islands — a long kind with
/// 「2/2」 — the source goes first; the kind with its 「1/2」, the time and
/// the maximum estimate stay whole.
@available(iOS 16.1, *)
struct EEWIslandExpandedBottom: View {
    enum Variant: CaseIterable {
        case full
        case withoutSource
    }

    let report: EEWActivityReport
    /// One variant of the row, for tests; nil picks the first that fits.
    var variant: Variant?

    /// Clear of the bottom corners, on top of the region's own margin.
    static let inset: CGFloat = 16

    var body: some View {
        Group {
            if report.kind == .cancelled {
                // The bottom region spans the Island below the camera cutout.
                EEWCancellationContent(report: report, surface: .expanded)
            } else {
                earthquakeContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.horizontal, Self.inset)
    }

    private var earthquakeContent: some View {
        VStack(spacing: 6) {
            Group {
                if let variant {
                    row(variant)
                } else {
                    ViewThatFits(in: .horizontal) {
                        ForEach(Variant.allCases, id: \.self) { row($0) }
                    }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            if report.showsDisclaimer {
                Text(verbatim: report.strings.disclaimer)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    private func row(_ variant: Variant) -> some View {
        HStack(spacing: 6) {
            EEWKindBadge(report: report, size: 10)
            Text(verbatim: variant == .full ? "\(report.sourceText) · \(report.originTime) ·" : "\(report.originTime) ·")
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text(verbatim: [
                    report.sourceText,
                    report.payload.origin.map { _ in report.strings.spokenOriginTime(report.originTime) },
                ].compactMap { $0 }.joined(separator: ", ")))
            EEWMaxEstimate(report: report, square: 7)
        }
        // A row is only chosen with a little room to spare: text is a
        // fraction of a point wider on some systems than others, and the row
        // is centred, so this costs nothing where it is drawn.
        .padding(.horizontal, 2)
    }
}

/// Expanded, trailing: the countdown at 30 pt, or 抵達 / 未提供.
@available(iOS 16.1, *)
struct EEWIslandExpandedArrival: View {
    let report: EEWActivityReport

    var body: some View {
        if report.kind != .cancelled {
            EEWArrivalSlot(report: report, metrics: .expanded)
                // Centred on the leading block, and inset from the edge as much
                // as the block is: the top-right corner curves in as tightly as
                // the top-left, and a countdown pushed into it would poke into
                // the curve.
                .frame(minHeight: EEWIslandExpandedLayout.blockRow)
                .padding(.horizontal, EEWIslandExpandedLayout.ringRoom)
                // The countdown is fixed-size: the centre gives way (its
                // epicentre truncates by design), never the number.
                .layoutPriority(1)
        }
    }
}

/// Compact, leading: the intensity block and the source. The fitting view
/// drops the source, then shrinks the block, before anything is clipped.
@available(iOS 16.1, *)
struct EEWIslandCompactLeading: View {
    let report: EEWActivityReport

    var body: some View {
        if report.kind == .cancelled {
            EEWIslandArrivalSymbol(report: report)
        } else {
            intensity
        }
    }

    private var intensity: some View {
        EEWIslandWidthReader { limited in
            EEWIslandIntensityPresentation(
                intensity: report.localIntensity, live: report.localIsLive, limitedInWidth: limited
            ) {
                Text(verbatim: report.strings.compactIntensity(report.localIntensity))
            } source: {
                Text(verbatim: report.sourceText)
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: report.spokenLocalLabel))
        .accessibilityValue(Text(verbatim: report.spokenLocalIntensity))
        .accessibilityHint(Text(verbatim: report.sourceText))
    }
}

/// Compact, trailing: the countdown or status, then a smaller fit.
/// Cancellation already has its symbol in the leading region.
@available(iOS 16.1, *)
struct EEWIslandCompactTrailing: View {
    let report: EEWActivityReport

    var body: some View {
        EEWIslandWidthReader { presentation(limitedInWidth: $0) }
    }

    @ViewBuilder
    func presentation(limitedInWidth: Bool) -> some View {
        if report.kind == .cancelled {
            if !limitedInWidth {
                EEWIslandFittingView(limitedInWidth: false) {
                    cancellationText(size: 13)
                } compact: {
                    cancellationText(size: 10.4)
                } smallest: {
                    cancellationText(size: 10)
                } fallback: {
                    Color.clear.frame(width: 0, height: 0)
                }
                // The leading symbol supplies the full status at every width.
                .accessibilityHidden(true)
            }
        } else {
            EEWIslandFittingView(limitedInWidth: limitedInWidth) {
                slot(scale: 1)
            } compact: {
                slot(scale: 0.8)
            } fallback: {
                EEWIslandArrivalSymbol(report: report)
            }
        }
    }

    private func cancellationText(size: CGFloat) -> some View {
        Text(verbatim: report.strings.lookup("eew.cancelled"))
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(.primary)
    }

    // Sizes go in here rather than on the candidate: an inner font wins over
    // an outer one, so `.font` on a finished slot would not shrink it.
    @ViewBuilder private func slot(scale: CGFloat) -> some View {
        switch report.arrival {
        case .countdown(let arrival):
            EEWCountdown(
                arrival: arrival, now: report.now, metrics: EEWCountdown.Metrics.compact.scaled(scale),
                strings: report.strings)
                .foregroundStyle(.primary)
        case .arrived:
            HStack(spacing: 3) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11 * scale, weight: .heavy))
                    .accessibilityHidden(true)
                Text(verbatim: report.strings.slot(.arrived) ?? "")
            }
            .font(.system(size: 13 * scale, weight: .heavy))
            .foregroundStyle(.primary)
            .modifier(EEWArrivalStatusAccessibility(report: report))
        case .unavailable, .cancelled:
            Text(verbatim: report.strings.slot(report.arrival) ?? "")
                .font(.system(size: 13 * scale, weight: .bold))
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text(verbatim: report.arrivalLabel))
                .accessibilityValue(Text(verbatim: report.strings.spokenArrivalStatus(report.arrival)))
        }
    }
}

@available(iOS 16.1, *)
struct EEWIslandArrivalSymbol: View {
    let report: EEWActivityReport

    var body: some View {
        Image(systemName: EEWPresentation.islandArrivalSymbol(for: report.arrival))
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 14, maxHeight: 14)
            .foregroundStyle(.primary)
            // The visible slot may only fit a symbol; VoiceOver still gets
            // the live countdown or the state, never a guessed arrival.
            .accessibilityRepresentation {
                switch report.arrival {
                case .countdown(let arrival):
                    EEWCountdown(
                        arrival: arrival, now: report.now, metrics: .compact, strings: report.strings)
                case .cancelled:
                    Text(verbatim: report.strings.cancelledTitle)
                case .arrived, .unavailable:
                    Text(verbatim: report.arrivalLabel)
                        .accessibilityValue(Text(verbatim: report.strings.spokenArrivalStatus(report.arrival)))
                }
            }
    }
}

/// Minimal shows as much of the arrival state as the host's mask can hold.
@available(iOS 16.1, *)
struct EEWIslandMinimal: View {
    private static let limitedDiameter: CGFloat = 28
    let report: EEWActivityReport

    var body: some View {
        EEWIslandWidthReader { presentation(limitedInWidth: $0) }
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    func presentation(limitedInWidth: Bool) -> some View {
        if report.arrival == .cancelled {
            EEWIslandArrivalSymbol(report: report)
        } else if limitedInWidth {
            restrictedArrival.frame(width: Self.limitedDiameter)
        } else {
            ViewThatFits {
                HStack(spacing: 3) {
                    EEWIslandIntensityBadge(
                        intensity: report.localIntensity, live: report.localIsLive, dense: true,
                        reservesLiveRingSpace: true
                    ) {
                        Text(verbatim: report.strings.compactIntensity(report.localIntensity))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: report.spokenLocalLabel))
                    .accessibilityValue(Text(verbatim: report.spokenLocalIntensity))
                    arrival(metrics: .minimal.scaled(0.9))
                }
                // Allow for the 22 pt ring at the rounded sides.
                .padding(.horizontal, report.localIsLive ? 4 : 2)
                .frame(minWidth: Self.limitedDiameter + 1)
                .fixedSize()

                arrival(metrics: .minimal)
                    .padding(.horizontal, 2)
                    .frame(minWidth: Self.limitedDiameter + 1)
                    .fixedSize()

                restrictedArrival
            }
        }
    }

    private var restrictedArrival: some View {
        ViewThatFits {
            if case .countdown = report.arrival {
                // 24 × 14 pt fits inside the 28 pt circle. Prefer complete
                // digits, but keep the clock symbol for wider times.
                arrival(metrics: .minimal.scaled(0.9))
                    .padding(.horizontal, 2)
                    .fixedSize()
            }
            EEWIslandArrivalSymbol(report: report)
        }
    }

    @ViewBuilder private func arrival(metrics: EEWCountdown.Metrics) -> some View {
        switch report.arrival {
        case .countdown(let arrival):
            EEWCountdown(
                arrival: arrival, now: report.now, metrics: metrics, strings: report.strings,
                reservesBothFormats: false)
                .foregroundStyle(.primary)
        case .arrived, .unavailable, .cancelled:
            EEWIslandArrivalSymbol(report: report)
        }
    }
}

// MARK: - Apple Watch

/// The Smart Stack layout (`.small`). Same order as the phone, same colours,
/// ring and "—" rules; depth, the maximum estimate and the notes do not fit
/// and stay on the phone.
///
///     [kind] #2                  氣象署
///     花蓮縣近海                   M6.6
///     預估 [ 4級 ]         震波 28 秒
@available(iOS 16.1, *)
struct EEWWatchView: View {
    let report: EEWActivityReport

    var body: some View {
        Group {
            if report.kind == .cancelled {
                EEWCancellationContent(report: report, surface: .small)
            } else {
                earthquakeContent
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 1)
        .foregroundStyle(.primary)
    }

    private var earthquakeContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            EEWWatchTitle(report: report)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                EEWEpicenterView(report: report)
                    .font(.system(size: 12, weight: .semibold))
                if let magnitude = report.magnitude {
                    Spacer(minLength: 0)
                    Text(verbatim: magnitude)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .layoutPriority(1)
                }
            }
            HStack(spacing: 4) {
                localIntensity
                arrival
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .lineLimit(1)
    }

    private var localIntensity: some View {
        let metrics = EEWIntensityBlock.Metrics.watch
        let key = report.localIsLive ? "eew.watch.local.live" : "eew.watch.local.estimate"
        return HStack(spacing: 3) {
            Text(verbatim: report.strings.lookup(key))
                .font(.system(size: 9, weight: report.localIsLive ? .bold : .regular))
                .foregroundStyle(report.localIsLive ? .primary : .secondary)
            EEWIntensityBlock(
                ordinal: report.localIntensity, live: report.localIsLive, metrics: metrics,
                strings: report.strings, ringColor: .primary
            )
            // The ring overlays the tile and extends by gap + stroke width.
            // Keep this room in both states so the values stay in place.
            .padding(metrics.ringGap + metrics.ringWidth)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: report.spokenLocalLabel))
        .accessibilityValue(Text(verbatim: report.spokenLocalIntensity))
    }

    private var arrival: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                Text(verbatim: report.strings.arrivalLabel(.arrived))
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                EEWArrivalSlot(report: report, metrics: .watch)
            }
            .fixedSize()
            EEWArrivalSlot(report: report, metrics: .watch).fixedSize()
            // Keep the value when the caption and full-size slot don't fit.
            switch report.arrival {
            case .countdown(let date):
                EEWCountdown(
                    arrival: date, now: report.now, metrics: .watch.scaled(0.85),
                    strings: report.strings)
            case .arrived, .unavailable, .cancelled:
                EEWArrivalSlot(report: report, metrics: .watch)
            }
        }
    }
}

/// The watch's title row: kind (and 「1/2」), report number, and the source.
///
/// Nothing in it is cut. When it does not fit the watch, the source goes
/// first, then the kind and number get a size smaller, then the number
/// loses its (最終)/(取消) — the kind already says 取消報, and the phone the
/// rest; a number too long even then (three digits) is left out rather than
/// cut. The kind with its 「1/2」 always stays.
@available(iOS 16.1, *)
struct EEWWatchTitle: View {
    enum Variant: CaseIterable {
        case full
        case withoutSource
        case smaller
        case plainNumber
        case kindOnly
    }

    let report: EEWActivityReport
    /// One variant, for tests; nil picks the first that fits.
    var variant: Variant?

    var body: some View {
        if let variant {
            row(variant)
        } else {
            ViewThatFits(in: .horizontal) {
                ForEach(Variant.allCases, id: \.self) { row($0) }
            }
        }
    }

    private func row(_ variant: Variant) -> some View {
        let smaller = variant != .full && variant != .withoutSource
        return HStack(spacing: 6) {
            EEWKindBadge(report: report, size: smaller ? 9 : 10)
                .accessibilityLabel(Text(verbatim: variant == .kindOnly && report.payload.isFinal
                    ? "\(report.kindLabel), \(report.strings.spokenReportNumber(report.payload))" : report.kindLabel))
            if variant != .kindOnly {
                Text(verbatim: variant == .plainNumber ? report.plainReportNumber : report.reportNumber)
                    .font(.system(size: smaller ? 10 : 11, weight: .bold))
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityLabel(Text(verbatim: report.strings.spokenReportNumber(report.payload)))
            }
            Spacer(minLength: 4)
            if variant == .full {
                Text(verbatim: report.sourceText)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .lineLimit(1)
    }
}

#if DEBUG
    /// Canvas fixtures use the same payload and report types as a live render.
    /// A fixed clock keeps each state inspectable during canvas updates.
    @available(iOS 16.1, *)
    enum EEWCountdownPreview: Int, CaseIterable, Identifiable {
        case nineSeconds, fiftyNineSeconds, oneMinute, tenMinutes, arrived, unavailable, cancelled

        static let attributes = EEWActivityAttributes(provider: "trem", eventId: "preview-countdown")
        static let now = Date(timeIntervalSince1970: 1_800_000_000)
        var id: Self { self }

        var state: EEWActivityAttributes.ContentState {
            let origin = Int(Self.now.timeIntervalSince1970)
            let serial = 123 + rawValue
            if self == .cancelled { return .init(d: "1|\(serial)|4|\(origin)|||||||||0") }
            let flags = self == .unavailable ? 3 : 11
            let nsspe = self == .unavailable ? "" : "8"
            return .init(d: "1|\(serial)|\(flags)|\(origin)|23.85|121.62|花蓮縣壽豐鄉東南方外海（臺灣東部海域）|6.1|120|4|9|2|\(nsspe)")
        }

        var report: EEWActivityReport? {
            guard let payload = EEWPayload(state.d, provider: Self.attributes.provider) else { return nil }
            let seconds: Int?
            switch self {
            case .nineSeconds, .arrived: seconds = 9
            case .fiftyNineSeconds: seconds = 59
            case .oneMinute: seconds = 60
            case .tenMinutes: seconds = 600
            case .unavailable, .cancelled: seconds = nil
            }
            return EEWActivityReport(
                payload: payload, estimate: seconds.map {
                    EEWLocalShaking.Estimate(scale: 4, intensity: 4, sArrivalMs: $0 * 1000)
                }, isStale: self == .arrived, now: Self.now)
        }

        static func report(for state: EEWActivityAttributes.ContentState) -> EEWActivityReport? {
            allCases.first { $0.state == state }?.report
        }
    }

    @available(iOS 16.1, *)
    enum EEWEpicenterPreview: Int, CaseIterable, Identifiable {
        case county, townshipNearshore, directionalOffshore, inland, ambiguous, referenceDistance
        case missing, noSource, cancelled, unavailable

        static let attributes = EEWActivityAttributes(provider: "trem", eventId: "preview-epicenter")
        static let now = EEWCountdownPreview.now
        var id: Self { self }

        var state: EEWActivityAttributes.ContentState {
            let origin = Int(Self.now.timeIntervalSince1970)
            let serial = 12345 + rawValue
            if self == .cancelled { return .init(d: "1|\(serial)|4|\(origin)|||||||||0") }
            let magnitude = self == .noSource ? "1.0" : "6.1"
            let name: String
            switch self {
            case .county: name = "花蓮縣"
            case .townshipNearshore, .noSource: name = "花蓮縣壽豐鄉近海"
            case .directionalOffshore, .unavailable: name = "花蓮縣壽豐鄉東南方外海"
            case .inland: name = "嘉義縣阿里山鄉"
            case .ambiguous: name = "新竹縣五峰鄉"
            case .referenceDistance: name = "花蓮縣政府南方 64.9 公里（臺灣東部海域）"
            case .missing, .cancelled: name = ""
            }
            return .init(d: "1|\(serial)|9|\(origin)|23.85|121.62|\(name)|\(magnitude)|15|4|9|2|9")
        }

        var report: EEWActivityReport? {
            guard let payload = EEWPayload(state.d, provider: Self.attributes.provider) else { return nil }
            let estimate = EEWPresentation.hasSource(payload) && self != .unavailable
                ? EEWLocalShaking.Estimate(scale: 4, intensity: 4, sArrivalMs: 125_000)
                : nil
            return EEWActivityReport(payload: payload, estimate: estimate, isStale: false, now: Self.now)
        }

        static func report(for state: EEWActivityAttributes.ContentState) -> EEWActivityReport? {
            allCases.first { $0.state == state }?.report
        }
    }
#endif
