import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import WidgetKit
import XCTest

final class SatelliteTimelineTests: XCTestCase {
    private let screen = CGSize(width: 338, height: 158)

    func testFreshnessBoundariesAndExactTimelineDatesUnderDeviceSkew() async throws {
        let stored = try storedObservation()
        let observedAt = stored.observation.observedAt
        for (age, state): (TimeInterval, Freshness) in [
            (-120.001, .unavailable), (-120, .fresh), (-119.999, .fresh),
            (1_799.999, .fresh), (1_800, .stale), (1_800.001, .stale),
            (7_199.999, .stale), (7_200, .unavailable), (7_200.001, .unavailable),
        ] {
            let time = observedAt.addingTimeInterval(age)
            let entry = SatelliteTimelinePlanner.entry(
                observation: stored, effectiveNow: time, deviceNow: time
            )
            XCTAssertEqual(entry.freshness, state, "age = \(age)")
            XCTAssertEqual(entry.frame?.observation, state == .unavailable ? nil : stored.observation)
        }

        for skew: TimeInterval in [-901.25, 900.25] {
            let effective = observedAt.addingTimeInterval(1_798.125)
            let device = effective.addingTimeInterval(skew)
            let plan = SatelliteTimelinePlanner.timeline(
                observation: stored, effectiveNow: effective, deviceNow: device,
                nextEligibleRefresh: observedAt.addingTimeInterval(2_000)
            )
            XCTAssertEqual(plan.entries.map(\.date), [
                device, observedAt.addingTimeInterval(1_800 + skew), observedAt.addingTimeInterval(7_200 + skew)
            ])
            XCTAssertEqual(plan.entries.map(\.freshness), [.fresh, .stale, .unavailable])
            let fresh = try XCTUnwrap(plan.entries[0].frame)
            let stale = try XCTUnwrap(plan.entries[1].frame)
            XCTAssertTrue(fresh.imagery.image === stale.imagery.image)
            XCTAssertNil(plan.entries[2].frame)
            XCTAssertEqual(plan.policy, .after(observedAt.addingTimeInterval(2_000 + skew)))
        }

        let boundary = observedAt.addingTimeInterval(1_800)
        let stalePlan = SatelliteTimelinePlanner.timeline(
            observation: stored, effectiveNow: boundary, deviceNow: boundary,
            nextEligibleRefresh: nil
        )
        XCTAssertEqual(stalePlan.entries.map(\.date), [boundary, observedAt.addingTimeInterval(7_200)])
        XCTAssertEqual(stalePlan.entries.map(\.freshness), [.stale, .unavailable])
    }

    func testSnapshotAndPlaceholderRemainNetworkFreeAndUseValidatedCache() async throws {
        let env = try Fixture(age: 16, offsets: [0])
        let provider = env.provider()
        XCTAssertEqual(provider.placeholder().freshness, .unavailable)
        let cold = await snapshot(provider)
        XCTAssertEqual(cold.freshness, .unavailable)

        let stored = try env.seed()
        let cached = await snapshot(provider)
        XCTAssertEqual(cached.freshness, .fresh)
        XCTAssertEqual(cached.frame?.observation, stored.observation)

        try Data("corrupt".utf8).write(to: env.slot, options: .atomic)
        let corrupt = await snapshot(provider)
        XCTAssertEqual(corrupt.freshness, .unavailable)
        XCTAssertNil(corrupt.frame)
        let snapshotRequests = await env.transport.requests
        XCTAssertTrue(snapshotRequests.isEmpty)
        let coldTimeline = await timeline(provider)
        XCTAssertEqual(coldTimeline.entries.first?.freshness, .fresh)
        let requests = await env.transport.requests
        XCTAssertEqual(requests.count, 10)
    }

