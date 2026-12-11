import CoreGraphics
import Foundation
import ImageIO

struct MapViewport {
    static let world = Double((1 << SatelliteTileGrid.zoom) * SatelliteTileGrid.tileSize)
    static let mosaic = CGRect(x: SatelliteTileGrid.columns.lowerBound * SatelliteTileGrid.tileSize,
                               y: SatelliteTileGrid.rows.lowerBound * SatelliteTileGrid.tileSize,
                               width: SatelliteTileGrid.size, height: SatelliteTileGrid.size)

    let window: CGRect

    init(size: CGSize) {
        let aspect = size.width / max(1, size.height)
        let center = Self.worldPoint(longitude: 121, latitude: 23.7)
        // Keep the broad survey extent in square widgets and a minimum same-scale
        // north–south span in wide widgets, including iPad's Extra Large ratio.
        let width = max(Self.world * 9.0 / 360, Self.world * 0.0154 * aspect)
        let height = width / aspect
        window = CGRect(x: center.x - width / 2, y: center.y - height / 2,
                        width: width, height: height)
    }

    static func worldPoint(longitude: Double, latitude: Double) -> CGPoint {
        CGPoint(x: world * (longitude + 180) / 360,
                y: world * (1 - asinh(tan(latitude * .pi / 180)) / .pi) / 2)
    }

    func drawRect(canvas: CGSize) -> CGRect {
        let scale = canvas.width / window.width
        return CGRect(x: (Self.mosaic.minX - window.minX) * scale,
                      y: canvas.height - (Self.mosaic.maxY - window.minY) * scale,
                      width: Self.mosaic.width * scale, height: Self.mosaic.height * scale)
    }
}

struct MapPalette {
    let water, land, coast, county: CGColor

    private static func color(_ rgb: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(rgb >> 16) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }

    static let light = Self(water: color(0x7898AD), land: color(0xA5B8B2),
                            coast: color(0x294B5B, 0.85), county: color(0x42616A, 0.35))
    static let dark = Self(water: color(0x142E41), land: color(0x35535A),
                           coast: color(0xC4DADB, 1.0), county: color(0xADCFCF, 0.35))
    static let accented = Self(water: color(0xFFFFFF, 0), land: color(0xFFFFFF, 0.15),
                               coast: color(0xFFFFFF, 1.0), county: color(0xFFFFFF, 0.37))
}

final class MapRaster {
    static let shared = MapRaster(bundle: .main)

    private struct Masks {
        let land: CGImage
        let coast: CGImage
        let county: CGImage

        init?(bundle: Bundle) {
            func asset(_ name: String) -> CGImage? {
                autoreleasepool {
                    guard let url = bundle.url(forResource: name, withExtension: "png", subdirectory: "SatelliteAssets"),
                          let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
                    return MapRaster.alphaMask(for: image) ?? image
                }
            }
            guard let land = asset("land"), let coast = asset("coast"),
                  let county = asset("county") else { return nil }
            self.land = land
            self.coast = coast
            self.county = county
        }
    }

    private static let cloudFade = opacityGradient(from: 0.18)
    private static let outlineFade = opacityGradient(from: 0.56)

    private static func opacityGradient(from opacity: CGFloat) -> CGGradient? {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                   colors: [CGColor(gray: 1, alpha: opacity), CGColor(gray: 1, alpha: 1)] as CFArray,
                   locations: nil)
    }

    private let masks: Masks?
    private let renders = NSCache<NSString, CGImage>()

    init(bundle: Bundle) {
        masks = Masks(bundle: bundle)
        renders.totalCostLimit = 14 * 1024 * 1024
        renders.countLimit = 12
    }

    static func alphaMask(for image: CGImage) -> CGImage? {
        // Quartz clips these RGBA assets using their alpha. Keep just that
        // channel at native resolution and release each decoded RGBA source.
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
        ) else { return nil }
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }

    func render(size: CGSize, scale: CGFloat, isDark: Bool,
                mode: MapRendering, entry: SatelliteEntry, footerHeight: CGFloat = 0) -> CGImage? {
        guard let masks, size.width > 1, size.height > 1 else { return nil }
        let density = min(scale, 1300 / max(size.width, size.height))
        let width = Int((size.width * density).rounded())
        let height = Int((size.height * density).rounded())
        let footerPixels = mode == .accented && entry.frame != nil
            ? Int(min(footerHeight * density, CGFloat(height)).rounded(.up)) : 0
        let frame = entry.frame
        let observation = frame?.observation.observedAtUnixSeconds ?? 0
        let revision = frame?.imagery.revision.base64EncodedString() ?? ""
        // Density also controls the dark shoreline outline at a fixed pixel size.
        let key = "\(width)x\(height)-\(density)-\(mode.rawValue)-\(isDark)-\(entry.freshness.rawValue)-\(observation)-\(revision)-\(footerPixels)" as NSString
        if let rendered = renders.object(forKey: key) { return rendered }

        let canvas = CGSize(width: width, height: height)
        let context = CGContext(data: nil, width: width, height: height,
                                bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let context else { return nil }
        let palette: MapPalette = mode == .accented ? .accented : isDark ? .dark : .light
        let map = MapViewport(size: canvas).drawRect(canvas: canvas)
        let bounds = CGRect(origin: .zero, size: canvas)
        context.interpolationQuality = .medium
        context.setFillColor(palette.water)
        context.fill(bounds)

        func apply(_ image: CGImage, color: CGColor) {
            context.saveGState()
            context.clip(to: map, mask: image)
            context.setFillColor(color)
            context.fill(bounds)
            context.restoreGState()
        }

        apply(masks.land, color: palette.land)
        if let frame {
            context.draw(frame.imagery.image, in: map)
        }
        func protectFooter(_ gradient: CGGradient?) {
            guard footerPixels > 0, let gradient else { return }
            context.saveGState()
            context.setBlendMode(.destinationIn)
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: footerPixels),
                                       end: CGPoint(x: 0, y: CGFloat(footerPixels) + 18 * density),
                                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            context.restoreGState()
        }
        // WidgetKit remaps colors in clear and tinted appearances, but keeps
        // opacity. Give text priority over clouds and keep the outlines visible.
        protectFooter(Self.cloudFade)
        if isDark && mode == .fullColor {
            // A subdued dark outline protects the light shoreline in dense cloud.
            context.saveGState()
            context.translateBy(x: 0, y: -0.65 * density)
            apply(masks.coast, color: CGColor(gray: 0.08, alpha: 0.85))
            context.restoreGState()
        }
        apply(masks.county, color: palette.county)
        apply(masks.coast, color: palette.coast)
        protectFooter(Self.outlineFade)

        guard let result = context.makeImage() else { return nil }
        renders.setObject(result, forKey: key, cost: result.bytesPerRow * result.height)
        return result
    }
}
