import SwiftUI
import WidgetKit

struct RadarWidget: Widget {
    static let kind = "NationwideRadar"
    private static let mapURL = URL(string: "dpip:///map?layer=radar")!

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: RadarTimelineProvider()) { entry in
            RadarWidgetContent(entry: entry)
                .widgetURL(Self.mapURL)
        }
        .configurationDisplayName("widget.radar")
        .description("widget.radar_description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

private struct RadarWidgetContent: View {
    let entry: RadarEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if #available(iOS 17.0, *) {
            ModernRadarWidgetContent(entry: entry, family: family)
                .containerBackground(for: .widget) { Color.clear }
        } else {
            RadarView(entry: entry, family: family, margins: EdgeInsets(widget: 16), rendering: .fullColor)
        }
    }
}

@available(iOS 17.0, *)
private struct ModernRadarWidgetContent: View {
    let entry: RadarEntry
    let family: WidgetFamily
    @Environment(\.widgetContentMargins) private var margins
    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        RadarView(entry: entry, family: family, margins: margins,
                  rendering: rendering == .fullColor ? .fullColor : .accented)
    }
}

#if DEBUG
@available(iOS 17.0, *)
#Preview("Radar Medium", as: .systemMedium) {
    RadarWidget()
} timeline: {
    RadarFixture.entry()
}

@available(iOS 17.0, *)
#Preview("Radar Large", as: .systemLarge) {
    RadarWidget()
} timeline: {
    RadarFixture.entry()
}

@available(iOS 17.0, *)
#Preview("Radar Extra Large", as: .systemExtraLarge) {
    RadarWidget()
} timeline: {
    RadarFixture.entry()
}
#endif
