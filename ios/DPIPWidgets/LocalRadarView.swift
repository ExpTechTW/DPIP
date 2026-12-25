import ImageIO
import SwiftUI
import WidgetKit

@available(iOS 17.0, *)
struct LocalRadarWidget: Widget {
    nonisolated static let kind = LocalRadarIntent.kind

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: LocalRadarIntent.self, provider: LocalRadarProvider()) { entry in
            LocalRadarView(entry: entry)
                .privacySensitive(entry.state != .preview)
                .widgetURL(entry.url)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("local.title")
        .description("local.description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@available(iOS 17.0, *)
struct LocalRadarView: View {
    let entry: LocalRadarEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.locale) private var locale

    var bundle: Bundle = .main
    var familyOverride: WidgetFamily?
    var marginsOverride: EdgeInsets?
    private var small: Bool { (familyOverride ?? family) == .systemSmall }

    private var resolver: WidgetTownshipResolver? {
        LocalRadarRuntime.resolver ?? (try? WidgetTownshipResourceLoader().load(bundle: bundle))
    }

    func map(scheme: ColorScheme) -> CGImage? {
        guard let resolver,
              let geography = LocalRadarRuntime.geography ?? (try? LocalRadarGeography.load(bundle: bundle))
        else { return nil }
        let view: LocalRadarViewport
        let png: Data
        if entry.state == .preview {
            guard let size = entry.previewSize, let town = resolver.directory.township(regionCode: LocalRadarGallery.regionCode),
                  let sample = LocalRadarViewport(township: town, fallback: false, family: size.family,
                                                  width: size.width, height: size.height) else { return nil }
            view = sample
            let source = LocalRadarSource(view)
            guard let data = try? LocalRadarGallery.sourcePNG(source),
                  let crop = try? LocalRadarObservation.crop(data, source: source, for: view) else { return nil }
            png = crop.png
        } else {
            guard let frame = entry.frame else { return nil }
            view = frame.viewport
            png = frame.png
        }
        guard let input = CGImageSourceCreateWithData(png as CFData, nil),
              let echoes = CGImageSourceCreateImageAtIndex(input, 0, nil),
              echoes.width == view.width, echoes.height == view.height,
              let base = try? LocalRadarBasemap(viewport: view, resolver: resolver, geography: geography,
                                               gpsTownCode: entry.gpsTownCode),
              let context = CGContext(data: nil, width: view.width, height: view.height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let palette: MapPalette = scheme == .dark ? .dark : .light
        context.saveGState()
        context.translateBy(x: 0, y: CGFloat(view.height))
        context.scaleBy(x: 1, y: -1)
        base.drawLand(in: context, palette: palette)
        context.restoreGState()
        context.interpolationQuality = .none
        context.draw(echoes, in: CGRect(x: 0, y: 0, width: view.width, height: view.height))
        context.translateBy(x: 0, y: CGFloat(view.height))
        context.scaleBy(x: 1, y: -1)
        base.drawBoundaries(in: context, palette: palette, scale: 2)
        return context.makeImage()
    }

    // Keep the sample visible behind the high-contrast Gallery caption.
    // Installed Medium and Large retain their text-only accessibility layout.
    func usesTextOnly(at size: DynamicTypeSize) -> Bool {
        entry.state != .preview && !small && size.isAccessibilitySize
    }

    var body: some View {
        let textOnly = usesTextOnly(at: type)
        let raster = textOnly || (entry.frame == nil && entry.state != .preview) ? nil : map(scheme: scheme)
        let copy = RadarWidgetCopy(locale: locale, resourceBundle: bundle)
        let text = copy.localInformation(
            entry, rendered: raster != nil || textOnly, small: small,
            directory: resolver?.directory
        )
        ZStack(alignment: .bottom) {
            if let raster {
                let image = Image(decorative: raster, scale: 2).resizable().interpolation(.none)
                if #available(iOS 18.0, *) {
                    image.widgetAccentedRenderingMode(.fullColor)
                } else { image }
            } else {
                Color(red: 0.04, green: 0.11, blue: 0.17)
            }
            ImageryWidgetCaption(
                family: familyOverride ?? family, title: text.place, source: text.visibleSource, symbol: text.symbol,
                symbolSpacing: WidgetLocationStyle.spacing, state: text.state, stamp: text.stamp,
                lightInk: raster == nil || scheme == .dark || mode != .fullColor,
                accented: mode == .accented
            )
            .padding(marginsOverride ?? margins)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text.spoken))
        .accessibilityIdentifier("local-radar-observation")
    }
}

extension WidgetTownshipDirectory {
    /// Shorten only a verified display name. Identity and speech keep the municipality.
    func compactRadarName(_ fullName: String) -> String {
        guard !fullName.isEmpty,
              let town = townships.first(where: { $0.administrativeAreaName + $0.displayName == fullName })
        else { return fullName }
        return town.displayName
    }
}

