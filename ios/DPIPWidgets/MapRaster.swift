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

    private static let cloudFade = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceGray(),
        colors: [CGColor(gray: 1, alpha: 0.65), CGColor(gray: 1, alpha: 1)] as CFArray,
        locations: nil
    )

    private let masks: Masks?
    private let renders = NSCache<NSString, CGImage>()
    private let radarRenders = RadarRasterCache()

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
            if footerPixels > 0, let gradient = Self.cloudFade {
                // WidgetKit remaps colors in clear and tinted appearances but keeps
                // opacity. Fade the cloud layer before drawing the geographic outlines.
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                context.draw(frame.imagery.image, in: map)
                context.saveGState()
                context.setBlendMode(.destinationIn)
                context.drawLinearGradient(gradient, start: .zero,
                                           end: CGPoint(x: 0, y: footerPixels),
                                           options: .drawsAfterEndLocation)
                context.restoreGState()
                context.endTransparencyLayer()
            } else {
                context.draw(frame.imagery.image, in: map)
            }
        }
        if isDark && mode == .fullColor {
            // A subdued dark outline protects the light shoreline in dense cloud.
            context.saveGState()
            context.translateBy(x: 0, y: -0.65 * density)
            apply(masks.coast, color: CGColor(gray: 0.08, alpha: 0.85))
            context.restoreGState()
        }
        apply(masks.county, color: palette.county)
        apply(masks.coast, color: palette.coast)

        guard let result = context.makeImage() else { return nil }
        renders.setObject(result, forKey: key, cost: result.bytesPerRow * result.height)
        return result
    }

    struct RadarLayers {
        let base: CGImage?
        let echoes: CGImage?
        let outlines: CGImage?
    }

    func renderRadar(size: CGSize, scale: CGFloat, isDark: Bool, mode: MapRendering, entry: RadarEntry) -> RadarLayers {
        guard size.width > 1, size.height > 1, scale > 0 else {
            return RadarLayers(base: nil, echoes: nil, outlines: nil)
        }
        let density = min(scale, 1_000 / max(size.width, size.height))
        let width = max(1, Int((size.width * density).rounded()))
        let height = max(1, Int((size.height * density).rounded()))
        let canvas = CGSize(width: width, height: height)
        let bounds = CGRect(origin: .zero, size: canvas)
        let map = MapViewport(size: canvas).drawRect(canvas: canvas)
        let palette: MapPalette = mode == .accented ? .accented : isDark ? .dark : .light
        let viewportKey = "radar-\(width)x\(height)-\(density)"
        let appearanceKey = "\(viewportKey)-\(mode.rawValue)-\(isDark)"

        func render(_ key: String, draw: (CGContext) -> Void) -> CGImage? {
            radarRenders.image(key: key) {
                guard let context = CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return nil }
                draw(context)
                return context.makeImage()
            }
        }

        func apply(_ image: CGImage, color: CGColor, in context: CGContext) {
            context.saveGState()
            context.clip(to: map, mask: image)
            context.setFillColor(color)
            context.fill(bounds)
            context.restoreGState()
        }

        let base = render("\(appearanceKey)-base") { context in
            context.setFillColor(palette.water)
            context.fill(bounds)
            context.interpolationQuality = .medium
            if let masks { apply(masks.land, color: palette.land, in: context) }
        }
        let outlines = masks.flatMap { masks in
            render("\(appearanceKey)-outlines") { context in
                context.interpolationQuality = .medium
                if isDark && mode == .fullColor {
                    context.saveGState()
                    context.translateBy(x: 0, y: -0.65 * density)
                    apply(masks.coast, color: CGColor(gray: 0.08, alpha: 0.85), in: context)
                    context.restoreGState()
                }
                apply(masks.county, color: palette.county, in: context)
                apply(masks.coast, color: palette.coast, in: context)
            }
        }
        let echoes = entry.frame.flatMap { frame -> CGImage? in
            guard !frame.imagery.isEmpty else { return nil }
            let revision = frame.imagery.revision.base64EncodedString()
            // The echo raster is identical across freshness and appearance.
            return render("\(viewportKey)-echoes-\(revision)") {
                $0.interpolationQuality = .none
                $0.draw(frame.imagery.image, in: map)
            }
        }
        return RadarLayers(base: base, echoes: echoes, outlines: outlines)
    }
}

/// Keep explicit allocation costs and evict before retaining the next raster.
private final class RadarRasterCache {
    private let lock = NSLock()
    private let limit = 8 * 1024 * 1024
    private var entries: [(key: String, image: CGImage, cost: Int)] = []
    private var cost = 0

    func image(key: String, render: () -> CGImage?) -> CGImage? {
        lock.withLock {
            if let index = entries.firstIndex(where: { $0.key == key }) {
                let hit = entries.remove(at: index)
                entries.append(hit)
                return hit.image
            }
            guard let image = render() else { return nil }
            let allocation = image.bytesPerRow * image.height
            if allocation <= limit {
                while cost + allocation > limit {
                    cost -= entries.removeFirst().cost
                }
                entries.append((key, image, allocation))
                cost += allocation
            }
            return image
        }
    }
}
