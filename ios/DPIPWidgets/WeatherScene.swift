import Foundation
import SwiftUI
#if DEBUG
import CoreGraphics
import CryptoKit

/// Only the explicit Xcode preview timelines use these procedural images.
enum SatelliteFixture {
    case fresh, stale, unavailable, alternate

    private static let primaryImage = makeImage(alternate: false)
    private static let alternateImage = makeImage(alternate: true)

    func entry() -> SatelliteEntry {
        // Fixed sample times exercise locale formatting and the stale state.
        let timestamp: Int64 = self == .alternate ? 1_704_153_600 : 1_704_196_800
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp + (self == .stale ? 1_800 : 0)))
        let imagery = self == .alternate ? Self.alternateImage : Self.primaryImage
        guard self != .unavailable, let imagery,
              let observation = SatelliteObservation(observedAtUnixSeconds: timestamp) else {
            return SatelliteEntry(previewDate: date)
        }
        let frame = SatelliteFrame(observation: observation, imagery: imagery)
        return SatelliteEntry(previewDate: date, frame: frame, freshness: self == .stale ? .stale : .fresh)
    }

    private static func makeImage(alternate: Bool) -> SatelliteImagery? {
        let side = SatelliteTileGrid.size
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: colorSpace, colors: [
                  CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
                  CGColor(srgbRed: 0.67, green: 0.72, blue: 0.76, alpha: 0.74),
                  CGColor(srgbRed: 0.33, green: 0.39, blue: 0.42, alpha: 0)
              ] as CFArray, locations: [0, 0.38, 1]) else { return nil }
        context.clear(CGRect(x: 0, y: 0, width: side, height: side))
        for band in 0..<11 {
            let x = CGFloat(211 + band * 29 + (alternate ? 106 : 0))
            let y = CGFloat(194 + band * 25 + (alternate ? -68 : 0))
            let center = CGPoint(x: x, y: y)
            context.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                       endCenter: center, endRadius: CGFloat(115 - (band % 3) * 14),
                                       options: [])
        }
        guard let image = context.makeImage(), let bytes = context.data else { return nil }
        let pixels = Data(bytes: bytes, count: context.bytesPerRow * side)
        return SatelliteImagery(image: image, revision: Data(SHA256.hash(data: pixels)))
    }
}
#endif

enum MapRendering: String {
    case fullColor, accented
}

struct WidgetCopy {
    let locale: Locale
    var resourceBundle: Bundle = .main

    private func localized(_ key: String) -> String {
        let identifier = locale.identifier.lowercased()
        let language = identifier.hasPrefix("zh") ? "zh-Hant" : identifier.hasPrefix("ja") ? "ja" : "en"
        let bundle = resourceBundle.path(forResource: language, ofType: "lproj")
            .flatMap(Bundle.init(path:)) ?? resourceBundle
        return bundle.localizedString(forKey: key, value: nil, table: "Satellite")
    }

    var title: String { localized("satellite.title") }
#if DEBUG
    var preview: String { localized("satellite.preview") }
#endif
    var stale: String { localized("satellite.stale") }
    var unavailable: String { localized("satellite.unavailable") }
    func source(for entry: SatelliteEntry, showsImagery: Bool) -> String? {
#if DEBUG
        if entry.isSyntheticPreview { return nil }
#endif
        return showsImagery ? localized("satellite.source") : nil
    }

    func accessibilityValue(for entry: SatelliteEntry, frame: SatelliteFrame?) -> String {
        var details: [String] = []
        if let frame {
            details.append(time(frame.observation.observedAt, spoken: true))
            if entry.freshness == .stale { details.append(stale) }
        } else {
            details.append(unavailable)
        }
        if let source = source(for: entry, showsImagery: frame != nil) {
            details.append(source)
        }
        return details.joined(separator: ". ")
    }

    func time(_ date: Date, spoken: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "Asia/Taipei")
        if spoken {
            formatter.setLocalizedDateFormatFromTemplate("yMMMMd")
            let day = formatter.string(from: date)
            formatter.dateFormat = "HH:mm"
            return String(format: localized("satellite.observed"), day, formatter.string(from: date))
        }
        formatter.setLocalizedDateFormatFromTemplate("Md")
        let day = formatter.string(from: date)
        formatter.dateFormat = "HH:mm"
        return "\(day) \(formatter.string(from: date))"
    }
}

extension EdgeInsets {
    init(widget margin: CGFloat) {
        self.init(top: margin, leading: margin, bottom: margin, trailing: margin)
    }
}
