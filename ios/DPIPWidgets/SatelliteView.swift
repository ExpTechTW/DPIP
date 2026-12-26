import SwiftUI
import WidgetKit

struct SatelliteView: View {
    let entry: SatelliteEntry
    let family: WidgetFamily
    let margins: EdgeInsets
    var renderingOverride: MapRendering?
    var bundle: Bundle = .main
    var rasterizer: MapRaster = .shared

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.displayScale) private var scale

    private var isDark: Bool { colorScheme == .dark }
    private var rendering: MapRendering {
        renderingOverride ?? .fullColor
    }
    private var copy: WidgetCopy { WidgetCopy(locale: locale, resourceBundle: bundle) }

    private var displayTitle: String {
#if DEBUG
        if entry.isSyntheticPreview { return copy.preview }
#endif
        return copy.title
    }

    var body: some View {
        GeometryReader { proxy in
            let raster = rasterizer.render(size: proxy.size, scale: scale, isDark: isDark,
                                           mode: rendering, entry: entry)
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
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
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
        ImageryWidgetCaption(
            family: family, title: displayTitle,
            state: frame != nil && entry.freshness == .stale ? copy.stale : "",
            stamp: frame.map { copy.time($0.observation.observedAt) } ?? "—",
            lightInk: isDark || rendering == .accented, accented: rendering == .accented
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: displayTitle))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("satellite-observation")
    }
}
