import SwiftUI
import WidgetKit

/// WidgetKit recolors ordinary black fills to white in Clear and Tinted.
/// A single full-color pixel supplies ink for the masked outline.
private struct ImageryBlackInk: View {
    private static let black: CGImage? = {
        guard let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                                      bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        return context.makeImage()
    }()

    var body: some View {
        Group {
            if #available(iOS 18.0, *), let pixel = Self.black {
                Image(decorative: pixel, scale: 1).resizable().widgetAccentedRenderingMode(.fullColor)
            } else {
                Color.black
            }
        }
    }
}

/// Only the foreground participates in layout and accessibility. Keep the
/// outline on the glyphs, even when WidgetKit recolors ordinary fills.
struct ImageryWidgetCaption: View {
    let family: WidgetFamily
    let title: String
    var source = ""
    var symbol: String?
    var symbolSpacing: CGFloat = 4
    let state: String
    let stamp: String
    let lightInk: Bool
    var accented = false
    @ScaledMetric(relativeTo: .subheadline) private var titleSize = 15.0
    @ScaledMetric(relativeTo: .caption) private var timeSize = 12.0

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type

    private var small: Bool { family == .systemSmall }
    private var titleFont: Font {
        small ? .footnote : .system(size: min(titleSize, family == .systemMedium ? 23 : 31))
    }
    private var detailFont: Font {
        small ? .caption : .system(size: min(timeSize, family == .systemMedium ? 18 : 23))
    }

    private var heading: some View {
        HStack(alignment: small ? .center : .lastTextBaseline, spacing: symbolSpacing) {
            if title.isEmpty {
                Text(verbatim: source).font(small ? .caption.weight(.semibold) : titleFont.bold())
            } else {
                Text(verbatim: title).font(titleFont.bold())
            }
            if let symbol {
                Image(systemName: symbol).font(.caption2).fixedSize().accessibilityHidden(true)
            }
        }
    }

    private var timestamp: some View {
        Text(verbatim: stamp).font(detailFont.bold().monospacedDigit())
            .fixedSize()
    }

    private var row: some View {
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            heading
            Spacer(minLength: small ? 6 : 8)
            timestamp
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            timestamp.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // Wrap the township-level qualifier together with the observation
    // status. Separate lines can overflow a short Medium at AX1.
    var secondary: String {
        guard !title.isEmpty && !source.isEmpty else { return state }
        return state.isEmpty ? source : source + " · " + state
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: small && !stamp.isEmpty ? 0 : 2) {
            if !secondary.isEmpty {
                Text(verbatim: secondary).font(small ? .caption.bold() : detailFont.weight(.semibold))
            }
            // Status never changes the proposal for the primary row. Test
            // intrinsic width before falling back to a separate time line.
            if stamp.isEmpty {
                heading
            } else if #available(iOS 16.0, *) {
                ViewThatFits(in: .horizontal) {
                    row
                    stacked
                }
            } else if small {
                stacked
            } else {
                row
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .dynamicTypeSize(...(small ? DynamicTypeSize.xLarge : .accessibility5))
    }

    private var outline: some View {
        let strong = !small && (contrast == .increased || type.isAccessibilitySize)
        let width: CGFloat = small ? 0.5 : strong ? 1 : 2.0 / 3
        return ZStack {
            caption.offset(x: width)
            caption.offset(x: -width)
            caption.offset(y: width)
            caption.offset(y: -width)
            if strong {
                caption.offset(x: width, y: width)
                caption.offset(x: width, y: -width)
                caption.offset(x: -width, y: width)
                caption.offset(x: -width, y: -width)
            }
        }
        .accessibilityHidden(true)
    }

    var body: some View {
        if #available(iOS 18.0, *), accented {
            caption.foregroundStyle(.white)
                .background {
                    ImageryBlackInk()
                        .mask { outline.padding(1) }
                        .padding(-1)
                        .accessibilityHidden(true)
                }
        } else {
            caption
                .foregroundStyle(lightInk ? Color.white : Color(red: 0.035, green: 0.12, blue: 0.17))
                .background { outline.foregroundStyle(lightInk ? Color.black : Color.white) }
        }
    }
}
