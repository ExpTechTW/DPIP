import ActivityKit
import os
import SwiftUI
import WidgetKit

/// The EEW Live Activity. The views and every rule they follow live in
/// ios/Shared (EEWActivityViews, EEWPresentation) so the app's tests can lay
/// them out; this file only places them.
@available(iOS 16.1, *)
struct EEWLiveActivity: Widget {
    #if DEBUG
        enum Preview {
            case countdown, epicenter

            var now: Date {
                switch self {
                case .countdown: EEWCountdownPreview.now
                case .epicenter: EEWEpicenterPreview.now
                }
            }

            func report(for state: EEWActivityAttributes.ContentState) -> EEWActivityReport? {
                switch self {
                case .countdown: EEWCountdownPreview.report(for: state)
                case .epicenter: EEWEpicenterPreview.report(for: state)
                }
            }
        }

        var preview: Preview? = nil
    #endif

    var body: some WidgetConfiguration {
        // iOS 18 also shows a Live Activity in the Apple Watch Smart Stack.
        // Without `.small` the watch gets the compact Island pieces; with it,
        // EEWWatchView. SE-0360 lets the two branches differ in type.
        if #available(iOS 18.0, *) {
            return configuration.supplementalActivityFamilies([.small])
        }
        return configuration
    }

    private var configuration: some WidgetConfiguration {
        ActivityConfiguration(for: EEWActivityAttributes.self) { context in
            rendered(EEWActivityContent(report: report(for: context)))
        } dynamicIsland: { context in
            // A format version this build does not understand shows nothing.
            let report = report(for: context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if let report { rendered(EEWIslandExpandedLeading(report: report)) }
                }
                DynamicIslandExpandedRegion(.center) {
                    if let report { rendered(EEWIslandExpandedCenter(report: report)) }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let report { rendered(EEWIslandExpandedArrival(report: report)) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let report {
                        rendered(EEWIslandExpandedBottom(report: report))
                            .padding(.top, 4)
                    }
                }
            } compactLeading: {
                if let report { rendered(EEWIslandCompactLeading(report: report)) }
            } compactTrailing: {
                if let report { rendered(EEWIslandCompactTrailing(report: report)) }
            } minimal: {
                if let report { rendered(EEWIslandMinimal(report: report)) }
            }
            // One even margin on every side of the expanded Island, so the
            // leading block's top and left margins match and its
            // ContainerRelativeShape corner stays concentric with the Island's
            // (HIG: even, matching margins, concentric with the outer edge).
            .contentMargins(.all, EEWIslandExpandedLayout.margin, for: .expanded)
            .keylineTint(report?.style.background.color)
        }
    }

    private func report(for context: ActivityViewContext<EEWActivityAttributes>) -> EEWActivityReport? {
        #if DEBUG
            if let preview { return preview.report(for: context.state) }
        #endif
        return EEWActivityReport(context)
    }

    private func rendered<Content: View>(_ content: Content) -> some View {
        #if DEBUG
            content.environment(\.eewCountdownFrozenAt, preview?.now)
        #else
            content
        #endif
    }
}

/// The activity's own view: the Lock Screen card, or on iOS 18 and later the
/// watch layout when the system asks for the `.small` family.
@available(iOS 16.1, *)
private struct EEWActivityContent: View {
    let report: EEWActivityReport?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let report {
                if #available(iOS 18.0, *) {
                    EEWActivityFamilyContent(report: report)
                } else {
                    EEWLockScreenView(report: report)
                }
            }
        }
        .activityBackgroundTint(report?.style.tint(for: colorScheme).color)
        .activitySystemActionForegroundColor(.primary)
    }
}

@available(iOS 18.0, *)
private struct EEWActivityFamilyContent: View {
    @Environment(\.activityFamily) private var family
    let report: EEWActivityReport

    var body: some View {
        switch family {
        case .small: EEWWatchView(report: report)
        default: EEWLockScreenView(report: report)
        }
    }
}

