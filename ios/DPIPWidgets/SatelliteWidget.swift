import SwiftUI
import WidgetKit

private struct WidgetContent: View {
    let entry: SatelliteEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if #available(iOS 17.0, *) {
            ModernWidgetContent(entry: entry, family: family)
                .containerBackground(for: .widget) { Color.clear }
        } else {
            SatelliteView(entry: entry, family: family, margins: EdgeInsets(widget: 16))
        }
    }
}

@available(iOS 17.0, *)
private struct ModernWidgetContent: View {
    let entry: SatelliteEntry
    let family: WidgetFamily
    @Environment(\.widgetContentMargins) private var margins
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        SatelliteView(entry: entry, family: family, margins: margins,
                      renderingOverride: rendering == .fullColor ? .fullColor : .accented)
    }
}

struct SatelliteWidget: Widget {
    private static let mapURL = URL(string: "dpip:///map?layer=satellite")!

#if DEBUG
    var previewLocale: Locale? = nil
    var previewTypeSize: DynamicTypeSize? = nil
#endif

    var body: some WidgetConfiguration {
        let configuration = StaticConfiguration(
            kind: "SatelliteBottom",
            provider: SatelliteTimelineProvider()
        ) { entry in
            let content = WidgetContent(entry: entry).widgetURL(Self.mapURL)
#if DEBUG
            if let locale = previewLocale {
                content.environment(\.locale, locale)
            } else if let typeSize = previewTypeSize {
                content.dynamicTypeSize(typeSize)
            } else {
                content
            }
#else
            content
#endif
        }
        .configurationDisplayName("widget.satellite")
        .description("widget.satellite_description")
        .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])

        return configuration.contentMarginsDisabled()
    }
}

#if DEBUG
@available(iOS 17.0, *)
#Preview("Medium", as: .systemMedium) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.fresh.entry()
}

@available(iOS 17.0, *)
#Preview("Large", as: .systemLarge) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.fresh.entry()
}

@available(iOS 17.0, *)
#Preview("iPad Extra Large", as: .systemExtraLarge) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.fresh.entry()
}

@available(iOS 17.0, *)
#Preview("Medium · Stale", as: .systemMedium) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.stale.entry()
}

@available(iOS 17.0, *)
#Preview("Medium · Unavailable", as: .systemMedium) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.unavailable.entry()
}

@available(iOS 17.0, *)
#Preview("Medium · Alternate", as: .systemMedium) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.alternate.entry()
}

@available(iOS 17.0, *)
#Preview("Large · Stale", as: .systemLarge) {
    SatelliteWidget()
} timeline: {
    SatelliteFixture.stale.entry()
}

@available(iOS 17.0, *)
#Preview("English · Stale", as: .systemMedium) {
    SatelliteWidget(previewLocale: Locale(identifier: "en-US"))
} timeline: {
    SatelliteFixture.stale.entry()
}

@available(iOS 17.0, *)
#Preview("Japanese · Stale", as: .systemMedium) {
    SatelliteWidget(previewLocale: Locale(identifier: "ja-JP"))
} timeline: {
    SatelliteFixture.stale.entry()
}

@available(iOS 17.0, *)
#Preview("Medium · Accessibility · Stale", as: .systemMedium) {
    SatelliteWidget(previewTypeSize: .accessibility3)
} timeline: {
    SatelliteFixture.stale.entry()
}
#endif
