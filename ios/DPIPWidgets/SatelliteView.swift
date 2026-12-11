import SwiftUI
import WidgetKit

struct SatelliteView: View {
    let entry: SatelliteEntry
    let family: WidgetFamily
    let margins: EdgeInsets
    var renderingOverride: MapRendering?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.displayScale) private var scale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var titleSize = 15.0
    @ScaledMetric(relativeTo: .caption) private var timeSize = 12.0
    @ScaledMetric(relativeTo: .caption2) private var detailSize = 11.0

    private var captionSize: Double { min(detailSize, 14) }
    private var footerHeight: CGFloat {
        margins.bottom + (typeSize.isAccessibilitySize ? 98 : 49)
    }

    private var isDark: Bool { colorScheme == .dark }
    private var rendering: MapRendering {
        renderingOverride ?? .fullColor
    }
    private var scrim: Color {
        isDark ? Color(red: 0.045, green: 0.10, blue: 0.145)
               : Color(red: 0.91, green: 0.95, blue: 0.96)
    }
    private var ink: Color {
        isDark || rendering == .accented ? .white : Color(red: 0.035, green: 0.12, blue: 0.17)
    }
    private var copy: WidgetCopy { WidgetCopy(locale: locale) }

    private var displayTitle: String {
#if DEBUG
        if entry.isSyntheticPreview { return copy.preview }
#endif
        return copy.title
    }

    var body: some View {
        GeometryReader { proxy in
            let raster = MapRaster.shared.render(size: proxy.size, scale: scale, isDark: isDark,
                                                 mode: rendering, entry: entry, footerHeight: footerHeight)
            ZStack(alignment: .bottom) {
                if let raster {
                    let map = Image(decorative: raster, scale: scale)
                        .resizable()
                    mapLayer(map)
                        .accessibilityHidden(true)
                }
                information(frame: raster == nil ? nil : entry.frame)
                    .padding(margins)
                    .background(alignment: .top) {
                        if rendering == .fullColor {
                            backdrop.accessibilityHidden(true)
                        }
                    }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
    }

    @ViewBuilder
    private func mapLayer(_ image: Image) -> some View {
        if #available(iOS 18.0, *), rendering == .accented {
            image
                .widgetAccentedRenderingMode(.accented)
        } else {
            image
        }
    }

    private var backdrop: some View {
        scrim.opacity(0.82)
            .overlay(alignment: .top) {
                LinearGradient(colors: [.clear, scrim.opacity(0.82)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 18)
                    .alignmentGuide(.top) { $0[.bottom] }
            }
    }

    private func information(frame: SatelliteFrame?) -> some View {
        let status = frame == nil ? Freshness.unavailable : entry.freshness
        let source = copy.source(for: entry, showsImagery: frame != nil)
        return VStack(alignment: .leading, spacing: 3) {
            if typeSize.isAccessibilitySize {
                title
                if let frame { time(frame) }
                statusText(status)
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        statusText(status)
                        title
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                    if let frame { time(frame) }
                }
            }
            if let source {
                Text(verbatim: source)
                    .font(.system(size: captionSize, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: displayTitle))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("satellite-observation")
    }

    private var title: some View {
        Text(verbatim: displayTitle)
            .font(.system(size: min(titleSize, family == .systemMedium ? 23 : 31), weight: .semibold))
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func time(_ frame: SatelliteFrame) -> some View {
        Text(verbatim: copy.time(frame.observation.observedAt))
            .font(.system(size: min(timeSize, family == .systemMedium ? 18 : 23), weight: .medium))
            .monospacedDigit()
            .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private func statusText(_ status: Freshness) -> some View {
        switch status {
        case .fresh:
            EmptyView()
        case .stale, .unavailable:
            Text(verbatim: status == .stale ? copy.stale : copy.unavailable)
                .font(.system(size: min(detailSize, family == .systemMedium ? 16 : 20), weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
