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
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var titleSize = 15.0
    @ScaledMetric(relativeTo: .caption) private var timeSize = 12.0

    private var copy: RadarWidgetCopy { RadarWidgetCopy(locale: locale) }
    private var dark: Bool { colorScheme == .dark }
    private var ink: Color {
        dark || rendering == .accented ? .white : Color(red: 0.035, green: 0.12, blue: 0.17)
    }
    private var scrim: Color {
        dark ? Color(red: 0.045, green: 0.10, blue: 0.145) : Color(red: 0.91, green: 0.95, blue: 0.96)
    }

    private func textShadow(_ frame: RadarFrame?) -> Color {
        // Bright echoes can sit directly under the white glyphs.
        guard frame?.imagery.isEmpty == false, dark || rendering == .accented else { return .clear }
        return .black
    }

    var body: some View {
        GeometryReader { geometry in
            let layers = MapRaster.shared.renderRadar(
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
            .frame(width: geometry.size.width, height: geometry.size.height)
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
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 3) {
                    title(frame)
                    timestamp(frame)
                }
                .background { backdrop(localized: true) }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    title(frame).layoutPriority(1)
                    Spacer(minLength: 0)
                    timestamp(frame)
                }
                .background { backdrop(localized: false) }
            }
        }
        .foregroundStyle(ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: copy.title(for: entry)))
        .accessibilityValue(Text(verbatim: copy.accessibilityValue(for: entry, frame: frame)))
        .accessibilityIdentifier("radar-observation")
    }

    private func title(_ frame: RadarFrame?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: copy.title(for: entry))
                .font(.system(size: min(titleSize, family == .systemMedium ? 23 : 31), weight: .semibold))
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .shadow(color: textShadow(frame), radius: 1)
            if frame?.imagery.isEmpty == true, entry.freshness == .fresh {
                Text(verbatim: copy.noEchoes)
                    .font(.system(size: min(timeSize, family == .systemMedium ? 18 : 23), weight: .medium))
            }
        }
        .alignmentGuide(.lastTextBaseline) { $0[.firstTextBaseline] }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func timestamp(_ frame: RadarFrame?) -> some View {
        let font = Font.system(size: min(timeSize, family == .systemMedium ? 18 : 23), weight: .medium)
        return Text(verbatim: frame.map { copy.time($0.observation.observedAt) } ?? "—")
            .font(frame != nil && entry.freshness == .stale ? font.italic() : font)
            .monospacedDigit()
            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            .shadow(color: textShadow(frame), radius: 1)
    }

    @ViewBuilder private func backdrop(localized: Bool) -> some View {
        if rendering == .fullColor {
            let fade = LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: scrim.opacity(0.28), location: 0.5),
                .init(color: scrim.opacity(0.35), location: 1)
            ], startPoint: .top, endPoint: .bottom)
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
}

struct RadarWidgetCopy {
    let locale: Locale
    var resourceBundle: Bundle = .main

    private func localized(_ suffix: String) -> String {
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

    func accessibilityValue(for entry: RadarEntry, frame: RadarFrame?) -> String {
        guard let frame else { return localized("unavailable") + ". " + localized("basemap") }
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