@available(iOS 16.1, *)
extension EEWActivityReport {
    /// Parses the push's `d` and estimates with what the app left in the App
    /// Group: the observer and the S-wave table. Without them the local
    /// intensity is 「—」 and the arrival 「未提供」.
    init?(_ context: ActivityViewContext<EEWActivityAttributes>) {
        var isStale = false
        if #available(iOS 16.2, *) { isStale = context.isStale }
        let store = EEWLiveActivityStore()
        self.init(
            provider: context.attributes.provider, d: context.state.d,
            observer: store?.observer()?.point, table: store?.table(), isStale: isStale)
        // When each draw happens and what it showed: how a device check reads
        // whether 抵達 came on time (the sender's redraw at the arrival, the
        // stale-date).
        let shown = String(describing: arrival)
        let event = context.attributes.eventId
        Self.renderLog.notice(
            "render \(event, privacy: .public): \(shown, privacy: .public), stale \(isStale, privacy: .public)")
    }

    private static let renderLog = Logger(subsystem: "com.exptech.dpip.dpip", category: "EEWRender")
}

#if DEBUG
    // Canvas-only fixtures: no Activity.request, Flutter bridge, or manager state.
    @available(iOS 16.1, *)
    enum EEWActivityPreviewData {
        static let cwa = EEWActivityAttributes(provider: "cwa", eventId: "preview-cwa")
        static let trem = EEWActivityAttributes(provider: "trem", eventId: "preview-trem")

        /// §6's vectors, ten seconds old.
        static func d(_ fields: String) -> EEWActivityAttributes.ContentState {
            let origin = Int(Date.now.timeIntervalSince1970) - 10
            return .init(d: fields.replacingOccurrences(of: "ORIGIN", with: String(origin)))
        }

        static var cwaStandard: EEWActivityAttributes.ContentState { d("1|2|0|ORIGIN|23.95|121.71|花蓮縣近海|6.6|10|5") }
        static var cwaEmergency: EEWActivityAttributes.ContentState {
            d("1|3|1|ORIGIN|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|8")
        }
        static var tremUsable: EEWActivityAttributes.ContentState { d("1|3|0|ORIGIN|23.95|121.71|花蓮縣近海|5.8|20|4|4||0") }
        static var tremLow: EEWActivityAttributes.ContentState { d("1|1|0|ORIGIN|23.95|121.71|花蓮縣近海|4.6|10|1|||0") }
        static var tremNoSource: EEWActivityAttributes.ContentState { d("1|1|8|ORIGIN|23.99|121.60|花蓮縣|1.0|10|2|3||3") }
        static var tremLocalFromNsspe: EEWActivityAttributes.ContentState {
            d("1|3|9|ORIGIN|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5")
        }
        static var tremFinal: EEWActivityAttributes.ContentState {
            d("1|6|3|ORIGIN|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0")
        }
        static var tremCancelled: EEWActivityAttributes.ContentState { d("1|2|4|ORIGIN|||||||||0") }
        static var layoutStress: EEWActivityAttributes.ContentState {
            d("1|123|11|ORIGIN|23.85|121.62|花蓮縣壽豐鄉東南方外海（臺灣東部海域）|6.1|120|4|9|2|9")
        }

        /// A rendered report with an injected estimate, for the plain previews.
        static func report(
            _ provider: String, _ state: EEWActivityAttributes.ContentState, travelSeconds: Int,
            localScale: Int = 4, isStale: Bool = false
        ) -> EEWActivityReport? {
            guard let payload = EEWPayload(state.d, provider: provider) else { return nil }
            let estimate = EEWPresentation.hasSource(payload)
                ? EEWLocalShaking.Estimate(scale: localScale, intensity: Double(localScale), sArrivalMs: travelSeconds * 1000)
                : nil
            return EEWActivityReport(payload: payload, estimate: estimate, isStale: isStale)
        }
    }

    @available(iOS 17.0, *)
    #Preview("Lock Screen / Content Small — Countdown", as: .content, using: EEWCountdownPreview.attributes) {
        EEWLiveActivity(preview: .countdown)
    } contentStates: {
        for scenario in EEWCountdownPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview(
        "Dynamic Island — Expanded Countdown", as: .dynamicIsland(.expanded), using: EEWCountdownPreview.attributes
    ) {
        EEWLiveActivity(preview: .countdown)
    } contentStates: {
        for scenario in EEWCountdownPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview(
        "Dynamic Island — Compact Countdown", as: .dynamicIsland(.compact), using: EEWCountdownPreview.attributes
    ) {
        EEWLiveActivity(preview: .countdown)
    } contentStates: {
        for scenario in EEWCountdownPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview(
        "Dynamic Island — Minimal Countdown", as: .dynamicIsland(.minimal), using: EEWCountdownPreview.attributes
    ) {
        EEWLiveActivity(preview: .countdown)
    } contentStates: {
        for scenario in EEWCountdownPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview(
        "Adaptive Epicenter — Lock Screen", as: .content, using: EEWEpicenterPreview.attributes
    ) {
        EEWLiveActivity(preview: .epicenter)
    } contentStates: {
        for scenario in EEWEpicenterPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview(
        "Adaptive Epicenter — Dynamic Island Expanded", as: .dynamicIsland(.expanded),
        using: EEWEpicenterPreview.attributes
    ) {
        EEWLiveActivity(preview: .epicenter)
    } contentStates: {
        for scenario in EEWEpicenterPreview.allCases { scenario.state }
    }

    @available(iOS 17.0, *)
    #Preview("Dynamic Island — Minimal Landscape 28 pt") {
        HStack(spacing: 8) {
            ForEach(EEWCountdownPreview.allCases) { scenario in
                if let report = scenario.report {
                    EEWIslandMinimal(report: report).presentation(limitedInWidth: true)
                        .frame(width: 28, height: 28)
                        .background(.black, in: Circle())
                        .clipShape(Circle())
                }
            }
        }
        .environment(\.eewCountdownFrozenAt, EEWCountdownPreview.now)
        .environment(\.colorScheme, .dark)
        .padding()
    }

    @available(iOS 17.0, *)
    #Preview("Small Family — 152 × 69.5 pt") {
        VStack(spacing: 8) {
            ForEach(EEWCountdownPreview.allCases) { scenario in
                if let report = scenario.report {
                    EEWWatchView(report: report)
                        .frame(width: 152, height: 69.5)
                        .background(report.style.tint.color, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .environment(\.eewCountdownFrozenAt, EEWCountdownPreview.now)
        .environment(\.colorScheme, .dark)
        .padding()
        .background(.black)
    }

    @available(iOS 17.0, *)
    #Preview("Lock Screen — CWA", as: .content, using: EEWActivityPreviewData.cwa) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.cwaStandard
        EEWActivityPreviewData.cwaEmergency
    }

    @available(iOS 17.0, *)
    #Preview("Lock Screen — TREM", as: .content, using: EEWActivityPreviewData.trem) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.tremUsable
        EEWActivityPreviewData.tremLow
        EEWActivityPreviewData.tremNoSource
        EEWActivityPreviewData.tremLocalFromNsspe
        EEWActivityPreviewData.tremFinal
        EEWActivityPreviewData.tremCancelled
        EEWActivityPreviewData.layoutStress
    }

    @available(iOS 17.0, *)
    #Preview("Dynamic Island — Expanded, CWA", as: .dynamicIsland(.expanded), using: EEWActivityPreviewData.cwa) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.cwaStandard
        EEWActivityPreviewData.cwaEmergency
    }

    @available(iOS 17.0, *)
    #Preview("Dynamic Island — Expanded, TREM", as: .dynamicIsland(.expanded), using: EEWActivityPreviewData.trem) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.tremUsable
        EEWActivityPreviewData.tremLow
        EEWActivityPreviewData.tremNoSource
        EEWActivityPreviewData.tremLocalFromNsspe
        EEWActivityPreviewData.tremFinal
        EEWActivityPreviewData.tremCancelled
        EEWActivityPreviewData.layoutStress
    }

    @available(iOS 17.0, *)
    #Preview("Dynamic Island — Compact", as: .dynamicIsland(.compact), using: EEWActivityPreviewData.trem) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.tremUsable
        EEWActivityPreviewData.tremNoSource
        EEWActivityPreviewData.tremLocalFromNsspe
        EEWActivityPreviewData.tremCancelled
        EEWActivityPreviewData.layoutStress
    }

    @available(iOS 17.0, *)
    #Preview("Dynamic Island — Minimal", as: .dynamicIsland(.minimal), using: EEWActivityPreviewData.trem) {
        EEWLiveActivity()
    } contentStates: {
        EEWActivityPreviewData.tremUsable
        EEWActivityPreviewData.tremNoSource
        EEWActivityPreviewData.tremLocalFromNsspe
        EEWActivityPreviewData.tremCancelled
    }

    /// The countdown, 抵達 from the clock, and 抵達 from the server's
    /// stale-date, with an injected estimate.
    @available(iOS 17.0, *)
    #Preview("Lock Screen — countdown and 抵達") {
        VStack(spacing: 12) {
            ForEach(
                Array(
                    [
                        EEWActivityPreviewData.report("cwa", EEWActivityPreviewData.cwaStandard, travelSeconds: 40),
                        EEWActivityPreviewData.report("trem", EEWActivityPreviewData.tremUsable, travelSeconds: 3),
                        EEWActivityPreviewData.report(
                            "cwa", EEWActivityPreviewData.cwaEmergency, travelSeconds: 40, localScale: 7, isStale: true),
                    ].compactMap { $0 }.enumerated()), id: \.offset
            ) { _, report in
                EEWLockScreenView(report: report)
                    .frame(width: 360)
                    .background(report.style.tint.color, in: RoundedRectangle(cornerRadius: 22))
            }
        }
        .padding()
        .background(.black)
    }

    @available(iOS 17.0, *)
    #Preview("Lock Screen — Light and Dark") {
        HStack {
            ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                if let report = EEWActivityPreviewData.report(
                    "trem", EEWActivityPreviewData.tremLocalFromNsspe, travelSeconds: 18)
                {
                    EEWLockScreenView(report: report)
                        .frame(width: 360)
                        .background(report.style.tint(for: scheme).color, in: RoundedRectangle(cornerRadius: 22))
                        .environment(\.colorScheme, scheme)
                }
            }
        }
        .padding()
    }

    @available(iOS 17.0, *)
    #Preview("Apple Watch — Smart Stack") {
        VStack(spacing: 12) {
            ForEach(
                Array(
                    [
                        EEWActivityPreviewData.report("cwa", EEWActivityPreviewData.cwaStandard, travelSeconds: 28),
                        EEWActivityPreviewData.report("trem", EEWActivityPreviewData.tremLocalFromNsspe, travelSeconds: 18),
                        EEWActivityPreviewData.report("trem", EEWActivityPreviewData.tremNoSource, travelSeconds: 0),
                        EEWActivityPreviewData.report("trem", EEWActivityPreviewData.tremCancelled, travelSeconds: 0),
                    ].compactMap { $0 }.enumerated()), id: \.offset
            ) { _, report in
                EEWWatchView(report: report)
                    .frame(width: 178)
                    .background(report.style.tint.color, in: RoundedRectangle(cornerRadius: 20))
            }
        }
        .padding()
        .background(.black)
    }

    /// 抵達 the way production reaches it: the server's stale-date passed.
    @available(iOS 16.2, *)
    struct EEWLiveActivityStalePreviews: PreviewProvider {
        static var previews: some View {
            Group {
                EEWActivityPreviewData.cwa
                    .previewContext(EEWActivityPreviewData.cwaStandard, isStale: true, viewKind: .content)
                    .previewDisplayName("Lock Screen — stale, CWA")
                EEWActivityPreviewData.trem
                    .previewContext(EEWActivityPreviewData.tremUsable, isStale: true, viewKind: .dynamicIsland(.expanded))
                    .previewDisplayName("Dynamic Island — stale, TREM")
            }
        }
    }
#endif
