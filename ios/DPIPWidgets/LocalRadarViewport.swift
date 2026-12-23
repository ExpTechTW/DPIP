import CoreGraphics
import Foundation

enum RadarViewportIdentity: Equatable, Sendable {
    case nationwide
    case local(LocalRadarViewport)
}

struct RadarCenter: Equatable, Sendable {
    let longitude: Double
    let latitude: Double

    init?(longitude: Double, latitude: Double) {
        let limit = atan(sinh(Double.pi)) * 180 / .pi
        guard (-180...180).contains(longitude), (-limit...limit).contains(latitude) else { return nil }
        self.longitude = longitude
        self.latitude = latitude
    }

    static func unproject(_ point: CGPoint, world: Double) -> Self? {
        guard world.isFinite, world > 0, (0...world).contains(point.x), (0...world).contains(point.y) else { return nil }
        return Self(longitude: point.x * 360 / world - 180,
                    latitude: atan(sinh(.pi * (1 - 2 * point.y / world))) * 180 / .pi)
    }
}

/// All rectangles use fractional XYZ tile units with north at the top.
/// Kilometres describe the scale at the center, not a geodesic rectangle.
struct LocalRadarViewport: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        case saved(String)
        case currentTownship(String)
        case gps
    }

    enum Family: CaseIterable, Sendable {
        case small, medium, large, extraLarge

        var widthKm: Double {
            switch self {
            case .small: 104
            case .large: 120
            case .medium, .extraLarge: 160
            }
        }
    }

    let source: Source
    let center: RadarCenter
    let family: Family
    let width: Int
    let height: Int
    let grid: WeatherImageryGrid
    let sourceWindow: CGRect
    let crop: CGRect
    let northWest: RadarCenter
    let southEast: RadarCenter

    var world: Double { Double(1 << grid.z) }

    init?(township: WidgetTownship, fallback: Bool, family: Family, width: Int, height: Int, zoom: Int = 9) {
        guard let center = RadarCenter(longitude: township.longitude, latitude: township.latitude) else { return nil }
        self.init(center: center, source: fallback ? .currentTownship(township.regionCode) : .saved(township.regionCode),
                  family: family, width: width, height: height, zoom: zoom)
    }

    init?(gps: RadarCenter, family: Family, width: Int, height: Int, zoom: Int = 9) {
        self.init(center: gps, source: .gps, family: family, width: width, height: height, zoom: zoom)
    }

    private init?(center: RadarCenter, source: Source, family: Family, width: Int, height: Int, zoom: Int) {
        guard zoom == 8 || zoom == 9, (1...1300).contains(width), (1...1300).contains(height) else { return nil }
        let world = Double(1 << zoom)
        let midpoint = MapViewport.worldPoint(longitude: center.longitude, latitude: center.latitude, world: world)
        let units = world / (2 * .pi * 6_378.137 * cos(center.latitude * .pi / 180))
        func window(_ km: Double, _ vertical: Double) -> CGRect {
            CGRect(x: midpoint.x - km * units / 2, y: midpoint.y - vertical * units / 2,
                   width: km * units, height: vertical * units)
        }
        let shared = window(160, 128)
        let vertical = family.widthKm * Double(height) / Double(width)
        guard vertical <= 128, let grid = WeatherImageryGrid(covering: shared, zoom: zoom) else { return nil }
        let crop = window(family.widthKm, vertical)
        guard let nw = RadarCenter.unproject(crop.origin, world: world),
              let se = RadarCenter.unproject(CGPoint(x: crop.maxX, y: crop.maxY), world: world) else { return nil }
        self.source = source
        self.center = center
        self.family = family
        self.width = width
        self.height = height
        self.grid = grid
        self.sourceWindow = shared
        self.crop = crop
        northWest = nw
        southEast = se
    }

    func pixel(longitude: Double, latitude: Double) -> CGPoint {
        let point = MapViewport.worldPoint(longitude: longitude, latitude: latitude, world: world)
        let scale = Double(width) / crop.width
        return CGPoint(x: (point.x - crop.minX) * scale, y: (point.y - crop.minY) * scale)
    }

    // Same fitted ranges as radar_scan_range.dart. Conservatively require
    // the whole crop inside one footprint. This says nothing about uptime.
    var supported: Bool {
        guard northWest.longitude >= 115, southEast.longitude <= 126.5,
              southEast.latitude >= 18, northWest.latitude <= 29 else { return false }
        let sites = [(120.8543, 21.9046, 457.72), (120.0808, 23.1472, 460.29),
                     (121.7644, 25.0735, 459.76), (124.1885, 24.4235, 398.69)]
        let radians = Double.pi / 180
        func square(_ x: Double) -> Double { x * x }
        return sites.contains { lon, lat, radius in
            let delta = max(abs(lon - northWest.longitude), abs(lon - southEast.longitude))
            let limit = square(sin(radius / (2 * 6_371)))
            return [northWest.latitude, southEast.latitude].allSatisfy { y in
                square(sin((y - lat) * radians / 2))
                    + cos(y * radians) * cos(lat * radians) * square(sin(delta * radians / 2)) <= limit
            }
        }
    }
}