    func testNormalThrottleAndNoNewerObservationKeepOriginalTime() async throws {
        let env = try Fixture(age: 60, offsets: [0], deviceSkew: 600)
        let provider = env.provider()
        let first = await timeline(provider)
        let observed = try SatelliteFixtures.observation()
        XCTAssertEqual(first.entries.first?.frame?.observation, observed)
        XCTAssertEqual(first.policy, .after(env.deviceNow.addingTimeInterval(1_200)))
        let firstRequests = await env.transport.requests
        XCTAssertEqual(firstRequests.count, 10)

        // A new coordinator still honors the reservation persisted in the App Group.
        env.advance(by: 500)
        let throttled = await timeline(env.provider())
        XCTAssertEqual(throttled.entries.first?.frame?.observation, observed)
        XCTAssertEqual(throttled.policy, first.policy)
        let throttledRequests = await env.transport.requests
        XCTAssertEqual(throttledRequests, firstRequests)

        env.advance(by: 700)
        let noUpdate = await timeline(provider)
        XCTAssertEqual(noUpdate.entries.first?.frame?.observation, observed)
        XCTAssertEqual(noUpdate.policy, .after(env.deviceNow.addingTimeInterval(1_200)))
        let finalRequests = await env.transport.requests
        XCTAssertEqual(finalRequests.count, 11)
    }

    func testOfflineKeepsFreshAndStaleImagesThenDropsHardExpiredImage() async throws {
        let env = try Fixture(age: 60, failure: URLError(.notConnectedToInternet), deviceSkew: -3_600)
        let record = try env.seed()
        let provider = env.provider()
        let fresh = await timeline(provider)
        XCTAssertEqual(fresh.entries.first?.freshness, .fresh)
        XCTAssertEqual(fresh.entries.first?.frame?.imagery.revision, record.imagery.revision)
        XCTAssertEqual(fresh.policy, .after(env.deviceNow.addingTimeInterval(2_400)))

        env.advance(by: 2_400)
        let stale = await timeline(provider)
        XCTAssertEqual(stale.entries.first?.freshness, .stale)
        XCTAssertEqual(stale.entries.first?.frame?.observation, record.observation)
        XCTAssertEqual(stale.entries.first?.frame?.imagery.revision, record.imagery.revision)
        XCTAssertEqual(stale.policy, .after(env.deviceNow.addingTimeInterval(3_600)))

        env.advance(by: 4_740)
        let expired = await timeline(provider)
        XCTAssertEqual(expired.entries.map(\.freshness), [.unavailable])
        XCTAssertNil(expired.entries.first?.frame)
    }

    func testRetryAfterAlsoAppliesToContendingTimeline() async throws {
        let env = try Fixture(age: 60, failure: SatelliteTileError.httpRetryAfter(status: 429, value: "9000"))
        let provider = env.provider()
        _ = try env.seed()
        let first = await timeline(provider)
        XCTAssertEqual(first.policy, .after(env.deviceNow.addingTimeInterval(9_000)))
        XCTAssertEqual(first.entries.map(\.freshness), [.fresh, .stale, .unavailable])

        env.advance(by: 300)
        let held = try XCTUnwrap(env.store.tryAcquireWriter())
        let contended = await timeline(env.provider())
        withExtendedLifetime(held) {}
        XCTAssertEqual(contended.policy, first.policy)
        let requests = await env.transport.requests
        XCTAssertEqual(requests.count, 1)
    }

    func testUnavailableStorageAndCancellationStillCompleteExactlyOnce() async throws {
        let env = try Fixture(age: 60)
        let missingStorage = SatelliteRefreshCoordinator(store: nil, transport: env.transport, clock: env.clock)
        let provider = env.provider(coordinator: missingStorage)
        let empty = await timeline(provider)
        XCTAssertEqual(empty.entries.map(\.freshness), [.unavailable])
        XCTAssertEqual(empty.policy, .after(env.deviceNow.addingTimeInterval(1_200)))

        let gate = Gate()
        let blocked = try Fixture(age: 60, offsets: [0], gate: gate)
        let observation = try blocked.seed(offset: -60)
        let expectation = expectation(description: "cancelled callback")
        expectation.assertForOverFulfill = true
        let task = blocked.provider().getTimeline { value in
            XCTAssertEqual(value.entries.first?.frame?.observation, observation.observation)
            expectation.fulfill()
        }
        try await gate.waitUntilRequested()
        task.cancel()
        await task.value
        await fulfillment(of: [expectation], timeout: 3)
        await gate.open()

        let requests = await env.transport.requests
        XCTAssertEqual(requests.count, 0)
    }

