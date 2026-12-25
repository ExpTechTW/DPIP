import SwiftUI
import WidgetKit

struct RadarView: View {
    let entry: RadarEntry
    let family: WidgetFamily
    let margins: EdgeInsets
    let rendering: MapRendering

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.displayScale) private var scale

    var bundle: Bundle = .main
    var rasterizer: MapRaster = .shared
    private var copy: RadarWidgetCopy { RadarWidgetCopy(locale: locale, resourceBundle: bundle) }
    private var dark: Bool { colorScheme == .dark }

    var body: some View {
        GeometryReader { geometry in
            let layers = rasterizer.renderRadar(
                size: geometry.size, scale: scale, isDark: dark, mode: rendering, entry: entry
            )
            // If Core Graphics cannot allocate the echo raster, present the
            // neutral frame rather than misreporting clear conditions.
            let frame = entry.frame.flatMap { $0.imagery.isEmpty || layers.echoes != nil ? $0 : nil }
            ZStack(alignment: .bottom) {
                ZStack {
                    layer(layers.base)
                    layer(layers.echoes, preservesColor: true)
                    layer(layers.outlines)
                }
                .accessibilityHidden(true)
                information(frame)
                    .padding(margins)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
            .clipped()
        }
    }

    @ViewBuilder private func layer(_ raster: CGImage?, preservesColor: Bool = false) -> some View {
        if let raster {
            let image = Image(decorative: raster, scale: scale).resizable()
                .interpolation(preservesColor ? .none : .medium)
            if #available(iOS 18.0, *), rendering == .accented {
                image.widgetAccentedRenderingMode(preservesColor ? .fullColor : .accented)
            } else {
                image
            }
        }
    }

    private func information(_ frame: RadarFrame?) -> some View {
        let small = family == .systemSmall
        let stamp = frame.map {
            let date = $0.observation.observedAt
            return small ? copy.compactTime(date, relativeTo: entry.effectiveDate) : copy.time(date)
        } ?? ""
        return ImageryWidgetCaption(
            family: family, title: copy.title(for: entry),
            state: copy.observationState(for: entry, frame: frame), stamp: stamp,
            lightInk: dark || rendering == .accented, accented: rendering == .accented
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: copy.accessibilityTitle(for: entry, family: family)))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("radar-observation")
    }
}

struct RadarWidgetCopy {
    let locale: Locale
    var resourceBundle: Bundle = .main

    func localized(_ suffix: String) -> String {
        let identifier = locale.identifier.lowercased()
        let language = identifier.hasPrefix("zh") ? "zh-Hant" : identifier.hasPrefix("ja") ? "ja" : "en"
        let bundle = resourceBundle.path(forResource: language, ofType: "lproj")
            .flatMap(Bundle.init(path:)) ?? resourceBundle
        return bundle.localizedString(forKey: "radar." + suffix, value: nil, table: "Radar")
    }

    var noEchoes: String { localized("empty") }

    func title(for entry: RadarEntry) -> String {
#if DEBUG
        if entry.isSyntheticPreview { return localized("preview") }
#endif
        return localized("title")
    }

    func observationState(for entry: RadarEntry, frame: RadarFrame?) -> String {
        guard let frame else { return localized(entry.expired ? "expired" : "missing") }
        var states: [String] = []
        if entry.freshness == .stale { states.append(localized("earlier")) }
        if frame.imagery.isEmpty { states.append(localized("none")) }
        return states.joined(separator: " · ")
    }

    func accessibilityTitle(for entry: RadarEntry, family: WidgetFamily) -> String {
        let title = title(for: entry)
        return family == .systemSmall ? title + ". DPIP" : title
    }

    func accessibilityValue(for entry: RadarEntry, frame: RadarFrame?) -> String {
        guard let frame else {
            return localized(entry.expired ? "expired" : "unavailable") + ". " + localized("basemap")
        }
        var details = [time(frame.observation.observedAt, spoken: true)]
        if entry.freshness == .stale { details.append(localized("stale")) }
        if frame.imagery.isEmpty { details.append(noEchoes) }
#if DEBUG
        if entry.isSyntheticPreview { return details.joined(separator: ". ") }
#endif
        details.append(localized("source"))
        details.append(localized("basemap"))
        return details.joined(separator: ". ")
    }

    func compactTime(_ date: Date, relativeTo reference: Date? = nil) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let calendar = RadarObservationTime.calendar
        formatter.timeZone = calendar.timeZone
        let sameDay = reference.map { calendar.isDate(date, inSameDayAs: $0) } ?? false
        formatter.dateFormat = sameDay ? "HH:mm" : "MM/dd HH:mm"
        return formatter.string(from: date)
    }

    func time(_ date: Date, spoken: Bool = false) -> String {
        if !spoken { return WidgetCopy(locale: locale).time(date) }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "Asia/Taipei")
        formatter.setLocalizedDateFormatFromTemplate("yMMMMd")
        let day = formatter.string(from: date)
        formatter.dateFormat = "HH:mm"
        return String(format: localized("observed"), day, formatter.string(from: date))
    }
}