extension RadarWidgetCopy {
    func localInformation(_ entry: LocalRadarEntry, rendered: Bool, small: Bool = false,
                          directory: WidgetTownshipDirectory? = nil)
        -> (source: String, visibleSource: String, symbol: String?, place: String, stamp: String, state: String, spoken: String) {
        if entry.state == .preview {
            let town = directory?.township(regionCode: LocalRadarGallery.regionCode)
            let title = town?.displayName ?? localized("local")
            let full = town.map { $0.administrativeAreaName + $0.displayName } ?? title
            return ("", "", nil, title, small ? "08:00" : "12/20 08:00", localized("sample"),
                    [localized("preview"), full, localized("basemap")].joined(separator: ". "))
        }
        let frame = rendered ? entry.frame : nil
        let status = frame == nil && entry.frame != nil ? .incomplete : entry.state
        let source: String
        var symbol: String?
        switch entry.target {
        case .currentLocation:
            switch entry.frame?.viewport.source {
            case .gps:
                source = localized("gps")
                symbol = WidgetLocationStyle.currentSymbol
            case .currentTownship: source = localized("area")
            default: source = localized("current")
            }
        case .saved:
            source = localized("saved")
        case .invalid: source = localized("local")
        }
        let date = frame?.observation.observedAt
        let reference = small ? (entry.effectiveDate ?? entry.date) : nil
        let stamp = date.map { compactTime($0, relativeTo: reference) } ?? ""
        var states = [String]()
        if entry.offline && frame != nil { states.append(localized("offline")) }
        switch status {
        case .fresh: break
        case .stale: states.append(localized("earlier"))
        case .empty: states.append(localized("none"))
        case .preview: break
        default: states.append(localized(status.rawValue))
        }
        if status == .stale && frame?.hasVisibleEchoes == false { states.append(localized("none")) }
        let state = states.joined(separator: " · ")
        let spokenSource: String
        if case .currentLocation = entry.target, case .currentTownship = entry.frame?.viewport.source {
            spokenSource = localized("townshipSource")
        } else {
            spokenSource = source
        }
        let spoken = [entry.place, spokenSource, date.map { time($0, spoken: true) } ?? "",
                      state.isEmpty ? localized("fresh") : state, localized("title"),
                      localized("source"), localized("basemap"), small && !state.contains("DPIP") ? "DPIP" : ""]
            .filter { !$0.isEmpty }.joined(separator: ". ")
        let place = directory?.compactRadarName(entry.place) ?? entry.place
        // Precise GPS may not safely identify a township near a boundary.
        // Township fallback always uses text, never a precision arrow.
        let label = symbol != nil && place.isEmpty ? localized("current") : place
        let visibleSource = symbol != nil || (entry.target != .currentLocation && !label.isEmpty) ? "" : source
        return (source, visibleSource, symbol, label, stamp, state, spoken)
    }
}

/// One synthetic reflectivity field for the same public township as the
/// weather preview. No App Group, location client, clock or observation.
enum LocalRadarGallery {
    static let regionCode = "407"

    // Work in source pixels, not screen coordinates. Neighbouring grid
    // cells share structure across several scales, then take a discrete
    // colour from the app's radar scale. This is not a weather simulation.
    private static let cells: [UInt32] = {
        let palette: [UInt32] = [0, 0x00A3FF, 0x005BFF, 0x0000FF,
                                 0x00D300, 0x00A000, 0xCCEA00, 0xFFD300, 0xFF8800]
        var seed: UInt32 = 407
        let values: [Double] = (0..<16384).map { _ in
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed) / Double(UInt32.max) - 0.5
        }
        func noise(_ x: Int, _ y: Int, _ size: Int) -> Double {
            let i = (x / size + y / size * 128 + size * 157) % values.count
            let dx = Double(x % size) / Double(size), dy = Double(y % size) / Double(size)
            func row(_ j: Int) -> Double {
                values[j % values.count] * (1 - dx) + values[(j + 1) % values.count] * dx
            }
            return row(i) * (1 - dy) + row(i + 128) * dy
        }
        return (0..<(128 * 104)).map { index in
            let x = index % 128, y = index / 128
            let d = Double(x) + 0.79 * Double(y) + 19 * noise(x, y, 31)
            let band = max(1.16 - abs(d - 72) / 32, 1.08 - abs(d - 135) / 36)
            let field = band + noise(x, y, 16) + noise(x, y, 7) * 0.65
                + noise(x, y, 3) * 0.45 + noise(x, y, 1) * 0.49
            guard field > 0.49 else { return 0 }
            let rgb = palette[min(palette.count - 1, 1 + Int((field - 0.49) * 5.9))]
            return (rgb << 8 | 255).bigEndian
        }
    }()

    static func sourcePNG(_ source: LocalRadarSource) throws -> Data {
        let stride = source.width * 4 + 1
        var rows = Data(count: stride * source.height)
        rows.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            for y in 0..<source.height {
                let row = y * 104 / source.height * 128
                for x in 0..<source.width {
                    let pixel = cells[row + x * 128 / source.width]
                    bytes.storeBytes(of: pixel, toByteOffset: y * stride + 1 + x * 4, as: UInt32.self)
                }
            }
        }
        return try RadarPNG.encodeScanlines(rows, width: source.width, height: source.height)
    }
}
