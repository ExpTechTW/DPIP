import CoreGraphics
import Foundation
import SwiftUI
import WidgetKit
import XCTest

final class RadarRefreshTests: XCTestCase {
    private static let timestamp: Int64 = 1_796_638_800
    private static let transparent = Data(base64Encoded: "R0lGODlhAQABAAAAACH5BAEAAAAALAAAAAABAAEAAAIBADs=")!
    private static let cloud = Data(base64Encoded: "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0egiAcIBJL9pccoov8Z/+c/")!

    func testClockCorrectionDuringListReselectsEligibleSlot() async throws {
        let fixture = try Fixture()
        let old = await fixture.coordinator(Transport()).refresh()
        XCTAssertEqual(old.outcome, .refreshed)
        fixture.time.advance(1_200)
        let new = await fixture.coordinator(Transport(list: "[\(Self.timestamp + 1_200)]")).refresh()
        XCTAssertEqual(new.outcome, .refreshed)
        fixture.time.advance(1_200)
        let transport = Transport(list: "[]", beforeList: { [time = fixture.time] in
            time.advance(0, wall: -1_800)
        })
        let provider = RadarTimelineProvider(coordinator: fixture.coordinator(transport))
        let plan: Timeline<RadarEntry> = await withCheckedContinuation { continuation in
            provider.getTimeline { continuation.resume(returning: $0) }
        }
        XCTAssertEqual(transport.urls.count, 1)
        XCTAssertEqual(plan.entries.first?.frame?.observation.observedAtUnixSeconds, Self.timestamp)
        XCTAssertEqual(plan.entries.map(\.freshness), [.fresh, .stale, .unavailable])
        XCTAssertEqual(plan.entries.last?.date, fixture.time.wall.addingTimeInterval(3_000))
    }

    func testClockCorrectionRestoresPreviouslyExpiredSlotDuringList() async throws {
        for list in ["[]", "[\(Self.timestamp)]"] {
            let fixture = try Fixture()
            let seed = await fixture.coordinator(Transport()).refresh()
            XCTAssertEqual(seed.outcome, .refreshed)
            fixture.time.advance(3_600)
            let transport = Transport(list: list, beforeList: { [time = fixture.time] in
                time.advance(0, wall: -600)
            })
            let provider = RadarTimelineProvider(coordinator: fixture.coordinator(transport))
            let plan: Timeline<RadarEntry> = await withCheckedContinuation { continuation in
                provider.getTimeline { continuation.resume(returning: $0) }
            }
            XCTAssertEqual(transport.urls.count, 1)
            XCTAssertEqual(plan.entries.first?.frame?.observation.observedAtUnixSeconds, Self.timestamp)
            XCTAssertEqual(plan.entries.map(\.freshness), [.stale, .unavailable])
            XCTAssertEqual(plan.entries.last?.date, fixture.time.wall.addingTimeInterval(600))
        }
    }

    func testClockCorrectionCanMakeANewerSlotEligibleWithoutInvalidatingTheFirst() async throws {
        let fixture = try Fixture()
        let old = await fixture.coordinator(Transport()).refresh()
        XCTAssertEqual(old.outcome, .refreshed)
        fixture.time.advance(1_200)
        let new = await fixture.coordinator(Transport(list: "[\(Self.timestamp + 1_200)]")).refresh()
        XCTAssertEqual(new.outcome, .refreshed)
        fixture.time.advance(1_200, wall: -600)
        let transport = Transport(list: "[]", beforeList: { [time = fixture.time] in
            time.advance(0, wall: 900)
        })
        let result = await fixture.coordinator(transport).refresh()
        XCTAssertEqual(transport.urls.count, 1)
        XCTAssertEqual(result.observation?.observation.observedAtUnixSeconds, Self.timestamp + 1_200)
    }

