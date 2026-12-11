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

    private func gradientHeight(_ height: CGFloat) -> CGFloat {
        if family == .systemMedium { return height * (typeSize.isAccessibilitySize ? 0.40 : 0.24) }
        return height * (typeSize.isAccessibilitySize ? 0.25 : 0.18)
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
            let fadeHeight = gradientHeight(proxy.size.height)
            let raster = MapRaster.shared.render(size: proxy.size, scale: scale, isDark: isDark,
                                                 mode: rendering, entry: entry, footerHeight: fadeHeight)
            ZStack(alignment: .bottom) {
                if let raster {
                    let map = Image(decorative: raster, scale: scale)
                        .resizable()
                    mapLayer(map)
                        .accessibilityHidden(true)
                }
                if rendering == .fullColor {
                    LinearGradient(colors: [.clear, scrim.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                        .frame(height: fadeHeight)
                        .accessibilityHidden(true)
                }
                information(frame: raster == nil ? nil : entry.frame)
                    .padding(.leading, min(margins.leading, 16))
                    .padding(.trailing, min(margins.trailing, 16))
                    .padding(.bottom, min(margins.bottom, 8))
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

    private func information(frame: SatelliteFrame?) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 2) {
                    title.frame(maxWidth: .infinity, alignment: .leading)
                    timestamp(frame).frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    title
                    Spacer(minLength: 0)
                    timestamp(frame)
                }
            }
        }
        .foregroundStyle(ink)
        // The glyph shadow supports contrast over bright or dark cloud without
        // requiring a deeper scrim across the map.
        .shadow(color: (isDark || rendering == .accented ? Color.black : .white).opacity(0.9), radius: 1.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: displayTitle))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("satellite-observation")
    }

    private var title: some View {
        Text(verbatim: displayTitle)
            .font(.system(size: min(titleSize, family == .systemMedium ? 23 : 31), weight: .semibold))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func timestamp(_ frame: SatelliteFrame?) -> some View {
        let font = Font.system(size: min(timeSize, family == .systemMedium ? 18 : 23), weight: .medium)
        return Text(verbatim: frame.map { copy.time($0.observation.observedAt) } ?? "—")
            .font(frame != nil && entry.freshness == .stale ? font.italic() : font)
            .monospacedDigit()
            .fixedSize()
    }
}