    func testProvidersCoalesceOneFlightAcrossConfigurations() async throws {
        XCTAssertTrue(SatelliteTimelineProvider().coordinator === SatelliteTimelineProvider().coordinator)
        let gate = Gate()
        let env = try Fixture(age: 60, offsets: [0], gate: gate)
        let coordinator = env.provider().coordinator
        let first = env.provider(coordinator: coordinator)
        let second = env.provider(coordinator: coordinator)
        let expected = try SatelliteFixtures.observation()
        let callbacks = expectation(description: "both configurations")
        callbacks.expectedFulfillmentCount = 2
        callbacks.assertForOverFulfill = true
        let complete: @Sendable (Timeline<SatelliteEntry>) -> Void = { timeline in
            XCTAssertEqual(timeline.entries.first?.frame?.observation, expected)
            callbacks.fulfill()
        }
        let firstTask = first.getTimeline(completion: complete)
        try await gate.waitUntilRequested()
        let secondTask = second.getTimeline(completion: complete)
        for _ in 0..<300 {
            if await coordinator.activeCallerCount == 2 { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        let subscribers = await coordinator.activeCallerCount
        XCTAssertEqual(subscribers, 2)
        await gate.open()
        await firstTask.value
        await secondTask.value
        await fulfillment(of: [callbacks], timeout: 3)
        let requests = await env.transport.requests
        XCTAssertEqual(requests.count, 10)
    }

    func testMosaicAlignmentCacheInvalidationAndTransparentObservation() throws {
        let mosaic = try SatelliteFixtures.mosaic()
        let observation = mosaic.observation
        let renderer = MapRaster(bundle: Bundle(for: Self.self))
        let date = observation.observedAt
        func entry(_ stored: SatelliteStoredObservation, state: Freshness = .fresh) -> SatelliteEntry {
            SatelliteEntry(date: date, frame: SatelliteFrame(stored), freshness: state)
        }
        let real = entry(try storedObservation(mosaic: mosaic))
        let first = try XCTUnwrap(renderer.render(size: screen, scale: 2, isDark: false, mode: .fullColor, entry: real))
        let same = renderer.render(size: screen, scale: 2, isDark: false, mode: .fullColor, entry: real)
        XCTAssertTrue(first === same)
        XCTAssertEqual([first.width, first.height], [676, 316])

        let stale = renderer.render(size: screen, scale: 2, isDark: false, mode: .fullColor,
                                    entry: entry(try storedObservation(mosaic: mosaic), state: .stale))
        XCTAssertFalse(first === stale)
        let dark = renderer.render(size: screen, scale: 2, isDark: true, mode: .fullColor, entry: real)
        let tinted = renderer.render(size: screen, scale: 2, isDark: false, mode: .accented, entry: real)
        let smaller = renderer.render(size: screen, scale: 1, isDark: false, mode: .fullColor, entry: real)
        XCTAssertFalse(first === dark)
        XCTAssertFalse(first === tinted)
        XCTAssertEqual(smaller?.width, 338)

        let clearTiles = SatelliteTileGrid.coordinates.map {
            SatelliteTile(observation: observation, coordinate: $0, webp: SatelliteFixtures.webp[4])
        }
        let clear = entry(try storedObservation(mosaic: SatelliteMosaicComposer().compose(clearTiles)))
        let clearRaster = try XCTUnwrap(renderer.render(size: screen, scale: 2, isDark: false, mode: .fullColor, entry: clear))
        let unavailable = SatelliteEntry(date: date)
        let base = try XCTUnwrap(renderer.render(size: screen, scale: 2, isDark: false, mode: .fullColor, entry: unavailable))
        XCTAssertFalse(first === clearRaster)
        XCTAssertFalse(base === clearRaster)
        XCTAssertEqual(try SatelliteFixtures.rgba(clearRaster), try SatelliteFixtures.rgba(base))
        XCTAssertEqual(clear.frame?.observation, observation)
        XCTAssertNil(unavailable.frame)

        // The entirely transparent center tile exposes the basemap. Colored
        // east/west edges in the synthetic grid must land on their XYZ side.
        let pixels = try SatelliteFixtures.rgba(first)
        let basePixels = try SatelliteFixtures.rgba(base)
        let size = CGSize(width: first.width, height: first.height)
        let window = MapViewport(size: size).window
        func difference(x: Double, y: Double) -> Bool {
            let column = Int((x - window.minX) * size.width / window.width)
            let row = Int((y - window.minY) * size.height / window.height)
            let offset = (row * first.width + column) * 4
            return pixels[offset..<offset + 4] != basePixels[offset..<offset + 4]
        }
        XCTAssertFalse(difference(x: 13_670, y: 7_070))
        XCTAssertTrue(difference(x: 13_550, y: 7_070))
        XCTAssertTrue(difference(x: 13_850, y: 7_070))
    }

    func testWidgetCreditsAndSpokenOrderForEverySupportedLocale() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: plugIns.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let stored = try storedObservation()
        let frame = SatelliteFrame(stored)
        let entry = SatelliteEntry(date: frame.observation.observedAt, frame: frame, freshness: .stale)
        let expected = [
            "en": "Data: JMA Himawari-9 via NOAA Open Data, ExpTech Studio (exptech.dev)",
            "ja": "データ出典：気象庁 ひまわり9号（NOAA Open Data 経由）、ExpTech Studio（exptech.dev）",
            "zh-Hant": "資料來源：日本氣象廳 Himawari-9（經 NOAA Open Data）、ExpTech Studio（exptech.dev）",
        ]
        for (language, credit) in expected {
            let copy = WidgetCopy(locale: Locale(identifier: language), resourceBundle: bundle)
            XCTAssertEqual(copy.source(for: entry, showsImagery: true), credit)
            XCTAssertEqual(copy.accessibilityValue(for: entry, frame: frame),
                           [copy.time(frame.observation.observedAt, spoken: true), copy.stale, credit]
                            .joined(separator: ". "))
            let fresh = SatelliteEntry(date: entry.date, frame: frame, freshness: .fresh)
            XCTAssertEqual(copy.accessibilityValue(for: fresh, frame: frame),
                           [copy.time(frame.observation.observedAt, spoken: true), credit].joined(separator: ". "))
            XCTAssertEqual(copy.accessibilityValue(for: entry, frame: nil), copy.unavailable)
#if DEBUG
            let preview = SatelliteFixture.fresh.entry()
            XCTAssertNil(copy.source(for: preview, showsImagery: true))
#endif
        }
    }

    @available(iOS 16.0, *)
    @MainActor func testImageryStatusStaysAboveTheSharedBaselineInFullColorAndAccentedModes() throws {
        // Flat-bottomed glyphs of different sizes reveal a bottom-aligned
        // stack. Compare actual ink, including the Clear/Tinted mask.
        func rows(_ status: String, _ accented: Bool, _ size: DynamicTypeSize) throws -> (Int, Int, Int) {
            let caption = ImageryWidgetCaption(family: .systemLarge, title: "HH", state: status,
                                               stamp: "HH", lightInk: accented, accented: accented)
                .environment(\.dynamicTypeSize, size)
                .frame(width: 290, height: 110, alignment: .bottom)
            let renderer = ImageRenderer(content: caption)
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.cgImage)
            let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
                                                  bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                                  space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
            func occupied(_ xs: Range<Int>) -> [Int] {
                (0..<image.height).filter { y in
                    xs.contains { x in bytes[y * context.bytesPerRow + x * 4 + 3] > 127 }
                }
            }
            // Check both tones, not just the silhouette. An all-white
            // mask can have the right bounds and still lose the edge.
            let pixels = stride(from: 0, to: image.height * context.bytesPerRow, by: 4)
            XCTAssertTrue(pixels.contains { bytes[$0 + 3] > 200 && bytes[$0] < 50 })
            XCTAssertTrue(pixels.contains { bytes[$0 + 3] > 200 && bytes[$0] > 200 })
            let left = occupied(0..<450), right = occupied(700..<image.width)
            let baseline = try XCTUnwrap(right.last)
            // Long status labels can span the gap above the primary row.
            // The gap alongside the timestamp itself must stay transparent.
            XCTAssertTrue(occupied(500..<680).allSatisfy { $0 < baseline - 24 })
            return try (XCTUnwrap(left.first), XCTUnwrap(left.last), baseline)
        }
        for accented in [false, true] {
            for size in [DynamicTypeSize.large, .accessibility5] {
                let fresh = try rows("", accented, size)
                for state in ["較早觀測", "Offline · Older", "オフライン · 過去の観測"] {
                    let stale = try rows(state, accented, size)
                    XCTAssertLessThan(stale.0, fresh.0)
                    XCTAssertEqual(stale.1, fresh.1)
                    XCTAssertEqual(stale.2, fresh.2)
                    XCTAssertLessThanOrEqual(abs(stale.1 - stale.2), 2)
                }
            }
        }
    }

