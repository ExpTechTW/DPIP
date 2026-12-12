#if DEBUG
import Foundation

/// Procedural cells for Xcode previews. This never enters the App Group cache.
enum RadarFixture {
    static func entry(empty: Bool = false, stale: Bool = false) -> RadarEntry {
        let timestamp: Int64 = 1_704_196_800
        let observation = RadarObservation(observedAtUnixSeconds: timestamp, sourceNode: .tnn1)!
        let date = observation.observedAt.addingTimeInterval(stale ? 1_800 : 0)
        let frame = (empty ? emptyImagery : echoImagery).map {
            RadarFrame(.init(observation: observation, downloadCompletedAt: date, committedAt: date,
                             png: Data(), imagery: $0))
        }
        return RadarEntry(previewDate: date, frame: frame, freshness: stale ? .stale : .fresh)
    }

    private static let emptyImagery = makeImage(empty: true)
    private static let echoImagery = makeImage(empty: false)

    private static func makeImage(empty: Bool) -> RadarImagery? {
        let side = WeatherImageryGrid.size
        var pixels = Data(count: side * side * 4)
        if !empty {
            let palette: [(UInt8, UInt8, UInt8)] = [
                (0, 158, 255), (0, 211, 117), (0, 244, 1), (234, 247, 0), (255, 151, 0), (255, 72, 0)
            ]
            let cells: [(Double, Double, Double, Double)] = [
                (370, 309, 66, 48), (422, 345, 68, 38), (487, 322, 44, 32),
                (325, 389, 30, 52), (458, 415, 49, 24), (568, 426, 51, 37)
            ]
            pixels.withUnsafeMutableBytes { (samples: UnsafeMutableRawBufferPointer) in
                for y in 215..<530 {
                    for x in 215..<660 {
                        let px = Double(x)
                        let py = Double(y)
                        var echo = 0.0
                        for (cx, cy, spreadX, spreadY) in cells {
                            let dx = (px - cx) / spreadX
                            let dy = (py - cy) / spreadY
                            echo = max(echo, exp(-(dx * dx + dy * dy)))
                        }
                        let texture = sin(px * 0.12 + cos(py * 0.08)) * sin(py * 0.09)
                            + 0.35 * cos(px * 0.37 + py * 0.19)
                        let strength = echo + texture * 0.14
                        guard strength > 0.48 else { continue }
                        let stop = min(palette.count - 1, Int((strength - 0.48) * 10))
                        let (red, green, blue) = palette[stop]
                        let i = (y * side + x) * 4
                        samples[i] = red
                        samples[i + 1] = green
                        samples[i + 2] = blue
                        samples[i + 3] = 255
                    }
                }
            }
        }
        guard let png = try? RadarPNG.encode(pixels) else { return nil }
        return RadarImagery(rgba: pixels, png: png, isEmpty: empty)
    }
}
#endif
