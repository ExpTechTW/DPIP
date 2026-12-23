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

struct LocalRadarBasemap {
    let viewport: LocalRadarViewport
    private let land = CGMutablePath()
    private let county = CGMutablePath()
    private let township = CGMutablePath()
    private let selected = CGMutablePath()

    init(viewport: LocalRadarViewport, resolver: WidgetTownshipResolver, geography: LocalRadarGeography) throws {
        self.viewport = viewport
        func append(_ lines: [[Int]], to path: CGMutablePath, closed: Bool) throws {
            guard !lines.isEmpty else { throw WidgetTownshipResourceError.invalidBoundaryData }
            for line in lines {
                try Task.checkCancellation()
                guard line.count >= (closed ? 6 : 4), line.count.isMultiple(of: 2) else {
                    throw WidgetTownshipResourceError.invalidBoundaryData
                }
                for index in stride(from: 0, to: line.count, by: 2) {
                    let lon = Double(line[index]) / 10_000
                    let lat = Double(line[index + 1]) / 10_000
                    guard (114...127.5).contains(lon), (17...30).contains(lat) else {
                        throw WidgetTownshipResourceError.invalidBoundaryData
                    }
                    let point = viewport.pixel(longitude: lon, latitude: lat)
                    if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                if closed { path.closeSubpath() }
            }
        }
        try append(geography.land, to: land, closed: true)
        try append(geography.county, to: county, closed: false)
        let selectedCode: String?
        switch viewport.source {
        case .saved(let code), .currentTownship(let code): selectedCode = code
        case .gps: selectedCode = nil
        }
        for town in resolver.directory.townships {
            try Task.checkCancellation()
            guard let shape = resolver.boundaries.shape(regionCode: town.regionCode),
                  shape.maxLongitude >= viewport.northWest.longitude, shape.minLongitude <= viewport.southEast.longitude,
                  shape.maxLatitude >= viewport.southEast.latitude, shape.minLatitude <= viewport.northWest.latitude else {
                continue
            }
            let chosen = town.regionCode == selectedCode
            let path = chosen ? selected : township
            for polygon in shape.polygons {
                for ring in polygon.rings {
                    var last: CGPoint?
                    for coordinate in ring {
                        let p = viewport.pixel(longitude: coordinate.longitude, latitude: coordinate.latitude)
                        if let last {
                            // Retain the original selected geometry. Suppress
                            // subpixel segments only in the faint background.
                            if !chosen && hypot(p.x - last.x, p.y - last.y) < 0.5 { continue }
                            path.addLine(to: p)
                        } else {
                            path.move(to: p)
                        }
                        last = p
                    }
                    path.closeSubpath()
                }
            }
        }
        if selectedCode != nil && selected.isEmpty { throw WidgetTownshipResourceError.invalidBoundaryData }
    }

    func isLand(at point: CGPoint) -> Bool {
        land.contains(point, using: .evenOdd)
    }

    /// The caller supplies an upper-left pixel coordinate system and draws
    /// echoes between the land fill and the boundary overlay.
    func drawLand(in context: CGContext, palette: MapPalette) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setFillColor(palette.water)
        context.fill(CGRect(x: 0, y: 0, width: viewport.width, height: viewport.height))
        context.setFillColor(palette.land)
        context.addPath(land)
        context.fillPath(using: .evenOdd)
    }

    func drawBoundaries(in context: CGContext, palette: MapPalette, scale: CGFloat) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setLineJoin(.round)
        context.setLineCap(.round)
        func stroke(_ path: CGPath, _ color: CGColor, _ width: CGFloat, alpha: CGFloat = 1) {
            context.setAlpha(alpha)
            context.setStrokeColor(color)
            context.setLineWidth(width * scale)
            context.addPath(path)
            context.strokePath()
        }
        context.saveGState()
        context.addPath(land)
        context.clip(using: .evenOdd)
        stroke(township, palette.county, 0.4, alpha: 0.55)
        context.restoreGState()
        stroke(county, palette.coast, 0.65, alpha: 0.65)
        stroke(land, palette.coast, 0.85)
        let ink = CGColor(srgbRed: 0.03, green: 0.15, blue: 0.23, alpha: 1)
        let white = CGColor(gray: 1, alpha: 1)
        switch viewport.source {
        case .gps:
            let center = viewport.pixel(longitude: viewport.center.longitude, latitude: viewport.center.latitude)
            let dot = CGRect(x: center.x - 3 * scale, y: center.y - 3 * scale, width: 6 * scale, height: 6 * scale)
            context.setFillColor(white)
            context.fillEllipse(in: dot.insetBy(dx: -1.5 * scale, dy: -1.5 * scale))
            context.setFillColor(ink)
            context.fillEllipse(in: dot)
        case .saved, .currentTownship:
            if case .currentTownship = viewport.source {
                context.setLineDash(phase: 0, lengths: [4 * scale, 3 * scale])
            }
            stroke(selected, white, 2.6)
            stroke(selected, ink, 1.2)
        }
    }
}
