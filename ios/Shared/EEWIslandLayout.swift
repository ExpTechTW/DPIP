import SwiftUI
import WidgetKit

/// Width is proposed by the host, not inferred from the device or activity count.
@available(iOS 16.1, *)
struct EEWIslandWidthReader<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        // Xcode 27 ships the iOS 27 SDK and Swift 6.4. Older SDKs rely on
        // the host's size proposal through ViewThatFits.
        #if compiler(>=6.4) && os(iOS)
            if #available(iOS 27.0, *) {
                EEWLimitedIslandWidthReader(content: content)
            } else {
                content(false)
            }
        #else
            content(false)
        #endif
    }
}

#if compiler(>=6.4) && os(iOS)
    @available(iOS 27.0, *)
    private struct EEWLimitedIslandWidthReader<Content: View>: View {
        @Environment(\.isDynamicIslandLimitedInWidth) private var limited
        let content: (Bool) -> Content

        var body: some View { content(limited) }
    }
#endif

@available(iOS 16.1, *)
struct EEWIslandFittingView<Regular: View, Compact: View, Smallest: View, Fallback: View>: View {
    let limitedInWidth: Bool
    @ViewBuilder let regular: () -> Regular
    @ViewBuilder let compact: () -> Compact
    @ViewBuilder let smallest: () -> Smallest
    @ViewBuilder let fallback: () -> Fallback

    var body: some View {
        ViewThatFits {
            if !limitedInWidth {
                regular().fixedSize()
            }
            // A truncated Text must never count as a successful fit. Measure the
            // complete candidate, including localized weak/strong intensity labels.
            compact().fixedSize()
            if Smallest.self != EmptyView.self {
                smallest().fixedSize()
            }
            // The terminal candidate must degrade without a partial label.
            fallback()
        }
        .lineLimit(1)
    }
}

// Preserve the existing three-candidate call sites. Badge presentations can
// insert one smaller, complete candidate without changing the fitting policy.
@available(iOS 16.1, *)
extension EEWIslandFittingView where Smallest == EmptyView {
    init(
        limitedInWidth: Bool,
        @ViewBuilder regular: @escaping () -> Regular,
        @ViewBuilder compact: @escaping () -> Compact,
        @ViewBuilder fallback: @escaping () -> Fallback
    ) {
        self.limitedInWidth = limitedInWidth
        self.regular = regular
        self.compact = compact
        self.smallest = { EmptyView() }
        self.fallback = fallback
    }
}

/// The Island intensity block. Its width includes the full localized label.
/// Compact leading also reserves space for the white nsspe ring.
@available(iOS 16.1, *)
struct EEWIslandIntensityBadge<Label: View>: View {
    let intensity: Int?
    var live = false
    var dense = false
    var reservesLiveRingSpace = false
    @ViewBuilder let label: () -> Label

    var body: some View {
        let side: CGFloat = dense ? 16 : 22
        let gap: CGFloat = 1.5
        let stroke: CGFloat = 1.5
        let reserveRing = live && reservesLiveRingSpace
        let denseLive = dense && reserveRing
        // Keep the whole weak/strong label and ring inside the 28 pt circle.
        // Reduce the dense tile's inset and round its corners to half its height.
        let inset: CGFloat = dense ? (denseLive ? 0.5 : 2) : 4
        let radius: CGFloat = dense ? (denseLive ? side / 2 : 5) : 7

        let size: CGFloat = dense ? 11 : 14
        Group {
            if EEWIntensity.determined(intensity) == nil {
                EEWUnknownIntensityMark(size: size)
            } else {
                label()
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, inset)
        .frame(minWidth: side, minHeight: side)
        .foregroundStyle(EEWIntensityColor.foreground(for: intensity).color)
        .background(
            EEWIntensityColor.color(for: intensity),
            in: RoundedRectangle(cornerRadius: radius, style: .continuous)
        )
        .modifier(EEWLiveRing(live: live, radius: radius, gap: gap, width: stroke))
        // The overlay puts the entire stroke outside the tile.
        .padding(reserveRing ? gap + stroke : 0)
    }
}

/// Compact leading: the block and the source text, then the block alone, then
/// the dense block, then the bare label or a symbol — a partial label never
/// wins.
@available(iOS 16.1, *)
struct EEWIslandIntensityPresentation<Label: View, Source: View>: View {
    let intensity: Int?
    var live = false
    let limitedInWidth: Bool
    @ViewBuilder let label: () -> Label
    @ViewBuilder let source: () -> Source

    private var standardBadgeMinimumWidth: CGFloat? {
        // These variants can fit a 28 pt square but cross the corners of the
        // restricted circle. Let the dense badge take a 28 pt proposal.
        switch EEWIntensity.grade(intensity) {
        case .weak, .strong: return 29
        default: return live ? 29 : nil
        }
    }

    private func badge(dense: Bool = false) -> some View {
        EEWIslandIntensityBadge(
            intensity: intensity, live: live, dense: dense, reservesLiveRingSpace: true, label: label
        )
    }

    var body: some View {
        EEWIslandFittingView(limitedInWidth: limitedInWidth) {
            HStack(spacing: 5) {
                badge()
                source()
            }
        } compact: {
            badge().frame(minWidth: standardBadgeMinimumWidth)
        } smallest: {
            badge(dense: true)
        } fallback: {
            ViewThatFits {
                // Never let clipped text win, even after removing the badge.
                if EEWIntensity.determined(intensity) == nil {
                    EEWUnknownIntensityMark(size: 11)
                } else {
                    label().font(.caption2.bold()).monospacedDigit().fixedSize()
                }
                Image(systemName: "waveform.path.ecg")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 16, maxHeight: 16)
                    .foregroundStyle(.red)
            }
        }
    }
}

/// A timer Text is greedy and has no useful intrinsic width in a widget host.
/// Measure a hidden monospaced envelope, then fix that width for the real
/// system timer. The envelope is layout only and never visible or accessible.
@available(iOS 16.1, *)
struct EEWIslandTimerEnvelope<Timer: View>: View {
    let sample: String
    @ViewBuilder let timer: () -> Timer

    var body: some View {
        Text(verbatim: sample)
            .monospacedDigit()
            .hidden()
            .accessibilityHidden(true)
            .overlay(alignment: .center) {
                // Widget time Text is horizontally flexible. An overlay does
                // not contribute to ViewThatFits' measurement, and maxWidth:
                // .infinity is not a fixed width when fixedSize probes ideal
                // sizes. Archive an explicit frame matching the measured sample.
                GeometryReader { geometry in
                    timer()
                        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .center)
                        .multilineTextAlignment(.center)
                }
            }
            // Include breathing room in the fitting decision itself; adding it
            // only to the overlay would let a cramped numeric candidate win.
            .padding(.horizontal, 2)
    }
}