    func testOneUnreadableSlotDoesNotHideValidObservationOrPermitOverwrite() async throws {
        let fixture = try Fixture()
        let seed = await fixture.coordinator(Transport()).refresh()
        XCTAssertEqual(seed.outcome, .refreshed)
        let files = WeatherImageryObservationFiles(containerURL: fixture.directory, namespace: "RadarWidget")
        let slot = files.slots[1]
        try Data("unreadable".utf8).write(to: slot)
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0], ofItemAtPath: slot.path)
        defer { try? manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: slot.path) }
        XCTAssertThrowsError(try files.readRecord(at: slot))
        fixture.time.advance(1_200)
        let transport = Transport()
        let coordinator = fixture.coordinator(transport)
        let cache = await coordinator.cachedObservation(at: fixture.time.wall)
        XCTAssertEqual(cache?.observation.observedAtUnixSeconds, Self.timestamp)
        let result = await coordinator.refresh()
        XCTAssertEqual(result.outcome, .storageFailure)
        XCTAssertEqual(result.observation?.png, seed.observation?.png)
        XCTAssertTrue(transport.urls.isEmpty)
        XCTAssertThrowsError(try files.readRecord(at: slot))
    }

    func testLargeRadarReusesOutlinesAndEchoesWithinRasterBudget() throws {
        let directory = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: directory.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let entry = try renderEntry(color: [255, 72, 0, 255])
        for size in [CGSize(width: 338, height: 354), CGSize(width: 350, height: 365)] {
            for scale in [CGFloat(2), CGFloat(3)] {
                let renderer = MapRaster(bundle: bundle)
                func draw(_ value: RadarEntry) -> MapRaster.RadarLayers {
                    renderer.renderRadar(size: size, scale: scale, isDark: false, mode: .fullColor, entry: value)
                }
                let first = draw(entry)
                let next = draw(RadarEntry(date: entry.date, frame: entry.frame, freshness: .stale))
                let base = try XCTUnwrap(first.base)
                let outlines = try XCTUnwrap(first.outlines)
                let echoes = try XCTUnwrap(first.echoes)
                XCTAssertEqual(base.height, min(1_000, Int(size.height * scale)))
                XCTAssertEqual(base.width, Int((size.width * CGFloat(base.height) / size.height).rounded()))
                XCTAssertTrue(next.outlines === outlines, "\(size) @\(scale)")
                XCTAssertTrue(next.echoes === echoes, "\(size) @\(scale)")
                XCTAssertNotNil(next.base)
                if scale == 2 { XCTAssertTrue(next.base === base) }
                XCTAssertNil(draw(RadarEntry(date: entry.date)).echoes)
            }
        }
    }

    func testRefreshPersistsCompleteEmptyGridAndThrottlesAcrossInstances() async throws {
        let fixture = try Fixture()
        let transport = Transport()
        let result = await fixture.coordinator(transport).refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertEqual(result.diagnostics.requests, 10)
        XCTAssertEqual(result.diagnostics.successfulTiles, 9)
        XCTAssertEqual(result.observation?.observation.observedAtUnixSeconds, Self.timestamp)
        XCTAssertEqual(result.observation?.imagery.isEmpty, true)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, result.observation?.png)
        let tileRequests = transport.urls.filter { $0.pathExtension == "webp" }
        XCTAssertEqual(Set(tileRequests).count, 9)
        XCTAssertTrue(tileRequests.allSatisfy {
            $0.host == "static.core-tnn1.exptech.dev" && $0.path.contains("/\(Self.timestamp)/6/")
        })
        XCTAssertEqual(transport.urls.first?.host, "api.core-tnn1.exptech.dev")

        fixture.time.advance(1_199)
        let throttled = await fixture.coordinator(transport).refresh()
        XCTAssertEqual(throttled.outcome, .throttled)
        XCTAssertEqual(throttled.diagnostics.requests, 0)
        fixture.time.advance(1)
        let unchanged = await fixture.coordinator(transport).refresh()
        XCTAssertEqual(unchanged.outcome, .noUpdate)
        XCTAssertEqual(unchanged.diagnostics.requests, 1)
        XCTAssertEqual(unchanged.observation?.png, result.observation?.png)
    }

    func testEmptyMalformedIncompleteAndInvalidResponsesKeepLastGood() async throws {
        let fixture = try Fixture()
        let seed = await fixture.coordinator(Transport()).refresh()
        let png = try XCTUnwrap(seed.observation?.png)
        for (list, tile, outcome): (String, TileReply, RadarRefreshOutcome) in [
            ("[]", .empty, .noUpdate),
            ("[123.0]", .empty, .invalidObservationList),
            ("[\(Self.timestamp + 3_500)]", .partial, .incompleteObservation),
            ("[\(Self.timestamp + 4_700)]", .invalid, .incompleteObservation),
            ("[\(Self.timestamp + 86_400)]", .empty, .noUpdate)
        ] {
            fixture.time.advance(1_200)
            let result = await fixture.coordinator(Transport(list: list, tile: tile)).refresh()
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(try fixture.store.loadLatest()?.png, png)
            // The disk record survives even after the 60-minute display cutoff.
            XCTAssertEqual(try fixture.store.loadLatest()?.observation.observedAtUnixSeconds, Self.timestamp)
        }
    }

    func testRetryIsSharedAndTransientBackoffEscalates() async throws {
        let fixture = try Fixture()
        let transport = Transport(tile: .transient)
        let coordinator = fixture.coordinator(transport)
        for delay: TimeInterval in [2_400, 3_600] {
            let result = await coordinator.refresh()
            XCTAssertEqual(result.outcome, .transientNetworkFailure)
            XCTAssertEqual(result.diagnostics.retries, 1)
            let due = await coordinator.timelineSchedule().next
            XCTAssertEqual(due, fixture.time.wall.addingTimeInterval(delay))
            fixture.time.advance(delay)
        }
        XCTAssertNil(try fixture.store.loadLatest())
    }

    func testRetryAfterRelativeAndAbsoluteWithClockCorrection() async throws {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        for usesAbsolute in [false, true] {
            let fixture = try Fixture()
            let expiry = fixture.time.wall.addingTimeInterval(7_200)
            let header = usesAbsolute ? formatter.string(from: expiry) : "7200"
            let coordinator = fixture.coordinator(Transport(listError: .httpRetryAfter(status: 429, value: header)))
            let result = await coordinator.refresh()
            XCTAssertEqual(result.outcome, .transientNetworkFailure)
            XCTAssertEqual(result.diagnostics.requests, 1)
            fixture.time.advance(300, wall: -3_600)
            let reloaded = fixture.coordinator(Transport())
            let due = await reloaded.timelineSchedule().next
            XCTAssertEqual(due, usesAbsolute ? expiry : fixture.time.wall.addingTimeInterval(6_900))
            let throttled = await reloaded.refresh()
            XCTAssertEqual(throttled.outcome, .throttled)
        }
    }

    func testRetryAfterSurvivesTheOperationDeadline() async throws {
        let fixture = try Fixture()
        let transport = Transport(listError: .httpRetryAfter(status: 429, value: "7200"), beforeList: { [time = fixture.time] in
            // A response can arrive as the extension runs out of its budget.
            time.advance(12)
        })
        let result = await fixture.coordinator(transport).refresh()
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertEqual(transport.urls.count, 1)

        let nextTransport = Transport()
        let nextCoordinator = fixture.coordinator(nextTransport)
        let due = await nextCoordinator.timelineSchedule().next
        XCTAssertEqual(due, fixture.time.wall.addingTimeInterval(7_200))
        let nextResult = await nextCoordinator.refresh()
        XCTAssertEqual(nextResult.outcome, .throttled)
        XCTAssertTrue(nextTransport.urls.isEmpty)
    }

    func testRequestByteAndNetworkAndOperationDeadlines() async throws {
        for limit in ["request", "byte", "request-time", "network-time", "operation-time"] {
            let fixture = try Fixture()
            var policy = RadarRefreshPolicy()
            switch limit {
            case "request": policy.maximumRequests = 4
            case "byte": policy.totalBytes = 75
            case "request-time":
                policy.requestDuration = 0.01
            case "network-time":
                policy.networkDuration = 0.01
            default: policy.operationDuration = 0.01
            }
            // Use system elapsed time here so the injected slow transfer
            // actually crosses the deadline.
            let transport = Transport(delay: limit.hasSuffix("time") ? 70_000_000 : 0)
            let coordinator = RadarRefreshCoordinator(
                store: fixture.store, transport: transport,
                clock: SatelliteRefreshClock(now: { fixture.time.wall }), policy: policy
            )
            let result = await coordinator.refresh()
            let expected: RadarRefreshOutcome = if limit == "request-time" {
                .transientNetworkFailure
            } else if limit.hasSuffix("time") {
                .deadlineExceeded
            } else {
                .budgetExhausted
            }
            XCTAssertEqual(result.outcome, expected, limit)
            XCTAssertLessThanOrEqual(result.diagnostics.requests, policy.maximumRequests)
            XCTAssertLessThanOrEqual(result.diagnostics.receivedBytes, policy.totalBytes)
            XCTAssertNil(try fixture.store.loadLatest())
        }
    }

    func testWriterOpenFailureUsesOnlyValidReadOnlyCache() async throws {
        enum Cache { case valid, corrupt, incomplete, missing, wrongSource }
        let cases: [(Cache, TimeInterval, Freshness)] = [
            (.valid, 0, .fresh), (.valid, 1_800, .stale), (.valid, 3_599, .stale),
            (.valid, 3_600, .unavailable), (.valid, 3_601, .unavailable), (.valid, -1, .unavailable),
            (.corrupt, 0, .unavailable), (.incomplete, 0, .unavailable),
            (.missing, 0, .unavailable), (.wrongSource, 0, .unavailable),
        ]
        for (cache, age, freshness) in cases {
            let fixture = try Fixture()
            let files = WeatherImageryObservationFiles(containerURL: fixture.directory, namespace: "RadarWidget")
            let slot = files.slots[0]
            let lock = files.coordinationDirectory.appendingPathComponent("refresh.lock")
            let manager = FileManager.default
            if cache != .missing {
                let observation = try XCTUnwrap(RadarObservation(
                    observedAtUnixSeconds: Self.timestamp, sourceNode: cache == .wrongSource ? .tyo1 : .tnn1
                ))
                let tiles = try WeatherImageryGrid.coordinates.map {
                    try RadarTile(observation: observation, coordinate: $0, data: Self.transparent, mimeType: "image/gif")
                }
                let mosaic = try RadarMosaicComposer().compose(tiles)
                try fixture.store.save(mosaic, downloadCompletedAt: fixture.time.wall, committedAt: fixture.time.wall)
                try manager.moveItem(at: lock, to: lock.appendingPathExtension("original"))
                if cache == .corrupt || cache == .incomplete {
                    var bytes = try Data(contentsOf: slot)
                    if cache == .corrupt { bytes[bytes.count - 1] ^= 1 } else { bytes.removeLast(40) }
                    try bytes.write(to: slot)
                }
            }
            try manager.createDirectory(at: lock, withIntermediateDirectories: true)
            XCTAssertThrowsError(try fixture.store.tryAcquireWriter())
            let attempt = files.coordinationDirectory.appendingPathComponent("refresh.json")
            let pending = files.coordinationDirectory.appendingPathComponent("refresh.pending")
            try Data("unchanged".utf8).write(to: attempt)
            try Data("pending".utf8).write(to: pending)
            let paths = files.slots + [attempt, pending]
            let before = paths.map { try? Data(contentsOf: $0) }
            fixture.time.advance(0, wall: age)
            let transport = Transport()
            let coordinator = fixture.coordinator(transport)
            let now = fixture.time.wall
            let readable = await coordinator.cachedObservation(at: now)
            XCTAssertEqual(readable != nil, freshness != .unavailable)
            let result = await coordinator.refresh()
            XCTAssertEqual(result.outcome, .storageFailure)
            XCTAssertEqual(result.observation?.png, readable?.png)
            let entry = RadarTimelinePlanner.entry(
                observation: result.observation, effectiveNow: now, deviceNow: now, policy: .init()
            )
            XCTAssertEqual(entry.freshness, freshness, "cache=\(cache), age=\(age)")
            XCTAssertEqual(result.diagnostics.requests, 0)
            XCTAssertTrue(transport.urls.isEmpty)
            XCTAssertEqual(paths.map { try? Data(contentsOf: $0) }, before)
            XCTAssertTrue(try lock.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true)
        }
    }

    func testFailedRadarLockIsIndependentOfSatelliteWriter() async throws {
        let fixture = try Fixture()
        let seed = await fixture.coordinator(Transport()).refresh()
        let lock = fixture.directory.appendingPathComponent("Library/Application Support/RadarWidget/v1/refresh.lock")
        try FileManager.default.moveItem(at: lock, to: lock.appendingPathExtension("original"))
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
        let started = expectation(description: "Satellite writer reached the list request")
        let gate = AsyncStream<Void>.makeStream()
        let satelliteStore = SatelliteObservationStore(containerURL: fixture.directory)
        let satellite = SatelliteRefreshCoordinator(
            store: satelliteStore,
            transport: SatelliteTransport(probe: TransferProbe(), shouldFail: false, beforeList: {
                started.fulfill()
                for await _ in gate.stream {}
            }),
            clock: fixture.time.clock
        )
        async let update = satellite.refresh()
        await fulfillment(of: [started], timeout: 3)
        XCTAssertNil(try satelliteStore.tryAcquireWriter())
        let transport = Transport()
        let result = await fixture.coordinator(transport).refresh()
        XCTAssertNil(try satelliteStore.tryAcquireWriter())
        gate.continuation.finish()
        let other = await update
        XCTAssertEqual(other.outcome, .refreshed)
        XCTAssertEqual(result.outcome, .storageFailure)
        XCTAssertNotNil(seed.observation)
        XCTAssertEqual(result.observation?.png, seed.observation?.png)
        XCTAssertTrue(transport.urls.isEmpty)
    }

    func testContendedWriterUsesCacheWithoutNetwork() async throws {
        let fixture = try Fixture()
        let seed = await fixture.coordinator(Transport()).refresh()
        let writer = try XCTUnwrap(fixture.store.tryAcquireWriter())
        let contended = await fixture.coordinator(Transport()).refresh()
        withExtendedLifetime(writer) {}
        XCTAssertEqual(contended.outcome, .lockContention)
        XCTAssertEqual(contended.diagnostics.requests, 0)
        XCTAssertEqual(contended.observation?.png, seed.observation?.png)
    }

    func testCancellationRemovesOnlyOneSubscriberAndLastCancellationDoesNotPublish() async throws {
        for cancelBoth in [false, true] {
            let fixture = try Fixture()
            let transport = Transport(delay: 100_000_000)
            let coordinator = fixture.coordinator(transport)
            let a = Task { await coordinator.refresh() }
            let b = Task { await coordinator.refresh() }
            let joined = await waitUntil { await coordinator.activeCallerCount == 2 }
            XCTAssertTrue(joined)
            a.cancel()
            if cancelBoth { b.cancel() }
            let first = await a.value
            let second = await b.value
            XCTAssertEqual(first.outcome, .cancelled)
            XCTAssertEqual(second.outcome, cancelBoth ? .cancelled : .refreshed)
            XCTAssertEqual(try fixture.store.loadLatest() == nil, cancelBoth)
            if !cancelBoth { XCTAssertEqual(transport.urls.count, 10) }
        }
    }

    func testCancelledQueuedPermitDoesNotStarveFollowingProduct() async throws {
        let permits = WeatherImageryNetworkPermits(capacity: 1)
        let firstEntered = expectation(description: "permit held")
        let first = Task {
            try await permits.withPermit {
                firstEntered.fulfill()
                try await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
        await fulfillment(of: [firstEntered], timeout: 1)
        let cancelled = Task { try await permits.withPermit { XCTFail("Cancelled waiter ran") } }
        let queued = await waitUntil { await permits.waitingCount == 1 }
        XCTAssertTrue(queued)
        let surviving = Task { try await permits.withPermit { true } }
        let bothQueued = await waitUntil { await permits.waitingCount == 2 }
        XCTAssertTrue(bothQueued)
        cancelled.cancel()
        let cancelledResult = await cancelled.result
        guard case .failure(let error) = cancelledResult, error is CancellationError else {
            first.cancel()
            return XCTFail("Expected CancellationError")
        }
        first.cancel()
        _ = await first.result
        let acquired = try await surviving.value
        XCTAssertTrue(acquired)
        let waitingCount = await permits.waitingCount
        XCTAssertEqual(waitingCount, 0)
    }

    func testPermitWaitingCountsAgainstNetworkDeadline() async throws {
        let fixture = try Fixture()
        let permits = WeatherImageryNetworkPermits(capacity: 1)
        let occupied = expectation(description: "permit held")
        let holding = Task {
            try await permits.withPermit {
                occupied.fulfill()
                try await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
        defer { holding.cancel() }
        await fulfillment(of: [occupied], timeout: 1)
        var policy = RadarRefreshPolicy()
        policy.networkDuration = 0.025
        let coordinator = RadarRefreshCoordinator(
            store: fixture.store, transport: Transport(), clock: SatelliteRefreshClock(now: { fixture.time.wall }),
            policy: policy, permits: permits
        )
        let result = await coordinator.refresh()
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertEqual(result.diagnostics.requests, 0)
        let waiting = await permits.waitingCount
        XCTAssertEqual(waiting, 0)
    }

    func testProductsShareThreePermitsAndFailuresStayIsolated() async throws {
        for failedProduct in ["none", "radar", "satellite"] {
            let fixture = try Fixture()
            let permits = WeatherImageryNetworkPermits()
            let probe = TransferProbe()
            let radarTransport = Transport(
                listError: failedProduct == "radar" ? .httpStatus(403) : nil, delay: 15_000_000, probe: probe
            )
            let satelliteTransport = SatelliteTransport(probe: probe, shouldFail: failedProduct == "satellite")
            let radar = fixture.coordinator(radarTransport, permits: permits)
            let satelliteStore = SatelliteObservationStore(containerURL: fixture.directory)
            let satellite = SatelliteRefreshCoordinator(
                store: satelliteStore, transport: satelliteTransport, clock: fixture.time.clock, permits: permits
            )
            async let a = radar.refresh()
            async let b = satellite.refresh()
            let (radarResult, satelliteResult) = await (a, b)
            XCTAssertEqual(radarResult.outcome, failedProduct == "radar" ? .networkFailure : .refreshed)
            XCTAssertEqual(satelliteResult.outcome, failedProduct == "satellite" ? .networkFailure : .refreshed)
            XCTAssertEqual(radarResult.diagnostics.requests, failedProduct == "radar" ? 1 : 10)
            XCTAssertEqual(satelliteResult.diagnostics.requests, failedProduct == "satellite" ? 1 : 10)
            XCTAssertEqual(probe.maximum, 3)
            XCTAssertEqual(probe.active, 0)
        }
    }

    func testTimelineProjectsClockAndPreservesEmptyTimestampWithoutNetworkForSnapshot() async throws {
        let fixture = try Fixture()
        let transport = Transport()
        let provider = RadarTimelineProvider(coordinator: fixture.coordinator(transport))
        XCTAssertEqual(provider.placeholder().freshness, .unavailable)
        let cold: RadarEntry = await withCheckedContinuation { continuation in
            provider.getSnapshot { continuation.resume(returning: $0) }
        }
        XCTAssertEqual(cold.freshness, .unavailable)
        XCTAssertEqual(transport.urls.count, 0)

        let plan: Timeline<RadarEntry> = await withCheckedContinuation { continuation in
            provider.getTimeline { continuation.resume(returning: $0) }
        }
        XCTAssertEqual(plan.entries.map(\.freshness), [.fresh, .stale, .unavailable])
        XCTAssertEqual(plan.entries[1].frame?.observation.observedAtUnixSeconds, Self.timestamp)
        XCTAssertNil(plan.entries[2].frame)

        let warm: RadarEntry = await withCheckedContinuation { continuation in
            provider.getSnapshot { continuation.resume(returning: $0) }
        }
        XCTAssertEqual(warm.frame?.imagery.isEmpty, true)
        XCTAssertEqual(transport.urls.count, 10)

        let record = try XCTUnwrap(fixture.store.loadLatest())
        let observed = record.observation.observedAt
        for skew: TimeInterval in [-3_600, 3_600] {
            let corrected = RadarTimelinePlanner.timeline(
                observation: record, effectiveNow: observed.addingTimeInterval(1_799),
                deviceNow: observed.addingTimeInterval(1_799 + skew),
                nextEligibleRefresh: observed.addingTimeInterval(2_000), policy: .init()
            )
            XCTAssertEqual(corrected.entries.map(\.date), [1_799, 1_800, 3_600].map {
                observed.addingTimeInterval($0 + skew)
            })
            XCTAssertEqual(corrected.policy, .after(observed.addingTimeInterval(2_000 + skew)))
        }
        for age: TimeInterval in [-1, 3_600] {
            let now = observed.addingTimeInterval(age)
            let invalid = RadarTimelinePlanner.entry(observation: record, effectiveNow: now, deviceNow: now, policy: .init())
            XCTAssertEqual(invalid.freshness, .unavailable)
        }
    }

    @available(iOS 16.0, *)
    @MainActor func testRadarCaptionWrapsWithoutClippingLocalizedTimes() throws {
        let bundle = try XCTUnwrap(Bundle(url: Bundle.main.builtInPlugInsURL!.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let entry = try renderEntry(color: nil)
        for lang in ["zh-Hant", "en", "ja"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
            let stale = RadarEntry(date: entry.date, frame: entry.frame, freshness: .stale)
            let caption = ImageryWidgetCaption(
                family: .systemMedium, title: copy.title(for: stale),
                state: copy.observationState(for: stale, frame: stale.frame),
                stamp: copy.time(try XCTUnwrap(stale.frame).observation.observedAt), lightInk: true
            ).environment(\.locale, copy.locale).environment(\.dynamicTypeSize, .accessibility5)
            let renderer = ImageRenderer(content: caption)
            renderer.proposedSize = ProposedViewSize(width: 260, height: nil)
            let wide = try XCTUnwrap(renderer.uiImage).size
            XCTAssertLessThanOrEqual(wide.width, 260)
            XCTAssertLessThanOrEqual(wide.height, 109)
            renderer.proposedSize = ProposedViewSize(width: 140, height: nil)
            let narrow = try XCTUnwrap(renderer.uiImage).size
            XCTAssertLessThanOrEqual(narrow.width, 140)
            XCTAssertGreaterThan(narrow.height, wide.height)
        }
    }

    func testSmallRadarChangesDateAtTaipeiMidnightWithoutChangingReloadOrFreshness() throws {
        let imagery = try XCTUnwrap(renderEntry(color: nil).frame?.imagery)
        let copy = RadarWidgetCopy(locale: Locale(identifier: "en-US"))
        let midnight: Int64 = 1_798_732_800 // 2027-01-01 00:00 Asia/Taipei
        for seconds: Int64 in [600, 1800, 2400, 3600] {
            let obs = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: midnight - seconds, sourceNode: .tnn1))
            let date = obs.observedAt
            let record = RadarStoredObservation(observation: obs, downloadCompletedAt: date, committedAt: date,
                                                png: Data(), imagery: imagery)
            let device = date.addingTimeInterval(-7200)
            func plan(_ small: Bool, age: TimeInterval = 0) -> Timeline<RadarEntry> {
                RadarTimelinePlanner.timeline(observation: record, effectiveNow: date.addingTimeInterval(age),
                                              deviceNow: device.addingTimeInterval(age),
                                              nextEligibleRefresh: date.addingTimeInterval(3300), policy: .init(), small: small)
            }
            let full = plan(false)
            let compact = plan(true)
            XCTAssertEqual(full.entries.map { $0.date.timeIntervalSince(device) }, [0, 1800, 3600])
            XCTAssertEqual(compact.policy, full.policy)
            XCTAssertEqual(compact.entries.map { $0.date.timeIntervalSince(device) },
                           Set<TimeInterval>([0, TimeInterval(seconds), 1800, 3600]).sorted())
            for entry in compact.entries.dropLast() {
                let age = entry.date.timeIntervalSince(device)
                XCTAssertEqual(entry.freshness, age < 1800 ? .fresh : .stale)
                XCTAssertEqual(entry.frame?.observation, obs)
                let stamp = copy.compactTime(date, relativeTo: entry.effectiveDate)
                XCTAssertEqual(stamp.count, age < TimeInterval(seconds) ? 5 : 11)
            }
            let last = try XCTUnwrap(compact.entries.last)
            XCTAssertNil(last.frame)
            XCTAssertTrue(last.expired)
            if seconds == 600 {
                let alreadyAcross = try XCTUnwrap(plan(true, age: 601).entries.first)
                XCTAssertEqual(copy.compactTime(date, relativeTo: alreadyAcross.effectiveDate), "12/31 23:50")
                XCTAssertEqual(copy.compactTime(date, relativeTo: date), "23:50")
            }
        }
    }

    func testRenderKeepsSourceColorsAndTransparencyAcrossAppearancesAndCacheIdentity() throws {
        let renderer = MapRaster(bundle: Bundle(for: Self.self))
        let size = CGSize(width: 338, height: 158)
        let red: [UInt8] = [255, 72, 0, 255]
        let green: [UInt8] = [0, 244, 1, 255]
        let first = try renderEntry(color: red)
        let second = try renderEntry(color: green)
        func echoes(_ entry: RadarEntry, size: CGSize, mode: MapRendering = .fullColor,
                    dark: Bool = false) throws -> CGImage {
            try XCTUnwrap(renderer.renderRadar(size: size, scale: 2, isDark: dark, mode: mode, entry: entry).echoes)
        }
        let light = try echoes(first, size: size)
        for (mode, dark): (MapRendering, Bool) in [(.fullColor, false), (.fullColor, true), (.accented, true)] {
            let image = try echoes(first, size: size, mode: mode, dark: dark)
            let bytes = try XCTUnwrap(image.dataProvider?.data as Data?)
            let center = (image.height / 2) * image.bytesPerRow + (image.width / 2) * 4
            XCTAssertEqual(Array(bytes[center..<(center + 4)]), red)
            XCTAssertEqual(Array(bytes.prefix(4)), [0, 0, 0, 0])
            XCTAssertTrue(image === light)
        }
        let revised = try echoes(second, size: size)
        let stale = RadarEntry(date: first.date, frame: first.frame, freshness: .stale)
        XCTAssertFalse(light === revised)
        XCTAssertTrue(light === (try echoes(stale, size: size)))
        XCTAssertFalse(light === (try echoes(first, size: CGSize(width: 320, height: 158))))
        let revisedBytes = try XCTUnwrap(revised.dataProvider?.data as Data?)
        let center = (revised.height / 2) * revised.bytesPerRow + (revised.width / 2) * 4
        XCTAssertEqual(Array(revisedBytes[center..<(center + 4)]), green)
    }

    func testLocalizedAccessibilityNamesTimeStatesAndSources() throws {
        let directory = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: directory.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let empty = try renderEntry(color: nil)
        let populated = try renderEntry(color: [0, 244, 1, 255])
        let stale = RadarEntry(date: empty.date, frame: empty.frame, freshness: .stale)
        let unavailable = RadarEntry(date: empty.date)
        for (language, title, noEcho, older, missing, cwa) in [
            ("zh-TW", "雷達回波", "觀測範圍內未見回波", "較早", "暫缺", "中央氣象署"),
            ("en-US", "Radar", "No echoes in the observed area", "Older", "unavailable", "Central Weather Administration"),
            ("ja-JP", "雨雲レーダー", "観測範囲内にエコーなし", "古い", "取得できません", "中央気象署")
        ] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: language), resourceBundle: bundle)
            XCTAssertEqual(copy.title(for: empty), title)
            XCTAssertEqual(copy.accessibilityTitle(for: empty, family: .systemSmall), title + ". DPIP")
            XCTAssertEqual(copy.accessibilityTitle(for: empty, family: .systemLarge), title)
            XCTAssertEqual(copy.observationState(for: populated, frame: populated.frame), "")
            XCTAssertEqual(copy.observationState(for: empty, frame: empty.frame), copy.localized("none"))
            XCTAssertEqual(copy.observationState(for: stale, frame: stale.frame),
                           copy.localized("earlier") + " · " + copy.localized("none"))
            XCTAssertEqual(copy.observationState(for: unavailable, frame: nil), copy.localized("missing"))
            XCTAssertNotEqual(copy.localized("missing"), "radar.missing")
            let expired = RadarEntry(date: empty.date, expired: true)
            XCTAssertEqual(copy.observationState(for: expired, frame: nil), copy.localized("expired"))
            XCTAssertTrue(copy.accessibilityValue(for: expired, frame: nil).contains(copy.localized("expired")))
            XCTAssertFalse(copy.accessibilityValue(for: expired, frame: nil).contains("18:20"))
            XCTAssertEqual(copy.noEchoes, noEcho)
            let fresh = copy.accessibilityValue(for: empty, frame: empty.frame)
            XCTAssertTrue(fresh.contains(noEcho))
            XCTAssertTrue(fresh.contains(cwa))
            XCTAssertTrue(fresh.contains("ExpTech Studio"))
            XCTAssertTrue(fresh.contains("Natural Earth"))
            XCTAssertTrue(fresh.contains("18:20"))
            XCTAssertFalse(copy.accessibilityValue(for: populated, frame: populated.frame).contains(noEcho))
            XCTAssertTrue(copy.accessibilityValue(for: stale, frame: stale.frame).contains(older))
            let missingValue = copy.accessibilityValue(for: unavailable, frame: nil)
            XCTAssertTrue(missingValue.contains(missing))
            XCTAssertFalse(missingValue.contains(cwa))
        }
    }

    private func renderEntry(color: [UInt8]?) throws -> RadarEntry {
        let side = WeatherImageryGrid.size
        var rgba = Data(count: side * side * 4)
        if let color {
            let start = MapViewport.mosaic
            let center = MapViewport.worldPoint(longitude: 121, latitude: 23.7)
            let (x, y) = (Int(center.x - start.minX), Int(center.y - start.minY))
            for row in y - 20..<y + 20 {
                for column in x - 20..<x + 20 {
                    let offset = (row * side + column) * 4
                    rgba.replaceSubrange(offset..<(offset + 4), with: color)
                }
            }
        }
        let png = try RadarPNG.encode(rgba)
        let imagery = try XCTUnwrap(RadarImagery(rgba: rgba, png: png, isEmpty: color == nil))
        let observation = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: Self.timestamp, sourceNode: .tnn1))
        let date = observation.observedAt
        let record = RadarStoredObservation(observation: observation, downloadCompletedAt: date,
                                            committedAt: date, png: png, imagery: imagery)
        return RadarEntry(date: date, frame: RadarFrame(record), freshness: .fresh)
    }

    private func waitUntil(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<200 {
            if await condition() { return true }
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
        return false
    }

    private final class Fixture {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let time = TestTime()
        let store: RadarObservationStore

        init() throws {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            store = RadarObservationStore(containerURL: directory)
        }

        deinit { try? FileManager.default.removeItem(at: directory) }

        func coordinator(_ transport: Transport, permits: WeatherImageryNetworkPermits = .shared) -> RadarRefreshCoordinator {
            RadarRefreshCoordinator(store: store, transport: transport, clock: time.clock, permits: permits)
        }
    }

    private final class TestTime: @unchecked Sendable {
        let lock = NSLock()
        private var elapsed: TimeInterval = 100
        private var date = Date(timeIntervalSince1970: TimeInterval(RadarRefreshTests.timestamp))
        var wall: Date { lock.withLock { date } }
        var clock: SatelliteRefreshClock {
            SatelliteRefreshClock(now: { self.wall }, instant: { self.lock.withLock { self.elapsed } })
        }
        func advance(_ seconds: TimeInterval, wall: TimeInterval? = nil) {
            lock.withLock {
                date.addTimeInterval(wall ?? seconds)
                elapsed += seconds
            }
        }
    }

    private enum TileReply { case empty, partial, invalid, transient }

    private final class Transport: WeatherImageryHTTPTransport, @unchecked Sendable {
        private let lock = NSLock()
        private var recordedURLs: [URL] = []
        var urls: [URL] { lock.withLock { recordedURLs } }

        let list: String
        let tile: TileReply
        let listError: WeatherImageryTileError?
        let delay: UInt64
        let probe: TransferProbe?
        let beforeList: (@Sendable () -> Void)?

        init(list: String? = nil, tile: TileReply = .empty, listError: WeatherImageryTileError? = nil,
             delay: UInt64 = 0, probe: TransferProbe? = nil, beforeList: (@Sendable () -> Void)? = nil) {
            self.list = list ?? "[\(RadarRefreshTests.timestamp)]"
            self.tile = tile
            self.listError = listError
            self.delay = delay
            self.probe = probe
            self.beforeList = beforeList
        }

        func data(
            for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
            accountBytes: (@Sendable (Int) throws -> Void)?
        ) async throws -> WeatherImageryHTTPBody {
            let url = try XCTUnwrap(request.url)
            lock.withLock { recordedURLs.append(url) }
            probe?.begin()
            defer { probe?.end() }
            if delay > 0 { try await Task.sleep(nanoseconds: delay) }
            let bytes: Data
            let mime: String
            if acceptedMIMETypes.contains("application/json") {
                beforeList?()
                if let listError { throw listError }
                bytes = Data(list.utf8)
                mime = "application/json"
            } else {
                if tile == .transient { throw WeatherImageryTileError.httpStatus(503) }
                if tile == .partial && url.lastPathComponent == "27.webp" {
                    throw WeatherImageryTileError.httpStatus(404)
                }
                bytes = tile == .invalid ? Data("broken".utf8) : RadarRefreshTests.transparent
                mime = "image/gif"
            }
            try accountBytes?(bytes.count)
            return .init(data: bytes, mimeType: mime)
        }
    }

    private struct SatelliteTransport: SatelliteHTTPTransport {
        let probe: TransferProbe
        let shouldFail: Bool
        var beforeList: (@Sendable () async -> Void)? = nil

        func data(for request: URLRequest, maximumBytes: Int, mimeType: String,
                  accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> Data {
            probe.begin()
            defer { probe.end() }
            if mimeType == "application/json" { await beforeList?() }
            try await Task.sleep(nanoseconds: 15_000_000)
            if shouldFail { throw WeatherImageryTileError.httpStatus(403) }
            let bytes = mimeType == "application/json" ? Data("[\(RadarRefreshTests.timestamp)]".utf8) : RadarRefreshTests.cloud
            try accountBytes?(bytes.count)
            return bytes
        }
    }

    private final class TransferProbe: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        private var highest = 0
        var active: Int { lock.withLock { count } }
        var maximum: Int { lock.withLock { highest } }

        func begin() {
            lock.withLock {
                count += 1
                highest = max(highest, count)
            }
        }

        func end() {
            lock.withLock { count -= 1 }
        }
    }

    func testSharedHoldDuringPermitWaitDoesNotCreateNationwideNetworkFailure() async throws {
        try await checkSharedHold(priorFailure: false)
        try await checkSharedHold(priorFailure: true)
    }

    private func checkSharedHold(priorFailure: Bool) async throws {
        let fixture = try Fixture()
        if priorFailure {
            let failed = await fixture.coordinator(Transport(listError: .httpStatus(503))).refresh()
            XCTAssertEqual(failed.outcome, .transientNetworkFailure)
            fixture.time.advance(2_400)
        }
        let permits = WeatherImageryNetworkPermits(capacity: 1)
        let occupied = expectation(description: "permit held before list")
        let holder = Task {
            try await permits.withPermit {
                occupied.fulfill()
                try await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
        defer { holder.cancel() }
        await fulfillment(of: [occupied], timeout: 1)
        let transport = Transport(listError: priorFailure ? .httpStatus(503) : nil)
        let coordinator = fixture.coordinator(transport, permits: permits)
        let refresh = Task { await coordinator.refresh() }
        let queued = await waitUntil { await permits.waitingCount == 1 }
        XCTAssertTrue(queued)
        let time = await fixture.time.clock.timelineTime()
        _ = try fixture.store.serverHold.deadline(at: time, receiving: .init(relative: [(time.instant + 60, nil)]))
        holder.cancel()
        let result = await refresh.value
        XCTAssertEqual(result.outcome, .throttled)
        XCTAssertEqual(result.diagnostics.requests, 0)
        XCTAssertTrue(transport.urls.isEmpty)
        XCTAssertEqual(WeatherImageryAttemptState.read(try fixture.store.loadAttemptState()).failures, priorFailure ? 1 : 0)
        let schedule = await coordinator.timelineSchedule()
        XCTAssertEqual(schedule.next, time.effective.addingTimeInterval(1_200))
        fixture.time.advance(1_199)
        let early = await coordinator.refresh()
        XCTAssertEqual(early.outcome, .throttled)
        fixture.time.advance(1)
        let due = await coordinator.refresh()
        if priorFailure {
            XCTAssertEqual(due.outcome, .transientNetworkFailure)
            let next = await coordinator.timelineSchedule().next
            XCTAssertEqual(next, fixture.time.wall.addingTimeInterval(3_600))
        } else {
            XCTAssertEqual(due.outcome, .refreshed)
        }
    }

    func testOutOfOrderAdmissionAndIndependentDatedAndUndatedHolds() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let hold = RadarServerHold(containerURL: root)
        let boot = UUID()
        let date = Date(timeIntervalSince1970: 1_796_638_801)
        func sample(_ offset: Double) -> WeatherImageryTime {
            .init(effective: date.addingTimeInterval(offset), device: date.addingTimeInterval(offset),
                  instant: 100 + offset, boot: boot, trusted: false)
        }
        let end = date.addingTimeInterval(7201)
        _ = try hold.deadline(at: sample(1), receiving: .init(relative: [(7301, end)]))
        _ = try hold.deadline(at: sample(0))
        XCTAssertEqual(try hold.deadline(at: sample(2)), end)
        _ = try hold.deadline(at: sample(3), receiving: .init(relative: [(8103, nil)]))
        let now = date.addingTimeInterval(601)
        let reboot = WeatherImageryTime(effective: now, device: now, instant: 1, boot: UUID(), trusted: true)
        XCTAssertEqual(try hold.deadline(at: reboot), end)
    }
}
