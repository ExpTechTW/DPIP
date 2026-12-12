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

    private func accentedFadeHeight(_ height: CGFloat) -> CGFloat {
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
            let fadeHeight = accentedFadeHeight(proxy.size.height)
            let raster = MapRaster.shared.render(size: proxy.size, scale: scale, isDark: isDark,
                                                 mode: rendering, entry: entry, footerHeight: fadeHeight)
            ZStack(alignment: .bottom) {
                if let raster {
                    let map = Image(decorative: raster, scale: scale)
                        .resizable()
                    mapLayer(map)
                        .accessibilityHidden(true)
                }
                information(frame: raster == nil ? nil : entry.frame)
                    .padding(margins)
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
                VStack(alignment: .leading, spacing: 3) {
                    title
                    timestamp(frame)
                }
                .background { footerBackdrop(localized: true) }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    title.layoutPriority(1)
                    Spacer(minLength: 0)
                    timestamp(frame)
                }
                .background { footerBackdrop(localized: false) }
            }
        }
        .foregroundStyle(ink)
        .shadow(color: rendering == .accented ? .black.opacity(0.9) : .clear, radius: 1.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: displayTitle))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("satellite-observation")
    }

    @ViewBuilder
    private func footerBackdrop(localized: Bool) -> some View {
        if rendering == .fullColor {
            let fade = LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: scrim.opacity(0.28), location: 0.5),
                .init(color: scrim.opacity(0.35), location: 1)
            ], startPoint: .top, endPoint: .bottom)

            // A background follows the laid-out text, including wrapped lines.
            // Extend it through the system insets without moving the text.
            Group {
                if localized {
                    fade.mask {
                        HStack(spacing: 0) {
                            Rectangle()
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 24)
                        }
                    }
                    .padding(.trailing, -24)
                } else {
                    fade.padding(.trailing, -margins.trailing)
                }
            }
            .padding(.leading, -margins.leading)
            .padding(.top, -12)
            .padding(.bottom, -margins.bottom)
            .accessibilityHidden(true)
        }
    }

    private var title: some View {
        Text(verbatim: displayTitle)
            .font(.system(size: min(titleSize, family == .systemMedium ? 23 : 31), weight: .semibold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func timestamp(_ frame: SatelliteFrame?) -> some View {
        let font = Font.system(size: min(timeSize, family == .systemMedium ? 18 : 23), weight: .medium)
        return Text(verbatim: frame.map { copy.time($0.observation.observedAt) } ?? "—")
            .font(frame != nil && entry.freshness == .stale ? font.italic() : font)
            .monospacedDigit()
            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
    }
}