    @available(iOS 16.0, *)
    @MainActor func testSatelliteMissingRasterKeepsTheUnavailableCaptionOnTheBottomMargin() throws {
        let bundle = try XCTUnwrap(Bundle(url: Bundle.main.builtInPlugInsURL!.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let frame = try SatelliteFrame(storedObservation())
        let entry = SatelliteEntry(date: frame.observation.observedAt, frame: frame, freshness: .stale)
        let locale = Locale(identifier: "en")
        let margins = EdgeInsets(top: 10, leading: 12, bottom: 16, trailing: 20)
        let view = SatelliteView(entry: entry, family: .systemMedium, margins: margins,
                                 bundle: bundle, rasterizer: MapRaster(bundle: Bundle(for: NSObject.self)))
        let reference = ImageryWidgetCaption(family: .systemMedium,
                                              title: WidgetCopy(locale: locale, resourceBundle: bundle).title,
                                              state: "", stamp: "—", lightInk: false)
            .padding(margins)
        func pixels(_ content: some View) throws -> Data {
            let renderer = ImageRenderer(content: content
                .environment(\.locale, locale)
                .environment(\.colorScheme, .light)
                .frame(width: screen.width, height: screen.height, alignment: .bottom))
            renderer.scale = 2
            return try SatelliteFixtures.rgba(XCTUnwrap(renderer.cgImage))
        }
        let expected = try pixels(reference)
        XCTAssertTrue(expected.contains { $0 != 0 })
        XCTAssertEqual(try pixels(view), expected)
    }

    @available(iOS 16.0, *)
    @MainActor func testSatelliteCaptionFitsLocalizedObservationTimesAndPreviewLabels() throws {
        let bundle = try XCTUnwrap(Bundle(url: Bundle.main.builtInPlugInsURL!.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let observed = try SatelliteFixtures.observation().observedAt
        for lang in ["zh-Hant", "en", "ja"] {
            let copy = WidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
            var titles = [copy.title]
#if DEBUG
            titles.append(copy.preview)
#endif
            for title in titles {
                for family in [WidgetFamily.systemMedium, .systemLarge, .systemExtraLarge] {
                    let caption = ImageryWidgetCaption(
                        family: family, title: title, state: copy.stale, stamp: copy.time(observed), lightInk: false
                    )
                    .environment(\.locale, copy.locale)
                    .environment(\.dynamicTypeSize, .accessibility5)
                    let renderer = ImageRenderer(content: caption)
                    renderer.proposedSize = ProposedViewSize(width: 260, height: nil)
                    let size = try XCTUnwrap(renderer.uiImage).size
                    XCTAssertLessThanOrEqual(size.width, 260, title)
                    XCTAssertLessThanOrEqual(size.height, family == .systemMedium ? 109 : 260, title)
                }
            }
        }
    }

    func testAccentedCloudsKeepFullOpacityBehindTheCaption() throws {
        let renderer = MapRaster(bundle: Bundle(for: Self.self))
        let side = SatelliteTileGrid.size
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        let imagery = SatelliteImagery(image: try XCTUnwrap(context.makeImage()), revision: Data([1]))
        let observation = try SatelliteFixtures.observation()
        let frame = SatelliteFrame(observation: observation, imagery: imagery)
        let entry = SatelliteEntry(date: observation.observedAt, frame: frame, freshness: .stale)
        for size in [screen, CGSize(width: 338, height: 354), CGSize(width: 748, height: 354)] {
            let raw = try XCTUnwrap(renderer.render(size: size, scale: 2, isDark: false,
                                                    mode: .accented, entry: entry))
            let pixels = try SatelliteFixtures.rgba(raw)
            let column = raw.width * 4 / 5
            for y in (raw.height - 130)..<raw.height {
                XCTAssertEqual(pixels[(raw.width * y + column) * 4 + 3], 255, "\(size) row \(y)")
            }
            XCTAssertTrue(raw === renderer.render(size: size, scale: 2, isDark: false,
                                                   mode: .accented, entry: entry))
        }
    }

    func testGeographicMasksCoverTaiwanOutlyingIslandsAndSharedBoundaries() throws {
        let bundle = Bundle(for: Self.self)
        let mainlandAndIslands: [(Double, Double)] = [
            (121.56, 25.03), (120.81, 21.95), (119.57, 23.57), (118.36, 24.45),
            (119.94, 26.16), (121.55, 22.05), (121.48, 22.66),
        ]
        for size in [screen, CGSize(width: 338, height: 354), CGSize(width: 748, height: 354)] {
            let viewport = MapViewport(size: size)
            for (longitude, latitude) in mainlandAndIslands {
                XCTAssertTrue(viewport.window.contains(MapViewport.worldPoint(longitude: longitude, latitude: latitude)))
            }
        }

        func mask(_ name: String) throws -> Data {
            let url = try XCTUnwrap(bundle.url(forResource: name, withExtension: "png", subdirectory: "SatelliteAssets"))
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            XCTAssertEqual(image.width, 1_536)
            XCTAssertEqual(image.height, 1_536)
            return try SatelliteFixtures.rgba(image)
        }

        func alpha(_ pixels: Data, x: Int, y: Int) -> UInt8 {
            pixels[(1_536 * y + x) * 4 + 3]
        }

        let land = try mask("land")
        for (longitude, latitude) in mainlandAndIslands {
            let point = MapViewport.worldPoint(longitude: longitude, latitude: latitude)
            let x = Int(((point.x - MapViewport.mosaic.minX) * 2).rounded())
            let y = Int(((point.y - MapViewport.mosaic.minY) * 2).rounded())
            XCTAssertGreaterThan(alpha(land, x: x, y: y), 200, "\(longitude), \(latitude)")
        }
        XCTAssertEqual(alpha(land, x: 610, y: 811), 0) // Taiwan Strait
        XCTAssertEqual(alpha(land, x: 869, y: 890), 0) // Pacific east of Taiwan

        let coast = try mask("coast")
        XCTAssertGreaterThan(alpha(coast, x: 833, y: 819), 180) // Hualien coastline
        XCTAssertGreaterThan(alpha(coast, x: 759, y: 1_027), 180) // Hengchun Peninsula
        let county = try mask("county")
        XCTAssertGreaterThan(alpha(county, x: 729, y: 803), 180) // Taichung–Changhua
        XCTAssertGreaterThan(alpha(county, x: 818, y: 716), 180) // Taipei–New Taipei
        XCTAssertEqual(alpha(county, x: 759, y: 1_027), 0) // The coast has its own layer.
    }

    func testGeographicAlphaMasksPreserveClippedPixelsAtNativeRenderSizes() throws {
        let bundle = Bundle(for: Self.self)
        let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        for name in ["land", "coast", "county"] {
            let url = try XCTUnwrap(bundle.url(forResource: name, withExtension: "png", subdirectory: "SatelliteAssets"))
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
            let original = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            let compact = try XCTUnwrap(MapRaster.alphaMask(for: original))
            XCTAssertEqual(compact.width, original.width)
            XCTAssertEqual(compact.height, original.height)
            XCTAssertEqual(compact.bitsPerPixel, 8)

            for size in [CGSize(width: 676, height: 316), CGSize(width: 1_014, height: 1_014),
                         CGSize(width: 1_300, height: 611)] {
                func clipped(_ mask: CGImage) throws -> Data {
                    let context = try XCTUnwrap(CGContext(
                        data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                        bytesPerRow: 0, space: srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                    ))
                    context.interpolationQuality = .medium
                    context.clip(to: MapViewport(size: size).drawRect(canvas: size), mask: mask)
                    context.setFillColor(CGColor(gray: 0.2, alpha: 0.85))
                    context.fill(CGRect(origin: .zero, size: size))
                    return Data(bytes: try XCTUnwrap(context.data), count: context.bytesPerRow * context.height)
                }
                let baseline = try clipped(original)
                XCTAssertTrue(baseline.contains { $0 > 0 }, name)
                XCTAssertTrue(try clipped(compact) == baseline, "\(name) at \(size)")
            }
        }
    }

#if DEBUG
    func testPreviewFixturesAreDeterministicAndSeparateFromColdProduction() async throws {
        let bundle = Bundle(for: Self.self)
        for name in ["b13-1796317200", "b13-1796360400"] {
            XCTAssertNil(bundle.url(forResource: name, withExtension: "png", subdirectory: "SatelliteAssets"))
        }
        let first = SatelliteFixture.fresh.entry()
        let same = SatelliteFixture.fresh.entry()
        let stale = SatelliteFixture.stale.entry()
        let alternate = SatelliteFixture.alternate.entry()
        let sample = try XCTUnwrap(first.frame)
        let other = try XCTUnwrap(alternate.frame)
        XCTAssertEqual(try SatelliteFixtures.rgba(sample.imagery.image),
                       try SatelliteFixtures.rgba(XCTUnwrap(same.frame).imagery.image))
        XCTAssertNotEqual(try SatelliteFixtures.rgba(sample.imagery.image),
                          try SatelliteFixtures.rgba(other.imagery.image))
        XCTAssertTrue(first.isSyntheticPreview)
        XCTAssertTrue(stale.isSyntheticPreview)
        XCTAssertTrue(alternate.isSyntheticPreview)
        XCTAssertEqual(first.date, same.date)
        XCTAssertEqual(first.frame?.imagery.revision, same.frame?.imagery.revision)
        XCTAssertEqual(first.frame?.observation, stale.frame?.observation)
        XCTAssertEqual(stale.freshness, .stale)
        XCTAssertNotEqual(first.frame?.observation, alternate.frame?.observation)
        XCTAssertNil(SatelliteFixture.unavailable.entry().frame)

        let env = try Fixture(age: 60)
        let provider = env.provider()
        XCTAssertNil(provider.placeholder().frame)
        XCTAssertFalse(provider.placeholder().isSyntheticPreview)
        let value = await snapshot(provider)
        XCTAssertNil(value.frame)
        XCTAssertFalse(value.isSyntheticPreview)
        let requests = await env.transport.requests
        XCTAssertEqual(requests.count, 0)
        let cold = await timeline(provider)
        XCTAssertEqual(cold.entries.map(\.freshness), [.unavailable])
        XCTAssertNil(cold.entries.first?.frame)
        XCTAssertTrue(cold.entries.allSatisfy { !$0.isSyntheticPreview })
    }
#endif

    private func storedObservation(mosaic: SatelliteMosaic? = nil) throws -> SatelliteStoredObservation {
        let env = try Fixture(age: 0)
        let payload = try mosaic ?? SatelliteFixtures.mosaic()
        try env.store.save(payload, downloadCompletedAt: env.effectiveNow, committedAt: env.effectiveNow)
        return try XCTUnwrap(env.store.loadLatest())
    }

    private func timeline(_ provider: SatelliteTimelineProvider) async -> Timeline<SatelliteEntry> {
        await withCheckedContinuation { continuation in
            provider.getTimeline { continuation.resume(returning: $0) }
        }
    }

    private func snapshot(_ provider: SatelliteTimelineProvider) async -> SatelliteEntry {
        await withCheckedContinuation { continuation in
            provider.getSnapshot { continuation.resume(returning: $0) }
        }
    }
}

private final class Fixture: Sendable {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let transport: Transport
    let time: TestTime
    let deviceSkew: TimeInterval

    init(age: TimeInterval, offsets: [Int64] = [], failure: (any Error)? = nil,
         deviceSkew: TimeInterval = 0, gate: Gate? = nil) throws {
        let observed = try SatelliteFixtures.observation()
        time = TestTime(observed.observedAt.addingTimeInterval(age))
        transport = Transport(observed.observedAtUnixSeconds, offsets: offsets, failure: failure, gate: gate)
        self.deviceSkew = deviceSkew
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    var store: SatelliteObservationStore { .init(containerURL: root) }
    var slot: URL { root.appendingPathComponent("Library/Caches/SatelliteWidget/v1/observation-a.record") }
    var effectiveNow: Date { time.now }
    var deviceNow: Date { effectiveNow.addingTimeInterval(deviceSkew) }
    var clock: SatelliteRefreshClock {
        .init(now: { [time] in time.now },
              deviceNow: { [time, deviceSkew] in time.now.addingTimeInterval(deviceSkew) },
              instant: { [time] in time.elapsed })
    }

    func provider(coordinator: SatelliteRefreshCoordinator? = nil) -> SatelliteTimelineProvider {
        .init(coordinator: coordinator ?? .init(store: store, transport: transport, clock: clock))
    }

    @discardableResult
    func seed(offset: Int64 = 0) throws -> SatelliteStoredObservation {
        try store.save(SatelliteFixtures.mosaic(offset: offset), downloadCompletedAt: effectiveNow,
                       committedAt: effectiveNow)
        return try XCTUnwrap(store.loadLatest())
    }

    func advance(by interval: TimeInterval) { time.advance(by: interval) }
}

private final class TestTime: @unchecked Sendable {
    private var value: Date
    private let start: Date
    private let lock = NSLock()
    init(_ value: Date) {
        self.value = value
        start = value
    }
    var elapsed: TimeInterval { now.timeIntervalSince(start) }
    var now: Date { lock.withLock { value } }
    func advance(by interval: TimeInterval) { lock.withLock { value += interval } }
}

private actor Transport: SatelliteHTTPTransport {
    private let observed: Int64
    private let offsets: [Int64]
    private let failure: (any Error)?
    private let gate: Gate?
    private(set) var requests: [String] = []

    init(_ observed: Int64, offsets: [Int64], failure: (any Error)?, gate: Gate?) {
        self.observed = observed
        self.offsets = offsets
        self.failure = failure
        self.gate = gate
    }

    func data(for request: URLRequest, maximumBytes: Int, mimeType: String,
              accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> Data {
        let url = try XCTUnwrap(request.url)
        requests.append(url.path)
        if let failure { throw failure }
        let data: Data
        if mimeType == "application/json" {
            await gate?.wait()
            let deltas = zip(offsets.dropFirst(), offsets).map { $0 - $1 }
            let values = offsets.first.map { [observed + $0] + deltas } ?? []
            data = Data(("[" + values.map(String.init).joined(separator: ",") + "]").utf8)
        } else {
            let path = url.deletingPathExtension().pathComponents
            let x = try XCTUnwrap(Int(path[path.count - 2]))
            let y = try XCTUnwrap(Int(path[path.count - 1]))
            let index = try XCTUnwrap(SatelliteTileGrid.coordinates.firstIndex(of: .init(z: SatelliteTileGrid.zoom, x: x, y: y)))
            data = SatelliteFixtures.webp[index]
        }
        try accountBytes?(data.count)
        return data
    }
}

private actor Gate {
    private var blocked: CheckedContinuation<Void, Never>?
    private var opened = false

    func wait() async {
        guard !opened else { return }
        await withCheckedContinuation {
            blocked = $0
        }
    }

    func waitUntilRequested() async throws {
        for _ in 0..<300 {
            if blocked != nil { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        _ = try XCTUnwrap(blocked, "Expected a list request to reach the transport")
    }

    func open() {
        opened = true
        blocked?.resume()
        blocked = nil
    }
}
