import CoreGraphics
import Foundation

/// Pinned NLSC and Natural Earth vectors from tool/gen/satellite_masks.py.
/// Administrative polygons can include open sea. Only these land rings
/// determine the coastline, including the mainland near offshore islands.
struct LocalRadarGeography: Decodable {
    let land: [[Int]]
    let county: [[Int]]

    static func load(bundle: Bundle) throws -> Self {
        guard let url = bundle.url(forResource: "LocalRadarGeography", withExtension: "json") else {
            throw WidgetTownshipResourceError.missingResource("LocalRadarGeography.json")
        }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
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

enum RadarPosition: Sendable {
    case gps(RadarCenter)
    case township(WidgetTownship)

    // One QPESUMS cell is about 1.25 km. Require half a cell
    // for the marker and at most two cells for an area label.
    static func qualify(_ sample: WidgetLocationSample, now: Date, started: Date,
                        resolver: WidgetTownshipResolver, geography: LocalRadarGeography) -> Self? {
        guard let accuracy = sample.horizontalAccuracy, (0...2500).contains(accuracy),
              sample.timestamp >= started.addingTimeInterval(-1),
              (0...600).contains(now.timeIntervalSince(sample.timestamp)),
              let point = RadarCenter(longitude: sample.longitude, latitude: sample.latitude) else { return nil }
        if sample.precise && accuracy <= 625 { return .gps(point) }

        return containingTown(point, accuracy: accuracy, resolver: resolver, geography: geography).map(Self.township)
    }

    static func containingTown(_ point: RadarCenter, accuracy: Double, resolver: WidgetTownshipResolver,
                               geography: LocalRadarGeography) -> WidgetTownship? {
        guard (0...2500).contains(accuracy) else { return nil }
        // Administrative polygons can extend over water. Require the whole
        // accuracy circle on mapped land and inside the exact boundary.
        guard let code = resolver.boundaries.codeAt(latitude: point.latitude, longitude: point.longitude),
              let shape = resolver.boundaries.shape(regionCode: code),
              let town = resolver.directory.township(regionCode: code) else { return nil }
        let scale = cos(point.latitude * .pi / 180) * 110_000
        func meters(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: (x - point.longitude) * scale, y: (y - point.latitude) * 110_000)
        }
        func clear(_ ring: [CGPoint]) -> Bool {
            guard var a = ring.last else { return false }
            for b in ring {
                let dx = b.x - a.x, dy = b.y - a.y
                let t = min(1, max(0, -(a.x * dx + a.y * dy) / max(0.001, dx * dx + dy * dy)))
                if hypot(a.x + dx * t, a.y + dy * t) <= accuracy + 15 { return false }
                a = b
            }
            return true
        }
        for polygon in shape.polygons {
            for ring in polygon.rings where !clear(ring.map({ meters($0.longitude, $0.latitude) })) { return nil }
        }
        let land = CGMutablePath()
        for line in geography.land {
            guard line.count >= 6, line.count.isMultiple(of: 2) else { return nil }
            let ring = stride(from: 0, to: line.count, by: 2).map {
                meters(Double(line[$0]) / 10000, Double(line[$0 + 1]) / 10000)
            }
            guard clear(ring) else { return nil }
            land.addLines(between: ring)
            land.closeSubpath()
        }
        guard land.contains(.zero, using: .evenOdd) else { return nil }
        return town
    }
}
